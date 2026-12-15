import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api_exception.dart';
import '../models/enums.dart';
import '../models/profile.dart';
import 'auth_provider.dart';
import 'core_providers.dart';

class ProfileNotifier extends AsyncNotifier<Profile> {
  static String _cacheKey(UserRole role) => 'profile_${role.apiValue}';

  @override
  Future<Profile> build() async {
    final auth = ref.watch(
      authNotifierProvider.select((s) => (status: s.status, userId: s.userId, role: s.role)),
    );
    final userId = auth.userId;
    final role = auth.role;
    if (auth.status != AuthStatus.authenticated || userId == null || role == null) {
      throw const ApiException('Tizimga kirish talab qilinadi');
    }
    Profile? cached;
    try {
      final raw = ref.read(localCacheProvider).readUserMap(userId, _cacheKey(role));
      if (raw != null) {
        final decoded = Profile.fromJson(raw);
        if (decoded.role == role) {
          cached = decoded;
        }
      }
    } catch (_) {}

    if (cached != null) {
      _refreshSilently(userId, role);
      return cached;
    }

    final fresh = await ref.read(profileRepositoryProvider).getProfile();
    await _persist(fresh);
    return fresh;
  }

  Future<void> _refreshSilently(int userId, UserRole role) async {
    try {
      final before = ref.read(authNotifierProvider);
      if (before.status != AuthStatus.authenticated || before.userId != userId) return;
      final fresh = await ref.read(profileRepositoryProvider).getProfile();
      await _persist(fresh);
      final current = ref.read(authNotifierProvider);
      if (current.status == AuthStatus.authenticated && current.userId == userId && current.role == role) {
        state = AsyncData(fresh);
      }
    } catch (_) {}
  }

  Future<void> _persist(Profile profile) async {
    try {
      final cache = ref.read(localCacheProvider);
      await cache.writeUserMap(profile.userId, _cacheKey(profile.role), profile.toJson());
      // Mirror shared personal fields onto the inactive role's cached profile if present
      // so role switching reflects the latest name, avatar, and location immediately.
      final otherRole = profile.role == UserRole.worker ? UserRole.employer : UserRole.worker;
      final otherRaw = cache.readUserMap(profile.userId, _cacheKey(otherRole));
      if (otherRaw != null) {
        final updatedOther = Map<String, dynamic>.from(otherRaw)
          ..['firstName'] = profile.firstName
          ..['lastName'] = profile.lastName
          ..['username'] = profile.username
          ..['regionId'] = profile.regionId
          ..['regionName'] = profile.regionName
          ..['districtId'] = profile.districtId
          ..['districtName'] = profile.districtName
          ..['latitude'] = profile.latitude
          ..['longitude'] = profile.longitude;
        if (profile.avatarUrl != null) {
          updatedOther['avatarUrl'] = profile.avatarUrl;
        } else {
          updatedOther.remove('avatarUrl');
        }
        if (profile.role == UserRole.worker) {
          updatedOther['hasWorkerProfile'] = true;
          updatedOther['workerProfessions'] = profile.professions.map((p) => p.toJson()).toList();
        }
        await cache.writeUserMap(profile.userId, _cacheKey(otherRole), updatedOther);
      }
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
