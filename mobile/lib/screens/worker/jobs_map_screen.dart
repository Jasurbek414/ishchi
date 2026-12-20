import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../core/formatters.dart';
import '../../data/uzbekistan_regions_data.dart';
import '../../l10n/l10n_x.dart';
import '../../models/job.dart';
import '../../state/core_providers.dart';
import '../../state/profile_provider.dart';
import '../../widgets/brand_header.dart';
import '../../widgets/map/app_map.dart';
import '../../widgets/map/explore_map.dart';
import '../../widgets/map/map_tiles.dart';
import '../../widgets/trust_badges.dart';
import '../../widgets/unlock_job_sheet.dart';
import '../../widgets/user_avatar.dart';

LatLng _jobCoordOrFallback(Job job, int index) {
  if (job.latitude != null && job.longitude != null) {
    return LatLng(job.latitude!, job.longitude!);
  }
  final region = uzbekistanRegionsGeo.where((r) => r.id == job.regionId).firstOrNull;
  final base = region?.center ?? uzbekistanCenter;
  final angle = index * 2.39996;
  final radius = 0.008 + (index % 8) * 0.004;
  return LatLng(base.latitude + radius * math.cos(angle), base.longitude + radius * math.sin(angle));
}

class JobsMapScreen extends ConsumerWidget {
  const JobsMapScreen({super.key, this.employerId, this.employerName});

  final int? employerId;
  final String? employerName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final profile = ref.watch(profileProvider).valueOrNull;
    final home = profile?.latitude != null && profile?.longitude != null
        ? LatLng(profile!.latitude!, profile.longitude!)
        : null;
    final repository = ref.read(jobRepositoryProvider);
    final headerTitle = employerName != null ? l10n.employerJobsMapTitle(employerName!) : 'Buyurtmalar xaritasi';

    Future<List<Job>> loadJobs(MapQuery q) async {
      final exact = await repository.mapSearch(
        latitude: q.center?.latitude,
        longitude: q.center?.longitude,
        radiusDegrees: q.radiusDegrees,
        professionId: q.professionId,
        employerId: employerId,
        urgentOnly: q.urgentOnly,
      );
      if (employerId != null) return exact;

      // In area-search mode ("Shu hududni qidirish"), restrict results to the visible viewport
      // instead of falling back to nationwide results across all of Uzbekistan.
      if (q.areaSearch && q.center != null && q.radiusDegrees != null) {
        final byId = <int, Job>{for (final j in exact) j.id: j};
        final c = q.center!;
        final r = q.radiusDegrees!;
        final matchingRegions = uzbekistanRegionsGeo
            .where((reg) =>
                (reg.center.latitude - c.latitude).abs() <= r &&
                (reg.center.longitude - c.longitude).abs() <= r)
            .toList();
        for (final reg in matchingRegions) {
          final page = await repository.search(
            regionId: reg.id,
            professionId: q.professionId,
            urgent: q.urgentOnly ? true : null,
            size: 50,
          );
          for (final j in page.content) {
            final idx = byId.length;
            final pt = _jobCoordOrFallback(j, idx);
            if ((pt.latitude - c.latitude).abs() <= r &&
                (pt.longitude - c.longitude).abs() <= r) {
              byId.putIfAbsent(j.id, () => j);
            }
          }
        }
        return byId.values.toList();
      }

      // On initial/region load, include active jobs whose creators only specified region+district so
      // the map displays real active postings even before every employer pins GPS.
      final page = await repository.search(
        regionId: q.regionId,
        professionId: q.professionId,
        urgent: q.urgentOnly ? true : null,
        size: 50,
      );
      final byId = <int, Job>{for (final j in exact) j.id: j};
      for (final j in page.content) {
        byId.putIfAbsent(j.id, () => j);
      }
      return byId.values.toList();
    }

    final coordIndexCache = <int, int>{};

    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          BrandHeader(
            trailingActions: [
              if (employerId == null)
                IconButton(
                  icon: const Icon(Icons.business_outlined),
                  tooltip: "Ish beruvchilarni xaritada ko'rish",
                  onPressed: () => context.push('/worker/employers-map'),
                ),
            ],
          ),
          Container(
            color: const Color(0xFF0B4DBB),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                  onPressed: () => Navigator.of(context).pop(),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    headerTitle,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ExploreMap<Job>(
              load: loadJobs,
              idOf: (job) => job.id,
              pointOf: (job) {
                final idx = coordIndexCache.putIfAbsent(job.id, () => coordIndexCache.length);
                return _jobCoordOrFallback(job, idx);
              },
              markerSize: PriceMarker.size,
              onItemOpen: (job) async {
                if (await confirmJobUnlock(context, ref, job)) {
                  if (context.mounted) context.push('/worker/jobs/${job.id}');
                }
              },
              markerBuilder: (context, job, selected) => PriceMarker(
                label: job.payment > 0 ? compactPrice(context, job.payment) : 'Kelishuv',
                urgent: job.urgent,
                selected: selected,
              ),
              cardBuilder: (context, job, distance) => _JobMapCard(job: job, distance: distance),
              bottomListTitle: 'Yaqin atrofdagi buyurtmalar',
              onViewAll: () => Navigator.of(context).pop(),
              listItemBuilder: (context, job, distance) => _JobBottomTile(
                job: job,
                distance: distance,
                onOpen: () async {
                  if (await confirmJobUnlock(context, ref, job)) {
                    if (context.mounted) context.push('/worker/jobs/${job.id}');
                  }
                },
              ),
              emptyText: l10n.noJobsInThisArea,
              showUrgentFilter: true,
              filters: employerId != null
                  ? const []
                  : [for (final p in profile?.professions ?? const []) MapFilterOption(p.id, p.name)],
              fallbackCenter: home,
              initialRegionId: profile?.regionId,
            ),
          ),
        ],
      ),
    );
  }
}

class _JobMapCard extends ConsumerWidget {
  const _JobMapCard({required this.job, required this.distance});

  final Job job;
  final String? distance;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    Future<void> open() async {
      if (await confirmJobUnlock(context, ref, job)) {
        if (context.mounted) context.push('/worker/jobs/${job.id}');
      }
    }

    return MapItemCard(
      leading: UserAvatar(url: job.employerAvatarUrl, name: job.employerName, radius: 22),
      title: job.title,
      subtitle: job.location,
      badges: [
        if (job.urgent) const UrgentBadge(),
        if (job.hasResponded)
          SignalBadge(icon: Icons.check_circle_outline, label: l10n.respondedLabel, color: Colors.green.shade700),
      ],
      facts: [
        MapFact(
          icon: Icons.payments_outlined,
          text: Formatters.jobPayment(context, job.payment, job.paymentType),
          strong: true,
        ),
        if (distance != null) MapFact(icon: Icons.near_me_outlined, text: distance!),
        MapFact(icon: Icons.schedule, text: Formatters.timeAgo(context, job.createdAt)),
      ],
      actionLabel: l10n.viewDetailsAction,
      onAction: open,
    );
  }
}

class _JobBottomTile extends StatelessWidget {
  const _JobBottomTile({
    required this.job,
    required this.distance,
    required this.onOpen,
  });

  final Job job;
  final String? distance;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: isDark ? const Color(0xFF1A1F29) : const Color(0xFFF8FAFC),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: isDark ? Colors.white10 : const Color(0xFFE5EAF2)),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF1FE),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  job.urgent ? PhosphorIconsFill.lightning : PhosphorIconsRegular.wrench,
                  color: job.urgent ? const Color(0xFFDC2626) : const Color(0xFF0B4DBB),
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: job.urgent ? const Color(0xFFFEE2E2) : const Color(0xFFDCFCE7),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            job.urgent ? 'Shoshilinch' : 'Faol',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: job.urgent ? const Color(0xFFDC2626) : const Color(0xFF15803D),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      job.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: isDark ? Colors.white : const Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      job.location,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: isDark ? Colors.white60 : const Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    Formatters.jobPayment(context, job.payment, job.paymentType),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0B4DBB),
                    ),
                  ),
                  if (distance != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      distance!,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: isDark ? Colors.white60 : const Color(0xFF64748B),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
