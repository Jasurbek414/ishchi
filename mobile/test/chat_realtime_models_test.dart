import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ishchi/core/token_storage.dart';
import 'package:ishchi/models/chat_models.dart';
import 'package:ishchi/models/in_app_notification.dart';
import 'package:ishchi/screens/chat_detail_screen.dart';
import 'package:ishchi/state/chat_provider.dart';
import 'package:ishchi/state/core_providers.dart';
import 'package:ishchi/state/in_app_notification_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MemoryTokenStorage implements TokenStorage {
  @override
  Future<String?> get accessToken async => null;
  @override
  Future<String?> get appPin async => null;
  @override
  Future<void> clear() async {}
  @override
  Future<void> clearAppPin() async {}
  @override
  Future<String?> get refreshToken async => null;
  @override
  Future<String?> get role async => null;
  @override
  Future<void> saveAccessToken(String accessToken) async {}
  @override
  Future<void> saveAppPin(String pin) async {}
  @override
  Future<void> saveSession({
    required String accessToken,
    required String refreshToken,
    required int userId,
    required String role,
  }) async {}
  @override
  Future<int?> get userId async => null;
}

class _FakeThreads extends ChatThreadsNotifier {
  _FakeThreads(this.items);
  final List<ChatThread> items;
  @override
  Future<List<ChatThread>> build() async => items;
  @override
  Future<void> refreshSilently() async {}
}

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

  test('ChatMessageItem toJson/fromJson and copyWith work cleanly', () {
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

    final roundtrip = ChatMessageItem.fromJson(readMsg.toJson());
    expect(roundtrip.id, 10);
    expect(roundtrip.isRead, isTrue);
    expect(roundtrip.text, 'Salom');
  });

  test('InAppNotification extracts top-level threadId from REST payload and clears by thread', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final n1 = InAppNotification.fromMap({
      'id': 101,
      'title': 'Behzod Nazarov',
      'body': 'Salom',
      'type': 'CHAT',
      'threadId': 55,
      'isRead': false,
      'createdAt': DateTime.now().toIso8601String(),
    });
    final n2 = InAppNotification.fromMap({
      'id': 102,
      'title': 'Yangi buyurtma',
      'body': 'Toshkentda ish',
      'type': 'JOB',
      'isRead': false,
      'createdAt': DateTime.now().toIso8601String(),
    });

    expect(n1.chatThreadId, 55);
    expect(n1.type, NotificationType.chat);
    expect(n2.chatThreadId, isNull);

    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        tokenStorageProvider.overrideWithValue(_MemoryTokenStorage()),
        inAppNotificationsProvider.overrideWith(
          (ref) => InAppNotificationNotifier(ref, userId: 7, authenticated: true),
        ),
      ],
    );
    addTearDown(container.dispose);

    final notifier = container.read(inAppNotificationsProvider.notifier);
    notifier.addNotification(n2);
    notifier.addNotification(n1);
    expect(container.read(inAppNotificationsProvider).length, 2);

    notifier.clearChatNotificationsForThread(55);
    final remaining = container.read(inAppNotificationsProvider);
    expect(remaining.map((e) => e.id).toList(), ['102']);
    await Future<void>.delayed(const Duration(milliseconds: 250));
  });

  testWidgets('Chat message bubble wraps short text tightly instead of stretching to maxWidth', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    tester.view.physicalSize = const Size(1080, 2200);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    final now = DateTime.now();
    final thread = ChatThread(
      id: 55,
      peerUserId: 2,
      peerName: 'Dilshod',
      peerPhone: '+998901234567',
      isOnline: true,
      category: ChatCategory.services,
      lastMessagePreview: 'Ha',
      lastMessageType: ChatMessageType.text,
      lastMessageAt: now,
    );
    final shortMsg = ChatMessageItem(
      id: 1,
      threadId: 55,
      senderId: 1,
      isMe: true,
      type: ChatMessageType.text,
      text: 'Ha',
      createdAt: now,
      isRead: true,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          chatThreadsProvider.overrideWith(() => _FakeThreads([thread])),
          chatMessagesProvider(55).overrideWith(
            (ref) => _StubMessagesNotifier(ref, [shortMsg]),
          ),
        ],
        child: const MaterialApp(
          home: ChatDetailScreen(threadId: 55),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();

    final shellFinder = find.byKey(const ValueKey('chat_bubble_shell'));
    expect(shellFinder, findsOneWidget);
    final bubbleSize = tester.getSize(shellFinder);
    final screenWidth = tester.view.physicalSize.width / tester.view.devicePixelRatio;
    // Before fix, Align stretched short bubbles to 0.76 * screenWidth (~298px).
    expect(bubbleSize.width, lessThan(screenWidth * 0.45));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}

class _StubMessagesNotifier extends ChatMessagesNotifier {
  _StubMessagesNotifier(Ref ref, List<ChatMessageItem> initial) : super(ref, 55) {
    state = AsyncData(initial);
  }

  @override
  Future<void> load() async {}

  @override
  Future<void> refreshSilently() async {}
}
