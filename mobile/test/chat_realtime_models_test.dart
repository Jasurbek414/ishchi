import 'package:flutter_test/flutter_test.dart';
import 'package:ishchi/models/chat_models.dart';

void main() {
  test('ChatThread parses peerOnline, peerTyping, and formats lastSeenText accurately', () {
    final now = DateTime.now().toUtc();
    final onlineThread = ChatThread.fromJson({
      'id': 1,
      'peerUserId': 42,
      'peerName': 'Behzod Nazarov',
      'peerUsername': 'behzod_usta',
      'peerPhone': '+998901234567',
      'peerOnline': true,
      'peerLastSeenAt': now.toIso8601String(),
      'peerTyping': true,
      'category': 'SERVICES',
      'lastMessagePreview': 'Salom',
      'lastMessageType': 'TEXT',
      'lastMessageAt': now.toIso8601String(),
    });

    expect(onlineThread.isOnline, isTrue);
    expect(onlineThread.peerTyping, isTrue);
    expect(onlineThread.lastSeenText, 'Onlayn');

    final offlineFiveMinAgo = onlineThread.copyWith(
      isOnline: false,
      peerTyping: false,
      peerLastSeenAt: DateTime.now().subtract(const Duration(minutes: 5)),
    );
    expect(offlineFiveMinAgo.isOnline, isFalse);
    expect(offlineFiveMinAgo.peerTyping, isFalse);
    expect(offlineFiveMinAgo.lastSeenText, '5 daqiqa oldin');
  });

  test('ChatMessageItem copyWith updates read status cleanly', () {
    final msg = ChatMessageItem.fromJson({
      'id': 10,
      'threadId': 1,
      'senderId': 7,
      'isMe': true,
      'type': 'TEXT',
      'text': 'Salom',
      'isRead': false,
      'createdAt': DateTime.now().toUtc().toIso8601String(),
    });

    expect(msg.isRead, isFalse);
    final readMsg = msg.copyWith(isRead: true);
    expect(readMsg.isRead, isTrue);
    expect(readMsg.text, 'Salom');
  });
}
