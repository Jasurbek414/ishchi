import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/enums.dart';
import '../models/profile.dart';
import 'auth_provider.dart';
import 'core_providers.dart';

class ProfileNotifier extends AsyncNotifier<Profile> {
  static const _cacheKey = 'profile';

  @override
  Future<Profile> build() async {
    final userId = ref.watch(authNotifierProvider.select((s) => s.userId));
    Profile? cached;
    if (userId != null) {
      try {
        final raw = ref.read(localCacheProvider).readUserMap(userId, _cacheKey);
        if (raw != null) cached = Profile.fromJson(raw);
      } catch (_) {}
    }

    if (cached != null) {
      _refreshSilently(userId);
      return cached;
    }

    final fresh = await ref.read(profileRepositoryProvider).getProfile();
    await _persist(fresh);
    return fresh;
  }

  Future<void> _refreshSilently(int? userId) async {
    try {
      final fresh = await ref.read(profileRepositoryProvider).getProfile();
      await _persist(fresh);
      if (ref.read(authNotifierProvider).userId == userId) {
        state = AsyncData(fresh);
      }
    } catch (_) {}
  }

  Future<void> _persist(Profile profile) async {
    try {
      await ref.read(localCacheProvider).writeUserMap(profile.userId, _cacheKey, profile.toJson());
    } catch (_) {}
  }

  Future<void> updateProfile({
    String? firstName,
    String? lastName,
    String? username,
    bool clearUsername = false,
    int? regionId,
    int? districtId,
    String? about,
    int? experienceYears,
    bool? available,
    List<int>? professionIds,
    double? latitude,
    double? longitude,
    WorkPreference? workPreference,
    bool? hasDriverLicense,
    String? driverLicenseCategories,
    bool clearLocation = false,
  }) async {
    final updated = await ref.read(profileRepositoryProvider).updateProfile(
          firstName: firstName,
          lastName: lastName,
          username: username,
          clearUsername: clearUsername,
          regionId: regionId,
          districtId: districtId,
          about: about,
          experienceYears: experienceYears,
          available: available,
          professionIds: professionIds,
          latitude: latitude,
          longitude: longitude,
          workPreference: workPreference,
          hasDriverLicense: hasDriverLicense,
          driverLicenseCategories: driverLicenseCategories,
          clearLocation: clearLocation,
        );
    await _persist(updated);
    state = AsyncData(updated);
  }

  Future<void> uploadAvatar(String filePath) async {
    final updated = await ref.read(profileRepositoryProvider).uploadAvatar(filePath);
    await _persist(updated);
    state = AsyncData(updated);
  }

  Future<void> setPresetAvatar(String avatarUrl) async {
    final updated = await ref.read(profileRepositoryProvider).setPresetAvatar(avatarUrl);
    await _persist(updated);
    state = AsyncData(updated);
  }

  Future<void> deleteAvatar() async {
    final updated = await ref.read(profileRepositoryProvider).deleteAvatar();
    await _persist(updated);
    state = AsyncData(updated);
  }

  Future<void> addExperience({
    required String companyName,
    required String positionTitle,
    String? description,
    required DateTime startDate,
    DateTime? endDate,
  }) async {
    final updated = await ref.read(profileRepositoryProvider).addExperience(
          companyName: companyName,
          positionTitle: positionTitle,
          description: description,
          startDate: startDate,
          endDate: endDate,
        );
    await _persist(updated);
    state = AsyncData(updated);
  }

  Future<void> updateExperience(
    int id, {
    required String companyName,
    required String positionTitle,
    String? description,
    required DateTime startDate,
    DateTime? endDate,
  }) async {
    final updated = await ref.read(profileRepositoryProvider).updateExperience(
          id,
          companyName: companyName,
          positionTitle: positionTitle,
          description: description,
          startDate: startDate,
          endDate: endDate,
        );
    await _persist(updated);
    state = AsyncData(updated);
  }

  Future<void> deleteExperience(int id) async {
    final updated = await ref.read(profileRepositoryProvider).deleteExperience(id);
    await _persist(updated);
    state = AsyncData(updated);
  }

  Future<void> toggleAvailableToday(bool value) async {
    final updated = await ref.read(profileRepositoryProvider).updateProfile(availableToday: value);
    await _persist(updated);
    state = AsyncData(updated);
  }
}

final profileProvider = AsyncNotifierProvider<ProfileNotifier, Profile>(ProfileNotifier.new);
