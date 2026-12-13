import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/region.dart';
import 'core_providers.dart';

final regionsProvider = FutureProvider<List<Region>>((ref) async {
  final cache = ref.read(localCacheProvider);
  final raw = cache.readSharedList('regions');
  if (raw != null && raw.isNotEmpty) {
    final cached = raw.map(Region.fromJson).toList();
    Future(() async {
      try {
        final fresh = await ref.read(locationRepositoryProvider).getRegions();
        await cache.writeSharedList('regions', fresh.map((r) => r.toJson()).toList());
      } catch (_) {}
    });
    return cached;
  }
  final fresh = await ref.read(locationRepositoryProvider).getRegions();
  await cache.writeSharedList('regions', fresh.map((r) => r.toJson()).toList());
  return fresh;
});

final districtsProvider = FutureProvider.family<List<District>, int>((ref, regionId) async {
  final cache = ref.read(localCacheProvider);
  final key = 'districts_$regionId';
  final raw = cache.readSharedList(key);
  if (raw != null && raw.isNotEmpty) {
    final cached = raw.map(District.fromJson).toList();
    Future(() async {
      try {
        final fresh = await ref.read(locationRepositoryProvider).getDistricts(regionId);
        await cache.writeSharedList(key, fresh.map((d) => d.toJson()).toList());
      } catch (_) {}
    });
    return cached;
  }
  final fresh = await ref.read(locationRepositoryProvider).getDistricts(regionId);
  await cache.writeSharedList(key, fresh.map((d) => d.toJson()).toList());
  return fresh;
});
