import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../state/app_lock_provider.dart';
import '../state/auth_provider.dart';

/// Full-screen 4-digit PIN lock overlay shown over the authenticated app when App Lock is active.
class AppLockGate extends ConsumerStatefulWidget {
  const AppLockGate({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends ConsumerState<AppLockGate> {
  String _pin = '';
  String? _errorText;
  bool _checking = false;

  Future<void> _onDigit(String digit) async {
    if (_checking || _pin.length >= 4) return;
    HapticFeedback.selectionClick();
    setState(() {
      _errorText = null;
      _pin += digit;
    });
    if (_pin.length == 4) {
      setState(() => _checking = true);
      final ok = await ref.read(appLockProvider.notifier).verifyPin(_pin);
      if (!mounted) return;
      if (!ok) {
        HapticFeedback.heavyImpact();
        final lock = ref.read(appLockProvider);
        setState(() {
          _pin = '';
          _checking = false;
          if (lock.lockedUntil != null && DateTime.now().isBefore(lock.lockedUntil!)) {
            final secs = lock.lockedUntil!.difference(DateTime.now()).inSeconds + 1;
            _errorText = "Ko'p noto'g'ri urinish. $secs soniya kuting.";
          } else {
            _errorText = "PIN-kod noto'g'ri";
          }
        });
      } else {
        setState(() {
          _pin = '';
          _checking = false;
        });
      }
    }
  }

  void _onBackspace() {
    if (_checking || _pin.isEmpty) return;
    setState(() {
      _errorText = null;
      _pin = _pin.substring(0, _pin.length - 1);
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authNotifierProvider);
    final lock = ref.watch(appLockProvider);
    final shouldShowLock = auth.status == AuthStatus.authenticated && lock.enabled && lock.locked;

    if (!shouldShowLock) {
      return widget.child;
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    const blue = Color(0xFF0B4DBB);

    return Stack(
      children: [
        widget.child,
        Positioned.fill(
          child: Material(
            color: isDark ? const Color(0xFF0F131A) : Colors.white,
            child: SafeArea(
              child: Column(
                children: [
                  const Spacer(flex: 2),
                  Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      color: blue.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(PhosphorIconsFill.shieldCheck, size: 34, color: blue),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Ilova qulfi',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: isDark ? Colors.white : const Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _errorText ?? 'Davom etish uchun 4 xonali PIN-kodni kiriting',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: _errorText != null ? FontWeight.w700 : FontWeight.w500,
                      color: _errorText != null
                          ? Theme.of(context).colorScheme.error
                          : (isDark ? Colors.white60 : const Color(0xFF64748B)),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(4, (i) {
                      final filled = i < _pin.length;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 140),
                        width: 16,
                        height: 16,
                        margin: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: filled
                              ? blue
                              : (isDark ? Colors.white12 : const Color(0xFFE2E8F0)),
                          shape: BoxShape.circle,
                        ),
                      );
                    }),
                  ),
                  const Spacer(),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 42),
                    child: Column(
                      children: [
                        for (final row in [
                          ['1', '2', '3'],
                          ['4', '5', '6'],
                          ['7', '8', '9'],
                        ])
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: row
                                  .map((d) => _PinKey(label: d, isDark: isDark, onTap: () => _onDigit(d)))
                                  .toList(),
                            ),
                          ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            const SizedBox(width: 72, height: 64),
                            _PinKey(label: '0', isDark: isDark, onTap: () => _onDigit('0')),
                            SizedBox(
                              width: 72,
                              height: 64,
                              child: IconButton(
                                onPressed: _onBackspace,
                                icon: Icon(
                                  Icons.backspace_outlined,
                                  color: isDark ? Colors.white70 : const Color(0xFF334155),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => ref.read(authNotifierProvider.notifier).logout(),
                    child: Text(
                      "PIN-kodni unutdingizmi? Chiqish",
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _PinKey extends StatelessWidget {
  const _PinKey({
    required this.label,
    required this.isDark,
    required this.onTap,
  });

  final String label;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isDark ? const Color(0xFF1A2230) : const Color(0xFFF3F6FB),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 68,
          height: 68,
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white : const Color(0xFF0F172A),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
