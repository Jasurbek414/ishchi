class AppSettings {
  const AppSettings({
    required this.walletEnabled,
    this.supportPhone,
    this.supportEmail,
    this.supportTelegram,
    this.aboutText,
    this.jobPostingFeeEnabled = false,
    this.jobPostingFee = 0,
    this.jobViewFeeEnabled = false,
    this.jobViewFee = 0,
    this.defaultThemeMode = 'LIGHT',
    this.defaultSeedColor = '#0284C7',
    this.mapTileUrl,
    this.mapAttribution,
    this.starsEnabled = true,
    this.starPriceUzs = 100,
    this.allowStarPayment = true,
    this.jobPostingFeeStars = 20,
    this.jobViewFeeStars = 5,
  });

  final bool walletEnabled;
  final String? supportPhone;
  final String? supportEmail;
  final String? supportTelegram;
  final String? aboutText;
  final bool jobPostingFeeEnabled;
  final num jobPostingFee;
  final bool jobViewFeeEnabled;
  final num jobViewFee;
  final String defaultThemeMode;
  final String defaultSeedColor;

  /// Tile URL template the admin chose for the maps; null means the built-in OpenStreetMap tiles.
  final String? mapTileUrl;
  final String? mapAttribution;

  final bool starsEnabled;
  final num starPriceUzs;
  final bool allowStarPayment;
  final int jobPostingFeeStars;
  final int jobViewFeeStars;

  factory AppSettings.fromJson(Map<String, dynamic> json) => AppSettings(
        walletEnabled: json['walletEnabled'] as bool? ?? false,
        supportPhone: json['supportPhone'] as String?,
        supportEmail: json['supportEmail'] as String?,
        supportTelegram: json['supportTelegram'] as String?,
        aboutText: json['aboutText'] as String?,
        jobPostingFeeEnabled: json['jobPostingFeeEnabled'] as bool? ?? false,
        jobPostingFee: json['jobPostingFee'] as num? ?? 0,
        jobViewFeeEnabled: json['jobViewFeeEnabled'] as bool? ?? false,
        jobViewFee: json['jobViewFee'] as num? ?? 0,
        defaultThemeMode: json['defaultThemeMode'] as String? ?? 'LIGHT',
        defaultSeedColor: json['defaultSeedColor'] as String? ?? '#0284C7',
        mapTileUrl: json['mapTileUrl'] as String?,
        mapAttribution: json['mapAttribution'] as String?,
        starsEnabled: json['starsEnabled'] as bool? ?? true,
        starPriceUzs: json['starPriceUzs'] as num? ?? 100,
        allowStarPayment: json['allowStarPayment'] as bool? ?? true,
        jobPostingFeeStars: (json['jobPostingFeeStars'] as num?)?.toInt() ?? 20,
        jobViewFeeStars: (json['jobViewFeeStars'] as num?)?.toInt() ?? 5,
      );

  Map<String, dynamic> toJson() => {
        'walletEnabled': walletEnabled,
        if (supportPhone != null) 'supportPhone': supportPhone,
        if (supportEmail != null) 'supportEmail': supportEmail,
        if (supportTelegram != null) 'supportTelegram': supportTelegram,
        if (aboutText != null) 'aboutText': aboutText,
        'jobPostingFeeEnabled': jobPostingFeeEnabled,
        'jobPostingFee': jobPostingFee,
        'jobViewFeeEnabled': jobViewFeeEnabled,
        'jobViewFee': jobViewFee,
        'defaultThemeMode': defaultThemeMode,
        'defaultSeedColor': defaultSeedColor,
        if (mapTileUrl != null) 'mapTileUrl': mapTileUrl,
        if (mapAttribution != null) 'mapAttribution': mapAttribution,
        'starsEnabled': starsEnabled,
        'starPriceUzs': starPriceUzs,
        'allowStarPayment': allowStarPayment,
        'jobPostingFeeStars': jobPostingFeeStars,
        'jobViewFeeStars': jobViewFeeStars,
      };
}
