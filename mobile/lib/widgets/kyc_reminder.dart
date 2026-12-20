import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../models/enums.dart';
import '../models/in_app_notification.dart';
import '../models/kyc_status.dart';
import '../state/auth_provider.dart';
import '../state/core_providers.dart';
import '../state/in_app_notification_provider.dart';
import '../state/kyc_providers.dart';
import '../state/profile_provider.dart';

/// Periodic KYC identification prompt (cooldown: once every 2 hours),
/// in-app notification emitter, and home card placed among dashboard cards.
class KycReminderCoordinator {
  KycReminderCoordinator._();

  static const Duration promptInterval = Duration(hours: 2);
  static bool _dialogOpen = false;
  static DateTime? _lastInMemoryAttempt;

  static String _prefsKey(int userId) => 'kyc_last_prompt_ms_u$userId';

  static String _notificationId(int userId) => 'kyc_reminder_u$userId';

  static void maybeScheduleCheck({
    required BuildContext context,
    required WidgetRef ref,
  }) {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!context.mounted) return;
      await _evaluateAndPrompt(context: context, ref: ref);
    });
  }

  static Future<void> _evaluateAndPrompt({
    required BuildContext context,
    required WidgetRef ref,
  }) async {
    if (_dialogOpen) return;

    final auth = ref.read(authNotifierProvider);
    if (auth.status != AuthStatus.authenticated ||
        auth.userId == null ||
        auth.role == UserRole.admin) {
      return;
    }

    final profile = ref.read(profileProvider).valueOrNull;
    if (profile == null || profile.verified) return;

    final kyc = ref.read(kycStatusProvider).valueOrNull;
    if (kyc == null || kyc.isApproved || kyc.isPending) return;

    // Avoid firing twice in rapid succession when shell widgets rebuild.
    final now = DateTime.now();
    if (_lastInMemoryAttempt != null &&
        now.difference(_lastInMemoryAttempt!) < const Duration(seconds: 15)) {
      return;
    }
    _lastInMemoryAttempt = now;

    // Skip if user is already on the KYC screen.
    try {
      final location = GoRouterState.of(context).matchedLocation;
      if (location.startsWith('/profile/kyc')) return;
    } catch (_) {}

    final prefs = ref.read(sharedPreferencesProvider);
    final key = _prefsKey(auth.userId!);
    final lastMs = prefs.getInt(key);
    if (lastMs != null) {
      final lastShown = DateTime.fromMillisecondsSinceEpoch(lastMs);
      if (now.difference(lastShown) < promptInterval) {
        return;
      }
    }

    // Record cooldown timestamp upfront so tapping "Keyinroq" waits the full 2 hours.
    await prefs.setInt(key, now.millisecondsSinceEpoch);
    if (!context.mounted) return;

    // Surface an in-app notification so the bell icon & notifications list reflect it.
    final notifNotifier = ref.read(inAppNotificationsProvider.notifier);
    final notifId = _notificationId(auth.userId!);
    final existingUnread = ref.read(inAppNotificationsProvider).any(
          (n) => n.id == notifId && !n.isRead,
        );
    if (!existingUnread) {
      notifNotifier.removeNotification(notifId);
      notifNotifier.addNotification(
        InAppNotification(
          id: notifId,
          title: kyc.isRejected
              ? "Identifikatsiya arizasini qayta yuboring"
              : "To'liq identifikatsiyadan o'ting",
          body: kyc.isRejected
              ? "Hujjatlaringizni qayta yuklang — profilingizga tasdiq belgisi beriladi."
              : "Shaxsingizni tasdiqlab ko'proq ishonch va imkoniyatlarga ega bo'ling.",
          createdAt: now,
          isRead: false,
          type: NotificationType.system,
          data: const {'type': 'kyc_reminder', 'route': '/profile/kyc'},
        ),
      );
    }

    _dialogOpen = true;
    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: true,
        builder: (ctx) => _KycReminderDialog(
          kyc: kyc,
          onVerify: () {
            Navigator.of(ctx).pop();
            if (context.mounted) {
              context.push('/profile/kyc');
            }
          },
          onLater: () => Navigator.of(ctx).pop(),
        ),
      );
    } finally {
      _dialogOpen = false;
    }
  }
}

/// Reusable wrapper mounted by WorkerShell & EmployerShell to trigger the
/// periodic KYC reminder modal on launch and every 2 hours while active.
class KycReminderObserver extends ConsumerStatefulWidget {
  const KycReminderObserver({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<KycReminderObserver> createState() => _KycReminderObserverState();
}

class _KycReminderObserverState extends ConsumerState<KycReminderObserver>
    with WidgetsBindingObserver {
  Timer? _periodicTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _periodicTimer = Timer.periodic(const Duration(minutes: 15), (_) {
      if (mounted) {
        KycReminderCoordinator.maybeScheduleCheck(context: context, ref: ref);
      }
    });
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (mounted) {
        KycReminderCoordinator.maybeScheduleCheck(context: context, ref: ref);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      KycReminderCoordinator.maybeScheduleCheck(context: context, ref: ref);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _periodicTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(kycStatusProvider);
    ref.listen<AsyncValue<KycStatusModel>>(kycStatusProvider, (_, next) {
      if (next.hasValue && mounted) {
        KycReminderCoordinator.maybeScheduleCheck(context: context, ref: ref);
      }
    });
    return widget.child;
  }
}

class _KycReminderDialog extends StatelessWidget {
  const _KycReminderDialog({
    required this.kyc,
    required this.onVerify,
    required this.onLater,
  });

  final KycStatusModel kyc;
  final VoidCallback onVerify;
  final VoidCallback onLater;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final rejected = kyc.isRejected;
    final bonus = kyc.starsEnabled && kyc.verificationBonusStars > 0
        ? kyc.verificationBonusStars
        : 0;

    return Dialog(
      backgroundColor: isDark ? const Color(0xFF1A1F29) : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 22),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: rejected
                      ? const [Color(0xFFDC2626), Color(0xFFB91C1C)]
                      : const [Color(0xFF0B4DBB), Color(0xFF1E40AF)],
                ),
                shape: BoxShape.circle,
              ),
              child: Icon(
                rejected ? PhosphorIconsFill.warningCircle : PhosphorIconsFill.shieldCheck,
                color: Colors.white,
                size: 30,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              rejected
                  ? "Identifikatsiyani qayta topshiring"
                  : "To'liq identifikatsiyadan o'ting",
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: isDark ? Colors.white : const Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              rejected && (kyc.rejectionReason?.isNotEmpty ?? false)
                  ? "Sabab: ${kyc.rejectionReason}\nHujjatlaringizni qayta yuklab tasdiq belgisini oling."
                  : "Shaxsingizni tasdiqlang — profilingizga ko'k tasdiq belgisi beriladi va ish beruvchi hamda ishchilar sizga ko'proq ishonadi.",
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                height: 1.4,
                color: isDark ? Colors.white70 : const Color(0xFF475569),
              ),
            ),
            if (bonus > 0) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF78350F).withValues(alpha: 0.4)
                      : const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.star_rounded, size: 17, color: Color(0xFFF59E0B)),
                    const SizedBox(width: 6),
                    Text(
                      "Tasdiqlanganda +$bonus yulduzcha bonus",
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: isDark ? const Color(0xFFFCD34D) : const Color(0xFF92400E),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: onVerify,
                style: FilledButton.styleFrom(
                  backgroundColor: rejected ? const Color(0xFFDC2626) : const Color(0xFF0B4DBB),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: Text(
                  rejected ? "Qayta topshirish" : "Identifikatsiyadan o'tish",
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
                ),
              ),
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: onLater,
              child: Text(
                "Keyinroq eslatish",
                style: TextStyle(
                  color: isDark ? Colors.white60 : const Color(0xFF64748B),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Card embedded on WorkerHomeScreen and WorkerSearchScreen (Employer home)
/// among dashboard cards whenever the signed-in user has not passed KYC.
class KycHomeCard extends ConsumerWidget {
  const KycHomeCard({super.key, this.margin = const EdgeInsets.only(bottom: 10)});

  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider).valueOrNull;
    if (profile == null || profile.verified || profile.role == UserRole.admin) {
      return const SizedBox.shrink();
    }
    final kyc = ref.watch(kycStatusProvider).valueOrNull;
    if (kyc == null || kyc.isApproved) {
      return const SizedBox.shrink();
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isPending = kyc.isPending;
    final isRejected = kyc.isRejected;
    final bonus = kyc.starsEnabled && kyc.verificationBonusStars > 0
        ? kyc.verificationBonusStars
        : 0;

    final Color accent = isPending
        ? const Color(0xFFD97706)
        : (isRejected ? const Color(0xFFDC2626) : const Color(0xFF0B4DBB));
    final Color cardBg = isPending
        ? (isDark ? const Color(0xFF78350F).withValues(alpha: 0.22) : const Color(0xFFFFFBEB))
        : (isRejected
            ? (isDark ? const Color(0xFF7F1D1D).withValues(alpha: 0.25) : const Color(0xFFFEF2F2))
            : (isDark ? const Color(0xFF1E3A8A).withValues(alpha: 0.26) : const Color(0xFFEFF6FF)));
    final Color borderColor = accent.withValues(alpha: isDark ? 0.45 : 0.25);

    final String title = isPending
        ? "Identifikatsiya tekshirilmoqda"
        : (isRejected
            ? "Identifikatsiya rad etildi"
            : "To'liq identifikatsiyadan o'ting");
    final String subtitle = isPending
        ? "Hujjatlaringiz moderatorlar tomonidan ko'rib chiqilmoqda."
        : (isRejected
            ? "Ma'lumotlarni to'g'rilab qayta yuboring."
            : (bonus > 0
                ? "Tasdiq belgisi va +$bonus ★ bonus oling."
                : "Tasdiq belgisi orqali ko'proq ishonch qozoning."));

    return Padding(
      padding: margin,
      child: Material(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: () => context.push('/profile/kyc'),
          borderRadius: BorderRadius.circular(18),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    isPending
                        ? PhosphorIconsFill.clockCountdown
                        : (isRejected ? PhosphorIconsFill.warningCircle : PhosphorIconsFill.shieldCheck),
                    color: accent,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: isDark ? Colors.white : const Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark ? Colors.white70 : const Color(0xFF475569),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    isPending ? "Holat" : (isRejected ? "Qayta" : "O'tish"),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
