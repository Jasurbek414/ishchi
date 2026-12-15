import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../data/uzbekistan_regions_data.dart';
import '../../l10n/l10n_x.dart';
import '../../models/worker.dart';
import '../../state/core_providers.dart';
import '../../state/profession_providers.dart';
import '../../state/profile_provider.dart';
import '../../widgets/brand_header.dart';
import '../../widgets/map/app_map.dart';
import '../../widgets/map/explore_map.dart';
import '../../widgets/map/map_tiles.dart';
import '../../widgets/trust_badges.dart';
import '../../widgets/user_avatar.dart';

LatLng _workerCoordOrFallback(Worker w, int index) {
  if (w.latitude != null && w.longitude != null) {
    return LatLng(w.latitude!, w.longitude!);
  }
  final region = uzbekistanRegionsGeo.where((r) => r.id == w.regionId).firstOrNull;
  final base = region?.center ?? uzbekistanCenter;
  final angle = index * 2.39996;
  final radius = 0.008 + (index % 10) * 0.0035;
  return LatLng(base.latitude + radius * math.cos(angle), base.longitude + radius * math.sin(angle));
}

class WorkersMapScreen extends ConsumerWidget {
  const WorkersMapScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final profile = ref.watch(profileProvider).valueOrNull;
    final professions = ref.watch(professionsProvider).valueOrNull ?? const [];
    final home = profile?.latitude != null && profile?.longitude != null
        ? LatLng(profile!.latitude!, profile.longitude!)
        : null;
    final repository = ref.read(workerRepositoryProvider);
    final coordIndexCache = <int, int>{};

    Future<List<Worker>> loadWorkers(MapQuery q) async {
      final exact = await repository.mapSearch(
        latitude: q.center?.latitude,
        longitude: q.center?.longitude,
        radiusDegrees: q.radiusDegrees,
        professionId: q.professionId,
      );
      final byId = <int, Worker>{for (final w in exact) w.id: w};

      if (q.areaSearch && q.center != null && q.radiusDegrees != null) {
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
            size: 60,
          );
          for (final w in page.content) {
            final pt = _workerCoordOrFallback(w, byId.length);
            if ((pt.latitude - c.latitude).abs() <= r &&
                (pt.longitude - c.longitude).abs() <= r) {
              byId.putIfAbsent(w.id, () => w);
            }
          }
        }
      } else {
        final page = await repository.search(
          regionId: q.regionId,
          professionId: q.professionId,
          size: 60,
        );
        for (final w in page.content) {
          byId.putIfAbsent(w.id, () => w);
        }
      }
      final list = byId.values.toList();
      if (profile != null) {
        return list.where((w) => w.userId != profile.userId).toList();
      }
      return list;
    }

    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          const BrandHeader(),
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
                    l10n.workersMapTitle,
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
            child: ExploreMap<Worker>(
              load: loadWorkers,
              idOf: (w) => w.id,
              pointOf: (w) {
                final idx = coordIndexCache.putIfAbsent(w.id, () => coordIndexCache.length);
                return _workerCoordOrFallback(w, idx);
              },
              markerSize: AvatarMarker.size,
              onItemOpen: (w) => context.push('/employer/workers/${w.id}'),
              markerBuilder: (context, w, selected) => AvatarMarker(
                selected: selected,
                badgeColor: w.availableToday ? Colors.green.shade600 : null,
                child: UserAvatar(url: w.avatarUrl, name: w.fullName, radius: 20),
              ),
              cardBuilder: (context, w, distance) => MapItemCard(
                leading: UserAvatar(url: w.avatarUrl, name: w.fullName, radius: 24),
                title: w.fullName,
                subtitle: w.professions.isNotEmpty ? w.professions.map((p) => p.name).join(', ') : 'Mutaxassis',
                badges: [
                  if (w.verified) const VerifiedBadge(),
                  if (w.ratingCount > 0) RatingBadge(average: w.ratingAverage, count: w.ratingCount),
                  if (w.availableToday) const AvailableTodayBadge(),
                ],
                facts: [
                  if (distance != null) MapFact(icon: Icons.near_me_outlined, text: distance),
                  MapFact(icon: Icons.location_on_outlined, text: '${w.regionName}, ${w.districtName}'),
                ],
                actionLabel: l10n.viewDetailsAction,
                onAction: () => context.push('/employer/workers/${w.id}'),
              ),
              bottomListTitle: 'Yaqin atrofdagi mutaxassislar',
              onViewAll: () => Navigator.of(context).pop(),
              listItemBuilder: (context, w, distance) => _WorkerBottomTile(
                worker: w,
                distance: distance,
                onOpen: () => context.push('/employer/workers/${w.id}'),
              ),
              emptyText: l10n.noWorkersInThisArea,
              filters: [for (final p in professions) MapFilterOption(p.id, p.name)],
              fallbackCenter: home,
              initialRegionId: profile?.regionId,
            ),
          ),
        ],
      ),
    );
  }
}

class _WorkerBottomTile extends StatelessWidget {
  const _WorkerBottomTile({
    required this.worker,
    required this.distance,
    required this.onOpen,
  });

  final Worker worker;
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
              UserAvatar(url: worker.avatarUrl, name: worker.fullName, radius: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      worker.fullName,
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
                      worker.professions.isNotEmpty
                          ? worker.professions.map((p) => p.name).join(', ')
                          : '${worker.regionName}, ${worker.districtName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF0B4DBB)),
                    ),
                  ],
                ),
              ),
              if (distance != null)
                Text(
                  distance!,
                  style: TextStyle(fontSize: 11.5, color: isDark ? Colors.white60 : const Color(0xFF64748B)),
                ),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right_rounded, size: 18, color: Color(0xFF64748B)),
            ],
          ),
        ),
      ),
    );
  }
}
