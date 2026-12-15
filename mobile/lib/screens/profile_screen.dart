import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../core/api_exception.dart';
import '../core/formatters.dart';
import '../core/theme.dart';
import '../l10n/l10n_x.dart';
import '../models/enums.dart';
import '../models/profile.dart';
import '../state/app_settings_provider.dart';
import '../state/core_providers.dart';
import '../state/auth_provider.dart';
import '../state/kyc_providers.dart';
import '../state/locale_provider.dart';
import '../state/profile_provider.dart';
import '../state/theme_provider.dart';
import '../state/wallet_provider.dart';
import '../widgets/async_view.dart';
import '../widgets/brand_header.dart';
import 'package:latlong2/latlong.dart';

import '../widgets/role_switch_sheet.dart';
import '../widgets/user_avatar.dart';
import '../widgets/avatar_picker_sheet.dart';
import '../widgets/app_bottom_nav.dart';
import '../widgets/username_picker_dialog.dart';
import 'location_picker_screen.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _confirmLogout(BuildContext context, WidgetRef ref) async {
    final cs = Theme.of(context).colorScheme;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(context.l10n.logoutConfirmTitle),
        content: Text(context.l10n.logoutConfirmMessage),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(context.l10n.commonCancel)),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.l10n.logoutAction, style: TextStyle(color: cs.error)),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(authNotifierProvider.notifier).logout();
    }
  }

  Future<void> _pinLocationOnMap(BuildContext context, WidgetRef ref, Profile profile) async {
    final currentPoint = profile.latitude != null && profile.longitude != null
        ? LatLng(profile.latitude!, profile.longitude!)
        : null;
    final picked = await Navigator.of(context).push<LatLng>(
      MaterialPageRoute(builder: (_) => LocationPickerScreen(initial: currentPoint)),
    );
    if (picked != null && context.mounted) {
      try {
        await ref.read(profileProvider.notifier).updateProfile(
              latitude: picked.latitude,
              longitude: picked.longitude,
            );
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Turgan joyingiz xaritada muvaffaqiyatli saqlandi!"),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.toString()), backgroundColor: Colors.red),
          );
        }
      }
    }
  }

  void _openRoleSwitch(BuildContext context, UserRole currentRole) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: currentRole == UserRole.employer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => RoleSwitchSheet(currentRole: currentRole),
    );
  }

  Future<void> _confirmDeleteAccount(BuildContext context, WidgetRef ref) async {
    final cs = Theme.of(context).colorScheme;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(context.l10n.deleteAccountConfirmTitle),
        content: Text(context.l10n.deleteAccountConfirmMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.l10n.commonCancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: cs.error),
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.l10n.deleteAccountAction),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      try {
        await ref.read(authNotifierProvider.notifier).deleteAccount();
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.l10n.deleteAccountSuccess)),
          );
        }
      } on ApiException catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.message), backgroundColor: cs.error),
          );
        }
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text("Hisobni o'chirib bo'lmadi, qayta urinib ko'ring"),
              backgroundColor: cs.error,
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final profileAsync = ref.watch(profileProvider);
    final appSettings = ref.watch(appSettingsProvider).valueOrNull;
    final showMoneyWallet = appSettings?.walletEnabled ?? false;
    final showStars = appSettings?.starsEnabled ?? false;
    final showWallet = showMoneyWallet || showStars;
    final walletAsync = showWallet ? ref.watch(walletProvider) : null;

    return Scaffold(
      backgroundColor: isDark ? cs.surface : Colors.white,
      body: Column(
        children: [
          BrandHeader(
            trailingActions: [
              IconButton(
                tooltip: context.l10n.editProfileMenu,
                icon: Icon(
                  PhosphorIcons.pencilSimple(),
                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                ),
                onPressed: () => context.push('/profile/edit'),
              ),
            ],
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                if (showWallet) ref.invalidate(walletProvider);
                ref.invalidate(appSettingsProvider);
                ref.invalidate(profileProvider);
                await ref.read(profileProvider.future);
              },
              child: AsyncView(
                value: profileAsync,
                onRetry: () => ref.invalidate(profileProvider),
                data: (profile) => ListView(
                  padding: EdgeInsets.fromLTRB(16, 4, 16, 28 + bottomNavClearance(context)),
                  children: [
                    Text(
                      context.l10n.profileTitle,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                        color: isDark ? Colors.white : const Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 12),
                    InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => context.push('/profile/edit'),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          children: [
                            GestureDetector(
                              onTap: () => AvatarPickerSheet.show(context, currentAvatarUrl: profile.avatarUrl),
                              child: Stack(
                                children: [
                                  UserAvatar(url: profile.avatarUrl, name: profile.fullName, radius: 40),
                                  Positioned(
                                    bottom: 0,
                                    right: 0,
                                    child: Container(
                                      padding: const EdgeInsets.all(5.5),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF0B4DBB),
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: isDark ? cs.surface : Colors.white,
                                          width: 2,
                                        ),
                                      ),
                                      child: const Icon(Icons.camera_alt_rounded, size: 14, color: Colors.white),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          profile.fullName,
                                          style: TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: -0.2,
                                            color: isDark ? Colors.white : const Color(0xFF0F172A),
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      if (profile.verified) ...[
                                        const SizedBox(width: 6),
                                        const Icon(Icons.verified_rounded, size: 18, color: Color(0xFF0B4DBB)),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    _formatPhoneDisplay(profile.phone),
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      color: isDark ? Colors.white70 : const Color(0xFF475569),
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  InkWell(
                                    borderRadius: BorderRadius.circular(8),
                                    onTap: () => showUsernamePickerSheet(
                                      context,
                                      ref,
                                      initialUsername: profile.username,
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(vertical: 2),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            PhosphorIconsRegular.at,
                                            size: 14,
                                            color: profile.username != null && profile.username!.isNotEmpty
                                                ? const Color(0xFF0B4DBB)
                                                : (isDark ? Colors.white54 : const Color(0xFF64748B)),
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            profile.username != null && profile.username!.isNotEmpty
                                                ? '@${profile.username!}'
                                                : 'Nick tanlash (@username)',
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                              color: profile.username != null && profile.username!.isNotEmpty
                                                  ? (isDark ? const Color(0xFF60A5FA) : const Color(0xFF0B4DBB))
                                                  : (isDark ? Colors.white54 : const Color(0xFF64748B)),
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          Icon(
                                            PhosphorIconsRegular.pencilSimple,
                                            size: 13,
                                            color: isDark ? Colors.white38 : const Color(0xFF94A3B8),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 7),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: isDark ? const Color(0xFF1E3A8A).withValues(alpha: 0.45) : const Color(0xFFE6EEFD),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          profile.role == UserRole.worker
                                              ? PhosphorIcons.hardHat()
                                              : PhosphorIcons.briefcase(),
                                          size: 14,
                                          color: isDark ? const Color(0xFF93C5FD) : const Color(0xFF0B4DBB),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          profile.role.label(context),
                                          style: TextStyle(
                                            color: isDark ? const Color(0xFF93C5FD) : const Color(0xFF0B4DBB),
                                            fontWeight: FontWeight.w700,
                                            fontSize: 12.5,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              color: isDark ? Colors.white54 : const Color(0xFF475569),
                              size: 22,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (profile.role != UserRole.admin) ...[
                      const SizedBox(height: 16),
                      _RoleSwitchBanner(
                        role: profile.role,
                        onTap: () => _openRoleSwitch(context, profile.role),
                      ),
                    ],
                    if (showWallet) ...[
                      const SizedBox(height: 14),
                      _WalletCard(
                        walletAsync: walletAsync!,
                        showMoney: showMoneyWallet,
                        showStars: showStars,
                      ),
                    ],
                    const SizedBox(height: 12),
                    const _PublicAnnouncementBanner(),
                    const SizedBox(height: 14),
                    _SectionCard(
                      children: [
                        _InfoTile(
                          icon: PhosphorIcons.mapPin(),
                          label: context.l10n.fieldRegion,
                          value: '${profile.regionName}, ${profile.districtName}',
                          trailing: TextButton.icon(
                            onPressed: () => _pinLocationOnMap(context, ref, profile),
                            style: TextButton.styleFrom(
                              foregroundColor: const Color(0xFF0B4DBB),
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            icon: const Icon(Icons.edit_location_alt_outlined, size: 16),
                            label: const Text("Xaritada belgilash", style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                          ),
                        ),
                        if (profile.role == UserRole.worker) ...[
                          const Divider(height: 1),
                          _InfoTile(
                            icon: PhosphorIcons.medal(),
                            label: context.l10n.experienceLabel,
                            value: profile.experienceYears != null
                                ? context.l10n.experienceYearsValue(profile.experienceYears!)
                                : context.l10n.commonNotSpecified,
                          ),
                          const Divider(height: 1),
                          _InfoTile(
                            icon: PhosphorIcons.briefcase(),
                            label: context.l10n.professionsLabel,
                            value: profile.professions.isNotEmpty
                                ? profile.professions.map((p) => p.name).join(', ')
                                : context.l10n.commonNotSelected,
                          ),
                          const Divider(height: 1),
                          _InfoTile(
                            icon: PhosphorIcons.checkCircle(),
                            label: context.l10n.statusLabel,
                            value: (profile.available ?? true) ? context.l10n.availableForWork : context.l10n.busyStatus,
                          ),
                        ],
                      ],
                    ),
                    if (profile.about != null && profile.about!.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      _SectionCard(
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(context.l10n.aboutMeLabel, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                                const SizedBox(height: 6),
                                Text(profile.about!, style: const TextStyle(height: 1.4, fontSize: 14)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (profile.role == UserRole.worker) ...[
                      const SizedBox(height: 14),
                      _AvailableTodayCard(profile: profile),
                    ],
                    const SizedBox(height: 14),
                    _SectionCard(
                      children: [
                        if (profile.role == UserRole.worker) ...[
                          _MenuTile(
                            icon: Icons.map_outlined,
                            label: "Xaritada e'lonlar va ish beruvchilar",
                            subtitle: "Atrofdagi barcha ish joylari va kompaniyalar",
                            onTap: () => context.push('/worker/jobs-map'),
                          ),
                          const Divider(height: 1),
                          _MenuTile(
                            icon: Icons.my_location_outlined,
                            label: "Turgan joyimni xaritada belgilash",
                            subtitle: profile.latitude != null ? "Aniq nuqta saqlangan" : "Xaritada nuqtani ko'rsating",
                            onTap: () => _pinLocationOnMap(context, ref, profile),
                          ),
                          const Divider(height: 1),
                        ] else if (profile.role == UserRole.employer) ...[
                          _MenuTile(
                            icon: PhosphorIcons.siren(),
                            label: "Favqulodda mutaxassislar",
                            subtitle: "24/7 tezkor ustalar (santexnik, elektrik...)",
                            onTap: () => context.push('/employer/emergency-specialists'),
                          ),
                          const Divider(height: 1),
                          _MenuTile(
                            icon: Icons.map_outlined,
                            label: "Xaritada ishchilar",
                            subtitle: "Atrofdagi barcha mutaxassislar",
                            onTap: () => context.push('/employer/workers-map'),
                          ),
                          const Divider(height: 1),
                          _MenuTile(
                            icon: Icons.my_location_outlined,
                            label: "Turgan joyimni xaritada belgilash",
                            subtitle: profile.latitude != null ? "Aniq nuqta saqlangan" : "Xaritada korxona nuqtasini ko'rsating",
                            onTap: () => _pinLocationOnMap(context, ref, profile),
                          ),
                          const Divider(height: 1),
                        ],
                        if (showWallet) ...[
                          _MenuTile(
                            icon: PhosphorIcons.wallet(),
                            label: "To'lovlar va balans",
                            subtitle: showMoneyWallet && showStars
                                ? "Yulduzcha, pul balansi va xaridlar"
                                : showStars
                                    ? "Yulduzcha balansi va bonuslar"
                                    : "Pul balansi va to'lovlar tarixi",
                            onTap: () => context.push('/profile/wallet'),
                          ),
                          const Divider(height: 1),
                        ],
                        _MenuTile(
                          icon: PhosphorIcons.bell(),
                          label: 'Bildirishnomalar',
                          onTap: () => context.push('/notifications'),
                        ),
                        const Divider(height: 1),
                        _MenuTile(
                          icon: PhosphorIcons.userGear(),
                          label: context.l10n.editProfileMenu,
                          onTap: () => context.push('/profile/edit'),
                        ),
                        const Divider(height: 1),
                        _KycMenuTile(
                          verified: profile.verified,
                          onTap: () => context.push('/profile/kyc'),
                        ),
                        if (profile.role == UserRole.worker) ...[
                          const Divider(height: 1),
                          _MenuTile(
                            icon: PhosphorIcons.handshake(),
                            label: "Ishchi bilan shartnoma",
                            subtitle: "Favqulodda mutaxassis arizasi va holati",
                            onTap: () => context.push('/worker/contract'),
                          ),
                          const Divider(height: 1),
                          _MenuTile(
                            icon: PhosphorIcons.checkCircle(),
                            label: context.l10n.myResponsesMenu,
                            onTap: () => context.push('/worker/my-applications'),
                          ),
                          const Divider(height: 1),
                          _MenuTile(
                            icon: PhosphorIcons.bellRinging(),
                            label: context.l10n.savedSearchesMenu,
                            onTap: () => context.push('/profile/saved-searches'),
                          ),
                        ],
                        const Divider(height: 1),
                        _MenuTile(
                          icon: PhosphorIcons.megaphone(),
                          label: "Ommaviy e'lon",
                          onTap: () => context.push('/profile/public-announcement'),
                        ),
                        const Divider(height: 1),
                        _MenuTile(
                          icon: PhosphorIcons.shieldCheck(),
                          label: 'Maxfiylik va xavfsizlik',
                          subtitle: 'Qurilmalar, parol, PIN-kod va kesh',
                          onTap: () => context.push('/profile/security'),
                        ),
                        const Divider(height: 1),
                        _MenuTile(
                          icon: PhosphorIcons.lock(),
                          label: context.l10n.changePasswordMenu,
                          onTap: () => context.push('/profile/change-password'),
                        ),
                        const Divider(height: 1),
                        _ThemeMenuTile(
                          onTap: () => context.push('/profile/theme'),
                        ),
                        const Divider(height: 1),
                        _LanguageMenuTile(
                          onTap: () => context.push('/profile/language'),
                        ),
                        const Divider(height: 1),
                        _MenuTile(
                          icon: PhosphorIcons.info(),
                          label: context.l10n.aboutAppMenu,
                          onTap: () => context.push('/profile/about'),
                        ),
                        const Divider(height: 1),
                        _MenuTile(
                          icon: PhosphorIcons.trash(),
                          label: context.l10n.deleteAccountAction,
                          color: cs.error,
                          onTap: () => _confirmDeleteAccount(context, ref),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: () => _confirmLogout(context, ref),
                      icon: Icon(PhosphorIcons.signOut(), color: cs.error, size: 18),
                      label: Text(context.l10n.logoutAction, style: TextStyle(color: cs.error)),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: cs.error),
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WalletCard extends ConsumerWidget {
  const _WalletCard({
    required this.walletAsync,
    required this.showMoney,
    required this.showStars,
  });

  final AsyncValue walletAsync;
  final bool showMoney;
  final bool showStars;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final hsl = HSLColor.fromColor(cs.primary);
    final lighter = hsl.withLightness((hsl.lightness + 0.20).clamp(0.0, 1.0)).toColor();
    final title = showMoney && showStars
        ? 'Pul va Yulduzcha balansi'
        : showStars
            ? 'Yulduzcha balansi'
            : context.l10n.walletBalanceLabel;

    return GestureDetector(
      onTap: () => context.push('/profile/wallet'),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [lighter, cs.primary],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(color: cs.primary.withValues(alpha: 0.25), blurRadius: 16, offset: const Offset(0, 8)),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), shape: BoxShape.circle),
              child: Icon(PhosphorIcons.wallet(PhosphorIconsStyle.fill), color: Colors.white, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
                  const SizedBox(height: 3),
                  walletAsync.when(
                    data: (wallet) => Wrap(
                      spacing: 10,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (showMoney)
                          Text(
                            Formatters.money(context, wallet.balance),
                            style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800),
                          ),
                        if (showStars)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.star_rounded, color: Color(0xFFFDE68A), size: 15),
                                const SizedBox(width: 4),
                                Text(
                                  '${wallet.starsBalance} ★',
                                  style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w800),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    loading: () => const SizedBox(
                      height: 18, width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    ),
                    error: (e, _) => Text(context.l10n.viewAction, style: const TextStyle(color: Colors.white)),
                  ),
                ],
              ),
            ),
            Icon(PhosphorIcons.caretRight(), color: Colors.white, size: 18),
          ],
        ),
      ),
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({required this.icon, required this.label, required this.value, this.trailing});

  final IconData icon;
  final String label;
  final String value;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(icon, color: cs.onSurfaceVariant, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
                const SizedBox(height: 2),
                Text(value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cs = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: isDark ? cs.surfaceContainerHighest.withValues(alpha: 0.45) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? Colors.white10 : const Color(0xFFE2E8F0),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }
}

/// "Bugun bo'shman" — the same-day availability signal, with its own expiry.
///
/// The standing `available` flag is a preference a worker sets once and forgets; day labour is
/// decided the same morning, so this is the one that tells an employer somebody can be called today.
/// The server expires it at midnight in Tashkent, so nobody has to remember to turn it off.
class _AvailableTodayCard extends ConsumerStatefulWidget {
  const _AvailableTodayCard({required this.profile});

  final Profile profile;

  @override
  ConsumerState<_AvailableTodayCard> createState() => _AvailableTodayCardState();
}

class _AvailableTodayCardState extends ConsumerState<_AvailableTodayCard> {
  bool _busy = false;

  bool get _isOn {
    final until = widget.profile.availableUntil;
    return until != null && until.isAfter(DateTime.now());
  }

  Future<void> _toggle(bool value) async {
    setState(() => _busy = true);
    try {
      await ref.read(profileRepositoryProvider).updateProfile(availableToday: value);
      ref.invalidate(profileProvider);
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return _SectionCard(
      children: [
        SwitchListTile(
          value: _isOn,
          onChanged: _busy ? null : _toggle,
          title: Text(context.l10n.availableTodayToggle,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
          subtitle: Text(context.l10n.availableTodayHint,
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5)),
          secondary: Icon(PhosphorIcons.calendarCheck(),
              color: _isOn ? context.themeSuccess : cs.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({required this.icon, required this.label, required this.onTap, this.color, this.subtitle});

  final IconData icon;
  final String label;
  final String? subtitle;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final itemColor = color ?? cs.onSurface;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9.5),
        child: Row(
          children: [
            Icon(icon, color: itemColor, size: 19),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: itemColor)),
                  if (subtitle != null) ...[
                    const SizedBox(height: 1.5),
                    Text(subtitle!, style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant)),
                  ],
                ],
              ),
            ),
            Icon(PhosphorIcons.caretRight(), color: color ?? cs.onSurfaceVariant, size: 16),
          ],
        ),
      ),
    );
  }
}

class _KycMenuTile extends ConsumerWidget {
  const _KycMenuTile({required this.verified, required this.onTap});

  final bool verified;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final kyc = ref.watch(kycStatusProvider).valueOrNull;

    final (String badgeText, Color badgeColor) = switch (true) {
      _ when verified || (kyc?.isApproved ?? false) => ('Tasdiqlangan', const Color(0xFF059669)),
      _ when kyc?.isPending ?? false => ('Tekshirilmoqda', const Color(0xFFD97706)),
      _ when kyc?.isRejected ?? false => ('Rad etilgan', const Color(0xFFDC2626)),
      _ => ('O‘tish', const Color(0xFF0B4DBB)),
    };

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9.5),
        child: Row(
          children: [
            Icon(
              PhosphorIcons.identificationCard(),
              color: (verified || (kyc?.isApproved ?? false)) ? const Color(0xFF059669) : cs.onSurface,
              size: 19,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Shaxsni tasdiqlash (KYC)',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 1.5),
                  Text(
                    'Pasport / ID karta va selfie orqali tasdiqlash',
                    style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: badgeColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                badgeText,
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: badgeColor),
              ),
            ),
            const SizedBox(width: 4),
            Icon(PhosphorIcons.caretRight(), color: cs.onSurfaceVariant, size: 16),
          ],
        ),
      ),
    );
  }
}

class _ThemeMenuTile extends ConsumerWidget {
  const _ThemeMenuTile({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeState = ref.watch(themeProvider);
    final cs = Theme.of(context).colorScheme;

    final modeLabel = switch (themeState.themeMode) {
      ThemeMode.light => context.l10n.themeModeLight,
      ThemeMode.dark => context.l10n.themeModeDark,
      _ => context.l10n.themeModeAuto,
    };

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Icon(PhosphorIcons.palette(), color: cs.onSurface, size: 20),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                context.l10n.themeMenu,
                style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500),
              ),
            ),
            Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                color: themeState.seedColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              modeLabel,
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
            ),
            const SizedBox(width: 4),
            Icon(PhosphorIcons.caretRight(), color: cs.onSurfaceVariant, size: 16),
          ],
        ),
      ),
    );
  }
}

class _LanguageMenuTile extends ConsumerWidget {
  const _LanguageMenuTile({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final language = ref.watch(localeProvider);
    final cs = Theme.of(context).colorScheme;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Icon(PhosphorIcons.globe(), color: cs.onSurface, size: 20),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                context.l10n.languageSettingsTitle,
                style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500),
              ),
            ),
            Text(
              language.nativeName,
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
            ),
            const SizedBox(width: 4),
            Icon(PhosphorIcons.caretRight(), color: cs.onSurfaceVariant, size: 16),
          ],
        ),
      ),
    );
  }
}


class _PublicAnnouncementBanner extends StatelessWidget {
  const _PublicAnnouncementBanner();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: isDark ? const Color(0xFF1E3A8A).withValues(alpha: 0.35) : const Color(0xFFEDF3FF),
        border: Border.all(
          color: isDark ? const Color(0xFF3B82F6).withValues(alpha: 0.3) : const Color(0xFFDCE7FE),
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => context.push('/profile/public-announcement'),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF0B4DBB).withValues(alpha: 0.35) : const Color(0xFFDCE7FE),
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Icon(
                      PhosphorIcons.megaphone(PhosphorIconsStyle.fill),
                      color: isDark ? const Color(0xFF93C5FD) : const Color(0xFF0B4DBB),
                      size: 19,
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
                          Flexible(
                            child: Text(
                              "Ommaviy e'lon berish",
                              style: TextStyle(
                                color: isDark ? Colors.white : const Color(0xFF0F172A),
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.2,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF2563EB) : const Color(0xFFBFDBFE),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              "TOP",
                              style: TextStyle(
                                color: isDark ? Colors.white : const Color(0xFF0B4DBB),
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.3,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        "Bosh sahifada minglab odamlarga ko'rsating",
                        style: TextStyle(
                          color: isDark ? Colors.white70 : const Color(0xFF475569),
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Icon(
                  Icons.chevron_right_rounded,
                  color: isDark ? Colors.white60 : const Color(0xFF475569),
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}


class _RoleSwitchBanner extends StatelessWidget {
  const _RoleSwitchBanner({required this.role, required this.onTap});

  final UserRole role;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isWorker = role == UserRole.worker;

    final targetTitle = isWorker ? "Ish beruvchi roliga o'tish" : "Ishchi roliga o'tish";
    final reminderText = isWorker
        ? "Eslatma: Istalgan vaqtda qayta ishchi roliga o'tishingiz mumkin"
        : "Eslatma: Istalgan vaqtda qayta ish beruvchi roliga o'tishingiz mumkin";

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(
          colors: [
            Color(0xFF0A43A3),
            Color(0xFF0B4DBB),
            Color(0xFF155CE0),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0B4DBB).withValues(alpha: 0.22),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10.5),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.35),
                      width: 1.5,
                    ),
                  ),
                  child: Center(
                    child: Icon(
                      PhosphorIcons.arrowsClockwise(PhosphorIconsStyle.bold),
                      color: Colors.white,
                      size: 19,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        targetTitle,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        reminderText,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.92),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w400,
                          height: 1.25,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  color: Colors.white.withValues(alpha: 0.8),
                  size: 15,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _formatPhoneDisplay(String raw) {
  final digits = raw.replaceAll(RegExp(r'\D'), '');
  if (digits.length == 12 && digits.startsWith('998')) {
    return '+998 ${digits.substring(3, 5)} ${digits.substring(5, 8)} ${digits.substring(8, 10)} ${digits.substring(10, 12)}';
  }
  return raw;
}
