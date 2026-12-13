import 'package:flutter/widgets.dart';

import '../l10n/l10n_x.dart';

enum TransactionType {
  topup,
  withdrawal,
  adminCredit,
  adminDebit,
  bonus,
  premiumPayment,
  jobPostingFee,
  jobViewFee,
  starPurchase;

  static TransactionType fromApi(String value) => switch (value) {
        'TOPUP' => TransactionType.topup,
        'WITHDRAWAL' => TransactionType.withdrawal,
        'ADMIN_CREDIT' => TransactionType.adminCredit,
        'ADMIN_DEBIT' => TransactionType.adminDebit,
        'BONUS' => TransactionType.bonus,
        'PREMIUM_PAYMENT' => TransactionType.premiumPayment,
        'JOB_POSTING_FEE' => TransactionType.jobPostingFee,
        'JOB_VIEW_FEE' => TransactionType.jobViewFee,
        'STAR_PURCHASE' => TransactionType.starPurchase,
        _ => TransactionType.bonus,
      };

  String label(BuildContext context) => switch (this) {
        TransactionType.topup => context.l10n.transactionTopup,
        TransactionType.withdrawal => context.l10n.transactionWithdrawal,
        TransactionType.adminCredit => context.l10n.transactionAdminCredit,
        TransactionType.adminDebit => context.l10n.transactionAdminDebit,
        TransactionType.bonus => context.l10n.transactionBonus,
        TransactionType.premiumPayment => context.l10n.transactionPremiumPayment,
        TransactionType.jobPostingFee => context.l10n.transactionJobPostingFee,
        TransactionType.jobViewFee => context.l10n.transactionJobViewFee,
        TransactionType.starPurchase => 'Yulduzcha xaridi',
      };
}

enum StarTransactionType {
  registrationBonus,
  chatBonus,
  activityBonus,
  verificationBonus,
  starPurchase,
  jobPostingFee,
  jobViewFee,
  adminCredit,
  adminDebit;

  static StarTransactionType fromApi(String value) => switch (value) {
        'REGISTRATION_BONUS' => StarTransactionType.registrationBonus,
        'CHAT_BONUS' => StarTransactionType.chatBonus,
        'ACTIVITY_BONUS' => StarTransactionType.activityBonus,
        'VERIFICATION_BONUS' => StarTransactionType.verificationBonus,
        'STAR_PURCHASE' => StarTransactionType.starPurchase,
        'JOB_POSTING_FEE' => StarTransactionType.jobPostingFee,
        'JOB_VIEW_FEE' => StarTransactionType.jobViewFee,
        'ADMIN_CREDIT' => StarTransactionType.adminCredit,
        'ADMIN_DEBIT' => StarTransactionType.adminDebit,
        _ => StarTransactionType.activityBonus,
      };

  String get label => switch (this) {
        StarTransactionType.registrationBonus => "Ro'yxatdan o'tish bonusi",
        StarTransactionType.chatBonus => 'Chat faolligi bonusi',
        StarTransactionType.activityBonus => 'Kunlik foydalanish bonusi',
        StarTransactionType.verificationBonus => "To'liq identifikatsiya bonusi",
        StarTransactionType.starPurchase => 'Pulga yulduzcha xaridi',
        StarTransactionType.jobPostingFee => "Buyurtma joylashtirish (yulduzcha)",
        StarTransactionType.jobViewFee => "Buyurtma ma'lumotini ochish (yulduzcha)",
        StarTransactionType.adminCredit => 'Admin tomonidan qo‘shildi',
        StarTransactionType.adminDebit => 'Admin tomonidan yechildi',
      };
}

class Wallet {
  Wallet({
    required this.id,
    required this.balance,
    this.starsBalance = 0,
    this.starPriceUzs = 100,
    this.starsEnabled = true,
    this.allowStarPayment = true,
    this.registrationBonusGranted = false,
    this.verificationBonusGranted = false,
    this.registrationBonusStars = 50,
    this.verificationBonusStars = 100,
    this.chatBonusStars = 2,
    this.dailyChatBonusCap = 20,
    this.dailyChatStarsToday = 0,
    this.dailyActivityBonusStars = 5,
    this.dailyActivityClaimedToday = false,
    this.jobPostingFeeStars = 20,
    this.jobViewFeeStars = 5,
  });

  final int id;
  final num balance;
  final int starsBalance;
  final num starPriceUzs;
  final bool starsEnabled;
  final bool allowStarPayment;
  final bool registrationBonusGranted;
  final bool verificationBonusGranted;
  final int registrationBonusStars;
  final int verificationBonusStars;
  final int chatBonusStars;
  final int dailyChatBonusCap;
  final int dailyChatStarsToday;
  final int dailyActivityBonusStars;
  final bool dailyActivityClaimedToday;
  final int jobPostingFeeStars;
  final int jobViewFeeStars;

  factory Wallet.fromJson(Map<String, dynamic> json) => Wallet(
        id: json['id'] as int,
        balance: json['balance'] as num,
        starsBalance: (json['starsBalance'] as num?)?.toInt() ?? 0,
        starPriceUzs: json['starPriceUzs'] as num? ?? 100,
        starsEnabled: json['starsEnabled'] as bool? ?? true,
        allowStarPayment: json['allowStarPayment'] as bool? ?? true,
        registrationBonusGranted: json['registrationBonusGranted'] as bool? ?? false,
        verificationBonusGranted: json['verificationBonusGranted'] as bool? ?? false,
        registrationBonusStars: (json['registrationBonusStars'] as num?)?.toInt() ?? 50,
        verificationBonusStars: (json['verificationBonusStars'] as num?)?.toInt() ?? 100,
        chatBonusStars: (json['chatBonusStars'] as num?)?.toInt() ?? 2,
        dailyChatBonusCap: (json['dailyChatBonusCap'] as num?)?.toInt() ?? 20,
        dailyChatStarsToday: (json['dailyChatStarsToday'] as num?)?.toInt() ?? 0,
        dailyActivityBonusStars: (json['dailyActivityBonusStars'] as num?)?.toInt() ?? 5,
        dailyActivityClaimedToday: json['dailyActivityClaimedToday'] as bool? ?? false,
        jobPostingFeeStars: (json['jobPostingFeeStars'] as num?)?.toInt() ?? 20,
        jobViewFeeStars: (json['jobViewFeeStars'] as num?)?.toInt() ?? 5,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'balance': balance,
        'starsBalance': starsBalance,
        'starPriceUzs': starPriceUzs,
        'starsEnabled': starsEnabled,
        'allowStarPayment': allowStarPayment,
        'registrationBonusGranted': registrationBonusGranted,
        'verificationBonusGranted': verificationBonusGranted,
        'registrationBonusStars': registrationBonusStars,
        'verificationBonusStars': verificationBonusStars,
        'chatBonusStars': chatBonusStars,
        'dailyChatBonusCap': dailyChatBonusCap,
        'dailyChatStarsToday': dailyChatStarsToday,
        'dailyActivityBonusStars': dailyActivityBonusStars,
        'dailyActivityClaimedToday': dailyActivityClaimedToday,
        'jobPostingFeeStars': jobPostingFeeStars,
        'jobViewFeeStars': jobViewFeeStars,
      };
}

class WalletTransaction {
  WalletTransaction({
    required this.id,
    required this.type,
    required this.amount,
    required this.balanceAfter,
    this.note,
    required this.createdAt,
  });

  final int id;
  final TransactionType type;
  final num amount;
  final num balanceAfter;
  final String? note;
  final DateTime createdAt;

  bool get isCredit => amount >= 0;

  factory WalletTransaction.fromJson(Map<String, dynamic> json) => WalletTransaction(
        id: json['id'] as int,
        type: TransactionType.fromApi(json['type'] as String),
        amount: json['amount'] as num,
        balanceAfter: json['balanceAfter'] as num,
        note: json['note'] as String?,
        createdAt: DateTime.parse(json['createdAt'] as String),
      );
}

class StarTransaction {
  StarTransaction({
    required this.id,
    required this.type,
    required this.amount,
    required this.balanceAfter,
    this.note,
    required this.createdAt,
  });

  final int id;
  final StarTransactionType type;
  final int amount;
  final int balanceAfter;
  final String? note;
  final DateTime createdAt;

  bool get isCredit => amount >= 0;

  factory StarTransaction.fromJson(Map<String, dynamic> json) => StarTransaction(
        id: json['id'] as int,
        type: StarTransactionType.fromApi(json['type'] as String),
        amount: (json['amount'] as num).toInt(),
        balanceAfter: (json['balanceAfter'] as num).toInt(),
        note: json['note'] as String?,
        createdAt: DateTime.parse(json['createdAt'] as String),
      );
}
