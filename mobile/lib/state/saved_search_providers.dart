import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/saved_search.dart';
import 'auth_provider.dart';
import 'core_providers.dart';

final savedSearchesProvider = FutureProvider.autoDispose<List<SavedSearch>>((ref) async {
  final auth = ref.watch(authNotifierProvider.select((s) => (status: s.status, userId: s.userId)));
  if (auth.status != AuthStatus.authenticated || auth.userId == null) {
    return const [];
  }
  return ref.watch(savedSearchRepositoryProvider).list();
});
