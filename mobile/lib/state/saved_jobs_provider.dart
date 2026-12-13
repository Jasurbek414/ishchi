import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _savedJobsKey = 'worker_saved_job_ids';

class SavedJobsNotifier extends Notifier<Set<int>> {
  @override
  Set<int> build() {
    _load();
    return const {};
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_savedJobsKey) ?? const [];
    final ids = raw.map(int.tryParse).whereType<int>().toSet();
    if (ids.isNotEmpty) {
      state = ids;
    }
  }

  Future<void> toggle(int jobId) async {
    final next = {...state};
    if (!next.add(jobId)) {
      next.remove(jobId);
    }
    state = next;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_savedJobsKey, next.map((e) => e.toString()).toList());
  }
}

final savedJobsProvider = NotifierProvider<SavedJobsNotifier, Set<int>>(SavedJobsNotifier.new);
