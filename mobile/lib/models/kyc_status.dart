class KycStatusModel {
  const KycStatusModel({
    this.id,
    this.status,
    required this.documentType,
    this.documentNumber,
    required this.fullName,
    required this.role,
    required this.hasPassportFront,
    required this.hasPassportBack,
    required this.hasSelfie,
    this.rejectionReason,
    this.submittedAt,
    this.reviewedAt,
    required this.verified,
    this.verificationBonusStars = 0,
    this.starsEnabled = false,
  });

  final int? id;
  final String? status; // null | PENDING | APPROVED | REJECTED
  final String documentType; // ID_CARD | PASSPORT
  final String? documentNumber;
  final String fullName;
  final String role;
  final bool hasPassportFront;
  final bool hasPassportBack;
  final bool hasSelfie;
  final String? rejectionReason;
  final DateTime? submittedAt;
  final DateTime? reviewedAt;
  final bool verified;
  final int verificationBonusStars;
  final bool starsEnabled;

  bool get isPending => status == 'PENDING';
  bool get isApproved => verified || status == 'APPROVED';
  bool get isRejected => !verified && status == 'REJECTED';
  bool get isNotSubmitted => !verified && status == null;

  factory KycStatusModel.fromJson(Map<String, dynamic> json) {
    return KycStatusModel(
      id: (json['id'] as num?)?.toInt(),
      status: json['status'] as String?,
      documentType: (json['documentType'] as String?) ?? 'ID_CARD',
      documentNumber: json['documentNumber'] as String?,
      fullName: (json['fullName'] as String?) ?? '',
      role: (json['role'] as String?) ?? 'WORKER',
      hasPassportFront: json['hasPassportFront'] as bool? ?? false,
      hasPassportBack: json['hasPassportBack'] as bool? ?? false,
      hasSelfie: json['hasSelfie'] as bool? ?? false,
      rejectionReason: json['rejectionReason'] as String?,
      submittedAt: json['submittedAt'] == null ? null : DateTime.tryParse(json['submittedAt'] as String),
      reviewedAt: json['reviewedAt'] == null ? null : DateTime.tryParse(json['reviewedAt'] as String),
      verified: json['verified'] as bool? ?? false,
      verificationBonusStars: (json['verificationBonusStars'] as num?)?.toInt() ?? 0,
      starsEnabled: json['starsEnabled'] as bool? ?? false,
    );
  }
}
