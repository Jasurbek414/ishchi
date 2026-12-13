import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/app_settings.dart';
import 'core_providers.dart';

final appSettingsProvider = FutureProvider<AppSettings>((ref) async {
  final cache = ref.read(localCacheProvider);
  final raw = cache.readSharedMap('app_settings');
  if (raw != null) {
    Future(() async {
      try {
        final fresh = await ref.read(appSettingsRepositoryProvider).get();
        await cache.writeSharedMap('app_settings', fresh.toJson());
      } catch (_) {}
    });
    return AppSettings.fromJson(raw);
  }
  final fresh = await ref.read(appSettingsRepositoryProvider).get();
  await cache.writeSharedMap('app_settings', fresh.toJson());
  return fresh;
});
