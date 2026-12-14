import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/kyc_status.dart';
import 'core_providers.dart';

final kycStatusProvider = FutureProvider.autoDispose<KycStatusModel>((ref) {
  return ref.watch(kycRepositoryProvider).fetchMyStatus();
});
