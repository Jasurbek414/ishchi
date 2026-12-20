import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../core/app_assets.dart';
import '../../l10n/l10n_x.dart';
import '../../models/enums.dart';
import '../../models/profession.dart';
import '../../state/profession_providers.dart';
import '../../state/profile_provider.dart';
import '../../state/promo_banner_providers.dart';
import '../../state/worker_providers.dart';
import '../../widgets/app_bottom_nav.dart';
import '../../widgets/async_view.dart';
import '../../widgets/brand_header.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/kyc_reminder.dart';
import '../../widgets/worker_card.dart';
import '../../widgets/worker_filter_sheet.dart';

class _PopularServiceItem {
  const _PopularServiceItem({
    required this.label,
    required this.icon,
    required this.keyword,
  });

  final String label;
  final IconData icon;
  final String keyword;
}

class WorkerSearchScreen extends ConsumerStatefulWidget {
  const WorkerSearchScreen({super.key});

  @override
  ConsumerState<WorkerSearchScreen> createState() => _WorkerSearchScreenState();
}

class _WorkerSearchScreenState extends ConsumerState<WorkerSearchScreen> {
  WorkerFilter _filter = defaultWorkerFilter;
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  String? _selectedServiceLabel;

  static const List<_PopularServiceItem> _popularServices = [
    _PopularServiceItem(label: 'Santexnik', icon: PhosphorIconsRegular.drop, keyword: 'santexnik'),
    _PopularServiceItem(label: 'Elektrik', icon: PhosphorIconsRegular.lightning, keyword: 'elektrik'),
    _PopularServiceItem(label: 'Qulf ustasi', icon: PhosphorIconsRegular.key, keyword: 'qulf'),
    _PopularServiceItem(label: 'Gaz va isitish', icon: PhosphorIconsRegular.fire, keyword: 'gaz'),
    _PopularServiceItem(label: 'Konditsioner', icon: PhosphorIconsRegular.snowflake, keyword: 'konditsioner'),
    _PopularServiceItem(label: "Ta'mirlash", icon: PhosphorIconsRegular.paintRoller, keyword: "bo'yoq"),
    _PopularServiceItem(label: "Ko'chirish", icon: PhosphorIconsRegular.truck, keyword: 'yuk'),
    _PopularServiceItem(label: 'Boshqa', icon: PhosphorIconsRegular.squaresFour, keyword: ''),
  ];

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _openFilterSheet() async {
    final result = await showModalBottomSheet<WorkerFilter>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => WorkerFilterSheet(initial: _filter),
    );
    if (result != null) {
      setState(() {
        _filter = result;
        _selectedServiceLabel = null;
      });
    }
  }

  void _toggleWorkPref(WorkPreference pref) {
    setState(() {
      _filter = (
        regionId: _filter.regionId,
        districtId: _filter.districtId,
        professionId: _filter.professionId,
        minExperience: _filter.minExperience,
        search: _filter.search,
        workPreference: _filter.workPreference == pref ? null : pref,
        availableToday: _filter.availableToday,
        emergency: _filter.emergency,
      );
    });
  }

  void _selectPopularService(_PopularServiceItem item) {
    if (item.keyword.isEmpty) {
      _openServicesCatalogSheet();
      return;
    }

    if (_selectedServiceLabel == item.label) {
      setState(() {
        _selectedServiceLabel = null;
        _searchController.clear();
        _filter = (
          regionId: _filter.regionId,
          districtId: _filter.districtId,
          professionId: null,
          minExperience: _filter.minExperience,
          search: null,
          workPreference: _filter.workPreference,
          availableToday: _filter.availableToday,
          emergency: _filter.emergency,
        );
      });
      return;
    }

    final professions = ref.read(professionsProvider).valueOrNull ?? const <Profession>[];
    final matched = professions
        .where((p) => p.name.toLowerCase().contains(item.keyword.toLowerCase()))
        .firstOrNull;

    setState(() {
      _selectedServiceLabel = item.label;
      if (matched != null) {
        _searchController.clear();
        _filter = (
          regionId: _filter.regionId,
          districtId: _filter.districtId,
          professionId: matched.id,
          minExperience: _filter.minExperience,
          search: null,
          workPreference: _filter.workPreference,
          availableToday: _filter.availableToday,
          emergency: _filter.emergency,
        );
      } else {
        _searchController.text = item.label;
        _filter = (
          regionId: _filter.regionId,
          districtId: _filter.districtId,
          professionId: null,
          minExperience: _filter.minExperience,
          search: item.keyword,
          workPreference: _filter.workPreference,
          availableToday: _filter.availableToday,
          emergency: _filter.emergency,
        );
      }
    });
  }

  void _openServicesCatalogSheet() {
    final professionsAsync = ref.read(professionsProvider);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return Container(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.78),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1A1F29) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 12),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 16, 10),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Xizmatlar katalogi',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                      ),
                    ),
                    if (_filter.professionId != null)
                      TextButton(
                        onPressed: () {
                          setState(() {
                            _selectedServiceLabel = null;
                            _filter = (
                              regionId: _filter.regionId,
                              districtId: _filter.districtId,
                              professionId: null,
                              minExperience: _filter.minExperience,
                              search: _filter.search,
                              workPreference: _filter.workPreference,
                              availableToday: _filter.availableToday,
                              emergency: _filter.emergency,
                            );
                          });
                          Navigator.pop(ctx);
                        },
                        child: const Text('Barchasi'),
                      ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: AsyncView(
                  value: professionsAsync,
                  onRetry: () => ref.invalidate(professionsProvider),
                  data: (list) => SafeArea(
                    top: false,
                    child: ListView.separated(
                      padding: const EdgeInsets.all(16),
                    itemCount: list.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final p = list[i];
                      final selected = _filter.professionId == p.id;
                      return ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(
                            color: selected
                                ? const Color(0xFF0B4DBB)
                                : (isDark ? Colors.white10 : const Color(0xFFE5EAF2)),
                          ),
                        ),
                        tileColor: selected
                            ? const Color(0xFFEAF1FE)
                            : (isDark ? const Color(0xFF222834) : const Color(0xFFF8FAFC)),
                        leading: CircleAvatar(
                          backgroundColor: const Color(0xFF0B4DBB).withValues(alpha: 0.12),
                          child: Icon(PhosphorIconsRegular.wrench, color: const Color(0xFF0B4DBB), size: 19),
                        ),
                        title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text(p.category, style: const TextStyle(fontSize: 12)),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () {
                          setState(() {
                            _selectedServiceLabel = p.name;
                            _searchController.clear();
                            _filter = (
                              regionId: _filter.regionId,
                              districtId: _filter.districtId,
                              professionId: p.id,
                              minExperience: _filter.minExperience,
                              search: null,
                              workPreference: _filter.workPreference,
                              availableToday: _filter.availableToday,
                              emergency: _filter.emergency,
                            );
                          });
                          Navigator.pop(ctx);
                        },
                      );
                    },
                  ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _clearFilters() {
    setState(() {
      _searchController.clear();
      _selectedServiceLabel = null;
      _filter = defaultWorkerFilter;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final searchTerm = _searchController.text.trim();
    final effectiveFilter = (
      regionId: _filter.regionId,
      districtId: _filter.districtId,
      professionId: _filter.professionId,
      minExperience: _filter.minExperience,
      search: searchTerm.isEmpty ? _filter.search : searchTerm,
      workPreference: _filter.workPreference,
      availableToday: _filter.availableToday,
      emergency: _filter.emergency,
    );
    final workersAsync = ref.watch(workersSearchProvider(effectiveFilter));
    final profileAsync = ref.watch(profileProvider);
    final bannersAsync = ref.watch(
      promoBannersProvider((audience: 'EMPLOYER', regionId: profileAsync.valueOrNull?.regionId)),
    );
    final apiBanners = bannersAsync.valueOrNull ?? const [];

    final hasActiveFilter = _selectedServiceLabel != null ||
        _filter.workPreference != null ||
        _filter.regionId != null ||
        _filter.professionId != null ||
        searchTerm.isNotEmpty;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F131A) : const Color(0xFFF8FAFC),
      body: Column(
        children: [
          const BrandHeader(),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => ref.refresh(workersSearchProvider(effectiveFilter).future),
              child: CustomScrollView(
                controller: _scrollController,
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _HeroBannerCarousel(
                            apiBannerTitles: apiBanners
                                .map((b) => (title: b.title, subtitle: b.subtitle ?? ''))
                                .toList(),
                          ),
                          const SizedBox(height: 14),
                          // Search Bar + Blue Filter Button
                          Row(
                            children: [
                              Expanded(
                                child: Container(
                                  height: 48,
                                  decoration: BoxDecoration(
                                    color: isDark ? const Color(0xFF1A1F29) : const Color(0xFFF1F4F9),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: isDark ? Colors.white10 : const Color(0xFFE4E9F1),
                                    ),
                                  ),
                                  child: TextField(
                                    controller: _searchController,
                                    textInputAction: TextInputAction.search,
                                    onChanged: (_) => setState(() {}),
                                    onSubmitted: (_) => setState(() {}),
                                    decoration: InputDecoration(
                                      hintText: 'Mutaxassis, xizmat yoki ish qidiring...',
                                      hintStyle: TextStyle(
                                        fontSize: 13.5,
                                        color: isDark ? Colors.white54 : const Color(0xFF64748B),
                                      ),
                                      prefixIcon: Icon(
                                        PhosphorIconsRegular.magnifyingGlass,
                                        size: 20,
                                        color: isDark ? Colors.white60 : const Color(0xFF334155),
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
                                      border: InputBorder.none,
                                      enabledBorder: InputBorder.none,
                                      focusedBorder: InputBorder.none,
                                      filled: false,
                                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Material(
                                color: const Color(0xFF0B4DBB),
                                borderRadius: BorderRadius.circular(14),
                                child: InkWell(
                                  onTap: _openFilterSheet,
                                  borderRadius: BorderRadius.circular(14),
                                  child: const SizedBox(
                                    width: 48,
                                    height: 48,
                                    child: Center(
                                      child: Icon(
                                        PhosphorIconsRegular.slidersHorizontal,
                                        color: Colors.white,
                                        size: 22,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          const KycHomeCard(),
                          // 4 Quick Category Tiles
                          Row(
                            children: [
                              Expanded(
                                child: _QuickCategoryTile(
                                  label: 'Favqulodda\nxizmat',
                                  icon: PhosphorIconsRegular.lightning,
                                  isEmergency: true,
                                  selected: false,
                                  onTap: () => context.push('/employer/emergency-specialists'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _QuickCategoryTile(
                                  label: 'Kundalik\nishchi',
                                  icon: PhosphorIconsRegular.calendar,
                                  selected: _filter.workPreference == WorkPreference.daily,
                                  onTap: () => _toggleWorkPref(WorkPreference.daily),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _QuickCategoryTile(
                                  label: 'Doimiy\nish',
                                  icon: PhosphorIconsRegular.briefcase,
                                  selected: _filter.workPreference == WorkPreference.permanent,
                                  onTap: () => _toggleWorkPref(WorkPreference.permanent),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _QuickCategoryTile(
                                  label: 'Xizmatlar\nkatalogi',
                                  icon: PhosphorIconsRegular.wrench,
                                  selected: false,
                                  onTap: _openServicesCatalogSheet,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),
                          // Ommabop xizmatlar Header
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Ommabop xizmatlar',
                                  style: TextStyle(
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.w800,
                                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                                  ),
                                ),
                              ),
                              GestureDetector(
                                onTap: _openServicesCatalogSheet,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'Barchasi',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: isDark ? Colors.white60 : const Color(0xFF64748B),
                                      ),
                                    ),
                                    Icon(
                                      Icons.chevron_right_rounded,
                                      size: 18,
                                      color: isDark ? Colors.white60 : const Color(0xFF64748B),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          // 2x4 Grid of Popular Services
                          GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            padding: EdgeInsets.zero,
                            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 4,
                              mainAxisSpacing: 8,
                              crossAxisSpacing: 8,
                              childAspectRatio: 0.96,
                            ),
                            itemCount: _popularServices.length,
                            itemBuilder: (_, idx) {
                              final item = _popularServices[idx];
                              final active = _selectedServiceLabel == item.label;
                              return _PopularServiceTile(
                                item: item,
                                selected: active,
                                onTap: () => _selectPopularService(item),
                              );
                            },
                          ),
                          const SizedBox(height: 18),
                          // Tavsiya etilgan mutaxassislar Header
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Tavsiya etilgan mutaxassislar',
                                  style: TextStyle(
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.w800,
                                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                                  ),
                                ),
                              ),
                              if (hasActiveFilter)
                                TextButton.icon(
                                  onPressed: _clearFilters,
                                  icon: const Icon(Icons.close_rounded, size: 15),
                                  label: const Text('Tozalash', style: TextStyle(fontSize: 12.5)),
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(horizontal: 8),
                                    minimumSize: const Size(0, 30),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                        ],
                      ),
                    ),
                  ),
                  // Specialists List
                  workersAsync.when(
                    loading: () => const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 40),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                    ),
                    error: (e, _) => SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          children: [
                            Text('Xatolik: $e', textAlign: TextAlign.center),
                            const SizedBox(height: 10),
                            ElevatedButton(
                              onPressed: () => ref.invalidate(workersSearchProvider(effectiveFilter)),
                              child: const Text('Qayta urinish'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    data: (page) {
                      final currentUserId = profileAsync.valueOrNull?.userId;
                      final workers = currentUserId != null
                          ? page.content.where((w) => w.userId != currentUserId).toList()
                          : page.content;
                      if (workers.isEmpty) {
                        return SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 20, 16, 100),
                            child: EmptyState(
                              message: context.l10n.noWorkersFound,
                              icon: Icons.person_search_outlined,
                            ),
                          ),
                        );
                      }
                      return SliverPadding(
                        padding: EdgeInsets.fromLTRB(16, 0, 16, 92 + bottomNavClearance(context)),
                        sliver: SliverList.separated(
                          itemCount: workers.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 10),
                          itemBuilder: (_, i) {
                            final worker = workers[i];
                            return WorkerCard(
                              worker: worker,
                              onTap: () => context.push('/employer/workers/${worker.id}'),
                            );
                          },
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroBannerCarousel extends StatefulWidget {
  const _HeroBannerCarousel({required this.apiBannerTitles});

  final List<({String title, String subtitle})> apiBannerTitles;

  @override
  State<_HeroBannerCarousel> createState() => _HeroBannerCarouselState();
}

class _HeroBannerCarouselState extends State<_HeroBannerCarousel> {
  final _controller = PageController();
  int _page = 0;
  Timer? _timer;

  List<({String title, String subtitle, String avatar})> get _slides {
    final defaults = [
      (
        title: 'Ishonchli mutaxassis\ntopish endi oson',
        subtitle: 'Uy, ofis va qurilish ishlari uchun\nmalakali ustalar',
        avatar: 'assets/avatars/avatar_mechanic.png',
      ),
      (
        title: '24/7 Favqulodda\nyordam xizmati',
        subtitle: 'Santexnik, elektrik va qulf ustalari\nbir necha daqiqada',
        avatar: 'assets/avatars/avatar_electrician.png',
      ),
      (
        title: 'Vositachisiz\nbevosita aloqa',
        subtitle: 'Narxni usta bilan kelishing va\ntezda buyurtma bering',
        avatar: 'assets/avatars/avatar_worker_1.png',
      ),
    ];
    if (widget.apiBannerTitles.isNotEmpty) {
      return [
        defaults.first,
        for (var i = 0; i < widget.apiBannerTitles.length; i++)
          (
            title: widget.apiBannerTitles[i].title,
            subtitle: widget.apiBannerTitles[i].subtitle.isNotEmpty
                ? widget.apiBannerTitles[i].subtitle
                : 'Ishchi platformasida tekshirilgan mutaxassislar',
            avatar: defaults[(i + 1) % defaults.length].avatar,
          ),
      ];
    }
    return defaults;
  }

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted || !_controller.hasClients) return;
      final total = _slides.length;
      if (total <= 1) return;
      final next = (_page + 1) % total;
      _controller.animateToPage(
        next,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final slides = _slides;
    return Column(
      children: [
        SizedBox(
          height: 138,
          child: PageView.builder(
            controller: _controller,
            itemCount: slides.length,
            onPageChanged: (i) => setState(() => _page = i),
            itemBuilder: (_, i) {
              final s = slides[i];
              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 1),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0A47B5), Color(0xFF1565D8), Color(0xFF2580EE)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF0B4DBB).withValues(alpha: 0.24),
                      blurRadius: 16,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  children: [
                    Positioned(
                      right: -12,
                      bottom: -14,
                      child: Container(
                        width: 136,
                        height: 136,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.10),
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                    Positioned(
                      right: 16,
                      top: 22,
                      bottom: 22,
                      child: Center(
                        child: Container(
                          width: 90,
                          height: 90,
                          padding: const EdgeInsets.all(11),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.96),
                            borderRadius: BorderRadius.circular(24),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.14),
                                blurRadius: 16,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Image.asset(
                            AppAssets.logo,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 16, 122, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            s.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17.5,
                              fontWeight: FontWeight.w800,
                              height: 1.15,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            s.subtitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.9),
                              fontSize: 12,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(slides.length, (i) {
            final active = i == _page;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: active ? 18 : 6,
              height: 6,
              decoration: BoxDecoration(
                color: active ? const Color(0xFF0B4DBB) : const Color(0xFFCBD5E1),
                borderRadius: BorderRadius.circular(3),
              ),
            );
          }),
        ),
      ],
    );
  }
}

class _QuickCategoryTile extends StatelessWidget {
  const _QuickCategoryTile({
    required this.label,
    required this.icon,
    required this.onTap,
    this.isEmergency = false,
    this.selected = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool isEmergency;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final Color bg;
    final Color border;
    final Color fg;

    if (isEmergency) {
      bg = isDark ? const Color(0xFF3F1618) : const Color(0xFFFDECEC);
      border = isDark ? const Color(0xFF7F1D1D) : const Color(0xFFF7CACA);
      fg = const Color(0xFFD92D20);
    } else if (selected) {
      bg = isDark ? const Color(0xFF1E3A5F) : const Color(0xFFE5EEFF);
      border = const Color(0xFF0B4DBB);
      fg = isDark ? const Color(0xFF60A5FA) : const Color(0xFF0B4DBB);
    } else {
      bg = isDark ? const Color(0xFF1A1F29) : const Color(0xFFF1F5F9);
      border = isDark ? Colors.white10 : const Color(0xFFE4E9F1);
      fg = isDark ? const Color(0xFF60A5FA) : const Color(0xFF0B4DBB);
    }

    final textColor = isEmergency
        ? const Color(0xFFD92D20)
        : (selected
            ? (isDark ? Colors.white : const Color(0xFF0B4DBB))
            : (isDark ? Colors.white : const Color(0xFF1E293B)));

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: border, width: selected ? 1.5 : 1),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: fg, size: 22),
              const SizedBox(height: 6),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: TextStyle(
                  fontSize: 11,
                  height: 1.18,
                  fontWeight: FontWeight.w700,
                  color: textColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PopularServiceTile extends StatelessWidget {
  const _PopularServiceTile({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final _PopularServiceItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = selected
        ? (isDark ? const Color(0xFF1E3A5F) : const Color(0xFFEAF1FE))
        : (isDark ? const Color(0xFF1A1F29) : const Color(0xFFF3F6FA));
    final border = selected
        ? const Color(0xFF0B4DBB)
        : (isDark ? Colors.white10 : const Color(0xFFE5EAF2));
    const iconColor = Color(0xFF0B4DBB);

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: border, width: selected ? 1.5 : 1),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                item.icon,
                color: isDark ? const Color(0xFF60A5FA) : iconColor,
                size: 24,
              ),
              const SizedBox(height: 7),
              Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: isDark ? Colors.white : const Color(0xFF1E293B),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
