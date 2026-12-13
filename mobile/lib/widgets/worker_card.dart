import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../models/worker.dart';
import 'user_avatar.dart';

class WorkerCard extends StatelessWidget {
  const WorkerCard({super.key, required this.worker, required this.onTap});

  final Worker worker;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final professionNames = worker.professions.map((p) => p.name).join(', ');
    final cardBg = isDark ? const Color(0xFF1A1F29) : Colors.white;
    final borderColor = isDark ? Colors.white10 : const Color(0xFFE5EAF2);
    final titleColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final mutedColor = isDark ? Colors.white60 : const Color(0xFF64748B);

    final ratingText = worker.ratingCount > 0 && worker.ratingAverage != null
        ? '${worker.ratingAverage!.toStringAsFixed(1)} (${worker.ratingCount})'
        : (professionNames.isNotEmpty
            ? professionNames
            : (worker.experienceYears != null
                ? '${worker.experienceYears} yil tajriba'
                : 'Mutaxassis'));

    return Material(
      color: cardBg,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderColor, width: 1),
          ),
          child: Row(
            children: [
              UserAvatar(
                url: worker.avatarUrl,
                name: worker.fullName,
                radius: 30,
                borderRadius: 14,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      worker.fullName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: titleColor,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        if (worker.ratingCount > 0 && worker.ratingAverage != null) ...[
                          const Icon(Icons.star_rounded, size: 16, color: Color(0xFFF59E0B)),
                          const SizedBox(width: 4),
                        ] else if (professionNames.isNotEmpty) ...[
                          const Icon(Icons.work_outline_rounded, size: 14, color: Color(0xFF0B4DBB)),
                          const SizedBox(width: 4),
                        ],
                        Expanded(
                          child: Text(
                            ratingText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: worker.ratingCount > 0 ? titleColor : const Color(0xFF0B4DBB),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        Icon(PhosphorIconsRegular.mapPin, size: 14, color: mutedColor),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            '${worker.regionName.replaceAll(' viloyati', '').replaceAll(' shahri', '')}, ${worker.districtName.replaceAll(' tumani', '')}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: mutedColor,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        if (worker.verified) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF14532D).withValues(alpha: 0.4)
                                  : const Color(0xFFE8F8EF),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.check_circle,
                                  size: 13,
                                  color: isDark ? const Color(0xFF4ADE80) : const Color(0xFF15803D),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Tasdiqlangan',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: isDark ? const Color(0xFF4ADE80) : const Color(0xFF15803D),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ] else if (!worker.available) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEE2E2),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Text(
                              'Band',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFFDC2626),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(Icons.chevron_right_rounded, color: mutedColor, size: 22),
            ],
          ),
        ),
      ),
    );
  }
}
