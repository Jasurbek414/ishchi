import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/api_exception.dart';
import '../core/formatters.dart';
import '../core/theme.dart';
import '../l10n/l10n_x.dart';
import '../models/wallet.dart';
import '../state/app_settings_provider.dart';
import '../state/wallet_provider.dart';
import '../widgets/async_view.dart';
import '../widgets/empty_state.dart';

class WalletScreen extends ConsumerStatefulWidget {
  const WalletScreen({super.key});

  @override
  ConsumerState<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends ConsumerState<WalletScreen> {
  bool _buyStarsBusy = false;
  int _historyTab = 0; // 0 = Yulduzchalar, 1 = Pul

  Future<void> _openTopUpSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const _TopUpSheet(),
    );
  }

  Future<void> _openBuyStarsSheet(Wallet wallet) async {
    final count = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _BuyStarsSheet(wallet: wallet, onNeedTopUp: _openTopUpSheet),
    );
    if (count == null || count <= 0) return;
    setState(() => _buyStarsBusy = true);
    try {
      await ref.read(walletProvider.notifier).purchaseStars(count);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$count ta yulduzcha muvaffaqiyatli xarid qilindi! ★'),
            backgroundColor: const Color(0xFF16A34A),
          ),
        );
      }
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _buyStarsBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final settings = ref.watch(appSettingsProvider).valueOrNull;
    final showMoney = settings?.walletEnabled ?? false;
    final showStars = settings?.starsEnabled ?? false;

    if (!showMoney && !showStars) {
      return Scaffold(
        appBar: AppBar(title: const Text('Balans va Yulduzchalar')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: EmptyState(
              icon: PhosphorIconsRegular.wallet,
              message: "Pullik tizim va hamyon hozircha o'chirilgan — platformadan bepul foydalanishingiz mumkin.",
            ),
          ),
        ),
      );
    }

    final walletAsync = ref.watch(walletProvider);
    final transactionsAsync = ref.watch(walletTransactionsProvider);
    final starTransactionsAsync = ref.watch(starTransactionsProvider);
    final activeTab = (!showStars && showMoney) ? 1 : ((showStars && !showMoney) ? 0 : _historyTab);

    return Scaffold(
      appBar: AppBar(title: const Text('Balans va Yulduzchalar')),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(appSettingsProvider);
          ref.invalidate(walletProvider);
          ref.invalidate(walletTransactionsProvider);
          ref.invalidate(starTransactionsProvider);
          await ref.read(walletProvider.future);
        },
        child: ListView(
          padding: EdgeInsets.fromLTRB(16, 16, 16, 24 + MediaQuery.paddingOf(context).bottom),
          children: [
            AsyncView(
              value: walletAsync,
              onRetry: () => ref.invalidate(walletProvider),
              data: (wallet) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _DualBalanceSection(
                    wallet: wallet,
                    showMoney: showMoney,
                    showStars: showStars,
                    buyStarsBusy: _buyStarsBusy,
                    onTopUp: _openTopUpSheet,
                    onBuyStars: () => _openBuyStarsSheet(wallet),
                  ),
                  if (showStars) ...[
                    const SizedBox(height: 18),
                    _EarnStarsGuideCard(wallet: wallet),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 22),
            if (showStars && showMoney) ...[
              Row(
                children: [
                  Expanded(
                    child: _HistorySwitchTab(
                      label: 'Yulduzchalar tarixi',
                      icon: Icons.star_rounded,
                      selected: activeTab == 0,
                      onTap: () => setState(() => _historyTab = 0),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _HistorySwitchTab(
                      label: 'Pul tarixi',
                      icon: PhosphorIconsRegular.wallet,
                      selected: activeTab == 1,
                      onTap: () => setState(() => _historyTab = 1),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
            ],
            if (activeTab == 0)
              AsyncView(
                value: starTransactionsAsync,
                onRetry: () => ref.invalidate(starTransactionsProvider),
                data: (page) {
                  if (page.content.isEmpty) {
                    return EmptyState(
                      message: "Hozircha yulduzchalar tarixi bo'sh — chat va faollik orqali yulduzcha yig'ing!",
                      icon: Icons.star_border_rounded,
                    );
                  }
                  return Column(
                    children: [
                      for (final tx in page.content) ...[
                        _StarTransactionTile(tx: tx, isDark: isDark),
                        const SizedBox(height: 8),
                      ],
                    ],
                  );
                },
              )
            else
              AsyncView(
                value: transactionsAsync,
                onRetry: () => ref.invalidate(walletTransactionsProvider),
                data: (page) {
                  if (page.content.isEmpty) {
                    return EmptyState(message: context.l10n.noTransactionsYet, icon: PhosphorIcons.receipt());
                  }
                  return Column(
                    children: [
                      for (final tx in page.content) ...[
                        _TransactionTile(tx: tx),
                        const SizedBox(height: 8),
                      ],
                    ],
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _DualBalanceSection extends StatelessWidget {
  const _DualBalanceSection({
    required this.wallet,
    required this.showMoney,
    required this.showStars,
    required this.buyStarsBusy,
    required this.onTopUp,
    required this.onBuyStars,
  });

  final Wallet wallet;
  final bool showMoney;
  final bool showStars;
  final bool buyStarsBusy;
  final VoidCallback onTopUp;
  final VoidCallback onBuyStars;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        if (showStars) ...[
        // Star Balance Hero Card
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFD97706), Color(0xFFF59E0B), Color(0xFFFBBF24)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFF59E0B).withValues(alpha: 0.28),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.22),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.star_rounded, color: Colors.white, size: 22),
                  ),
                  const SizedBox(width: 9),
                  const Expanded(
                    child: Text(
                      'Yulduzcha balansi',
                      style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '1 ★ = ${Formatters.money(context, wallet.starPriceUzs)}',
                      style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                '${wallet.starsBalance} ★',
                style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 4),
              Text(
                wallet.allowStarPayment
                    ? "Platforma pullik xizmatlarida yulduzcha yoki pul bilan to'lash mumkin"
                    : "Faollik, chat va identifikatsiya orqali yulduzcha yig'ing",
                style: TextStyle(color: Colors.white.withValues(alpha: 0.92), fontSize: 12),
              ),
              if (showMoney) ...[
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: buyStarsBusy || !wallet.starsEnabled ? null : onBuyStars,
                    icon: buyStarsBusy
                        ? const SizedBox(
                            height: 16,
                            width: 16,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFB45309)),
                          )
                        : const Icon(Icons.auto_awesome_rounded, color: Color(0xFFB45309), size: 19),
                    label: const Text('Pulga yulduzcha sotib olish'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: const Color(0xFFB45309),
                      minimumSize: const Size.fromHeight(46),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (showStars && showMoney) const SizedBox(height: 12),
        ],
        if (showMoney)
          // Money Balance Hero Card
          Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF0A47B5), Color(0xFF1565D8), Color(0xFF2580EE)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0B4DBB).withValues(alpha: 0.26),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(PhosphorIcons.wallet(PhosphorIconsStyle.fill), color: Colors.white, size: 20),
                  ),
                  const SizedBox(width: 9),
                  Text(
                    context.l10n.balanceLabel,
                    style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                Formatters.money(context, wallet.balance),
                style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: onTopUp,
                  icon: Icon(PhosphorIcons.plusCircle(), color: const Color(0xFF0B4DBB), size: 19),
                  label: Text(context.l10n.walletTopUpAction),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF0B4DBB),
                    minimumSize: const Size.fromHeight(46),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _EarnStarsGuideCard extends StatelessWidget {
  const _EarnStarsGuideCard({required this.wallet});

  final Wallet wallet;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1A1F29) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: isDark ? Colors.white10 : const Color(0xFFE5EAF2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.stars_rounded, color: Color(0xFFF59E0B), size: 20),
              const SizedBox(width: 8),
              Text(
                "Qanday qilib yulduzcha yig'iladi?",
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _BonusRuleRow(
            icon: PhosphorIconsRegular.userPlus,
            title: "Ro'yxatdan o'tish",
            reward: '+${wallet.registrationBonusStars} ★',
            done: wallet.registrationBonusGranted,
            statusText: wallet.registrationBonusGranted ? 'Olindi' : 'Tasdiqlang',
          ),
          const Divider(height: 16),
          _BonusRuleRow(
            icon: PhosphorIconsRegular.shieldCheck,
            title: "To'liq identifikatsiyadan o'tish",
            reward: '+${wallet.verificationBonusStars} ★',
            done: wallet.verificationBonusGranted,
            statusText: wallet.verificationBonusGranted ? 'Olindi' : 'Hujjat tasdiqlanganda',
          ),
          const Divider(height: 16),
          _BonusRuleRow(
            icon: PhosphorIconsRegular.chatCircleDots,
            title: "Chatdan foydalanish (kunlik limit ${wallet.dailyChatBonusCap} ★)",
            reward: '+${wallet.chatBonusStars} ★ / xabar',
            done: wallet.dailyChatStarsToday >= wallet.dailyChatBonusCap && wallet.dailyChatBonusCap > 0,
            statusText: '${wallet.dailyChatStarsToday}/${wallet.dailyChatBonusCap} ★ bugun',
          ),
          const Divider(height: 16),
          _BonusRuleRow(
            icon: PhosphorIconsRegular.lightning,
            title: 'Platformadan kunlik foydalanish',
            reward: '+${wallet.dailyActivityBonusStars} ★ / kun',
            done: wallet.dailyActivityClaimedToday,
            statusText: wallet.dailyActivityClaimedToday ? 'Bugun olindi' : 'Kutilmoqda',
          ),
        ],
      ),
    );
  }
}

class _BonusRuleRow extends StatelessWidget {
  const _BonusRuleRow({
    required this.icon,
    required this.title,
    required this.reward,
    required this.done,
    required this.statusText,
  });

  final IconData icon;
  final String title;
  final String reward;
  final bool done;
  final String statusText;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: done
                ? (isDark ? const Color(0xFF14532D).withValues(alpha: 0.45) : const Color(0xFFDCFCE7))
                : (isDark ? const Color(0xFF1E3A8A).withValues(alpha: 0.35) : const Color(0xFFEAF1FE)),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(
            done ? Icons.check_rounded : icon,
            size: 18,
            color: done ? const Color(0xFF16A34A) : const Color(0xFF0B4DBB),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 1),
              Text(
                statusText,
                style: TextStyle(
                  fontSize: 11.5,
                  color: done ? const Color(0xFF16A34A) : (isDark ? Colors.white60 : const Color(0xFF64748B)),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF78350F).withValues(alpha: 0.45) : const Color(0xFFFEF3C7),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            reward,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: isDark ? const Color(0xFFFCD34D) : const Color(0xFFB45309),
            ),
          ),
        ),
      ],
    );
  }
}

class _HistorySwitchTab extends StatelessWidget {
  const _HistorySwitchTab({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: selected ? const Color(0xFF0B4DBB) : (isDark ? const Color(0xFF1A1F29) : Colors.white),
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: selected ? const Color(0xFF0B4DBB) : (isDark ? Colors.white12 : const Color(0xFFE2E8F0)),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 17,
                color: selected ? Colors.white : (isDark ? Colors.white70 : const Color(0xFF475569)),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.white : (isDark ? Colors.white : const Color(0xFF0F172A)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StarTransactionTile extends StatelessWidget {
  const _StarTransactionTile({required this.tx, required this.isDark});

  final StarTransaction tx;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final color = tx.isCredit ? const Color(0xFF16A34A) : const Color(0xFFDC2626);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: tx.isCredit
                    ? (isDark ? const Color(0xFF78350F).withValues(alpha: 0.45) : const Color(0xFFFEF3C7))
                    : const Color(0xFFFEE2E2),
                shape: BoxShape.circle,
              ),
              child: Icon(
                tx.isCredit ? Icons.star_rounded : Icons.remove_circle_outline_rounded,
                color: tx.isCredit ? const Color(0xFFF59E0B) : color,
                size: 18,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tx.type.label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                  if (tx.note != null && tx.note!.isNotEmpty)
                    Text(
                      tx.note!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, color: isDark ? Colors.white60 : const Color(0xFF64748B)),
                    ),
                  Text(
                    Formatters.dateTime(tx.createdAt),
                    style: TextStyle(fontSize: 11, color: isDark ? Colors.white54 : const Color(0xFF94A3B8)),
                  ),
                ],
              ),
            ),
            Text(
              '${tx.isCredit ? '+' : ''}${tx.amount} ★',
              style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }
}

class _TransactionTile extends StatelessWidget {
  const _TransactionTile({required this.tx});

  final WalletTransaction tx;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final color = tx.isCredit ? context.themeSuccess : cs.error;
    final icon = tx.isCredit ? PhosphorIcons.arrowDown() : PhosphorIcons.arrowUp();
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(color: color.withValues(alpha: 0.12), shape: BoxShape.circle),
              child: Icon(icon, color: color, size: 18),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tx.type.label(context), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                  if (tx.note != null && tx.note!.isNotEmpty)
                    Text(tx.note!, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11.5)),
                  Text(Formatters.dateTime(tx.createdAt),
                      style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11)),
                ],
              ),
            ),
            Text(
              '${tx.isCredit ? '+' : ''}${Formatters.money(context, tx.amount)}',
              style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 13.5),
            ),
          ],
        ),
      ),
    );
  }
}

class _BuyStarsSheet extends StatefulWidget {
  const _BuyStarsSheet({required this.wallet, required this.onNeedTopUp});

  final Wallet wallet;
  final VoidCallback onNeedTopUp;

  @override
  State<_BuyStarsSheet> createState() => _BuyStarsSheetState();
}

class _BuyStarsSheetState extends State<_BuyStarsSheet> {
  final _controller = TextEditingController(text: '100');
  static const _presets = [50, 100, 250, 500];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final bottomPadding = MediaQuery.paddingOf(context).bottom;
    final count = int.tryParse(_controller.text.trim()) ?? 0;
    final cost = count * widget.wallet.starPriceUzs;
    final enoughMoney = widget.wallet.balance >= cost;

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 20,
          bottom: bottomInset > 0 ? bottomInset + 12 : bottomPadding + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Yulduzcha sotib olish',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              'Kurs: 1 ★ = ${Formatters.money(context, widget.wallet.starPriceUzs)} · Pul balansingiz: ${Formatters.money(context, widget.wallet.balance)}',
              style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _controller,
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Yulduzchalar soni',
                prefixIcon: Icon(Icons.star_rounded, color: Color(0xFFF59E0B)),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _presets.map((p) {
                final selected = count == p;
                return ChoiceChip(
                  label: Text('$p ★'),
                  selected: selected,
                  onSelected: (_) => setState(() => _controller.text = p.toString()),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: cs.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  const Expanded(
                    child: Text("Jami to'lov:", style: TextStyle(fontWeight: FontWeight.w600)),
                  ),
                  Text(
                    Formatters.money(context, cost),
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: Color(0xFF0B4DBB)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (!enoughMoney && count > 0) ...[
              Text(
                "Hamyonda mablag' yetarli emas. Avval hisobingizni to'ldiring.",
                style: TextStyle(color: cs.error, fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () {
                  Navigator.pop(context);
                  widget.onNeedTopUp();
                },
                child: Text(context.l10n.walletTopUpAction),
              ),
            ] else
              FilledButton(
                onPressed: count > 0 ? () => Navigator.of(context).pop(count) : null,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFD97706),
                  minimumSize: const Size.fromHeight(48),
                ),
                child: Text('$count ★ sotib olish'),
              ),
          ],
        ),
      ),
    );
  }
}

class _TopUpSheet extends ConsumerWidget {
  const _TopUpSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final bottomPadding = MediaQuery.paddingOf(context).bottom;
    final settings = ref.watch(appSettingsProvider).valueOrNull;
    final tg = settings?.supportTelegram?.trim();
    final phone = settings?.supportPhone?.trim();

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, bottomPadding + 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0B4DBB).withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(PhosphorIconsRegular.creditCard, color: const Color(0xFF0B4DBB), size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    context.l10n.walletTopUpAction,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: cs.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Text(
                "Onlayn to'lov tizimi (Payme / Click / Uzum) tez orada ishga tushiriladi. Hozircha hisobni faqat rasmiy to'lov tasdiqlangandan so'ng administrator orqali to'ldirish mumkin.",
                style: TextStyle(fontSize: 13.5, height: 1.45),
              ),
            ),
            const SizedBox(height: 16),
            if (tg != null && tg.isNotEmpty) ...[
              FilledButton.icon(
                onPressed: () {
                  final clean = tg.startsWith('@') ? tg.substring(1) : tg;
                  launchUrl(Uri.parse('https://t.me/$clean'), mode: LaunchMode.externalApplication);
                },
                icon: Icon(PhosphorIconsRegular.paperPlaneTilt, size: 18),
                label: Text('Administratorga yozish (@${tg.replaceFirst('@', '')})'),
              ),
              const SizedBox(height: 8),
            ] else if (phone != null && phone.isNotEmpty) ...[
              FilledButton.icon(
                onPressed: () => launchUrl(Uri.parse('tel:$phone')),
                icon: Icon(PhosphorIconsRegular.phone, size: 18),
                label: Text("Qo'llab-quvvatlash: $phone"),
              ),
              const SizedBox(height: 8),
            ],
            OutlinedButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(context.l10n.commonClose),
            ),
          ],
        ),
      ),
    );
  }
}
