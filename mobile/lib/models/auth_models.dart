import 'enums.dart';

class AuthResult {
  AuthResult({
    required this.accessToken,
    required this.refreshToken,
    required this.userId,
    required this.role,
  });

  final String accessToken;
  final String refreshToken;
  final int userId;
  final UserRole role;

  factory AuthResult.fromJson(Map<String, dynamic> json) => AuthResult(
        accessToken: json['accessToken'] as String,
        refreshToken: json['refreshToken'] as String,
        userId: json['userId'] as int,
        role: UserRole.fromApi(json['role'] as String),
      );
}

/// Result of register/resend-otp/forgot-password. When [telegramLinkUrl] is set, no code has
/// been sent yet — the user must open the Telegram bot first; the code is dispatched
/// automatically once the backend sees them link.
class OtpDispatchResult {
  OtpDispatchResult({required this.message, this.telegramLinkUrl});

  final String message;
  final String? telegramLinkUrl;

  factory OtpDispatchResult.fromJson(Map<String, dynamic> json) => OtpDispatchResult(
        message: json['message'] as String,
        telegramLinkUrl: json['telegramLinkUrl'] as String?,
      );
}

class DeviceSession {
  const DeviceSession({
    required this.id,
    required this.deviceName,
    required this.platform,
    required this.ipAddress,
    required this.createdAt,
    required this.lastUsedAt,
    required this.expiresAt,
    required this.current,
  });

  final int id;
  final String deviceName;
  final String platform;
  final String ipAddress;
  final DateTime createdAt;
  final DateTime lastUsedAt;
  final DateTime expiresAt;
  final bool current;

  factory DeviceSession.fromJson(Map<String, dynamic> json) => DeviceSession(
        id: (json['id'] as num).toInt(),
        deviceName: json['deviceName']?.toString() ?? "Noma'lum qurilma",
        platform: json['platform']?.toString() ?? 'Ilova',
        ipAddress: json['ipAddress']?.toString() ?? '',
        createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? '') ?? DateTime.now(),
        lastUsedAt: DateTime.tryParse(json['lastUsedAt']?.toString() ?? '') ?? DateTime.now(),
        expiresAt: DateTime.tryParse(json['expiresAt']?.toString() ?? '') ?? DateTime.now(),
        current: json['current'] == true,
      );
}

class PrivacySettings {
  const PrivacySettings({
    required this.showOnlineStatus,
    required this.hidePhoneInSearch,
  });

  final bool showOnlineStatus;
  final bool hidePhoneInSearch;

  PrivacySettings copyWith({
    bool? showOnlineStatus,
    bool? hidePhoneInSearch,
  }) =>
      PrivacySettings(
        showOnlineStatus: showOnlineStatus ?? this.showOnlineStatus,
        hidePhoneInSearch: hidePhoneInSearch ?? this.hidePhoneInSearch,
      );

  factory PrivacySettings.fromJson(Map<String, dynamic> json) => PrivacySettings(
        showOnlineStatus: json['showOnlineStatus'] != false,
        hidePhoneInSearch: json['hidePhoneInSearch'] == true,
      );

  Map<String, dynamic> toJson() => {
        'showOnlineStatus': showOnlineStatus,
        'hidePhoneInSearch': hidePhoneInSearch,
      };
}
