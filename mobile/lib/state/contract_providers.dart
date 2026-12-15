import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/contract_status.dart';
import 'auth_provider.dart';
import 'core_providers.dart';

final contractStatusProvider = FutureProvider.autoDispose<ContractStatus>((ref) {
  ref.watch(authNotifierProvider.select((s) => (status: s.status, userId: s.userId)));
  return ref.watch(contractRepositoryProvider).getContractStatus();
});
