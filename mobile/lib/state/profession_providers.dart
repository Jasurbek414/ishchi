import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/profession.dart';
import 'core_providers.dart';

final professionsProvider = FutureProvider<List<Profession>>((ref) async {
  final cache = ref.read(localCacheProvider);
  final raw = cache.readSharedList('professions');
  if (raw != null && raw.isNotEmpty) {
    final cached = raw.map(Profession.fromJson).toList();
    Future(() async {
      try {
        final fresh = await ref.read(professionRepositoryProvider).getProfessions();
        await cache.writeSharedList('professions', fresh.map((p) => p.toJson()).toList());
      } catch (_) {}
    });
    return cached;
  }
  final fresh = await ref.read(professionRepositoryProvider).getProfessions();
  await cache.writeSharedList('professions', fresh.map((p) => p.toJson()).toList());
  return fresh;
});
