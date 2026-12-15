import 'dart:async';
import 'dart:convert';
import 'dart:io' show WebSocket;

import 'package:flutter/foundation.dart';

import '../core/api_config.dart';
import '../core/token_storage.dart';
import '../models/chat_models.dart';
import '../models/in_app_notification.dart';

sealed class ChatRealtimeEvent {
  const ChatRealtimeEvent();
}

class ChatPresenceEvent extends ChatRealtimeEvent {
  const ChatPresenceEvent({
    required this.userId,
    required this.online,
    this.lastSeenAt,
  });

  final int userId;
  final bool online;
  final DateTime? lastSeenAt;
}

class ChatTypingEvent extends ChatRealtimeEvent {
  const ChatTypingEvent({
    required this.threadId,
    required this.userId,
    required this.typing,
  });

  final int threadId;
  final int userId;
  final bool typing;
}

class ChatMessagePushEvent extends ChatRealtimeEvent {
  const ChatMessagePushEvent({
    required this.threadId,
    required this.message,
    this.updated = false,
  });

  final int threadId;
  final ChatMessageItem message;
  final bool updated;
}

class ChatReadReceiptEvent extends ChatRealtimeEvent {
  const ChatReadReceiptEvent({
    required this.threadId,
    required this.readerId,
  });

  final int threadId;
  final int readerId;
}

class ChatNotificationPushEvent extends ChatRealtimeEvent {
  const ChatNotificationPushEvent(this.notification);

  final InAppNotification notification;
}

class ChatNotificationsClearedEvent extends ChatRealtimeEvent {
  const ChatNotificationsClearedEvent({this.threadId});

  final int? threadId;
}

/// Persistent RFC-6455 WebSocket connection (`/ws/chat`) with automatic
/// keep-alive ping, backoff reconnect, and graceful teardown on app background.
class ChatRealtimeClient {
  ChatRealtimeClient(this._tokenStorage, {Future<bool> Function()? ensureFreshSession})
      : _ensureFreshSession = ensureFreshSession;

  final TokenStorage _tokenStorage;
  final Future<bool> Function()? _ensureFreshSession;
  final _eventsController = StreamController<ChatRealtimeEvent>.broadcast();

  Stream<ChatRealtimeEvent> get events => _eventsController.stream;

  WebSocket? _socket;
  Timer? _pingTimer;
  Timer? _reconnectTimer;
  bool _shouldConnect = false;
  bool _connecting = false;
  int _backoffSeconds = 2;

  bool get isConnected => _socket != null;

  Uri _buildWsUri() {
    final httpBase = ApiConfig.baseUrl.replaceFirst(RegExp(r'/api/?$'), '');
    final wsBase = httpBase.startsWith('https://')
        ? httpBase.replaceFirst('https://', 'wss://')
        : httpBase.replaceFirst('http://', 'ws://');
    return Uri.parse('$wsBase/ws/chat');
  }

  Future<void> connect() async {
    _shouldConnect = true;
    if (kIsWeb || _connecting || _socket != null) return;
    _reconnectTimer?.cancel();
    _connecting = true;
    try {
      if (_ensureFreshSession != null) {
        final ok = await _ensureFreshSession();
        if (!ok || !_shouldConnect) {
          _connecting = false;
          return;
        }
      }
      final token = await _tokenStorage.accessToken;
      if (!_shouldConnect || token == null || token.isEmpty) {
        _connecting = false;
        return;
      }

      final uri = _buildWsUri();
      final socket = await WebSocket.connect(
        uri.toString(),
        headers: {'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 12));

      if (!_shouldConnect) {
        await socket.close();
        _connecting = false;
        return;
      }

      _socket = socket;
      _backoffSeconds = 2;
      try {
        socket.add('{"type":"ping"}');
      } catch (_) {}
      _startPing();

      socket.listen(
        _onRawFrame,
        onError: (_) => _onDisconnected(),
        onDone: _onDisconnected,
        cancelOnError: true,
      );
    } catch (_) {
      _onDisconnected();
    } finally {
      _connecting = false;
    }
  }

  Future<void> disconnect() async {
    _shouldConnect = false;
    _reconnectTimer?.cancel();
    _pingTimer?.cancel();
    final sock = _socket;
    _socket = null;
    if (sock != null) {
      try {
        sock.add(jsonEncode({'type': 'presence', 'online': false}));
        await sock.close().timeout(const Duration(milliseconds: 500));
      } catch (_) {}
    }
  }

  bool sendTyping(int threadId, bool typing) {
    final sock = _socket;
    if (sock == null) return false;
    try {
      sock.add(jsonEncode({
        'type': 'typing',
        'threadId': threadId,
        'typing': typing,
      }));
      return true;
    } catch (_) {
      return false;
    }
  }

  void _startPing() {
    _pingTimer?.cancel();
    _pingTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      final sock = _socket;
      if (sock == null) return;
      try {
        sock.add('{"type":"ping"}');
      } catch (_) {
        _onDisconnected();
      }
    });
  }

  void _onDisconnected() {
    _pingTimer?.cancel();
    _socket = null;
    if (!_shouldConnect || _eventsController.isClosed) return;
    _reconnectTimer?.cancel();
    final delay = _backoffSeconds;
    _backoffSeconds = (_backoffSeconds * 2).clamp(2, 15);
    _reconnectTimer = Timer(Duration(seconds: delay), () {
      if (_shouldConnect) connect();
    });
  }

  void _onRawFrame(dynamic raw) {
    if (raw is! String || _eventsController.isClosed) return;
    try {
      final map = jsonDecode(raw);
      if (map is! Map<String, dynamic>) return;
      switch (map['type']?.toString()) {
        case 'presence':
          final userId = (map['userId'] as num?)?.toInt();
          if (userId != null) {
            _eventsController.add(ChatPresenceEvent(
              userId: userId,
              online: map['online'] == true,
              lastSeenAt: map['lastSeenAt'] != null
                  ? DateTime.tryParse(map['lastSeenAt'].toString())
                  : null,
            ));
          }
          break;
        case 'typing':
          final threadId = (map['threadId'] as num?)?.toInt();
          final userId = (map['userId'] as num?)?.toInt();
          if (threadId != null && userId != null) {
            _eventsController.add(ChatTypingEvent(
              threadId: threadId,
              userId: userId,
              typing: map['typing'] == true,
            ));
          }
          break;
        case 'message':
          final threadId = (map['threadId'] as num?)?.toInt();
          final msgMap = map['message'];
          if (threadId != null && msgMap is Map<String, dynamic>) {
            _eventsController.add(ChatMessagePushEvent(
              threadId: threadId,
              message: ChatMessageItem.fromJson(msgMap),
            ));
          }
          break;
        case 'message_updated':
          final threadId = (map['threadId'] as num?)?.toInt();
          final msgMap = map['message'];
          if (threadId != null && msgMap is Map<String, dynamic>) {
            _eventsController.add(ChatMessagePushEvent(
              threadId: threadId,
              message: ChatMessageItem.fromJson(msgMap),
              updated: true,
            ));
          }
          break;
        case 'read':
          final threadId = (map['threadId'] as num?)?.toInt();
          final readerId = (map['readerId'] as num?)?.toInt();
          if (threadId != null && readerId != null) {
            _eventsController.add(ChatReadReceiptEvent(
              threadId: threadId,
              readerId: readerId,
            ));
          }
          break;
        case 'notification':
          final nMap = map['notification'];
          if (nMap is Map<String, dynamic>) {
            _eventsController.add(ChatNotificationPushEvent(
              InAppNotification.fromMap(nMap),
            ));
          }
          break;
        case 'notifications_cleared':
          _eventsController.add(ChatNotificationsClearedEvent(
            threadId: (map['threadId'] as num?)?.toInt(),
          ));
          break;
      }
    } catch (_) {}
  }

  void dispose() {
    disconnect();
    _eventsController.close();
  }
}
