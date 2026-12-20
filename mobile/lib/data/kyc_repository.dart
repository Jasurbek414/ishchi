import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../core/api_client.dart';
import '../models/kyc_status.dart';

class KycRepository {
  KycRepository(this._client);

  final ApiClient _client;

  Future<KycStatusModel> fetchMyStatus() async {
    final data = await _client.get('/kyc');
    return KycStatusModel.fromJson(data);
  }

  Future<KycStatusModel> submit({
    required String documentType,
    String? documentNumber,
    String? fullName,
    required String passportFrontPath,
    String? passportBackPath,
    required String selfiePath,
  }) async {
    final data = await _client.postMultipart('/kyc/submit', () async {
      final map = <String, dynamic>{
        'documentType': documentType,
        if (documentNumber != null && documentNumber.trim().isNotEmpty) 'documentNumber': documentNumber.trim(),
        if (fullName != null && fullName.trim().isNotEmpty) 'fullName': fullName.trim(),
        'passportFront': await ApiClient.imagePartFromFile(passportFrontPath),
        if (passportBackPath != null && passportBackPath.isNotEmpty)
          'passportBack': await ApiClient.imagePartFromFile(passportBackPath),
        'selfie': await ApiClient.imagePartFromFile(selfiePath),
      };
      return FormData.fromMap(map);
    });
    return KycStatusModel.fromJson(data);
  }

  Future<Uint8List> fetchDocumentBytes(String slot) async {
    final list = await _client.getBytes('/kyc/documents/$slot');
    return Uint8List.fromList(list);
  }
}
