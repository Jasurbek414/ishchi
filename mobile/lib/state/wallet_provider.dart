import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/page_response.dart';
import '../models/wallet.dart';
import 'auth_provider.dart';
import 'core_providers.dart';

class WalletNotifier extends AsyncNotifier<Wallet> {
  static const _cacheKey = 'wallet';

  @override
  Future<Wallet> build() async {
    final userId = ref.watch(authNotifierProvider.select((s) => s.userId));
    Wallet? cached;
    if (userId != null) {
      try {
        final raw = ref.read(localCacheProvider).readUserMap(userId, _cacheKey);
        if (raw != null) cached = Wallet.fromJson(raw);
      } catch (_) {}
    }

    if (cached != null) {
      _refreshSilently(userId);
      return cached;
    }

    final fresh = await ref.read(walletRepositoryProvider).getWallet();
    await _persist(userId, fresh);
    return fresh;
  }

  Future<void> _refreshSilently(int? userId) async {
    try {
      final fresh = await ref.read(walletRepositoryProvider).getWallet();
      await _persist(userId, fresh);
      if (ref.read(authNotifierProvider).userId == userId) {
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

final walletTransactionsProvider = FutureProvider<PageResponse<WalletTransaction>>((ref) {
  return ref.watch(walletRepositoryProvider).getTransactions(size: 50);
});

final starTransactionsProvider = FutureProvider<PageResponse<StarTransaction>>((ref) {
  return ref.watch(walletRepositoryProvider).getStarTransactions(size: 50);
});
