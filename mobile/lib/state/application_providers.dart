import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/job_application.dart';
import '../models/page_response.dart';
import 'auth_provider.dart';
import 'core_providers.dart';

/// The employer's shortlist for one job.
final jobApplicationsProvider = FutureProvider.autoDispose.family<List<JobApplication>, int>((ref, jobId) {
  return ref.watch(jobApplicationRepositoryProvider).forJob(jobId);
});

/// The worker's own responses, newest first.
final myApplicationsProvider = FutureProvider.autoDispose<PageResponse<JobApplication>>((ref) async {
  final auth = ref.watch(authNotifierProvider.select((s) => (status: s.status, userId: s.userId)));
  if (auth.status != AuthStatus.authenticated || auth.userId == null) {
    return PageResponse<JobApplication>(
      content: const [],
      page: 0,
      size: 50,
      totalElements: 0,
      totalPages: 0,
      last: true,
    );
  }
  return ref.watch(jobApplicationRepositoryProvider).mine(size: 50);
});
