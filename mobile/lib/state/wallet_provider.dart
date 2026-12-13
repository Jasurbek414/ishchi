import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/page_response.dart';
import '../models/wallet.dart';
import 'core_providers.dart';

class WalletNotifier extends AsyncNotifier<Wallet> {
  @override
  Future<Wallet> build() {
    return ref.read(walletRepositoryProvider).getWallet();
  }

  Future<void> topUp(num amount) async {
    final wallet = await ref.read(walletRepositoryProvider).topUp(amount);
    state = AsyncData(wallet);
    ref.invalidate(walletTransactionsProvider);
  }

  Future<void> purchaseStars(int starsCount) async {
    final wallet = await ref.read(walletRepositoryProvider).purchaseStars(starsCount);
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
