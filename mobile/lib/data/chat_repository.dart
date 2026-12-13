import 'package:dio/dio.dart';

import '../core/api_client.dart';
import '../models/chat_models.dart';

class ChatRepository {
  ChatRepository(this._client);

  final ApiClient _client;

  Future<List<ChatThread>> listThreads() async {
    final res = await _client.getList('/chats/threads');
    return res.map((e) => ChatThread.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<int> getUnreadCount() async {
    final res = await _client.get('/chats/unread-count');
    return (res['unreadCount'] as num?)?.toInt() ?? 0;
  }

  Future<List<ChatContact>> searchContacts([String query = '']) async {
    final res = await _client.getList('/chats/contacts', query: {'q': query});
    return res.map((e) => ChatContact.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<List<ChatContact>> matchContacts(List<String> phones) async {
    if (phones.isEmpty) return const [];
    final res = await _client.postList('/chats/contacts/match', data: {'phones': phones});
    return res.map((e) => ChatContact.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<ChatPeerProfile> getPeerProfile(int userId) async {
    final res = await _client.get('/chats/users/$userId/profile');
    return ChatPeerProfile.fromJson(res);
  }

  Future<ChatThread> openThread({
    int? peerUserId,
    int? workerId,
    int? employerId,
    int? jobId,
    String? orderTitle,
    ChatCategory? category,
  }) async {
    final res = await _client.post('/chats/threads/open', data: {
      if (peerUserId != null) 'peerUserId': peerUserId,
      if (workerId != null) 'workerId': workerId,
      if (employerId != null) 'employerId': employerId,
      if (jobId != null) 'jobId': jobId,
      if (orderTitle != null) 'orderTitle': orderTitle,
      if (category != null) 'category': category.apiValue,
    });
    return ChatThread.fromJson(res);
  }

  Future<ChatThread> getThread(int threadId) async {
    final res = await _client.get('/chats/threads/$threadId');
    return ChatThread.fromJson(res);
  }

  Future<List<ChatMessageItem>> getMessages(int threadId, {int page = 0, int size = 150}) async {
    final res = await _client.getList(
      '/chats/threads/$threadId/messages',
      query: {'page': page, 'size': size},
    );
    return res.map((e) => ChatMessageItem.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<ChatMessageItem> sendText(int threadId, String text, {int? replyToId}) async {
    final res = await _client.post('/chats/threads/$threadId/messages', data: {
      'type': 'TEXT',
      'text': text,
      if (replyToId != null) 'replyToId': replyToId,
    });
    return ChatMessageItem.fromJson(res);
  }

  Future<ChatMessageItem> sendLocation(
    int threadId, {
    required double latitude,
    required double longitude,
    required String address,
    int? replyToId,
  }) async {
    final res = await _client.post('/chats/threads/$threadId/messages', data: {
      'type': 'LOCATION',
      'latitude': latitude,
      'longitude': longitude,
      'locationAddress': address,
      if (replyToId != null) 'replyToId': replyToId,
    });
    return ChatMessageItem.fromJson(res);
  }

  Future<ChatMessageItem> sendImage(
    int threadId,
    String filePath, {
    String? caption,
    int? replyToId,
  }) async {
    final lower = filePath.toLowerCase();
    final subType = lower.endsWith('.png')
        ? 'png'
        : lower.endsWith('.webp')
            ? 'webp'
            : 'jpeg';
    final res = await _client.postMultipart('/chats/threads/$threadId/media', () async {
      return FormData.fromMap({
        'file': await MultipartFile.fromFile(
          filePath,
          contentType: DioMediaType('image', subType),
        ),
        if (caption != null && caption.isNotEmpty) 'caption': caption,
        if (replyToId != null) 'replyToId': replyToId,
      });
    });
    return ChatMessageItem.fromJson(res);
  }

  Future<ChatMessageItem> editMessage(int messageId, String text) async {
    final res = await _client.patch('/chats/messages/$messageId', data: {'text': text});
    return ChatMessageItem.fromJson(res);
  }

  Future<void> deleteMessage(int messageId) async {
    await _client.delete('/chats/messages/$messageId');
  }

  Future<void> markThreadRead(int threadId) async {
    await _client.post('/chats/threads/$threadId/read');
  }

  Future<void> markAllRead() async {
    await _client.post('/chats/read-all');
  }

  Future<void> toggleArchive(int threadId) async {
    await _client.post('/chats/threads/$threadId/archive');
  }

  Future<void> setTyping(int threadId, bool typing) async {
    await _client.post('/chats/threads/$threadId/typing', data: {'typing': typing});
  }

  Future<void> setPresence(bool online) async {
    await _client.post('/chats/presence', data: {'online': online});
  }
}
