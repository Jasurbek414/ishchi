import 'package:flutter_test/flutter_test.dart';
import 'package:ishchi/models/app_settings.dart';
import 'package:ishchi/models/wallet.dart';

void main() {
  test('Wallet parses dual money and star balances cleanly with defaults', () {
    final w = Wallet.fromJson({
      'id': 1,
      'balance': 125000,
      'starsBalance': 320,
      'starPriceUzs': 100,
      'starsEnabled': true,
      'allowStarPayment': true,
      'registrationBonusGranted': true,
      'verificationBonusGranted': false,
      'registrationBonusStars': 50,
      'verificationBonusStars': 100,
      'chatBonusStars': 2,
      'dailyChatBonusCap': 20,
      'dailyChatStarsToday': 6,
      'dailyActivityBonusStars': 5,
      'dailyActivityClaimedToday': true,
      'jobPostingFeeStars': 20,
      'jobViewFeeStars': 5,
    });
    expect(w.balance, 125000);
    expect(w.starsBalance, 320);
    expect(w.starPriceUzs, 100);
    expect(w.registrationBonusGranted, isTrue);
    expect(w.verificationBonusGranted, isFalse);
    expect(w.dailyChatStarsToday, 6);
    expect(w.dailyActivityClaimedToday, isTrue);

    final legacy = Wallet.fromJson({'id': 2, 'balance': 5000});
    expect(legacy.starsBalance, 0);
    expect(legacy.starPriceUzs, 100);
  });

  test('StarTransaction parses server enum values cleanly', () {
    final tx = StarTransaction.fromJson({
      'id': 9,
      'type': 'VERIFICATION_BONUS',
      'amount': 100,
      'balanceAfter': 150,
      'note': "To'liq identifikatsiya",
      'createdAt': '2026-12-13T10:00:00Z',
    });
    expect(tx.type, StarTransactionType.verificationBonus);
    expect(tx.isCredit, isTrue);
    expect(tx.amount, 100);
  });

  test('AppSettings parses star billing toggles cleanly', () {
    final s = AppSettings.fromJson({
      'walletEnabled': true,
      'starsEnabled': true,
      'starPriceUzs': 150,
      'allowStarPayment': true,
      'jobPostingFeeEnabled': true,
      'jobPostingFee': 2000,
      'jobPostingFeeStars': 15,
      'jobViewFeeEnabled': true,
      'jobViewFee': 500,
      'jobViewFeeStars': 5,
    });
    expect(s.starsEnabled, isTrue);
    expect(s.starPriceUzs, 150);
    expect(s.jobPostingFeeStars, 15);
    expect(s.jobViewFeeStars, 5);
  });
}
