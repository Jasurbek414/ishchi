import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auth_provider.dart';
import 'core_providers.dart';

class SavedJobsNotifier extends Notifier<Set<int>> {
  String _storageKey(int? userId) =>
      userId == null ? 'worker_saved_job_ids' : 'worker_saved_job_ids_u$userId';

  @override
  Set<int> build() {
    final userId = ref.watch(authNotifierProvider.select((s) => s.userId));
    try {
      final prefs = ref.read(sharedPreferencesProvider);
      final raw = prefs.getStringList(_storageKey(userId)) ??
          (userId != null ? prefs.getStringList('worker_saved_job_ids') : null) ??
          const [];
      return raw.map(int.tryParse).whereType<int>().toSet();
    } catch (_) {
      return const {};
    }
  }

  Future<void> toggle(int jobId) async {
    final next = {...state};
    if (!next.add(jobId)) {
      next.remove(jobId);
    }
    state = next;
    try {
      final userId = ref.read(authNotifierProvider).userId;
      final prefs = ref.read(sharedPreferencesProvider);
      await prefs.setStringList(_storageKey(userId), next.map((e) => e.toString()).toList());
    } catch (_) {}
  }
}

final savedJobsProvider = NotifierProvider<SavedJobsNotifier, Set<int>>(SavedJobsNotifier.new);
