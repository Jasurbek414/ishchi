import 'package:dio/dio.dart';

import '../core/api_client.dart';
import '../models/auth_models.dart';
import '../models/enums.dart';
import '../models/profile.dart';

class UsernameCheckResult {
  const UsernameCheckResult({required this.username, required this.available, required this.message});

  final String username;
  final bool available;
  final String message;

  factory UsernameCheckResult.fromJson(Map<String, dynamic> json) => UsernameCheckResult(
        username: json['username']?.toString() ?? '',
        available: json['available'] == true,
        message: json['message']?.toString() ?? '',
      );
}

class ProfileRepository {
  ProfileRepository(this._client);

  final ApiClient _client;

  Future<Profile> getProfile() async {
    final res = await _client.get('/profile');
    return Profile.fromJson(res);
  }

  Future<UsernameCheckResult> checkUsername(String username) async {
    final res = await _client.get('/profile/username-check', query: {'username': username});
    return UsernameCheckResult.fromJson(res);
  }

  Future<Profile> updateProfile({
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
    /// True marks the worker free for today (the server expires it at midnight in Tashkent);
    /// false clears it. Left null so an unrelated profile edit does not reset it.
    bool? availableToday,
    /// True removes the place from the map; null coordinates alone leave it as it is.
    bool clearLocation = false,
  }) async {
    final body = <String, dynamic>{
      if (clearLocation) 'clearLocation': true,
      if (clearUsername) 'clearUsername': true,
      if (firstName != null) 'firstName': firstName,
      if (lastName != null) 'lastName': lastName,
      if (username != null) 'username': username,
      if (regionId != null) 'regionId': regionId,
      if (districtId != null) 'districtId': districtId,
      if (about != null) 'about': about,
      if (experienceYears != null) 'experienceYears': experienceYears,
      if (available != null) 'available': available,
      if (professionIds != null) 'professionIds': professionIds,
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
      if (workPreference != null) 'workPreference': workPreference.apiValue,
      if (hasDriverLicense != null) 'hasDriverLicense': hasDriverLicense,
      if (driverLicenseCategories != null) 'driverLicenseCategories': driverLicenseCategories,
      if (availableToday != null) 'availableToday': availableToday,
    };
    final res = await _client.patch('/profile', data: body);
    return Profile.fromJson(res);
  }

  Future<Profile> uploadAvatar(String filePath) async {
    // Built on demand rather than up front: a retry after a token refresh needs a fresh stream,
    // because a FormData body cannot be sent twice.
    final res = await _client.postMultipart('/profile/avatar', () async => FormData.fromMap({
          'file': await ApiClient.imagePartFromFile(filePath),
        }));
    return Profile.fromJson(res);
  }

  Future<Profile> setPresetAvatar(String avatarUrl) async {
    final res = await _client.post('/profile/avatar/preset', data: {'avatarUrl': avatarUrl});
    return Profile.fromJson(res);
  }

  Future<Profile> deleteAvatar() async {
    await _client.delete('/profile/avatar');
    return getProfile();
  }

  Future<Profile> addExperience({
    required String companyName,
    required String positionTitle,
    String? description,
    required DateTime startDate,
    DateTime? endDate,
  }) async {
    final res = await _client.post('/profile/experience', data: _experienceBody(
      companyName: companyName,
      positionTitle: positionTitle,
      description: description,
      startDate: startDate,
      endDate: endDate,
    ));
    return Profile.fromJson(res);
  }

  Future<Profile> updateExperience(
    int id, {
    required String companyName,
    required String positionTitle,
    String? description,
    required DateTime startDate,
    DateTime? endDate,
  }) async {
    final res = await _client.patch('/profile/experience/$id', data: _experienceBody(
      companyName: companyName,
      positionTitle: positionTitle,
      description: description,
      startDate: startDate,
      endDate: endDate,
    ));
    return Profile.fromJson(res);
  }

  Future<Profile> deleteExperience(int id) async {
    await _client.delete('/profile/experience/$id');
    return getProfile();
  }

  Map<String, dynamic> _experienceBody({
    required String companyName,
    required String positionTitle,
    String? description,
    required DateTime startDate,
    DateTime? endDate,
  }) {
    String fmt(DateTime d) =>
        '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    return {
      'companyName': companyName,
      'positionTitle': positionTitle,
      if (description != null && description.isNotEmpty) 'description': description,
      'startDate': fmt(startDate),
      if (endDate != null) 'endDate': fmt(endDate),
    };
  }

  Future<List<DeviceSession>> listSessions(String? currentRefreshToken) async {
    final res = await _client.getListWithHeaders(
      '/profile/sessions',
      headers: currentRefreshToken != null && currentRefreshToken.isNotEmpty
          ? {'X-Refresh-Token': currentRefreshToken}
          : null,
    );
    return res.map((e) => DeviceSession.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<String> revokeSession(int sessionId) async {
    final res = await _client.deleteReturningMap('/profile/sessions/$sessionId');
    return res['message']?.toString() ?? 'Sessiya yopildi';
  }

  Future<String> revokeOtherSessions(String? currentRefreshToken) async {
    final res = await _client.post(
      '/profile/sessions/revoke-others',
      data: currentRefreshToken != null && currentRefreshToken.isNotEmpty
          ? {'refreshToken': currentRefreshToken}
          : null,
      headers: currentRefreshToken != null && currentRefreshToken.isNotEmpty
          ? {'X-Refresh-Token': currentRefreshToken}
          : null,
    );
    return res['message']?.toString() ?? 'Boshqa qurilmalar chiqarildi';
  }

  Future<PrivacySettings> getPrivacy() async {
    final res = await _client.get('/profile/privacy');
    return PrivacySettings.fromJson(res);
  }

  Future<PrivacySettings> updatePrivacy({
    bool? showOnlineStatus,
    bool? hidePhoneInSearch,
  }) async {
    final res = await _client.patch('/profile/privacy', data: {
      if (showOnlineStatus != null) 'showOnlineStatus': showOnlineStatus,
      if (hidePhoneInSearch != null) 'hidePhoneInSearch': hidePhoneInSearch,
    });
    return PrivacySettings.fromJson(res);
  }
}
