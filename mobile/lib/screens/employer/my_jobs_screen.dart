import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../l10n/l10n_x.dart';
import '../../models/enums.dart';
import '../../models/job.dart';
import '../../state/job_providers.dart';
import '../../widgets/app_bottom_nav.dart';
import '../../widgets/async_view.dart';
import '../../widgets/notification_bell_button.dart';

class MyJobsScreen extends ConsumerStatefulWidget {
  const MyJobsScreen({super.key});

  @override
  ConsumerState<MyJobsScreen> createState() => _MyJobsScreenState();
}

class _MyJobsScreenState extends ConsumerState<MyJobsScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  static const _statuses = <JobStatus?>[
    null,
    JobStatus.active,
    JobStatus.inProgress,
    JobStatus.completed,
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _statuses.length, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeCount = ref.watch(myJobsProvider(JobStatus.active)).valueOrNull?.totalElements ?? 0;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F131A) : const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: isDark ? const Color(0xFF0F131A) : Colors.white,
        surfaceTintColor: Colors.transparent,
        title: Text(
          'Buyurtmalarim',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: isDark ? Colors.white : const Color(0xFF0F172A),
          ),
        ),
        actions: const [NotificationBellButton()],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          indicatorColor: const Color(0xFF0B4DBB),
          indicatorWeight: 2.5,
          labelColor: isDark ? Colors.white : const Color(0xFF0F172A),
          unselectedLabelColor: isDark ? Colors.white60 : const Color(0xFF64748B),
          labelStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
          unselectedLabelStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500),
          dividerColor: isDark ? Colors.white10 : const Color(0xFFE5EAF2),
          tabs: [
            const Tab(text: 'Hammasi'),
            Tab(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Faol'),
                  if (activeCount > 0) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0B4DBB),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '$activeCount',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const Tab(text: 'Jarayonda'),
            const Tab(text: 'Yakunlangan'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: _statuses.map((status) => _JobsTab(status: status)).toList(),
      ),
    );
  }
}

class _JobsTab extends ConsumerWidget {
  const _JobsTab({required this.status});

  final JobStatus? status;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final jobsAsync = ref.watch(myJobsProvider(status));

    return RefreshIndicator(
      onRefresh: () => ref.refresh(myJobsProvider(status).future),
      child: AsyncView(
        value: jobsAsync,
        onRetry: () => ref.invalidate(myJobsProvider(status)),
        data: (page) {
          final items = page.content;
          return ListView(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 92 + bottomNavClearance(context)),
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              if (items.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    context.l10n.noJobsInThisTab,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Color(0xFF64748B), fontSize: 14),
                  ),
                )
              else
                ...items.map(
                  (job) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _OrderCard(
                      job: job,
                      onTap: () => context.push('/employer/jobs/${job.id}/manage'),
                    ),
                  ),
                ),
              const SizedBox(height: 20),
              _CreateOrderCtaBlock(
                onTap: () => context.push('/employer/jobs/new'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.job, required this.onTap});

  final Job job;
  final VoidCallback onTap;

  IconData _iconForProfession(String professionName) {
    final lower = professionName.toLowerCase();
    if (lower.contains('santexnik')) return PhosphorIconsRegular.drop;
    if (lower.contains('elektr')) return PhosphorIconsRegular.lightning;
    if (lower.contains('konditsioner')) return PhosphorIconsRegular.snowflake;
    if (lower.contains('qulf')) return PhosphorIconsRegular.key;
    if (lower.contains('gaz')) return PhosphorIconsRegular.fire;
    if (lower.contains('yuk') || lower.contains('evakuator')) return PhosphorIconsRegular.truck;
    if (lower.contains('bo\'yoq') || lower.contains('ta\'mir')) return PhosphorIconsRegular.paintRoller;
    return PhosphorIconsRegular.wrench;
  }

  ({String label, Color bg, Color fg}) _statusBadge(BuildContext context, JobStatus s) {
    return switch (s) {
      JobStatus.active => (
          label: 'Faol',
          bg: const Color(0xFFE8F1FF),
          fg: const Color(0xFF1D4ED8),
        ),
      JobStatus.inProgress => (
          label: 'Jarayonda',
          bg: const Color(0xFFFEF3C7),
          fg: const Color(0xFFB45309),
        ),
      JobStatus.completed => (
          label: 'Yakunlangan',
          bg: const Color(0xFFDCFCE7),
          fg: const Color(0xFF15803D),
        ),
      JobStatus.cancelled => (
          label: 'Bekor qilindi',
          bg: const Color(0xFFFEE2E2),
          fg: const Color(0xFFDC2626),
        ),
      JobStatus.expired => (
          label: 'Muddati o‘tgan',
          bg: const Color(0xFFF1F5F9),
          fg: const Color(0xFF64748B),
        ),
    };
  }

  String _formatDate(DateTime dt) {
    const months = [
      'yan', 'fev', 'mar', 'apr', 'may', 'iyn',
      'iyl', 'avg', 'sen', 'okt', 'noy', 'dek',
    ];
    final local = dt.toLocal();
    final m = months[local.month - 1];
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '${local.day} $m, $hh:$mm';
  }

  String _formatSum(num amount) {
    final f = NumberFormat('#,###', 'en_US').format(amount.round()).replaceAll(',', ' ');
    return "$f so'm";
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final badge = _statusBadge(context, job.status);
    final cardBg = isDark ? const Color(0xFF1A1F29) : Colors.white;
    final borderColor = isDark ? Colors.white10 : const Color(0xFFE5EAF2);
    final titleColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final mutedColor = isDark ? Colors.white60 : const Color(0xFF64748B);

    return Material(
      color: cardBg,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor, width: 1),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF1E3A5F).withValues(alpha: 0.5)
                      : const Color(0xFFEDF3FF),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Center(
                  child: Icon(
                    _iconForProfession(job.professionName),
                    color: isDark ? const Color(0xFF60A5FA) : const Color(0xFF0B4DBB),
                    size: 24,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            job.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: titleColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                          decoration: BoxDecoration(
                            color: badge.bg,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            badge.label,
                            style: TextStyle(
                              color: badge.fg,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      job.description,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12.5, color: mutedColor),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(PhosphorIconsRegular.calendar, size: 14, color: mutedColor),
                        const SizedBox(width: 4),
                        Text(
                          _formatDate(job.createdAt),
                          style: TextStyle(fontSize: 12, color: mutedColor, fontWeight: FontWeight.w500),
                        ),
                        const Spacer(),
                        Text(
                          _formatSum(job.payment),
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: titleColor,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(Icons.chevron_right_rounded, color: mutedColor, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

class _CreateOrderCtaBlock extends StatelessWidget {
  const _CreateOrderCtaBlock({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        children: [
          Container(
            width: 78,
            height: 78,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1A1F29) : const Color(0xFFEDF3FF),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Icon(
                PhosphorIconsDuotone.clipboardText,
                size: 42,
                color: isDark ? const Color(0xFF60A5FA) : const Color(0xFF5B8DEF),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Yangi buyurtma yarating',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: isDark ? Colors.white : const Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Kerakli xizmat turini tanlang va\nmutaxassis toping',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13.5,
              height: 1.35,
              color: isDark ? Colors.white60 : const Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton.icon(
              onPressed: onTap,
              icon: const Icon(Icons.add_rounded, color: Colors.white, size: 22),
              label: const Text(
                'Yangi buyurtma',
                style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: Colors.white),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0B4DBB),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                elevation: 0,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
