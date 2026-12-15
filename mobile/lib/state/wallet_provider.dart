import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api_exception.dart';
import '../models/page_response.dart';
import '../models/wallet.dart';
import 'auth_provider.dart';
import 'core_providers.dart';

class WalletNotifier extends AsyncNotifier<Wallet> {
  static const _cacheKey = 'wallet';

  @override
  Future<Wallet> build() async {
    final auth = ref.watch(authNotifierProvider.select((s) => (status: s.status, userId: s.userId)));
    final userId = auth.userId;
    if (auth.status != AuthStatus.authenticated || userId == null) {
      throw const ApiException('Tizimga kirish talab qilinadi');
    }
    Wallet? cached;
    try {
      final raw = ref.read(localCacheProvider).readUserMap(userId, _cacheKey);
      if (raw != null) cached = Wallet.fromJson(raw);
    } catch (_) {}

    if (cached != null) {
      _refreshSilently(userId);
      return cached;
    }

    final fresh = await ref.read(walletRepositoryProvider).getWallet();
    await _persist(userId, fresh);
    return fresh;
  }

  Future<void> _refreshSilently(int userId) async {
    try {
      final before = ref.read(authNotifierProvider);
      if (before.status != AuthStatus.authenticated || before.userId != userId) return;
      final fresh = await ref.read(walletRepositoryProvider).getWallet();
      await _persist(userId, fresh);
      final after = ref.read(authNotifierProvider);
      if (after.status == AuthStatus.authenticated && after.userId == userId) {
        state = AsyncData(fresh);
      }
    } catch (_) {}
  }

  Future<void> _persist(int? userId, Wallet w) async {
    if (userId == null) return;
    try {
      await ref.read(localCacheProvider).writeUserMap(userId, _cacheKey, w.toJson());
    } catch (_) {}
  }

  Future<void> topUp(num amount) async {
    final wallet = await ref.read(walletRepositoryProvider).topUp(amount);
    await _persist(ref.read(authNotifierProvider).userId, wallet);
    state = AsyncData(wallet);
    ref.invalidate(walletTransactionsProvider);
  }

  Future<void> purchaseStars(int starsCount) async {
    final wallet = await ref.read(walletRepositoryProvider).purchaseStars(starsCount);
    await _persist(ref.read(authNotifierProvider).userId, wallet);
    state = AsyncData(wallet);
    ref.invalidate(walletTransactionsProvider);
    ref.invalidate(starTransactionsProvider);
  }
}

final walletProvider = AsyncNotifierProvider<WalletNotifier, Wallet>(WalletNotifier.new);

final walletTransactionsProvider = FutureProvider.autoDispose<PageResponse<WalletTransaction>>((ref) async {
  final auth = ref.watch(authNotifierProvider.select((s) => (status: s.status, userId: s.userId)));
  if (auth.status != AuthStatus.authenticated || auth.userId == null) {
    return PageResponse<WalletTransaction>(
      content: const [],
      page: 0,
      size: 50,
      totalElements: 0,
      totalPages: 0,
      last: true,
    );
  }
  return ref.watch(walletRepositoryProvider).getTransactions(size: 50);
});

final starTransactionsProvider = FutureProvider.autoDispose<PageResponse<StarTransaction>>((ref) async {
  final auth = ref.watch(authNotifierProvider.select((s) => (status: s.status, userId: s.userId)));
  if (auth.status != AuthStatus.authenticated || auth.userId == null) {
    return PageResponse<StarTransaction>(
      content: const [],
      page: 0,
      size: 50,
      totalElements: 0,
      totalPages: 0,
      last: true,
    );
  }
  return ref.watch(walletRepositoryProvider).getStarTransactions(size: 50);
});
