import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../l10n/l10n_x.dart';
import '../../models/job.dart';
import '../../state/job_providers.dart';
import '../../state/job_region_filter_provider.dart';
import '../../state/location_providers.dart';
import '../../state/profile_provider.dart';
import '../../state/saved_jobs_provider.dart';
import '../../widgets/app_bottom_nav.dart';
import '../../widgets/async_view.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/job_card.dart';
import '../../widgets/job_filter_sheet.dart';
import '../../widgets/region_district_selector.dart';
import '../../widgets/unlock_job_sheet.dart';

class WorkerJobsScreen extends ConsumerStatefulWidget {
  const WorkerJobsScreen({super.key});

  @override
  ConsumerState<WorkerJobsScreen> createState() => _WorkerJobsScreenState();
}

class _WorkerJobsScreenState extends ConsumerState<WorkerJobsScreen> {
  // regionId/districtId live in jobRegionFilterProvider (persisted); everything else here.
  JobFilter _filter = defaultJobFilter;
  int _tabIndex = 0; // 0=Barchasi, 1=Shoshilinch, 2=Javob berilgan, 3=Saqlangan
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openJob(Job job) async {
    if (await confirmJobUnlock(context, ref, job)) {
      if (mounted) context.push('/worker/jobs/${job.id}');
    }
  }

  void _openFilterSheet() async {
    final region = ref.read(jobRegionFilterProvider);
    final initial = (
      regionId: region.regionId,
      districtId: region.districtId,
      professionId: _filter.professionId,
      jobType: _filter.jobType,
      minPayment: _filter.minPayment,
      maxPayment: _filter.maxPayment,
      search: _filter.search,
      sort: _filter.sort,
      nearRegionId: _filter.nearRegionId,
      nearDistrictId: _filter.nearDistrictId,
      urgent: _filter.urgent,
    );
    final result = await showModalBottomSheet<JobFilter>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => JobFilterSheet(initial: initial),
    );
    if (result == null) return;
    await ref.read(jobRegionFilterProvider.notifier).set(result.regionId, result.districtId);
    setState(() {
      _filter = (
        regionId: null,
        districtId: null,
        professionId: result.professionId,
        jobType: result.jobType,
        minPayment: result.minPayment,
        maxPayment: result.maxPayment,
        search: result.search,
        sort: result.sort,
        nearRegionId: result.nearRegionId,
        nearDistrictId: result.nearDistrictId,
        urgent: result.urgent,
      );
    });
  }

  void _openSortSheet() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final options = [
      (key: 'newest', label: "Eng yangilari", icon: PhosphorIconsRegular.clock),
      (key: 'nearest', label: "Menga yaqinlari", icon: PhosphorIconsRegular.mapPin),
      (key: 'highest_pay', label: "Eng yuqori to'lov", icon: PhosphorIconsRegular.money),
    ];

    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Text(
                  'Saralash',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(height: 6),
              for (final opt in options)
                ListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  leading: Icon(
                    opt.icon,
                    color: _filter.sort == opt.key ? const Color(0xFF0B4DBB) : null,
                  ),
                  title: Text(
                    opt.label,
                    style: TextStyle(
                      fontWeight: _filter.sort == opt.key ? FontWeight.w700 : FontWeight.w500,
                      color: _filter.sort == opt.key ? const Color(0xFF0B4DBB) : (isDark ? Colors.white : null),
                    ),
                  ),
                  trailing: _filter.sort == opt.key
                      ? const Icon(Icons.check_circle, color: Color(0xFF0B4DBB))
                      : null,
                  onTap: () {
                    final profile = ref.read(profileProvider).valueOrNull;
                    setState(() {
                      _filter = (
                        regionId: _filter.regionId,
                        districtId: _filter.districtId,
                        professionId: _filter.professionId,
                        jobType: _filter.jobType,
                        minPayment: _filter.minPayment,
                        maxPayment: _filter.maxPayment,
                        search: _filter.search,
                        sort: opt.key,
                        nearRegionId: opt.key == 'nearest' ? profile?.regionId : _filter.nearRegionId,
                        nearDistrictId: opt.key == 'nearest' ? profile?.districtId : _filter.nearDistrictId,
                        urgent: _filter.urgent,
                      );
                    });
                    Navigator.pop(ctx);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _selectProfession(int? professionId) {
    setState(() {
      _filter = (
        regionId: _filter.regionId,
        districtId: _filter.districtId,
        professionId: professionId,
        jobType: _filter.jobType,
        minPayment: _filter.minPayment,
        maxPayment: _filter.maxPayment,
        search: _filter.search,
        sort: _filter.sort,
        nearRegionId: _filter.nearRegionId,
        nearDistrictId: _filter.nearDistrictId,
        urgent: _filter.urgent,
      );
    });
  }

  Future<void> _openRegionPicker() async {
    final current = ref.read(jobRegionFilterProvider);
    int? pickedRegion = current.regionId;
    int? pickedDistrict = current.districtId;

    final applied = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) => SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 20,
              bottom: MediaQuery.viewInsetsOf(sheetContext).bottom + 20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        context.l10n.fieldRegion,
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                      ),
                    ),
                    TextButton(
                      onPressed: () => setSheetState(() {
                        pickedRegion = null;
                        pickedDistrict = null;
                      }),
                      child: Text(context.l10n.clearAction),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  context.l10n.regionFilterPersistedHint,
                  style: TextStyle(fontSize: 12.5, color: Theme.of(sheetContext).colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 14),
                RegionDistrictSelector(
                  regionId: pickedRegion,
                  districtId: pickedDistrict,
                  onChanged: (r, d) => setSheetState(() {
                    pickedRegion = r;
                    pickedDistrict = d;
                  }),
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: () => Navigator.of(sheetContext).pop(true),
                  child: Text(context.l10n.applyAction),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (applied == true) {
      await ref.read(jobRegionFilterProvider.notifier).set(pickedRegion, pickedDistrict);
    }
  }

  String _regionLabel(BuildContext context, JobRegionFilter region, List<dynamic> regions, List<dynamic> districts) {
    if (region.regionId == null) return context.l10n.allRegionsOption;
    final regionName = regions.cast<dynamic>().firstWhere(
          (r) => r.id == region.regionId,
          orElse: () => null,
        )?.name as String?;
    if (regionName == null) return context.l10n.regionSelectedFallback;
    if (region.districtId == null) return regionName;
    final districtName = districts.cast<dynamic>().firstWhere(
          (d) => d.id == region.districtId,
          orElse: () => null,
        )?.name as String?;
    return districtName != null ? '$regionName, $districtName' : regionName;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final region = ref.watch(jobRegionFilterProvider);
    final savedIds = ref.watch(savedJobsProvider);
    final searchTerm = _searchController.text.trim();
    final filter = (
      regionId: region.regionId,
      districtId: region.districtId,
      professionId: _filter.professionId,
      jobType: _filter.jobType,
      minPayment: _filter.minPayment,
      maxPayment: _filter.maxPayment,
      search: searchTerm.isEmpty ? _filter.search : searchTerm,
      sort: _filter.sort,
      nearRegionId: _filter.nearRegionId,
      nearDistrictId: _filter.nearDistrictId,
      urgent: _filter.urgent,
    );
    final jobsAsync = ref.watch(jobsSearchProvider(filter));
    final myProfessions = ref.watch(profileProvider).valueOrNull?.professions ?? const [];
    final regionsAsync = ref.watch(regionsProvider);
    final districtsAsync = region.regionId != null ? ref.watch(districtsProvider(region.regionId!)) : null;

    final hasExtraFilters = _filter.professionId != null ||
        _filter.jobType != null ||
        _filter.minPayment != null ||
        _filter.maxPayment != null ||
        (_filter.urgent ?? false);

    final loadedItems = jobsAsync.valueOrNull?.content ?? const <Job>[];
    final allCount = jobsAsync.valueOrNull?.totalElements ?? loadedItems.length;
    final urgentCount = loadedItems.where((j) => j.urgent).length;
    final respondedCount = loadedItems.where((j) => j.hasResponded).length;
    final savedCount = loadedItems.where((j) => savedIds.contains(j.id)).length;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F131A) : const Color(0xFFF8FAFC),
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Title + Subtitle + Top-right Map Square Button
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Buyurtmalar',
                          style: TextStyle(
                            fontSize: 23,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                            color: isDark ? Colors.white : const Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          "Usta va xizmatlar bo'yicha buyurtmalar",
                          style: TextStyle(
                            fontSize: 12.5,
                            color: isDark ? Colors.white60 : const Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Material(
                    color: isDark ? const Color(0xFF1A1F29) : Colors.white,
                    borderRadius: BorderRadius.circular(13),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(13),
                      onTap: () => context.push('/worker/jobs-map'),
                      child: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(
                            color: isDark ? Colors.white12 : const Color(0xFFE2E8F0),
                          ),
                        ),
                        child: Icon(
                          PhosphorIconsRegular.mapTrifold,
                          size: 21,
                          color: isDark ? Colors.white : const Color(0xFF0F172A),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // 4 Filter Category Tabs with Counts
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: _OrdersFilterTab(
                      icon: Icons.format_list_bulleted_rounded,
                      label: 'Barchasi',
                      count: allCount,
                      selected: _tabIndex == 0,
                      onTap: () => setState(() => _tabIndex = 0),
                    ),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: _OrdersFilterTab(
                      icon: PhosphorIconsRegular.lightning,
                      label: 'Shoshilinch',
                      count: urgentCount,
                      selected: _tabIndex == 1,
                      onTap: () => setState(() => _tabIndex = 1),
                    ),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: _OrdersFilterTab(
                      icon: Icons.check_circle_outline_rounded,
                      label: 'Javob berilgan',
                      count: respondedCount,
                      selected: _tabIndex == 2,
                      onTap: () => setState(() => _tabIndex = 2),
                    ),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: _OrdersFilterTab(
                      icon: PhosphorIconsRegular.bookmarkSimple,
                      label: 'Saqlangan',
                      count: savedCount,
                      selected: _tabIndex == 3,
                      onTap: () => setState(() => _tabIndex = 3),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // Region Selector Pill
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Material(
                color: isDark ? const Color(0xFF1E3A8A).withValues(alpha: 0.25) : const Color(0xFFEBF2FE),
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  onTap: _openRegionPicker,
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isDark ? const Color(0xFF3B82F6).withValues(alpha: 0.3) : const Color(0xFFD6E4FC),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(PhosphorIconsFill.mapPin, color: Color(0xFF0B4DBB), size: 19),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            regionsAsync.when(
                              data: (regions) => _regionLabel(
                                context,
                                region,
                                regions,
                                districtsAsync?.valueOrNull ?? const [],
                              ),
                              loading: () => context.l10n.loadingEllipsis,
                              error: (_, __) => context.l10n.allRegionsOption,
                            ),
                            style: TextStyle(
                              color: isDark ? Colors.white : const Color(0xFF0F172A),
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: isDark ? Colors.white70 : const Color(0xFF475569),
                          size: 20,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),

            // Search + Filter + Sort Row
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 46,
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1A1F29) : Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isDark ? Colors.white12 : const Color(0xFFE2E8F0),
                        ),
                      ),
                      child: TextField(
                        controller: _searchController,
                        textInputAction: TextInputAction.search,
                        onSubmitted: (_) => setState(() {}),
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          hintText: 'Qidirish...',
                          hintStyle: TextStyle(
                            fontSize: 13.5,
                            color: isDark ? Colors.white54 : const Color(0xFF64748B),
                          ),
                          prefixIcon: Icon(
                            Icons.search_rounded,
                            size: 20,
                            color: isDark ? Colors.white54 : const Color(0xFF64748B),
                          ),
                          suffixIcon: searchTerm.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.close_rounded, size: 18),
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() {});
                                  },
                                )
                              : null,
                          filled: false,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Material(
                        color: isDark ? const Color(0xFF1A1F29) : Colors.white,
                        borderRadius: BorderRadius.circular(13),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(13),
                          onTap: _openFilterSheet,
                          child: Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(
                                color: isDark ? Colors.white12 : const Color(0xFFE2E8F0),
                              ),
                            ),
                            child: Icon(
                              Icons.tune_rounded,
                              size: 20,
                              color: isDark ? Colors.white : const Color(0xFF0F172A),
                            ),
                          ),
                        ),
                      ),
                      if (hasExtraFilters)
                        Positioned(
                          top: -2,
                          right: -2,
                          child: Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: const Color(0xFF0B4DBB),
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 1.5),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(width: 8),
                  Material(
                    color: isDark ? const Color(0xFF1A1F29) : Colors.white,
                    borderRadius: BorderRadius.circular(13),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(13),
                      onTap: _openSortSheet,
                      child: Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(
                            color: _filter.sort != 'newest'
                                ? const Color(0xFF0B4DBB)
                                : (isDark ? Colors.white12 : const Color(0xFFE2E8F0)),
                          ),
                        ),
                        child: Icon(
                          PhosphorIconsRegular.arrowsDownUp,
                          size: 20,
                          color: _filter.sort != 'newest'
                              ? const Color(0xFF0B4DBB)
                              : (isDark ? Colors.white : const Color(0xFF0F172A)),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            if (myProfessions.isNotEmpty) ...[
              const SizedBox(height: 10),
              SizedBox(
                height: 34,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    _ProfessionPill(
                      label: context.l10n.allFilterOption,
                      selected: _filter.professionId == null,
                      onTap: () => _selectProfession(null),
                    ),
                    for (final p in myProfessions)
                      _ProfessionPill(
                        label: p.name,
                        selected: _filter.professionId == p.id,
                        onTap: () => _selectProfession(_filter.professionId == p.id ? null : p.id),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 10),

            // Jobs List
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => ref.refresh(jobsSearchProvider(filter).future),
                child: AsyncView(
                  value: jobsAsync,
                  onRetry: () => ref.invalidate(jobsSearchProvider(filter)),
                  data: (page) {
                    final visible = switch (_tabIndex) {
                      1 => page.content.where((j) => j.urgent).toList(),
                      2 => page.content.where((j) => j.hasResponded).toList(),
                      3 => page.content.where((j) => savedIds.contains(j.id)).toList(),
                      _ => page.content,
                    };
                    if (visible.isEmpty) {
                      return ListView(
                        children: [
                          const SizedBox(height: 60),
                          EmptyState(
                            message: _tabIndex == 3
                                ? "Saqlangan buyurtmalar yo'q — yoqqan buyurtmani saqlash tugmasini bosing"
                                : context.l10n.noJobsFound,
                            icon: _tabIndex == 3 ? PhosphorIconsRegular.bookmarkSimple : Icons.search_off,
                          ),
                        ],
                      );
                    }
                    return ListView.separated(
                      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + bottomNavClearance(context)),
                      itemCount: visible.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, i) {
                        final job = visible[i];
                        return JobCard(
                          job: job,
                          onTap: () => _openJob(job),
                          isSaved: savedIds.contains(job.id),
                          onToggleSave: () => ref.read(savedJobsProvider.notifier).toggle(job.id),
                        );
                      },
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OrdersFilterTab extends StatelessWidget {
  const _OrdersFilterTab({
    required this.icon,
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: selected
          ? const Color(0xFF0B4DBB)
          : (isDark ? const Color(0xFF1A1F29) : Colors.white),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected
                  ? const Color(0xFF0B4DBB)
                  : (isDark ? Colors.white12 : const Color(0xFFE2E8F0)),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 18,
                color: selected ? Colors.white : (isDark ? Colors.white70 : const Color(0xFF334155)),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: selected ? Colors.white : (isDark ? Colors.white : const Color(0xFF334155)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 3),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(
                      color: selected
                          ? Colors.white.withValues(alpha: 0.22)
                          : (isDark ? Colors.white12 : const Color(0xFFEAF1FE)),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '$count',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        color: selected ? Colors.white : const Color(0xFF0B4DBB),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfessionPill extends StatelessWidget {
  const _ProfessionPill({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: selected
            ? const Color(0xFF0B4DBB)
            : (isDark ? const Color(0xFF1A1F29) : Colors.white),
        borderRadius: BorderRadius.circular(17),
        child: InkWell(
          borderRadius: BorderRadius.circular(17),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(17),
              border: Border.all(
                color: selected
                    ? const Color(0xFF0B4DBB)
                    : (isDark ? Colors.white12 : const Color(0xFFE2E8F0)),
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: selected ? Colors.white : (isDark ? Colors.white : const Color(0xFF334155)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
