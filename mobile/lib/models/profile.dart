import 'enums.dart';
import 'profession.dart';
import 'work_experience.dart';

class Profile {
  Profile({
    required this.userId,
    required this.phone,
    this.username,
    required this.role,
    required this.firstName,
    required this.lastName,
    this.avatarUrl,
    required this.regionId,
    required this.regionName,
    required this.districtId,
    required this.districtName,
    this.about,
    this.experienceYears,
    this.available,
    required this.professions,
    this.latitude,
    this.longitude,
    this.workPreference,
    this.hasDriverLicense = false,
    this.driverLicenseCategories,
    this.experiences = const [],
    this.availableUntil,
    this.ratingAverage,
    this.ratingCount = 0,
    this.verified = false,
    this.hasWorkerProfile = false,
    this.workerProfessions = const [],
  });

  final int userId;
  final String phone;
  final String? username;
  final UserRole role;
  final String firstName;
  final String lastName;
  final String? avatarUrl;
  final int regionId;
  final String regionName;
  final int districtId;
  final String districtName;
  final String? about;
  final int? experienceYears;
  final bool? available;
  final List<Profession> professions;
  final double? latitude;
  final double? longitude;
  final WorkPreference? workPreference;
  final bool hasDriverLicense;
  final String? driverLicenseCategories;
  final List<WorkExperience> experiences;

  /// Set while "I can work today" is still in effect; the server expires it at midnight.
  final DateTime? availableUntil;
  final double? ratingAverage;
  final int ratingCount;

  /// Documents checked by an admin. Only ever true for a worker profile.
  final bool verified;

  /// True once the user has a saved WorkerProfile (even if currently switched to EMPLOYER).
  final bool hasWorkerProfile;

  /// Saved professions on the user's WorkerProfile so role switching never asks again.
  final List<Profession> workerProfessions;

  String get fullName => '$firstName $lastName';

  factory Profile.fromJson(Map<String, dynamic> json) => Profile(
        userId: json['userId'] as int,
        phone: json['phone'] as String,
        username: json['username'] as String?,
        role: UserRole.fromApi(json['role'] as String),
        firstName: json['firstName'] as String,
        lastName: json['lastName'] as String,
        avatarUrl: json['avatarUrl'] as String?,
        regionId: json['regionId'] as int,
        regionName: json['regionName'] as String,
        districtId: json['districtId'] as int,
        districtName: json['districtName'] as String,
        about: json['about'] as String?,
        experienceYears: json['experienceYears'] as int?,
        available: json['available'] as bool?,
        professions: (json['professions'] as List<dynamic>? ?? [])
            .map((e) => Profession.fromJson(e as Map<String, dynamic>))
            .toList(),
        latitude: (json['latitude'] as num?)?.toDouble(),
        longitude: (json['longitude'] as num?)?.toDouble(),
        workPreference: WorkPreference.fromApi(json['workPreference'] as String?),
        hasDriverLicense: json['hasDriverLicense'] as bool? ?? false,
        driverLicenseCategories: json['driverLicenseCategories'] as String?,
        experiences: (json['experiences'] as List<dynamic>? ?? [])
            .map((e) => WorkExperience.fromJson(e as Map<String, dynamic>))
            .toList(),
        availableUntil: json['availableUntil'] == null
            ? null
            : DateTime.tryParse(json['availableUntil'] as String),
        ratingAverage: (json['ratingAverage'] as num?)?.toDouble(),
        ratingCount: (json['ratingCount'] as num?)?.toInt() ?? 0,
        verified: json['verified'] as bool? ?? false,
        hasWorkerProfile: json['hasWorkerProfile'] as bool? ?? (UserRole.fromApi(json['role'] as String) == UserRole.worker),
        workerProfessions: (json['workerProfessions'] as List<dynamic>? ?? [])
            .map((e) => Profession.fromJson(e as Map<String, dynamic>))
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'userId': userId,
        'phone': phone,
        if (username != null) 'username': username,
        'role': role.apiValue,
        'firstName': firstName,
        'lastName': lastName,
        if (avatarUrl != null) 'avatarUrl': avatarUrl,
        'regionId': regionId,
        'regionName': regionName,
        'districtId': districtId,
        'districtName': districtName,
        if (about != null) 'about': about,
        if (experienceYears != null) 'experienceYears': experienceYears,
        if (available != null) 'available': available,
        'professions': professions.map((p) => p.toJson()).toList(),
        if (latitude != null) 'latitude': latitude,
        if (longitude != null) 'longitude': longitude,
        if (workPreference != null) 'workPreference': workPreference!.apiValue,
        'hasDriverLicense': hasDriverLicense,
        if (driverLicenseCategories != null) 'driverLicenseCategories': driverLicenseCategories,
        'experiences': experiences.map((e) => e.toJson()).toList(),
        if (availableUntil != null) 'availableUntil': availableUntil!.toIso8601String(),
        if (ratingAverage != null) 'ratingAverage': ratingAverage,
        'ratingCount': ratingCount,
        'verified': verified,
        'hasWorkerProfile': hasWorkerProfile,
        'workerProfessions': workerProfessions.map((p) => p.toJson()).toList(),
      };
}
