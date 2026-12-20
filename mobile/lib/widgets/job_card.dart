import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../core/api_config.dart';
import '../core/formatters.dart';
import '../l10n/l10n_x.dart';
import '../models/enums.dart';
import '../models/job.dart';

class JobCard extends StatelessWidget {
  const JobCard({
    super.key,
    required this.job,
    required this.onTap,
    this.isSaved = false,
    this.onToggleSave,
  });

  final Job job;
  final VoidCallback onTap;
  final bool isSaved;
  final VoidCallback? onToggleSave;

  IconData _categoryIcon() {
    final text = '${job.professionName} ${job.title}'.toLowerCase();
    if (text.contains('elektr') || text.contains('rozet') || text.contains('yorit')) {
      return PhosphorIconsRegular.wrench;
    }
    if (text.contains('santex') || text.contains('quvur') || text.contains('vanna')) {
      return PhosphorIconsRegular.drop;
    }
    if (text.contains('tikuv') || text.contains('kiyim') || text.contains('sotuv')) {
      return PhosphorIconsRegular.tShirt;
    }
    if (text.contains("ta'mir") || text.contains("bo'yoq") || text.contains('suvoq') || text.contains('kvartira')) {
      return PhosphorIconsRegular.wall;
    }
    if (text.contains('qulf') || text.contains('kalit')) {
      return PhosphorIconsRegular.key;
    }
    if (text.contains('gaz') || text.contains('isit')) {
      return PhosphorIconsRegular.fire;
    }
    if (text.contains('konditsion') || text.contains('sovut')) {
      return PhosphorIconsRegular.snowflake;
    }
    if (text.contains('yuk') || text.contains("ko'chir") || text.contains('haydov') || text.contains('evakuat')) {
      return PhosphorIconsRegular.truck;
    }
    if (text.contains('oshpaz') || text.contains('taom')) {
      return PhosphorIconsRegular.cookingPot;
    }
    return PhosphorIconsRegular.briefcase;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF1A1F29) : Colors.white;
    final borderColor = isDark ? Colors.white10 : const Color(0xFFE5EAF2);
    final titleColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final bodyColor = isDark ? Colors.white70 : const Color(0xFF334155);
    final mutedColor = isDark ? Colors.white54 : const Color(0xFF64748B);

    final isRecent = DateTime.now().difference(job.createdAt.toLocal()).inHours < 24;
    final statusLabel = switch (job.status) {
      JobStatus.active => isRecent ? 'Yangi' : 'Faol',
      JobStatus.inProgress => 'Jarayonda',
      JobStatus.completed => 'Bajarildi',
      JobStatus.cancelled => 'Bekor',
      JobStatus.expired => 'Muddati tugagan',
    };
    final statusBg = switch (job.status) {
      JobStatus.active => isRecent
          ? (isDark ? const Color(0xFF78350F).withValues(alpha: 0.45) : const Color(0xFFFEF3C7))
          : (isDark ? const Color(0xFF14532D).withValues(alpha: 0.45) : const Color(0xFFE5F6EB)),
      JobStatus.inProgress => isDark ? const Color(0xFF1E3A8A).withValues(alpha: 0.45) : const Color(0xFFE0ECFE),
      JobStatus.completed => isDark ? const Color(0xFF14532D).withValues(alpha: 0.45) : const Color(0xFFDCFCE7),
      JobStatus.cancelled || JobStatus.expired =>
        isDark ? const Color(0xFF7F1D1D).withValues(alpha: 0.45) : const Color(0xFFFEE2E2),
    };
    final statusFg = switch (job.status) {
      JobStatus.active => isRecent
          ? (isDark ? const Color(0xFFFCD34D) : const Color(0xFFB45309))
          : (isDark ? const Color(0xFF86EFAC) : const Color(0xFF15803D)),
      JobStatus.inProgress => isDark ? const Color(0xFF93C5FD) : const Color(0xFF0B4DBB),
      JobStatus.completed => isDark ? const Color(0xFF86EFAC) : const Color(0xFF15803D),
      JobStatus.cancelled || JobStatus.expired =>
        isDark ? const Color(0xFFFCA5A5) : const Color(0xFFDC2626),
    };

    final durationText = job.durationLabel(context) ?? job.jobType.label(context);
    final dateText = DateFormat('dd.MM.yyyy').format(job.createdAt.toLocal());

    return Material(
      color: cardBg,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderColor, width: 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1E3A8A).withValues(alpha: 0.35) : const Color(0xFFEAF1FE),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: job.images.isNotEmpty
                        ? CachedNetworkImage(
                            imageUrl: ApiConfig.resolveMediaUrl(job.images.first.url),
                            fit: BoxFit.cover,
                            errorWidget: (_, __, ___) => Icon(
                              _categoryIcon(),
                              size: 22,
                              color: isDark ? const Color(0xFF60A5FA) : const Color(0xFF0B4DBB),
                            ),
                          )
                        : Icon(
                            _categoryIcon(),
                            size: 22,
                            color: isDark ? const Color(0xFF60A5FA) : const Color(0xFF0B4DBB),
                          ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                job.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
                                  height: 1.25,
                                  color: titleColor,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3.5),
                              decoration: BoxDecoration(
                                color: statusBg,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Text(
                                statusLabel,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: statusFg,
                                ),
                              ),
                            ),
                            if (onToggleSave != null) ...[
                              const SizedBox(width: 4),
                              GestureDetector(
                                onTap: onToggleSave,
                                behavior: HitTestBehavior.opaque,
                                child: Padding(
                                  padding: const EdgeInsets.only(left: 4, top: 2),
                                  child: Icon(
                                    isSaved
                                        ? PhosphorIconsFill.bookmarkSimple
                                        : PhosphorIconsRegular.bookmarkSimple,
                                    size: 20,
                                    color: isSaved ? const Color(0xFF0B4DBB) : mutedColor,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 5,
                          children: [
                            if (job.urgent)
                              _JobTagPill(
                                icon: PhosphorIconsFill.lightning,
                                label: 'Shoshilinch',
                                bg: isDark
                                    ? const Color(0xFF7F1D1D).withValues(alpha: 0.45)
                                    : const Color(0xFFFEE2E2),
                                fg: isDark ? const Color(0xFFFCA5A5) : const Color(0xFFDC2626),
                              ),
                            if (job.hasResponded)
                              _JobTagPill(
                                icon: Icons.check_circle_outline_rounded,
                                label: context.l10n.respondedLabel,
                                bg: isDark
                                    ? const Color(0xFF14532D).withValues(alpha: 0.45)
                                    : const Color(0xFFDCFCE7),
                                fg: isDark ? const Color(0xFF86EFAC) : const Color(0xFF15803D),
                              ),
                            if (!job.urgent && !job.hasResponded)
                              _JobTagPill(
                                icon: PhosphorIconsRegular.stack,
                                label: job.jobType == JobType.daily ? 'Kunlik' : 'Oddiy',
                                bg: isDark
                                    ? const Color(0xFF1E3A8A).withValues(alpha: 0.38)
                                    : const Color(0xFFE0ECFE),
                                fg: isDark ? const Color(0xFF93C5FD) : const Color(0xFF0B4DBB),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(PhosphorIconsRegular.mapPin, size: 15, color: mutedColor),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      job.location,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: mutedColor),
                    ),
                  ),
                ],
              ),
              if (job.description.trim().isNotEmpty) ...[
                const SizedBox(height: 5),
                Text(
                  job.description.trim(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, height: 1.35, color: bodyColor),
                ),
              ],
              const SizedBox(height: 10),
              Divider(height: 1, color: borderColor),
              const SizedBox(height: 9),
              Row(
                children: [
                  const Icon(PhosphorIconsRegular.money, size: 16, color: Color(0xFF0B4DBB)),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      Formatters.jobPayment(context, job.payment, job.paymentType),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0B4DBB),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(width: 1, height: 13, color: borderColor),
                  const SizedBox(width: 10),
                  Icon(PhosphorIconsRegular.clock, size: 14.5, color: mutedColor),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      durationText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: bodyColor),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(width: 1, height: 13, color: borderColor),
                  const SizedBox(width: 8),
                  Icon(PhosphorIconsRegular.calendarBlank, size: 14.5, color: mutedColor),
                  const SizedBox(width: 4),
                  Text(
                    dateText,
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: bodyColor),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _JobTagPill extends StatelessWidget {
  const _JobTagPill({
    required this.icon,
    required this.label,
    required this.bg,
    required this.fg,
  });

  final IconData icon;
  final String label;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: fg),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: fg),
          ),
        ],
      ),
    );
  }
}
