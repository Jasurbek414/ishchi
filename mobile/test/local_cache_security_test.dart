import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ishchi/core/api_client.dart';
import 'package:ishchi/core/local_cache.dart';
import 'package:ishchi/models/auth_models.dart';
import 'package:ishchi/models/enums.dart';
import 'package:ishchi/models/profile.dart';
import 'package:ishchi/state/core_providers.dart';
import 'package:ishchi/state/theme_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _fakeJwt(int expEpochSeconds) {
  final header = base64Url.encode(utf8.encode('{"alg":"HS256"}'));
  final payload = base64Url.encode(utf8.encode('{"sub":"1","exp":$expEpochSeconds}'));
  return '$header.$payload.sig';
}

void main() {
  test('LocalCache isolates per-user entries and clears them cleanly', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final cache = LocalCache(prefs);

    await cache.writeUserMap(1, 'profile', {'name': 'Jasurbek'});
    await cache.writeUserMap(2, 'profile', {'name': 'Behzod'});
    await cache.writeSharedList('regions', [{'id': 1, 'name': 'Toshkent'}]);

    expect(cache.readUserMap(1, 'profile')?['name'], 'Jasurbek');
    expect(cache.readUserMap(2, 'profile')?['name'], 'Behzod');
    expect(cache.estimateDataCacheBytes(), greaterThan(0));

    await cache.clearUser(1);
    expect(cache.readUserMap(1, 'profile'), isNull);
    expect(cache.readUserMap(2, 'profile')?['name'], 'Behzod');
    expect(cache.readSharedList('regions')?.first['name'], 'Toshkent');
  });

  test('ApiClient.isAccessTokenExpiringSoon detects expired and fresh JWTs', () {
    final nowSec = DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000;
    expect(ApiClient.isAccessTokenExpiringSoon(_fakeJwt(nowSec - 120)), isTrue);
    expect(ApiClient.isAccessTokenExpiringSoon(_fakeJwt(nowSec + 30)), isTrue);
    expect(ApiClient.isAccessTokenExpiringSoon(_fakeJwt(nowSec + 3600)), isFalse);
  });

  test('DeviceSession and PrivacySettings parse JSON cleanly', () {
    final s = DeviceSession.fromJson({
      'id': 5,
      'deviceName': 'Samsung A54',
      'platform': 'Android',
      'ipAddress': '185.139.137.*',
      'createdAt': DateTime.now().toUtc().toIso8601String(),
      'lastUsedAt': DateTime.now().toUtc().toIso8601String(),
      'expiresAt': DateTime.now().toUtc().add(const Duration(days: 7)).toIso8601String(),
      'current': true,
    });
    expect(s.current, isTrue);
    expect(s.deviceName, 'Samsung A54');

    final p = PrivacySettings.fromJson({'showOnlineStatus': false, 'hidePhoneInSearch': true});
    expect(p.showOnlineStatus, isFalse);
    expect(p.hidePhoneInSearch, isTrue);
    expect(p.toJson()['hidePhoneInSearch'], isTrue);
  });

  test('AppThemeState defaults to ThemeMode.light to avoid dark->white startup flash', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final cache = LocalCache(prefs);
    await cache.writeSharedMap('app_settings_v1', {
      'defaultThemeMode': 'LIGHT',
      'defaultSeedColor': '#2563EB',
    });

    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);

    const def = AppThemeState();
    expect(def.themeMode, ThemeMode.light);

    final state = container.read(themeProvider);
    expect(state.themeMode, ThemeMode.light);
    expect(state.seedColor, const Color(0xFF2563EB));
  });

  test('Profile preserves hasWorkerProfile and workerProfessions across role serialization', () {
    final p = Profile.fromJson({
      'userId': 1,
      'phone': '+998901234567',
      'role': 'EMPLOYER',
      'firstName': 'Jasurbek',
      'lastName': 'Muminov',
      'regionId': 1,
      'regionName': 'Namangan',
      'districtId': 10,
      'districtName': 'Namangan tumani',
      'professions': [],
      'hasWorkerProfile': true,
      'workerProfessions': [
        {'id': 7, 'name': 'Elektrik', 'category': 'Qurilish'},
      ],
    });
    expect(p.role, UserRole.employer);
    expect(p.hasWorkerProfile, isTrue);
    expect(p.workerProfessions.length, 1);
    expect(p.workerProfessions.first.name, 'Elektrik');

    final restored = Profile.fromJson(p.toJson());
    expect(restored.hasWorkerProfile, isTrue);
    expect(restored.workerProfessions.first.id, 7);
  });
}
