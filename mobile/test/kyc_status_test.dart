import 'package:flutter_test/flutter_test.dart';
import 'package:ishchi/models/kyc_status.dart';

void main() {
  test('KycStatusModel parses statuses and bonus stars cleanly', () {
    final pending = KycStatusModel.fromJson({
      'id': 12,
      'status': 'PENDING',
      'documentType': 'ID_CARD',
      'documentNumber': 'AD 1234567',
      'fullName': 'Jasur Karimov',
      'role': 'EMPLOYER',
      'hasPassportFront': true,
      'hasPassportBack': true,
      'hasSelfie': true,
      'verified': false,
      'verificationBonusStars': 50,
      'starsEnabled': true,
    });

    expect(pending.isPending, isTrue);
    expect(pending.isApproved, isFalse);
    expect(pending.isRejected, isFalse);
    expect(pending.documentNumber, 'AD 1234567');

    final rejected = KycStatusModel.fromJson({
      'id': 12,
      'status': 'REJECTED',
      'documentType': 'PASSPORT',
      'fullName': 'Jasur Karimov',
      'role': 'WORKER',
      'hasPassportFront': true,
      'hasPassportBack': false,
      'hasSelfie': true,
      'rejectionReason': 'Selfie xira',
      'verified': false,
    });

    expect(rejected.isRejected, isTrue);
    expect(rejected.rejectionReason, 'Selfie xira');
  });
}
