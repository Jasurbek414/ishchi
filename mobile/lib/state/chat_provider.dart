import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/chat_realtime_client.dart';
import '../models/chat_models.dart';
import 'auth_provider.dart';
import 'core_providers.dart';
import 'in_app_notification_provider.dart';
import 'wallet_provider.dart';

class ChatThreadsNotifier extends AsyncNotifier<List<ChatThread>> {
  Timer? _pollTimer;
  StreamSubscription<ChatRealtimeEvent>? _rtSub;
  final Map<int, Timer> _typingExpiryTimers = {};

  @override
  Future<List<ChatThread>> build() async {
    ref.onDispose(() {
      _pollTimer?.cancel();
      _pollTimer = null;
      _rtSub?.cancel();
      _rtSub = null;
      for (final t in _typingExpiryTimers.values) {
        t.cancel();
      }
      _typingExpiryTimers.clear();
    });

    final auth = ref.watch(authNotifierProvider);
    if (auth.status != AuthStatus.authenticated) {
      return const [];
    }

    _rtSub?.cancel();
    _rtSub = ref.read(chatRealtimeProvider).events.listen(_handleRealtimeEvent);

    // Fallback sync stays gentle (15s) because WebSocket delivers updates live.
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      refreshSilently();
    });

    final uid = auth.userId;
    if (uid != null) {
      try {
        final raw = ref.read(localCacheProvider).readUserList(uid, 'chat_threads');
        if (raw != null && raw.isNotEmpty) {
          // Never show stale persisted online/typing state before live sync arrives.
          final cached = raw
              .map((e) => ChatThread.fromJson(e).copyWith(isOnline: false, peerTyping: false))
              .toList();
          refreshSilently();
          return cached;
        }
      } catch (_) {}
    }

    final fresh = await ref.read(chatRepositoryProvider).listThreads();
    await _persistThreads(uid, fresh);
    return fresh;
  }

  Future<void> _persistThreads(int? userId, List<ChatThread> list) async {
    if (userId == null) return;
    try {
      await ref
          .read(localCacheProvider)
          .writeUserList(userId, 'chat_threads', list.take(80).map((t) => t.toJson()).toList());
    } catch (_) {}
  }

  void _handleRealtimeEvent(ChatRealtimeEvent event) {
    final current = state.valueOrNull;
    if (current == null) return;

    if (event is ChatPresenceEvent) {
      var changed = false;
      final updated = [
        for (final t in current)
          if (t.peerUserId == event.userId)
            (() {
              changed = true;
              return t.copyWith(
                isOnline: event.online,
                peerLastSeenAt: event.lastSeenAt ?? t.peerLastSeenAt,
              );
            })()
          else
            t,
      ];
      if (changed) state = AsyncData(updated);
      return;
    }

    if (event is ChatTypingEvent) {
      _typingExpiryTimers[event.threadId]?.cancel();
      if (event.typing) {
        _typingExpiryTimers[event.threadId] = Timer(const Duration(seconds: 6), () {
          _setThreadTyping(event.threadId, false);
        });
      }
      _setThreadTyping(event.threadId, event.typing);
      return;
    }

    if (event is ChatMessagePushEvent) {
      final idx = current.indexWhere((t) => t.id == event.threadId);
      if (idx == -1) {
        refreshSilently();
        return;
      }
      final existing = current[idx];
      final m = event.message;
      final preview = m.deleted
          ? "Xabar o'chirildi"
          : (m.type == ChatMessageType.image
              ? ((m.text != null && m.text!.trim().isNotEmpty) ? m.text! : "Rasm jo'natildi")
              : (m.type == ChatMessageType.location
                  ? (m.locationAddress ?? 'Joylashuv')
                  : (m.text ?? '')));
      final activeThread = ref.read(activeChatThreadIdProvider);
      final isViewing = activeThread == event.threadId;
      final nextUnread = event.updated || m.isMe || isViewing
          ? existing.unreadCount
          : existing.unreadCount + 1;

      final nextThread = existing.copyWith(
        lastMessagePreview: preview,
        lastMessageType: m.type,
        lastMessageFromMe: m.isMe,
        lastMessageRead: m.isRead,
        lastMessageAt: m.createdAt,
        unreadCount: nextUnread,
        peerTyping: event.updated ? existing.peerTyping : false,
        archived: event.updated ? existing.archived : false,
      );

      if (event.updated) {
        final copy = [...current];
        copy[idx] = nextThread;
        state = AsyncData(copy);
      } else {
        final reordered = [nextThread, ...current.where((t) => t.id != event.threadId)];
        state = AsyncData(reordered);
      }
      return;
    }

    if (event is ChatReadReceiptEvent) {
      final updated = [
        for (final t in current)
          if (t.id == event.threadId && t.lastMessageFromMe && !t.lastMessageRead)
            t.copyWith(lastMessageRead: true)
          else
            t,
      ];
      state = AsyncData(updated);
    }
  }

  void _setThreadTyping(int threadId, bool typing) {
    final current = state.valueOrNull;
    if (current == null) return;
    var changed = false;
    final updated = [
      for (final t in current)
        if (t.id == threadId && t.peerTyping != typing)
          (() {
            changed = true;
            return t.copyWith(peerTyping: typing);
          })()
        else
          t,
    ];
    if (changed) state = AsyncData(updated);
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final fresh = await ref.read(chatRepositoryProvider).listThreads();
      await _persistThreads(ref.read(authNotifierProvider).userId, fresh);
      return fresh;
    });
  }

  Future<void> refreshSilently() async {
    final auth = ref.read(authNotifierProvider);
    if (auth.status != AuthStatus.authenticated) return;
    try {
      final fresh = await ref.read(chatRepositoryProvider).listThreads();
      await _persistThreads(auth.userId, fresh);
      state = AsyncData(fresh);
    } catch (_) {}
  }

  Future<ChatThread> openThread({
    int? peerUserId,
    int? workerId,
    int? employerId,
    int? jobId,
    String? orderTitle,
    ChatCategory? category,
  }) async {
    final thread = await ref.read(chatRepositoryProvider).openThread(
          peerUserId: peerUserId,
          workerId: workerId,
          employerId: employerId,
          jobId: jobId,
          orderTitle: orderTitle,
          category: category,
        );
    final current = state.valueOrNull ?? const [];
    final updated = [thread, ...current.where((t) => t.id != thread.id)];
    state = AsyncData(updated);
    return thread;
  }

  void updateThreadFromLocalMessage(int threadId, ChatMessageItem m, {bool edited = false}) {
    final current = state.valueOrNull;
    if (current == null) return;
    final idx = current.indexWhere((t) => t.id == threadId);
    if (idx == -1) return;
    final existing = current[idx];
    final preview = m.deleted
        ? "Xabar o'chirildi"
        : (m.type == ChatMessageType.image
            ? ((m.text != null && m.text!.trim().isNotEmpty) ? m.text! : "Rasm jo'natildi")
            : (m.type == ChatMessageType.location
                ? (m.locationAddress ?? 'Joylashuv')
                : (m.text ?? '')));
    final nextThread = existing.copyWith(
      lastMessagePreview: preview,
      lastMessageType: m.type,
      lastMessageFromMe: m.isMe,
      lastMessageRead: m.isRead,
      lastMessageAt: m.createdAt,
      archived: edited ? existing.archived : false,
    );
    final updated = edited
        ? ([...current]..[idx] = nextThread)
        : [nextThread, ...current.where((t) => t.id != threadId)];
    state = AsyncData(updated);
    _persistThreads(ref.read(authNotifierProvider).userId, updated);
  }

  void clearThreadUnreadLocally(int threadId) {
    final current = state.valueOrNull;
    if (current == null) return;
    var changed = false;
    final next = [
      for (final t in current)
        if (t.id == threadId && t.unreadCount > 0)
          (() {
            changed = true;
            return t.copyWith(unreadCount: 0);
          })()
        else
          t,
    ];
    if (changed) state = AsyncData(next);
  }

  Future<void> markThreadRead(int threadId) async {
    final current = state.valueOrNull;
    String? peerName;
    if (current != null) {
      for (final t in current) {
        if (t.id == threadId) {
          peerName = t.peerName;
          break;
        }
      }
      state = AsyncData([
        for (final t in current)
          if (t.id == threadId && t.unreadCount > 0) t.copyWith(unreadCount: 0) else t,
      ]);
    }
    ref
        .read(inAppNotificationsProvider.notifier)
        .clearChatNotificationsForThread(threadId, peerName: peerName);
    try {
      await ref.read(chatRepositoryProvider).markThreadRead(threadId);
    } catch (_) {}
  }

  Future<void> markAllRead() async {
    final current = state.valueOrNull;
    if (current != null) {
      state = AsyncData([
        for (final t in current)
          if (t.unreadCount > 0) t.copyWith(unreadCount: 0) else t,
      ]);
    }
    ref.read(inAppNotificationsProvider.notifier).clearAllChatNotifications();
    await ref.read(chatRepositoryProvider).markAllRead();
  }

  Future<void> toggleArchive(int threadId) async {
    final current = state.valueOrNull;
    if (current != null) {
      state = AsyncData([
        for (final t in current)
          if (t.id == threadId) t.copyWith(archived: !t.archived) else t,
      ]);
    }
    await ref.read(chatRepositoryProvider).toggleArchive(threadId);
    await refreshSilently();
  }
}

final chatThreadsProvider = AsyncNotifierProvider<ChatThreadsNotifier, List<ChatThread>>(
  ChatThreadsNotifier.new,
);

/// Currently opened chat detail threadId (null when on list or outside chat).
final activeChatThreadIdProvider = StateProvider<int?>((ref) => null);

final totalUnreadMessagesProvider = Provider<int>((ref) {
  final threads = ref.watch(chatThreadsProvider).valueOrNull ?? const [];
  var total = 0;
  for (final t in threads) {
    if (!t.archived) total += t.unreadCount;
  }
  return total;
});

class ChatMessagesNotifier extends StateNotifier<AsyncValue<List<ChatMessageItem>>> {
  ChatMessagesNotifier(this._ref, this.threadId) : super(const AsyncLoading()) {
    _hydrateFromCache();
    load();
    _rtSub = _ref.read(chatRealtimeProvider).events.listen(_handleRealtimeEvent);
    _pollTimer = Timer.periodic(const Duration(seconds: 12), (_) {
      _pollTick++;
      final wsConnected = _ref.read(chatRealtimeProvider).isConnected;
      if (!wsConnected || _pollTick % 4 == 0) {
        refreshSilently();
      }
    });
  }

  final Ref _ref;
  final int threadId;
  Timer? _pollTimer;
  Timer? _stopTypingTimer;
  StreamSubscription<ChatRealtimeEvent>? _rtSub;
  DateTime? _lastTypingSentAt;
  bool _sendingTypingState = false;
  int _pollTick = 0;

  void _hydrateFromCache() {
    final uid = _ref.read(authNotifierProvider).userId;
    if (uid == null) return;
    try {
      final raw = _ref.read(localCacheProvider).readUserList(uid, 'chat_msgs_$threadId');
      if (raw != null && raw.isNotEmpty) {
        final cached = raw.map(ChatMessageItem.fromJson).toList();
        state = AsyncData(cached);
      }
    } catch (_) {}
  }

  Future<void> _persistMessages(List<ChatMessageItem> list) async {
    final uid = _ref.read(authNotifierProvider).userId;
    if (uid == null) return;
    try {
      final realOnly = list.where((m) => m.id > 0).toList();
      final tail = realOnly.length > 60 ? realOnly.sublist(realOnly.length - 60) : realOnly;
      await _ref
          .read(localCacheProvider)
          .writeUserList(uid, 'chat_msgs_$threadId', tail.map((m) => m.toJson()).toList());
    } catch (_) {}
  }

  void _clearThreadNotifications() {
    final threads = _ref.read(chatThreadsProvider).valueOrNull;
    final peerName = threads?.where((t) => t.id == threadId).firstOrNull?.peerName;
    _ref
        .read(inAppNotificationsProvider.notifier)
        .clearChatNotificationsForThread(threadId, peerName: peerName);
  }

  void _handleRealtimeEvent(ChatRealtimeEvent event) {
    if (!mounted) return;
    if (event is ChatMessagePushEvent && event.threadId == threadId) {
      final current = state.valueOrNull;
      if (current == null) return;
      final myUserId = _ref.read(authNotifierProvider).userId;
      final incoming = myUserId != null
          ? event.message.copyWith(isMe: event.message.senderId == myUserId)
          : event.message;
      if (event.updated) {
        state = AsyncData([
          for (final m in current)
            if (m.id == incoming.id) incoming else m,
        ]);
      } else {
        if (current.any((m) => m.id == incoming.id)) return;
        var droppedOptimistic = false;
        final next = <ChatMessageItem>[];
        for (final m in current) {
          if (!droppedOptimistic && m.id < 0 && incoming.isMe && m.text == incoming.text) {
            droppedOptimistic = true;
            continue;
          }
          next.add(m);
        }
        next.add(incoming);
        state = AsyncData(next);
        _persistMessages(next);
        if (!incoming.isMe) {
          _ref.read(chatThreadsProvider.notifier).markThreadRead(threadId);
        }
      }
      return;
    }

    if (event is ChatReadReceiptEvent && event.threadId == threadId) {
      final current = state.valueOrNull;
      if (current == null) return;
      state = AsyncData([
        for (final m in current)
          if (m.isMe && !m.isRead) m.copyWith(isRead: true) else m,
      ]);
    }
  }

  void onTextChanged(String text) {
    final hasContent = text.trim().isNotEmpty;
    if (!hasContent) {
      clearTyping();
      return;
    }

    final now = DateTime.now();
    if (!_sendingTypingState ||
        _lastTypingSentAt == null ||
        now.difference(_lastTypingSentAt!).inMilliseconds >= 2200) {
      _sendingTypingState = true;
      _lastTypingSentAt = now;
      _dispatchTyping(true);
    }

    _stopTypingTimer?.cancel();
    _stopTypingTimer = Timer(const Duration(milliseconds: 3500), () {
      if (mounted) clearTyping();
    });
  }

  void clearTyping() {
    _stopTypingTimer?.cancel();
    _stopTypingTimer = null;
    if (!_sendingTypingState) return;
    _sendingTypingState = false;
    _lastTypingSentAt = null;
    _dispatchTyping(false);
  }

  void _dispatchTyping(bool typing) {
    final sentViaWs = _ref.read(chatRealtimeProvider).sendTyping(threadId, typing);
    if (!sentViaWs) {
      _ref.read(chatRepositoryProvider).setTyping(threadId, typing).catchError((_) {});
    }
  }

  Future<void> load() async {
    try {
      final msgs = await _ref.read(chatRepositoryProvider).getMessages(threadId);
      if (!mounted) return;
      final current = state.valueOrNull ?? const [];
      final pendingOptimistic = current.where((m) => m.id < 0).toList();
      final combined = [...msgs, ...pendingOptimistic];
      state = AsyncData(combined);
      _persistMessages(msgs);
      _clearThreadNotifications();
      _ref.read(chatThreadsProvider.notifier)
        ..clearThreadUnreadLocally(threadId)
        ..refreshSilently();
    } catch (e, st) {
      if (!mounted) return;
      if (state.valueOrNull == null) {
        state = AsyncError(e, st);
      }
    }
  }

  Future<void> refreshSilently() async {
    try {
      final msgs = await _ref.read(chatRepositoryProvider).getMessages(threadId);
      if (!mounted) return;
      final current = state.valueOrNull ?? const [];
      final pendingOptimistic = current.where((m) => m.id < 0).toList();
      final combined = [...msgs, ...pendingOptimistic];
      state = AsyncData(combined);
      _persistMessages(msgs);
      _clearThreadNotifications();
    } catch (_) {}
  }

  Future<void> sendText(String text, {int? replyToId}) async {
    clearTyping();
    final trimmed = text.trim();
    final myUserId = _ref.read(authNotifierProvider).userId ?? 0;
    final tempId = -DateTime.now().microsecondsSinceEpoch;
    final current = state.valueOrNull ?? const [];
    final replyTarget = replyToId != null ? current.where((m) => m.id == replyToId).firstOrNull : null;
    final optimistic = ChatMessageItem(
      id: tempId,
      threadId: threadId,
      senderId: myUserId,
      isMe: true,
      type: ChatMessageType.text,
      text: trimmed,
      replyToId: replyToId,
      replyToPreview: replyTarget?.text,
      createdAt: DateTime.now(),
      isRead: false,
    );
    state = AsyncData([...current, optimistic]);
    _ref.read(chatThreadsProvider.notifier).updateThreadFromLocalMessage(threadId, optimistic);

    try {
      final msg = await _ref.read(chatRepositoryProvider).sendText(threadId, trimmed, replyToId: replyToId);
      if (!mounted) return;
      final latest = state.valueOrNull ?? const [];
      final alreadyHasReal = latest.any((m) => m.id == msg.id);
      final updatedList = <ChatMessageItem>[];
      for (final m in latest) {
        if (m.id == tempId) {
          if (!alreadyHasReal) updatedList.add(msg);
        } else {
          updatedList.add(m);
        }
      }
      if (!alreadyHasReal && !updatedList.any((m) => m.id == msg.id)) {
        updatedList.add(msg);
      }
      state = AsyncData(updatedList);
      _persistMessages(updatedList);
      _ref.read(chatThreadsProvider.notifier).updateThreadFromLocalMessage(threadId, msg);
      _ref.invalidate(walletProvider);
      _ref.invalidate(starTransactionsProvider);
    } catch (e) {
      if (mounted) {
        final latest = state.valueOrNull ?? const [];
        state = AsyncData(latest.where((m) => m.id != tempId).toList());
      }
      rethrow;
    }
  }

  Future<void> sendImage(String filePath, {String? caption, int? replyToId}) async {
    final msg = await _ref.read(chatRepositoryProvider).sendImage(
          threadId,
          filePath,
          caption: caption,
          replyToId: replyToId,
        );
    if (!mounted) return;
    final current = state.valueOrNull ?? const [];
    if (!current.any((m) => m.id == msg.id)) {
      final updated = [...current, msg];
      state = AsyncData(updated);
      _persistMessages(updated);
    }
    _ref.read(chatThreadsProvider.notifier).updateThreadFromLocalMessage(threadId, msg);
    _ref.invalidate(walletProvider);
    _ref.invalidate(starTransactionsProvider);
  }

  Future<void> sendLocation(double latitude, double longitude, String address, {int? replyToId}) async {
    final msg = await _ref.read(chatRepositoryProvider).sendLocation(
          threadId,
          latitude: latitude,
          longitude: longitude,
          address: address,
          replyToId: replyToId,
        );
    if (!mounted) return;
    final current = state.valueOrNull ?? const [];
    if (!current.any((m) => m.id == msg.id)) {
      final updated = [...current, msg];
      state = AsyncData(updated);
      _persistMessages(updated);
    }
    _ref.read(chatThreadsProvider.notifier).updateThreadFromLocalMessage(threadId, msg);
    _ref.invalidate(walletProvider);
    _ref.invalidate(starTransactionsProvider);
  }

  Future<void> editMessage(int messageId, String newText) async {
    clearTyping();
    final updated = await _ref.read(chatRepositoryProvider).editMessage(messageId, newText);
    if (!mounted) return;
    final current = state.valueOrNull ?? const [];
    final next = [
      for (final m in current)
        if (m.id == messageId) updated else m,
    ];
    state = AsyncData(next);
    _persistMessages(next);
    _ref.read(chatThreadsProvider.notifier).updateThreadFromLocalMessage(threadId, updated, edited: true);
  }

  Future<void> deleteMessage(int messageId) async {
    await _ref.read(chatRepositoryProvider).deleteMessage(messageId);
    if (!mounted) return;
    final current = state.valueOrNull ?? const [];
    ChatMessageItem? updatedDeleted;
    final next = [
      for (final m in current)
        if (m.id == messageId)
          (updatedDeleted = m.copyWith(deleted: true, text: "Xabar o'chirildi"))
        else
          m,
    ];
    state = AsyncData(next);
    _persistMessages(next);
    if (updatedDeleted != null) {
      _ref.read(chatThreadsProvider.notifier).updateThreadFromLocalMessage(threadId, updatedDeleted, edited: true);
    }
  }

  @override
  void dispose() {
    clearTyping();
    _pollTimer?.cancel();
    _rtSub?.cancel();
    super.dispose();
  }
}

final chatMessagesProvider =
    StateNotifierProvider.autoDispose.family<ChatMessagesNotifier, AsyncValue<List<ChatMessageItem>>, int>(
  (ref, threadId) => ChatMessagesNotifier(ref, threadId),
);
