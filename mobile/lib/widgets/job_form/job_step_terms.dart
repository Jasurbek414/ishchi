import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../core/formatters.dart';
import '../../models/enums.dart';
import '../../models/price_guidance.dart';
import '../../state/core_providers.dart';
import '../price_guidance_hint.dart';
import 'job_form_common.dart';

class JobStepTerms extends ConsumerWidget {
  const JobStepTerms({
    super.key,
    required this.jobType,
    required this.paymentType,
    required this.durationUnit,
    required this.durationValueController,
    required this.paymentController,
    required this.extraConditionsController,
    required this.startDate,
    required this.workersNeeded,
    required this.urgent,
    required this.professionId,
    required this.regionId,
    required this.onJobTypeChanged,
    required this.onPaymentTypeChanged,
    required this.onDurationUnitChanged,
    required this.onPickStartDate,
    required this.onClearStartDate,
    required this.onWorkersChanged,
    required this.onUrgentChanged,
  });

  final JobType jobType;
  final PaymentType paymentType;
  final DurationUnit durationUnit;
  final TextEditingController durationValueController;
  final TextEditingController paymentController;
  final TextEditingController extraConditionsController;
  final DateTime? startDate;
  final int workersNeeded;
  final bool urgent;
  final int? professionId;
  final int? regionId;

  final ValueChanged<JobType> onJobTypeChanged;
  final ValueChanged<PaymentType> onPaymentTypeChanged;
  final ValueChanged<DurationUnit> onDurationUnitChanged;
  final VoidCallback onPickStartDate;
  final VoidCallback onClearStartDate;
  final ValueChanged<int> onWorkersChanged;
  final ValueChanged<bool> onUrgentChanged;

  Future<void> _openPriceGuidanceSheet(BuildContext context, WidgetRef ref) async {
    if (professionId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Bozor narxini ko'rish uchun avval 1-bosqichda kasbni tanlang")),
      );
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => _MarketPriceSheet(
        ref: ref,
        professionId: professionId!,
        regionId: regionId,
        paymentType: paymentType,
        onApplyAmount: (amount) {
          final rounded = amount.round();
          paymentController.text = formatDigitsWithSpaces('$rounded');
          Navigator.pop(ctx);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dateText = startDate == null
        ? 'Bugun / tanlanmagan'
        : '${startDate!.day.toString().padLeft(2, '0')}.${startDate!.month.toString().padLeft(2, '0')}.${startDate!.year}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Card 1: Bajarish shartlari (Ish turi, davomiyligi, to'lov turi, to'lov)
        JobFormCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const JobFormSectionHeader(
                icon: PhosphorIconsFill.clipboardText,
                title: 'Bajarish shartlari',
              ),
              const SizedBox(height: 14),
              const JobFieldLabel('Ish turi', requiredField: true),
              Row(
                children: [
                  Expanded(
                    child: _SelectableOptionCard(
                      icon: PhosphorIconsRegular.calendar,
                      label: 'Bir kunlik',
                      selected: jobType == JobType.daily,
                      onTap: () => onJobTypeChanged(JobType.daily),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _SelectableOptionCard(
                      icon: PhosphorIconsRegular.calendarDots,
                      label: 'Bir necha kunlik',
                      selected: jobType == JobType.temporary,
                      onTap: () => onJobTypeChanged(JobType.temporary),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _SelectableOptionCard(
                      icon: PhosphorIconsRegular.briefcase,
                      label: 'Doimiy (ishchi)',
                      selected: jobType == JobType.permanent,
                      onTap: () => onJobTypeChanged(JobType.permanent),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        JobFieldLabel(
                          jobType == JobType.permanent ? 'Sinov muddati (ixtiyoriy)' : 'Davomiyligi (ixtiyoriy)',
                        ),
                        TextField(
                          controller: durationValueController,
                          keyboardType: TextInputType.number,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                          decoration: jobFieldDecoration(
                            context,
                            hintText: jobType == JobType.daily ? '1' : 'Masalan: 3',
                            prefixIcon: PhosphorIconsRegular.calendarBlank,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const JobFieldLabel('Birlik'),
                        DropdownButtonFormField<DurationUnit>(
                          value: durationUnit,
                          isExpanded: true,
                          decoration: jobFieldDecoration(
                            context,
                            hintText: 'Tanlang',
                            prefixIcon: PhosphorIconsRegular.clock,
                          ),
                          items: DurationUnit.values
                              .map((u) => DropdownMenuItem(
                                    value: u,
                                    child: Text(u.label(context)),
                                  ))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) onDurationUnitChanged(v);
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const JobFieldLabel('Boshlanish sanasi (ixtiyoriy)'),
              InkWell(
                onTap: onPickStartDate,
                borderRadius: BorderRadius.circular(13),
                child: Container(
                  height: 48,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1C2331) : const Color(0xFFF6F8FC),
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(
                      color: isDark ? Colors.white12 : const Color(0xFFE3EAF4),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        PhosphorIconsRegular.calendarCheck,
                        size: 19,
                        color: isDark ? Colors.white60 : const Color(0xFF475569),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          dateText,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: startDate == null ? FontWeight.w500 : FontWeight.w600,
                            color: startDate == null
                                ? (isDark ? Colors.white54 : const Color(0xFF64748B))
                                : (isDark ? Colors.white : const Color(0xFF0F172A)),
                          ),
                        ),
                      ),
                      if (startDate != null)
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: onClearStartDate,
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const JobFieldLabel("To'lov turi", requiredField: true),
              Row(
                children: [
                  Expanded(
                    child: _SelectableOptionCard(
                      icon: PhosphorIconsRegular.wallet,
                      label: 'Bir martalik summa',
                      horizontal: true,
                      selected: paymentType == PaymentType.fixed,
                      onTap: () => onPaymentTypeChanged(PaymentType.fixed),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _SelectableOptionCard(
                      icon: PhosphorIconsRegular.arrowsClockwise,
                      label: 'Kunlik stavka',
                      horizontal: true,
                      selected: paymentType == PaymentType.dailyRate,
                      onTap: () => onPaymentTypeChanged(PaymentType.dailyRate),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const JobFieldLabel("To'lov (so'm)", requiredField: true),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    flex: 11,
                    child: TextField(
                      controller: paymentController,
                      keyboardType: TextInputType.number,
                      inputFormatters: [ThousandsSeparatorInputFormatter()],
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                      decoration: jobFieldDecoration(
                        context,
                        hintText: '4 000 000',
                        prefixIcon: PhosphorIconsRegular.money,
                        suffixText: "so'm",
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 10,
                    child: InkWell(
                      onTap: () => _openPriceGuidanceSheet(context, ref),
                      borderRadius: BorderRadius.circular(13),
                      child: Container(
                        height: 48,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF1E3A8A).withValues(alpha: 0.3)
                              : const Color(0xFFF0F5FF),
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(
                            color: isDark
                                ? const Color(0xFF3B82F6).withValues(alpha: 0.4)
                                : const Color(0xFFD5E2FA),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              PhosphorIconsRegular.info,
                              size: 16,
                              color: isDark ? const Color(0xFF93C5FD) : kJobFormBlue,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                "Taklif: bozor narxini ko'rish",
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  height: 1.15,
                                  fontWeight: FontWeight.w700,
                                  color: isDark ? const Color(0xFF93C5FD) : kJobFormBlue,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: isDark ? const Color(0xFF93C5FD) : kJobFormBlue,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              PriceGuidanceHint(
                professionId: professionId,
                regionId: regionId,
                paymentType: paymentType,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // Card 2: Shoshilinch buyurtma
        JobFormCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(Icons.bolt_rounded, color: Color(0xFFF59E0B), size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Shoshilinch buyurtma',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: isDark ? Colors.white : const Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      "E'loningiz ustuvor ko'rinadi va tezroq ustalar ko'radi",
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark ? Colors.white60 : const Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Switch(
                value: urgent,
                activeColor: Colors.white,
                activeTrackColor: kJobFormBlue,
                onChanged: onUrgentChanged,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // Card 3: Kerakli ishchilar soni
        JobFormCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Icon(
                PhosphorIconsRegular.users,
                size: 20,
                color: isDark ? const Color(0xFF60A5FA) : kJobFormBlue,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: RichText(
                  text: TextSpan(
                    text: 'Kerakli ishchilar soni',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white : const Color(0xFF0F172A),
                    ),
                    children: const [
                      TextSpan(
                        text: ' *',
                        style: TextStyle(color: Color(0xFFEF4444)),
                      ),
                    ],
                  ),
                ),
              ),
              _StepperCircleButton(
                icon: Icons.remove_rounded,
                enabled: workersNeeded > 1,
                onTap: () => onWorkersChanged((workersNeeded - 1).clamp(1, 50)),
              ),
              SizedBox(
                width: 36,
                child: Text(
                  '$workersNeeded',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ),
              _StepperCircleButton(
                icon: Icons.add_rounded,
                enabled: workersNeeded < 50,
                onTap: () => onWorkersChanged((workersNeeded + 1).clamp(1, 50)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // Card 4: Qo'shimcha shartlar (ixtiyoriy)
        JobFormCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const JobFormSectionHeader(
                icon: PhosphorIconsRegular.note,
                title: "Qo'shimcha shartlar (ixtiyoriy)",
              ),
              const SizedBox(height: 12),
              StatefulBuilder(
                builder: (context, setLocalState) {
                  return TextField(
                    controller: extraConditionsController,
                    maxLines: 3,
                    maxLength: 300,
                    onChanged: (_) => setLocalState(() {}),
                    decoration: jobFieldDecoration(
                      context,
                      hintText: 'Maxsus talablar, ish vaqti, asbob-uskunalar, boshqa shartlar...',
                    ).copyWith(
                      counterText: '${extraConditionsController.text.length} / 300',
                      counterStyle: TextStyle(
                        fontSize: 11.5,
                        color: isDark ? Colors.white54 : const Color(0xFF64748B),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SelectableOptionCard extends StatelessWidget {
  const _SelectableOptionCard({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.horizontal = false,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool horizontal;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = selected
        ? kJobFormBlue
        : (isDark ? Colors.white12 : const Color(0xFFE3EAF4));
    final fillColor = selected
        ? (isDark ? const Color(0xFF1E3A8A).withValues(alpha: 0.35) : const Color(0xFFF3F7FF))
        : (isDark ? const Color(0xFF1C2331) : Colors.white);
    final contentColor = selected
        ? (isDark ? const Color(0xFF93C5FD) : kJobFormBlue)
        : (isDark ? Colors.white70 : const Color(0xFF334155));

    return Material(
      color: fillColor,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: horizontal ? 12 : 8,
            vertical: horizontal ? 12 : 11,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: borderColor,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              if (horizontal)
                Row(
                  children: [
                    Icon(icon, size: 19, color: contentColor),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                          color: contentColor,
                        ),
                      ),
                    ),
                  ],
                )
              else
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: 2),
                    Icon(icon, size: 22, color: contentColor),
                    const SizedBox(height: 6),
                    Text(
                      label,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.15,
                        fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                        color: contentColor,
                      ),
                    ),
                  ],
                ),
              if (selected)
                Positioned(
                  top: horizontal ? -8 : -7,
                  right: horizontal ? -8 : -4,
                  child: Container(
                    width: 18,
                    height: 18,
                    decoration: const BoxDecoration(
                      color: kJobFormBlue,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.check_rounded, size: 12, color: Colors.white),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StepperCircleButton extends StatelessWidget {
  const _StepperCircleButton({
    required this.icon,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: enabled
          ? (isDark ? const Color(0xFF1E3A8A).withValues(alpha: 0.45) : const Color(0xFFEEF3FC))
          : (isDark ? Colors.white10 : const Color(0xFFF1F5F9)),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: enabled ? onTap : null,
        child: SizedBox(
          width: 34,
          height: 34,
          child: Icon(
            icon,
            size: 18,
            color: enabled
                ? (isDark ? const Color(0xFF93C5FD) : kJobFormBlue)
                : (isDark ? Colors.white24 : const Color(0xFFCBD5E1)),
          ),
        ),
      ),
    );
  }
}

class _MarketPriceSheet extends StatelessWidget {
  const _MarketPriceSheet({
    required this.ref,
    required this.professionId,
    required this.regionId,
    required this.paymentType,
    required this.onApplyAmount,
  });

  final WidgetRef ref;
  final int professionId;
  final int? regionId;
  final PaymentType paymentType;
  final ValueChanged<num> onApplyAmount;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      child: FutureBuilder<PriceGuidance>(
        future: ref.read(jobRepositoryProvider).priceGuidance(
              professionId: professionId,
              regionId: regionId,
              paymentType: paymentType,
            ),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const SizedBox(
              height: 180,
              child: Center(child: CircularProgressIndicator()),
            );
          }

          final g = snapshot.data;
          if (g == null || !g.hasData) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(PhosphorIconsRegular.chartBar, size: 42, color: kJobFormBlue),
                const SizedBox(height: 10),
                const Text(
                  'Bozor narxi hali shakllanmagan',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                Text(
                  "Tanlangan kasb va hudud bo'yicha aniq o'rtacha narx chiqarish uchun kamida 5 ta o'xshash e'lon kerak.",
                  textAlign: TextAlign.center,
                  style: TextStyle(color: isDark ? Colors.white60 : const Color(0xFF64748B)),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Tushunarli'),
                ),
              ],
            );
          }

          final low = g.lowPayment ?? g.medianPayment!;
          final med = g.medianPayment!;
          final high = g.highPayment ?? g.medianPayment!;

          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Bozordagi real narxlar',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                "${g.sampleSize} ta o'xshash e'lon asosida (${paymentType.label(context)}). Birini bosib avtomatik qo'ying:",
                style: TextStyle(fontSize: 13, color: isDark ? Colors.white60 : const Color(0xFF64748B)),
              ),
              const SizedBox(height: 16),
              _PriceChoiceRow(
                label: 'Tejamkor taklif',
                amountText: Formatters.money(context, low),
                onTap: () => onApplyAmount(low),
              ),
              const SizedBox(height: 8),
              _PriceChoiceRow(
                label: "O'rtacha bozor narxi (tavsiya)",
                amountText: Formatters.money(context, med),
                highlighted: true,
                onTap: () => onApplyAmount(med),
              ),
              const SizedBox(height: 8),
              _PriceChoiceRow(
                label: 'Tezkor / yuqori taklif',
                amountText: Formatters.money(context, high),
                onTap: () => onApplyAmount(high),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _PriceChoiceRow extends StatelessWidget {
  const _PriceChoiceRow({
    required this.label,
    required this.amountText,
    required this.onTap,
    this.highlighted = false,
  });

  final String label;
  final String amountText;
  final VoidCallback onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: highlighted
          ? (isDark ? const Color(0xFF1E3A8A).withValues(alpha: 0.4) : const Color(0xFFEBF2FF))
          : (isDark ? Colors.white10 : const Color(0xFFF6F8FC)),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontWeight: highlighted ? FontWeight.w800 : FontWeight.w600,
                    fontSize: 13.5,
                  ),
                ),
              ),
              Text(
                amountText,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14.5,
                  color: highlighted ? kJobFormBlue : null,
                ),
              ),
              const SizedBox(width: 6),
              const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: kJobFormBlue),
            ],
          ),
        ),
      ),
    );
  }
}
