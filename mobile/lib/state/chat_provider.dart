import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/chat_models.dart';
import 'auth_provider.dart';
import 'core_providers.dart';
import 'wallet_provider.dart';

class ChatThreadsNotifier extends AsyncNotifier<List<ChatThread>> {
  Timer? _pollTimer;

  @override
  Future<List<ChatThread>> build() async {
    ref.onDispose(() {
      _pollTimer?.cancel();
      _pollTimer = null;
    });

    final auth = ref.watch(authNotifierProvider);
    if (auth.status != AuthStatus.authenticated) {
      return const [];
    }

    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 6), (_) {
      refreshSilently();
    });

    return ref.read(chatRepositoryProvider).listThreads();
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() => ref.read(chatRepositoryProvider).listThreads());
  }

  Future<void> refreshSilently() async {
    final auth = ref.read(authNotifierProvider);
    if (auth.status != AuthStatus.authenticated) return;
    try {
      final fresh = await ref.read(chatRepositoryProvider).listThreads();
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

  Future<void> markThreadRead(int threadId) async {
    final current = state.valueOrNull;
    if (current != null) {
      state = AsyncData([
        for (final t in current)
          if (t.id == threadId && t.unreadCount > 0) t.copyWith(unreadCount: 0) else t,
      ]);
    }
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
    load();
    _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) => refreshSilently());
  }

  final Ref _ref;
  final int threadId;
  Timer? _pollTimer;

  Future<void> load() async {
    try {
      final msgs = await _ref.read(chatRepositoryProvider).getMessages(threadId);
      if (!mounted) return;
      state = AsyncData(msgs);
      _ref.read(chatThreadsProvider.notifier).refreshSilently();
    } catch (e, st) {
      if (!mounted) return;
      state = AsyncError(e, st);
    }
  }

  Future<void> refreshSilently() async {
    try {
      final msgs = await _ref.read(chatRepositoryProvider).getMessages(threadId);
      if (!mounted) return;
      state = AsyncData(msgs);
      _ref.read(chatThreadsProvider.notifier).refreshSilently();
    } catch (_) {}
  }

  Future<void> sendText(String text, {int? replyToId}) async {
    final msg = await _ref.read(chatRepositoryProvider).sendText(threadId, text, replyToId: replyToId);
    final current = state.valueOrNull ?? const [];
    state = AsyncData([...current, msg]);
    _ref.read(chatThreadsProvider.notifier).refreshSilently();
    _ref.invalidate(walletProvider);
    _ref.invalidate(starTransactionsProvider);
  }

  Future<void> sendImage(String filePath, {String? caption, int? replyToId}) async {
    final msg = await _ref.read(chatRepositoryProvider).sendImage(
          threadId,
          filePath,
          caption: caption,
          replyToId: replyToId,
        );
    final current = state.valueOrNull ?? const [];
    state = AsyncData([...current, msg]);
    _ref.read(chatThreadsProvider.notifier).refreshSilently();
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
    final current = state.valueOrNull ?? const [];
    state = AsyncData([...current, msg]);
    _ref.read(chatThreadsProvider.notifier).refreshSilently();
    _ref.invalidate(walletProvider);
    _ref.invalidate(starTransactionsProvider);
  }

  Future<void> editMessage(int messageId, String newText) async {
    final updated = await _ref.read(chatRepositoryProvider).editMessage(messageId, newText);
    final current = state.valueOrNull ?? const [];
    state = AsyncData([
      for (final m in current)
        if (m.id == messageId) updated else m,
    ]);
    _ref.read(chatThreadsProvider.notifier).refreshSilently();
  }

  Future<void> deleteMessage(int messageId) async {
    await _ref.read(chatRepositoryProvider).deleteMessage(messageId);
    await refreshSilently();
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }
}

final chatMessagesProvider =
    StateNotifierProvider.autoDispose.family<ChatMessagesNotifier, AsyncValue<List<ChatMessageItem>>, int>(
  (ref, threadId) => ChatMessagesNotifier(ref, threadId),
);
