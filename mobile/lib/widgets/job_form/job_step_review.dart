import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../core/api_config.dart';
import '../../core/formatters.dart';
import '../../l10n/l10n_x.dart';
import '../../models/enums.dart';
import '../../models/job.dart';
import '../../state/app_settings_provider.dart';
import '../../state/location_providers.dart';
import '../../state/profession_providers.dart';
import '../../state/wallet_provider.dart';
import 'job_form_common.dart';

class JobStepReview extends ConsumerWidget {
  const JobStepReview({
    super.key,
    required this.isEdit,
    required this.title,
    required this.description,
    required this.extraConditions,
    required this.professionId,
    required this.regionId,
    required this.districtId,
    required this.location,
    required this.jobType,
    required this.paymentType,
    required this.paymentAmount,
    required this.durationValue,
    required this.durationUnit,
    required this.startDate,
    required this.workersNeeded,
    required this.urgent,
    required this.existingImages,
    required this.pendingImages,
    required this.paymentMethod,
    required this.onPaymentMethodChanged,
    required this.onEditStep,
  });

  final bool isEdit;
  final String title;
  final String description;
  final String extraConditions;
  final int? professionId;
  final int? regionId;
  final int? districtId;
  final LatLng? location;
  final JobType jobType;
  final PaymentType paymentType;
  final num paymentAmount;
  final int? durationValue;
  final DurationUnit durationUnit;
  final DateTime? startDate;
  final int workersNeeded;
  final bool urgent;
  final List<JobImage> existingImages;
  final List<XFile> pendingImages;
  final String paymentMethod;
  final ValueChanged<String> onPaymentMethodChanged;
  final ValueChanged<int> onEditStep;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final professions = ref.watch(professionsProvider).valueOrNull ?? const [];
    final regions = ref.watch(regionsProvider).valueOrNull ?? const [];
    final districts = regionId == null
        ? const []
        : (ref.watch(districtsProvider(regionId!)).valueOrNull ?? const []);

    String professionName = '—';
    for (final p in professions) {
      if (p.id == professionId) {
        professionName = p.name;
        break;
      }
    }

    String regionName = '';
    for (final r in regions) {
      if (r.id == regionId) {
        regionName = r.name;
        break;
      }
    }
    String districtName = '';
    for (final d in districts) {
      if (d.id == districtId) {
        districtName = d.name;
        break;
      }
    }

    final placeLabel = [regionName, districtName].where((s) => s.isNotEmpty).join(', ');
    final jobTypeLabel = switch (jobType) {
      JobType.daily => 'Bir kunlik',
      JobType.temporary => 'Bir necha kunlik',
      JobType.permanent => 'Doimiy (ishchi)',
    };
    final durationLabel = durationValue != null
        ? '$durationValue ${durationUnit.label(context)}'
        : (jobType == JobType.daily ? '1 kun' : 'Belgilanmagan');
    final totalPhotos = existingImages.length + pendingImages.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Card 1: Buyurtma ma'lumotlari
        JobFormCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              JobFormSectionHeader(
                icon: PhosphorIconsFill.briefcase,
                title: "Buyurtma ma'lumotlari",
                trailing: JobFormEditPill(onTap: () => onEditStep(0)),
              ),
              const SizedBox(height: 12),
              Text(
                title,
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                description,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.45,
                  color: isDark ? Colors.white70 : const Color(0xFF475569),
                ),
              ),
              const SizedBox(height: 12),
              _MetaLine(
                icon: PhosphorIconsRegular.stack,
                label: 'Kasb (toifa):',
                value: professionName,
              ),
              const SizedBox(height: 6),
              _MetaLine(
                icon: PhosphorIconsRegular.mapPin,
                label: 'Joy:',
                value: placeLabel.isEmpty ? 'Tanlanmagan' : placeLabel,
              ),
              if (location != null) ...[
                const SizedBox(height: 6),
                const _MetaLine(
                  icon: Icons.gps_fixed_rounded,
                  label: 'Xarita:',
                  value: 'Aniq nuqta belgilangan',
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        // Card 2: Bajarish shartlari
        JobFormCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              JobFormSectionHeader(
                icon: PhosphorIconsRegular.calendar,
                title: 'Bajarish shartlari',
                trailing: JobFormEditPill(onTap: () => onEditStep(1)),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _TermMetricTile(
                      icon: PhosphorIconsRegular.calendar,
                      label: 'Ish turi',
                      value: jobTypeLabel,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _TermMetricTile(
                      icon: PhosphorIconsRegular.wallet,
                      label: "To'lov turi",
                      value: paymentType.label(context),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _TermMetricTile(
                      icon: PhosphorIconsRegular.clock,
                      label: 'Davomiyligi',
                      value: durationLabel,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _TermMetricTile(
                      icon: PhosphorIconsRegular.money,
                      label: "To'lov miqdori",
                      value: Formatters.money(context, paymentAmount),
                      highlightBlue: true,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _TermMetricTile(
                      icon: PhosphorIconsRegular.users,
                      label: 'Kerakli ishchilar',
                      value: '$workersNeeded nafar',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _TermMetricTile(
                      icon: Icons.bolt_rounded,
                      iconColor: const Color(0xFFF59E0B),
                      label: 'Shoshilinch',
                      value: urgent ? 'Ha' : "Yo'q",
                    ),
                  ),
                ],
              ),
              if (startDate != null) ...[
                const SizedBox(height: 12),
                _TermMetricTile(
                  icon: PhosphorIconsRegular.calendarCheck,
                  label: 'Boshlanish sanasi',
                  value:
                      '${startDate!.day.toString().padLeft(2, '0')}.${startDate!.month.toString().padLeft(2, '0')}.${startDate!.year}',
                ),
              ],
              if (extraConditions.trim().isNotEmpty) ...[
                const SizedBox(height: 12),
                Divider(color: isDark ? Colors.white10 : const Color(0xFFEBF0F7)),
                const SizedBox(height: 8),
                Text(
                  "Qo'shimcha shartlar:",
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white60 : const Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  extraConditions.trim(),
                  style: TextStyle(
                    fontSize: 13.5,
                    color: isDark ? Colors.white70 : const Color(0xFF334155),
                  ),
                ),
              ],
            ],
          ),
        ),
        // Card 3: Rasmlar (agar bo'lsa)
        if (totalPhotos > 0) ...[
          const SizedBox(height: 12),
          JobFormCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                JobFormSectionHeader(
                  icon: PhosphorIconsRegular.image,
                  title: 'Rasmlar ($totalPhotos ta)',
                  trailing: JobFormEditPill(onTap: () => onEditStep(0)),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 84,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final img in existingImages)
                        Padding(
                          padding: const EdgeInsets.only(right: 10),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: CachedNetworkImage(
                              imageUrl: ApiConfig.resolveMediaUrl(img.url),
                              width: 102,
                              height: 84,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                      for (final file in pendingImages)
                        Padding(
                          padding: const EdgeInsets.only(right: 10),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.file(
                              File(file.path),
                              width: 102,
                              height: 84,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        if (!isEdit) _PostingFeeCard(
          paymentMethod: paymentMethod,
          onPaymentMethodChanged: onPaymentMethodChanged,
        ),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF172033) : const Color(0xFFEEF4FD),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isDark ? const Color(0xFF283B5E) : const Color(0xFFD8E5FA),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(PhosphorIconsRegular.info, size: 20, color: kJobFormBlue),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isEdit ? "O'zgarishlarni saqlash" : "E'lonni joylashtirish",
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: isDark ? Colors.white : const Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      "E'loningiz tekshiruvdan so'ng darhol ilovada ko'rinadi. Qoidalarni buzgan e'lonlar chop etilmaydi.",
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.4,
                        color: isDark ? Colors.white70 : const Color(0xFF475569),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PostingFeeCard extends ConsumerWidget {
  const _PostingFeeCard({
    required this.paymentMethod,
    required this.onPaymentMethodChanged,
  });

  final String paymentMethod;
  final ValueChanged<String> onPaymentMethodChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsProvider).valueOrNull;
    if (settings == null || !settings.walletEnabled || !settings.jobPostingFeeEnabled) {
      return const SizedBox.shrink();
    }
    final hasMoney = settings.jobPostingFee > 0;
    final hasStars = settings.starsEnabled && settings.allowStarPayment && settings.jobPostingFeeStars > 0;
    if (!hasMoney && !hasStars) return const SizedBox.shrink();

    final effective = hasStars && (paymentMethod == 'STARS' || !hasMoney) ? 'STARS' : 'MONEY';
    final wallet = ref.watch(walletProvider).valueOrNull;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: JobFormCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            JobFormSectionHeader(
              icon: Icons.account_balance_wallet_outlined,
              title: "E'lon joylashtirish to'lovi",
              subtitle: effective == 'STARS'
                  ? "Tanlangan usul: ${settings.jobPostingFeeStars} ★ yulduzcha"
                  : context.l10n.jobPostingFeeNotice(Formatters.money(context, settings.jobPostingFee)),
            ),
            if (wallet != null) ...[
              const SizedBox(height: 8),
              Text(
                "Joriy balansingiz: ${wallet.starsBalance} ★  •  ${Formatters.money(context, wallet.balance)}",
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: isDark ? Colors.white60 : const Color(0xFF475569),
                ),
              ),
            ],
            if (hasMoney && hasStars) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: Text('${settings.jobPostingFeeStars} ★ bilan'),
                    selected: effective == 'STARS',
                    onSelected: (_) => onPaymentMethodChanged('STARS'),
                  ),
                  ChoiceChip(
                    label: Text(Formatters.money(context, settings.jobPostingFee)),
                    selected: effective == 'MONEY',
                    onSelected: (_) => onPaymentMethodChanged('MONEY'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MetaLine extends StatelessWidget {
  const _MetaLine({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      children: [
        Icon(icon, size: 17, color: kJobFormBlue),
        const SizedBox(width: 8),
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            color: isDark ? Colors.white60 : const Color(0xFF64748B),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: isDark ? Colors.white : const Color(0xFF0F172A),
            ),
          ),
        ),
      ],
    );
  }
}

class _TermMetricTile extends StatelessWidget {
  const _TermMetricTile({
    required this.icon,
    required this.label,
    required this.value,
    this.highlightBlue = false,
    this.iconColor = kJobFormBlue,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool highlightBlue;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: isDark ? Colors.white10 : const Color(0xFFEEF4FD),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 17, color: iconColor),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  color: isDark ? Colors.white54 : const Color(0xFF64748B),
                ),
              ),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: highlightBlue ? 14 : 13.5,
                  fontWeight: FontWeight.w800,
                  color: highlightBlue
                      ? (isDark ? const Color(0xFF60A5FA) : kJobFormBlue)
                      : (isDark ? Colors.white : const Color(0xFF0F172A)),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
