import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../core/api_exception.dart';
import '../core/formatters.dart';
import '../models/auth_models.dart';
import '../state/app_lock_provider.dart';
import '../state/auth_provider.dart';
import '../state/core_providers.dart';

class PrivacySecurityScreen extends ConsumerStatefulWidget {
  const PrivacySecurityScreen({super.key});

  @override
  ConsumerState<PrivacySecurityScreen> createState() => _PrivacySecurityScreenState();
}

class _PrivacySecurityScreenState extends ConsumerState<PrivacySecurityScreen> {
  static const _blue = Color(0xFF0B4DBB);

  List<DeviceSession> _sessions = const [];
  bool _loadingSessions = true;
  String? _sessionsError;

  PrivacySettings? _privacy;
  bool _loadingPrivacy = true;
  bool _savingPrivacy = false;

  int _cacheKeys = 0;
  int _cacheBytes = 0;
  bool _clearingCache = false;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    _refreshCacheStats();
    await Future.wait([_loadSessions(), _loadPrivacy()]);
  }

  void _refreshCacheStats() {
    try {
      final cache = ref.read(localCacheProvider);
      setState(() {
        _cacheKeys = cache.cachedKeyCount();
        _cacheBytes = cache.estimateDataCacheBytes();
      });
    } catch (_) {}
  }

  Future<void> _loadSessions() async {
    setState(() {
      _loadingSessions = true;
      _sessionsError = null;
    });
    try {
      final refresh = await ref.read(tokenStorageProvider).refreshToken;
      final list = await ref.read(profileRepositoryProvider).listSessions(refresh);
      if (!mounted) return;
      setState(() {
        _sessions = list;
        _loadingSessions = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _sessionsError = e.message;
        _loadingSessions = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sessionsError = '$e';
        _loadingSessions = false;
      });
    }
  }

  Future<void> _loadPrivacy() async {
    setState(() => _loadingPrivacy = true);
    try {
      final p = await ref.read(profileRepositoryProvider).getPrivacy();
      if (!mounted) return;
      setState(() {
        _privacy = p;
        _loadingPrivacy = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingPrivacy = false);
    }
  }

  Future<void> _updatePrivacy({bool? showOnlineStatus, bool? hidePhoneInSearch}) async {
    if (_savingPrivacy) return;
    final prev = _privacy;
    setState(() {
      _savingPrivacy = true;
      if (prev != null) {
        _privacy = prev.copyWith(
          showOnlineStatus: showOnlineStatus,
          hidePhoneInSearch: hidePhoneInSearch,
        );
      }
    });
    try {
      final fresh = await ref.read(profileRepositoryProvider).updatePrivacy(
            showOnlineStatus: showOnlineStatus,
            hidePhoneInSearch: hidePhoneInSearch,
          );
      if (!mounted) return;
      setState(() => _privacy = fresh);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _privacy = prev);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _savingPrivacy = false);
    }
  }

  Future<void> _revokeSession(DeviceSession session) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Qurilmani chiqarish'),
        content: Text('"${session.deviceName}" qurilmasidagi sessiyani yopmoqchimisiz?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Bekor qilish')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Chiqarish'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final msg = await ref.read(profileRepositoryProvider).revokeSession(session.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      await _loadSessions();
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _revokeAllOtherSessions() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Boshqa qurilmalardan chiqish'),
        content: const Text("Joriy telefoningizdan tashqari barcha boshqa faol qurilmalar tizimdan chiqariladi."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Bekor qilish')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Chiqarish'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final refresh = await ref.read(tokenStorageProvider).refreshToken;
      final msg = await ref.read(profileRepositoryProvider).revokeOtherSessions(refresh);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      await _loadSessions();
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _configurePin({required bool currentlyEnabled}) async {
    if (currentlyEnabled) {
      final choice = await showModalBottomSheet<String>(
        context: context,
        useSafeArea: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (ctx) => SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(PhosphorIconsRegular.key, color: _blue),
                title: const Text("PIN-kodni o'zgartirish"),
                onTap: () => Navigator.pop(ctx, 'change'),
              ),
              ListTile(
                leading: Icon(PhosphorIconsRegular.lockOpen, color: Theme.of(context).colorScheme.error),
                title: Text("Ilova qulfini o'chirish", style: TextStyle(color: Theme.of(context).colorScheme.error)),
                onTap: () => Navigator.pop(ctx, 'disable'),
              ),
            ],
          ),
        ),
      );
      if (choice == 'disable') {
        await ref.read(appLockProvider.notifier).disablePin();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Ilova qulfi o'chirildi")));
        }
        return;
      } else if (choice != 'change') {
        return;
      }
    }

    if (!mounted) return;
    final pinCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    String? error;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('4 xonali PIN-kod'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text("Ilova ochilganda himoya uchun 4 ta raqamli PIN-kod o'rnating."),
              const SizedBox(height: 12),
              TextField(
                controller: pinCtrl,
                obscureText: true,
                maxLength: 4,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(labelText: 'Yangi PIN (4 raqam)', counterText: ''),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: confirmCtrl,
                obscureText: true,
                maxLength: 4,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(labelText: 'PIN ni tasdiqlang', counterText: ''),
              ),
              if (error != null) ...[
                const SizedBox(height: 8),
                Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 12.5)),
              ],
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Bekor qilish')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: _blue),
              onPressed: () {
                if (pinCtrl.text.length != 4) {
                  setDialogState(() => error = "PIN-kod 4 ta raqamdan iborat bo'lishi kerak");
                  return;
                }
                if (pinCtrl.text != confirmCtrl.text) {
                  setDialogState(() => error = 'PIN-kodlar mos kelmadi');
                  return;
                }
                Navigator.pop(ctx, true);
              },
              child: const Text('Saqlash'),
            ),
          ],
        ),
      ),
    );
    if (saved == true) {
      await ref.read(appLockProvider.notifier).setPin(pinCtrl.text);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Ilova PIN-kodi yoqildi")),
        );
      }
    }
    pinCtrl.dispose();
    confirmCtrl.dispose();
  }

  Future<void> _clearCache() async {
    setState(() => _clearingCache = true);
    await ref.read(localCacheProvider).clearAllWithMedia();
    if (!mounted) return;
    _refreshCacheStats();
    setState(() => _clearingCache = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Ilova keshi va vaqtinchalik rasmlar tozalandi")),
    );
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final appLock = ref.watch(appLockProvider);
    final otherCount = _sessions.where((s) => !s.current).length;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F131A) : const Color(0xFFF4F7FC),
      appBar: AppBar(
        title: const Text('Maxfiylik va xavfsizlik'),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _loadAll,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
            children: [
              _SectionTitle('Kirish va parollar', isDark: isDark),
              const SizedBox(height: 8),
              _SecurityCard(
                isDark: isDark,
                children: [
                  ListTile(
                    leading: const _BadgeIcon(icon: PhosphorIconsRegular.key),
                    title: const Text("Parolni o'zgartirish", style: TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: const Text("Joriy qurilmadan chiqmasdan parolni yangilang"),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => context.push('/profile/change-password'),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: _BadgeIcon(
                      icon: appLock.enabled ? PhosphorIconsFill.shieldCheck : PhosphorIconsRegular.shield,
                      color: appLock.enabled ? const Color(0xFF16A34A) : _blue,
                    ),
                    title: const Text('Ilova qulfi (PIN-kod)', style: TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(
                      appLock.enabled
                          ? 'Yoqilgan — ilova ochilishida 4 xonali PIN so\'raladi'
                          : 'Ilovaga kirishda 4 xonali PIN-kod himoyasi',
                    ),
                    trailing: Switch(
                      value: appLock.enabled,
                      activeColor: Colors.white,
                      activeTrackColor: _blue,
                      onChanged: (_) => _configurePin(currentlyEnabled: appLock.enabled),
                    ),
                    onTap: () => _configurePin(currentlyEnabled: appLock.enabled),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(child: _SectionTitle('Faol qurilmalar', isDark: isDark)),
                  if (otherCount > 0)
                    TextButton(
                      onPressed: _revokeAllOtherSessions,
                      child: Text(
                        "Boshqalardan chiqish",
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              _SecurityCard(
                isDark: isDark,
                children: [
                  if (_loadingSessions)
                    const Padding(
                      padding: EdgeInsets.all(20),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_sessionsError != null)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          Text(_sessionsError!),
                          const SizedBox(height: 8),
                          OutlinedButton(onPressed: _loadSessions, child: const Text('Qayta yuklash')),
                        ],
                      ),
                    )
                  else if (_sessions.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text("Faol sessiyalar topilmadi"),
                    )
                  else
                    for (int i = 0; i < _sessions.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      _SessionRow(
                        session: _sessions[i],
                        isDark: isDark,
                        onRevoke: _sessions[i].current ? null : () => _revokeSession(_sessions[i]),
                      ),
                    ],
                ],
              ),
              const SizedBox(height: 18),
              _SectionTitle('Maxfiylik', isDark: isDark),
              const SizedBox(height: 8),
              _SecurityCard(
                isDark: isDark,
                children: [
                  if (_loadingPrivacy)
                    const Padding(
                      padding: EdgeInsets.all(18),
                      child: Center(child: LinearProgressIndicator()),
                    )
                  else ...[
                    SwitchListTile(
                      secondary: const _BadgeIcon(icon: PhosphorIconsRegular.eye),
                      title: const Text('Onlayn va oxirgi faollik', style: TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: const Text("Boshqalarga «Onlayn» va kirish vaqtimni ko'rsatish"),
                      value: _privacy?.showOnlineStatus ?? true,
                      activeColor: Colors.white,
                      activeTrackColor: _blue,
                      onChanged: (v) => _updatePrivacy(showOnlineStatus: v),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      secondary: const _BadgeIcon(icon: PhosphorIconsRegular.phoneSlash),
                      title: const Text('Telefon raqamini yashirish', style: TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: const Text("Qidiruv va profil ko'rishda raqamingiz qisman yashiriladi"),
                      value: _privacy?.hidePhoneInSearch ?? false,
                      activeColor: Colors.white,
                      activeTrackColor: _blue,
                      onChanged: (v) => _updatePrivacy(hidePhoneInSearch: v),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 18),
              _SectionTitle('Kesh va xotira', isDark: isDark),
              const SizedBox(height: 8),
              _SecurityCard(
                isDark: isDark,
                children: [
                  ListTile(
                    leading: const _BadgeIcon(icon: PhosphorIconsRegular.database),
                    title: const Text('Saqlangan kesh ma\'lumotlari', style: TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(
                      "$_cacheKeys ta bo'lim (${_formatBytes(_cacheBytes)}) + rasmlar keshi",
                    ),
                    trailing: FilledButton.tonal(
                      onPressed: _clearingCache ? null : _clearCache,
                      child: _clearingCache
                          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Text('Tozalash'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Theme.of(context).colorScheme.error,
                  side: BorderSide(color: Theme.of(context).colorScheme.error),
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text("Akkauntni o'chirish"),
                      content: const Text("Akkauntingiz va barcha sessiyalaringiz faolsizlantiriladi. Tasdiqlaysizmi?"),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Bekor qilish')),
                        FilledButton(
                          style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text("O'chirish"),
                        ),
                      ],
                    ),
                  );
                  if (ok == true) {
                    await ref.read(authNotifierProvider.notifier).deleteAccount();
                  }
                },
                icon: const Icon(PhosphorIconsRegular.trash, size: 18),
                label: const Text("Akkauntni o'chirish"),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text, {required this.isDark});

  final String text;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w800,
          color: isDark ? Colors.white70 : const Color(0xFF475569),
        ),
      ),
    );
  }
}

class _SecurityCard extends StatelessWidget {
  const _SecurityCard({required this.children, required this.isDark});

  final List<Widget> children;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF151B26) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? Colors.white10 : const Color(0xFFE5ECF6),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: children,
      ),
    );
  }
}

class _BadgeIcon extends StatelessWidget {
  const _BadgeIcon({required this.icon, this.color = const Color(0xFF0B4DBB)});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: isDark ? color.withValues(alpha: 0.2) : color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Icon(icon, size: 20, color: color),
    );
  }
}

class _SessionRow extends StatelessWidget {
  const _SessionRow({
    required this.session,
    required this.isDark,
    this.onRevoke,
  });

  final DeviceSession session;
  final bool isDark;
  final VoidCallback? onRevoke;

  IconData _platformIcon(String p) {
    final lower = p.toLowerCase();
    if (lower.contains('ios') || lower.contains('iphone')) return PhosphorIconsRegular.deviceMobile;
    if (lower.contains('web')) return PhosphorIconsRegular.globe;
    return PhosphorIconsRegular.deviceMobile;
  }

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: _BadgeIcon(
        icon: _platformIcon(session.platform),
        color: session.current ? const Color(0xFF16A34A) : const Color(0xFF0B4DBB),
      ),
      title: Row(
        children: [
          Flexible(
            child: Text(
              session.deviceName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
            ),
          ),
          if (session.current) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFFDCFCE7),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                'Joriy qurilma',
                style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF15803D)),
              ),
            ),
          ],
        ],
      ),
      subtitle: Text(
        '${session.platform} • ${session.ipAddress} • ${Formatters.timeAgo(context, session.lastUsedAt)}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 12, color: isDark ? Colors.white60 : const Color(0xFF64748B)),
      ),
      trailing: onRevoke == null
          ? null
          : IconButton(
              tooltip: 'Chiqarish',
              icon: Icon(PhosphorIconsRegular.signOut, color: Theme.of(context).colorScheme.error, size: 20),
              onPressed: onRevoke,
            ),
    );
  }
}
