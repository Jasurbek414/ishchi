import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../core/api_exception.dart';
import '../../core/app_assets.dart';
import '../../core/formatters.dart';
import '../../l10n/l10n_x.dart';
import '../../models/enums.dart';
import '../../models/job.dart';
import '../../state/app_settings_provider.dart';
import '../../state/application_providers.dart';
import '../../state/job_providers.dart';
import '../../state/profile_provider.dart';
import '../../state/promo_banner_providers.dart';
import '../../state/saved_jobs_provider.dart';
import '../../state/wallet_provider.dart';
import '../../widgets/app_bottom_nav.dart';
import '../../widgets/async_view.dart';
import '../../widgets/brand_header.dart';
import '../../widgets/job_card.dart';
import '../../widgets/role_switch_sheet.dart';
import '../../widgets/unlock_job_sheet.dart';
import '../../widgets/user_avatar.dart';

class WorkerHomeScreen extends ConsumerStatefulWidget {
  const WorkerHomeScreen({super.key, this.onSeeAllJobs});

  final VoidCallback? onSeeAllJobs;

  @override
  ConsumerState<WorkerHomeScreen> createState() => _WorkerHomeScreenState();
}

class _WorkerHomeScreenState extends ConsumerState<WorkerHomeScreen> {
  int? _quickProfessionId;
  bool _togglingAvailability = false;

  static const _previewCount = 5;

  String _greeting(BuildContext context) {
    final hour = DateTime.now().hour;
    if (hour < 6) return context.l10n.greetingNight;
    if (hour < 12) return context.l10n.greetingMorning;
    if (hour < 18) return context.l10n.greetingDay;
    return context.l10n.greetingEvening;
  }

  Future<void> _openJob(Job job) async {
    if (await confirmJobUnlock(context, ref, job)) {
      if (mounted) context.push('/worker/jobs/${job.id}');
    }
  }

  Future<void> _toggleAvailability(bool current) async {
    setState(() => _togglingAvailability = true);
    try {
      await ref.read(profileProvider.notifier).updateProfile(available: !current);
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _togglingAvailability = false);
    }
  }

  void _openRoleSwitch() {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => const RoleSwitchSheet(currentRole: UserRole.worker),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final profileAsync = ref.watch(profileProvider);
    final savedIds = ref.watch(savedJobsProvider);
    final settings = ref.watch(appSettingsProvider).valueOrNull;
    final walletAsync = ref.watch(walletProvider);
    final appsAsync = ref.watch(myApplicationsProvider);

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F131A) : const Color(0xFFF8FAFC),
      body: Column(
        children: [
          BrandHeader(
            trailingActions: [
              IconButton(
                icon: Icon(
                  PhosphorIcons.arrowsClockwise(PhosphorIconsStyle.bold),
                  size: 22,
                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                ),
                tooltip: "Ish beruvchi roliga o'tish",
                onPressed: _openRoleSwitch,
              ),
              IconButton(
                icon: Icon(
                  PhosphorIconsRegular.mapTrifold,
                  size: 22,
                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                ),
                tooltip: context.l10n.viewEmployersOnMapTooltip,
                onPressed: () => context.push('/worker/jobs-map'),
              ),
            ],
          ),
          Expanded(
            child: AsyncView(
              value: profileAsync,
              data: (profile) {
                final JobFilter filter = (
                  regionId: null,
                  districtId: null,
                  professionId: _quickProfessionId,
                  jobType: null,
                  minPayment: null,
                  maxPayment: null,
                  search: null,
                  sort: 'nearest',
                  nearRegionId: profile.regionId,
                  nearDistrictId: profile.districtId,
                  urgent: null,
                );
                final jobsAsync = ref.watch(jobsSearchProvider(filter));
                final bannersAsync =
                    ref.watch(promoBannersProvider((audience: 'WORKER', regionId: profile.regionId)));
                final apiBanners = bannersAsync.valueOrNull ?? const [];
                final available = profile.available ?? true;
                final ratingText = profile.ratingCount > 0 && profile.ratingAverage != null
                    ? '${profile.ratingAverage!.toStringAsFixed(1)} (${profile.ratingCount})'
                    : '0.0';
                final walletEnabled = settings?.walletEnabled ?? false;
                final balanceValue = walletAsync.valueOrNull?.balance ?? 0;
                final appsCount = appsAsync.valueOrNull?.totalElements ?? 0;

                return RefreshIndicator(
                  onRefresh: () async {
                    ref.invalidate(jobsSearchProvider(filter));
                    ref.invalidate(walletProvider);
                    ref.invalidate(myApplicationsProvider);
                    await ref.read(jobsSearchProvider(filter).future);
                  },
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(16, 4, 16, 20 + bottomNavClearance(context)),
                    children: [
                      // Greeting + Location + Profile Avatar
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${_greeting(context)}, ${profile.firstName}! 👋',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.3,
                                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                                  ),
                                ),
                                const SizedBox(height: 3),
                                GestureDetector(
                                  onTap: () => context.push('/profile/edit'),
                                  behavior: HitTestBehavior.opaque,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        PhosphorIconsRegular.mapPin,
                                        size: 15,
                                        color: Color(0xFF0B4DBB),
                                      ),
                                      const SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          '${profile.regionName}, ${profile.districtName}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w500,
                                            color: isDark ? Colors.white70 : const Color(0xFF475569),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 2),
                                      Icon(
                                        Icons.keyboard_arrow_down_rounded,
                                        size: 16,
                                        color: isDark ? Colors.white54 : const Color(0xFF64748B),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          GestureDetector(
                            onTap: () => context.push('/profile/edit'),
                            child: Container(
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: const Color(0xFF0B4DBB).withValues(alpha: 0.2),
                                  width: 1.5,
                                ),
                              ),
                              child: UserAvatar(
                                url: profile.avatarUrl,
                                name: profile.fullName,
                                radius: 22,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Hero Banner Carousel with craftsman photo
                      _WorkerHeroCarousel(
                        apiBanners: apiBanners
                            .map((b) => (title: b.title, subtitle: b.subtitle ?? ''))
                            .toList(),
                        onActionTap: () => widget.onSeeAllJobs?.call(),
                      ),
                      const SizedBox(height: 12),

                      // 2-Column Stat Cards (Real Rating & Wallet/Applications)
                      Row(
                        children: [
                          Expanded(
                            child: _StatSummaryCard(
                              icon: Icons.star_rounded,
                              iconColor: const Color(0xFFF59E0B),
                              iconBg: isDark
                                  ? const Color(0xFF78350F).withValues(alpha: 0.45)
                                  : const Color(0xFFFEF3C7),
                              label: 'Reyting va baho',
                              value: ratingText,
                              trailingStar: profile.ratingCount > 0,
                              onTap: () => context.push('/worker/my-applications'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _StatSummaryCard(
                              icon: walletEnabled
                                  ? PhosphorIconsRegular.wallet
                                  : PhosphorIconsRegular.checkCircle,
                              iconColor: const Color(0xFF0B4DBB),
                              iconBg: isDark
                                  ? const Color(0xFF1E3A8A).withValues(alpha: 0.45)
                                  : const Color(0xFFEAF1FE),
                              label: walletEnabled ? 'Pul balansi' : 'Javoblarim',
                              value: walletEnabled
                                  ? Formatters.money(context, balanceValue)
                                  : '$appsCount ta ariza',
                              onTap: () => context.push(
                                walletEnabled ? '/profile/wallet' : '/worker/my-applications',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      // 4-Column Quick Action Cards
                      Row(
                        children: [
                          Expanded(
                            child: _QuickActionCard(
                              icon: PhosphorIconsRegular.mapTrifold,
                              iconColor: const Color(0xFF0B4DBB),
                              iconBg: isDark
                                  ? const Color(0xFF1E3A8A).withValues(alpha: 0.45)
                                  : const Color(0xFFEAF1FE),
                              label: 'Xaritada\nishlar',
                              onTap: () => context.push('/worker/jobs-map'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _QuickActionCard(
                              icon: PhosphorIconsRegular.stack,
                              iconColor: const Color(0xFF7C3AED),
                              iconBg: isDark
                                  ? const Color(0xFF4C1D95).withValues(alpha: 0.45)
                                  : const Color(0xFFEDE9FE),
                              label: 'Mening\narizalarim',
                              onTap: () => context.push('/worker/my-applications'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _QuickActionCard(
                              icon: PhosphorIconsRegular.bellRinging,
                              iconColor: const Color(0xFFD97706),
                              iconBg: isDark
                                  ? const Color(0xFF78350F).withValues(alpha: 0.45)
                                  : const Color(0xFFFEF3C7),
                              label: 'Saqlangan\nqidiruv',
                              onTap: () => context.push('/profile/saved-searches'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _QuickActionCard(
                              icon: PhosphorIconsRegular.handshake,
                              iconColor: const Color(0xFF16A34A),
                              iconBg: isDark
                                  ? const Color(0xFF14532D).withValues(alpha: 0.45)
                                  : const Color(0xFFDCFCE7),
                              label: 'Tezkor\nshartnoma',
                              onTap: () => context.push('/worker/contract'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Status Toggle Card
                      _AvailabilityCard(
                        available: available,
                        busy: _togglingAvailability,
                        onToggle: () => _toggleAvailability(available),
                      ),
                      const SizedBox(height: 14),

                      // Quick Profession Filter Chips
                      if (profile.professions.isNotEmpty) ...[
                        SizedBox(
                          height: 36,
                          child: ListView(
                            scrollDirection: Axis.horizontal,
                            children: [
                              _QuickChip(
                                label: context.l10n.allFilterOption,
                                selected: _quickProfessionId == null,
                                onTap: () => setState(() => _quickProfessionId = null),
                              ),
                              for (final p in profile.professions)
                                _QuickChip(
                                  label: p.name,
                                  selected: _quickProfessionId == p.id,
                                  onTap: () => setState(() => _quickProfessionId = p.id),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],

                      // Section Header
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Hududingizga yaqin buyurtmalar',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 16.5,
                                color: isDark ? Colors.white : const Color(0xFF0F172A),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          TextButton(
                            onPressed: widget.onSeeAllJobs,
                            style: TextButton.styleFrom(
                              foregroundColor: const Color(0xFF0B4DBB),
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              visualDensity: VisualDensity.compact,
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  "Barchasini ko'rish",
                                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                                ),
                                SizedBox(width: 3),
                                Icon(Icons.arrow_forward_rounded, size: 15),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),

                      // Jobs Preview
                      AsyncView(
                        value: jobsAsync,
                        onRetry: () => ref.invalidate(jobsSearchProvider(filter)),
                        data: (page) {
                          if (page.content.isEmpty) {
                            return Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
                              decoration: BoxDecoration(
                                color: isDark ? const Color(0xFF1A1F29) : Colors.white,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: isDark ? Colors.white10 : const Color(0xFFE5EAF2),
                                ),
                              ),
                              child: Column(
                                children: [
                                  Icon(
                                    PhosphorIconsRegular.briefcase,
                                    size: 38,
                                    color: isDark ? Colors.white54 : const Color(0xFF64748B),
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    context.l10n.noMatchingJobsYet,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: isDark ? Colors.white : const Color(0xFF0F172A),
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    context.l10n.addMoreProfessionsHint,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: isDark ? Colors.white60 : const Color(0xFF64748B),
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }
                          final preview = page.content.take(_previewCount).toList();
                          return Column(
                            children: [
                              for (final job in preview) ...[
                                JobCard(
                                  job: job,
                                  onTap: () => _openJob(job),
                                  isSaved: savedIds.contains(job.id),
                                  onToggleSave: () => ref.read(savedJobsProvider.notifier).toggle(job.id),
                                ),
                                const SizedBox(height: 10),
                              ],
                              if (page.content.length > _previewCount || page.totalElements > _previewCount)
                                OutlinedButton(
                                  onPressed: widget.onSeeAllJobs,
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size.fromHeight(46),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                  ),
                                  child: Text(context.l10n.seeMoreJobsAction),
                                ),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _WorkerHeroCarousel extends StatefulWidget {
  const _WorkerHeroCarousel({required this.apiBanners, required this.onActionTap});

  final List<({String title, String subtitle})> apiBanners;
  final VoidCallback onActionTap;

  @override
  State<_WorkerHeroCarousel> createState() => _WorkerHeroCarouselState();
}

class _WorkerHeroCarouselState extends State<_WorkerHeroCarousel> {
  final _controller = PageController();
  int _page = 0;
  Timer? _timer;

  List<({String title, String subtitle, String cta})> get _slides {
    final defaults = [
      (
        title: "O'z hududingizdagi\nish va ustalarni toping",
        subtitle: "Santexnik, elektr, quruvchi va yana ko'plab xizmatlar.",
        cta: "Buyurtmalarni ko'rish",
      ),
      (
        title: "Kunlik va doimiy\nbuyurtmalar bir joyda",
        subtitle: "Hududingizga yaqin faol e'lonlarni bir zumda toping.",
        cta: "Xaritada ko'rish",
      ),
      (
        title: "Vositachisiz\nbevosita bog'laning",
        subtitle: "Narxni kelishing va o'zingizga qulay buyurtmani oling.",
        cta: "Barchasini ko'rish",
      ),
    ];
    if (widget.apiBanners.isNotEmpty) {
      return [
        defaults.first,
        for (final b in widget.apiBanners)
          (
            title: b.title,
            subtitle: b.subtitle.isNotEmpty ? b.subtitle : 'Ishchi platformasida yangi buyurtmalar',
            cta: "Ko'rish",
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
          height: 152,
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
                    colors: [Color(0xFF0A47B5), Color(0xFF1565D8), Color(0xFF2B84F2)],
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
                      right: -18,
                      bottom: -24,
                      child: Container(
                        width: 150,
                        height: 150,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.09),
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                    Positioned(
                      right: 2,
                      bottom: -2,
                      top: 6,
                      child: IgnorePointer(
                        child: Image.asset(
                          AppAssets.loginHero,
                          fit: BoxFit.contain,
                          alignment: Alignment.bottomRight,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 15, 132, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                s.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.w800,
                                  height: 1.18,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                s.subtitle,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.88),
                                  fontSize: 11.5,
                                  height: 1.3,
                                ),
                              ),
                            ],
                          ),
                          Material(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(20),
                              onTap: () {
                                if (i == 1) {
                                  context.push('/worker/jobs-map');
                                } else {
                                  widget.onActionTap();
                                }
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6.5),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      s.cta,
                                      style: const TextStyle(
                                        color: Color(0xFF0F172A),
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    const Icon(Icons.arrow_forward_rounded, size: 14, color: Color(0xFF0F172A)),
                                  ],
                                ),
                              ),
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
              height: 6,
              width: active ? 20 : 6,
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

class _StatSummaryCard extends StatelessWidget {
  const _StatSummaryCard({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.label,
    required this.value,
    required this.onTap,
    this.trailingStar = false,
  });

  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String label;
  final String value;
  final VoidCallback onTap;
  final bool trailingStar;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: isDark ? const Color(0xFF1A1F29) : Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: isDark ? Colors.white10 : const Color(0xFFE5EAF2)),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(color: iconBg, shape: BoxShape.circle),
                child: Icon(icon, size: 19, color: iconColor),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: isDark ? Colors.white60 : const Color(0xFF64748B),
                      ),
                    ),
                    const SizedBox(height: 1),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            value,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: isDark ? Colors.white : const Color(0xFF0F172A),
                            ),
                          ),
                        ),
                        if (trailingStar) ...[
                          const SizedBox(width: 3),
                          const Icon(Icons.star_rounded, size: 14, color: Color(0xFFF59E0B)),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, size: 18, color: isDark ? Colors.white38 : const Color(0xFF94A3B8)),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  const _QuickActionCard({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: isDark ? const Color(0xFF1A1F29) : Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: isDark ? Colors.white10 : const Color(0xFFE5EAF2)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: 19, color: iconColor),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  height: 1.15,
                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AvailabilityCard extends StatelessWidget {
  const _AvailabilityCard({required this.available, required this.busy, required this.onToggle});

  final bool available;
  final bool busy;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = available
        ? (isDark ? const Color(0xFF14532D).withValues(alpha: 0.35) : const Color(0xFFECFDF5))
        : (isDark ? const Color(0xFF7F1D1D).withValues(alpha: 0.35) : const Color(0xFFFFF1F2));
    final border = available
        ? (isDark ? const Color(0xFF22C55E).withValues(alpha: 0.3) : const Color(0xFFBBF7D0))
        : (isDark ? const Color(0xFFEF4444).withValues(alpha: 0.3) : const Color(0xFFFECDD3));
    final accent = available ? const Color(0xFF16A34A) : const Color(0xFFDC2626);
    final subtitleColor = isDark ? Colors.white70 : const Color(0xFF475569);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
            child: Icon(
              available ? Icons.check_rounded : Icons.pause_rounded,
              color: Colors.white,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  available ? context.l10n.availableStatusTitle : context.l10n.busyStatusTitle,
                  style: TextStyle(fontWeight: FontWeight.w800, color: accent, fontSize: 14),
                ),
                const SizedBox(height: 1),
                Text(
                  available ? context.l10n.availableStatusHint : context.l10n.busyStatusHint,
                  style: TextStyle(fontSize: 12, color: subtitleColor),
                ),
              ],
            ),
          ),
          if (busy)
            SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: accent))
          else
            Switch(
              value: available,
              onChanged: (_) => onToggle(),
              activeColor: accent,
            ),
        ],
      ),
    );
  }
}

class _QuickChip extends StatelessWidget {
  const _QuickChip({required this.label, required this.selected, required this.onTap});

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
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: selected
                    ? const Color(0xFF0B4DBB)
                    : (isDark ? Colors.white12 : const Color(0xFFE2E8F0)),
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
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
