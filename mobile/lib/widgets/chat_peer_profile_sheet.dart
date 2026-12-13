import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/api_exception.dart';
import '../models/chat_models.dart';
import '../state/chat_provider.dart';
import '../state/core_providers.dart';
import 'user_avatar.dart';

/// Opens a Telegram-style profile preview bottom sheet for any user found via search, contacts,
/// or chat header, with direct actions to message, call, or view their full worker card.
Future<void> showChatPeerProfileSheet(
  BuildContext context,
  WidgetRef ref, {
  required int userId,
  String? fallbackName,
  String? fallbackAvatarUrl,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _ChatPeerProfileSheet(
      userId: userId,
      fallbackName: fallbackName,
      fallbackAvatarUrl: fallbackAvatarUrl,
    ),
  );
}

class _ChatPeerProfileSheet extends ConsumerStatefulWidget {
  const _ChatPeerProfileSheet({
    required this.userId,
    this.fallbackName,
    this.fallbackAvatarUrl,
  });

  final int userId;
  final String? fallbackName;
  final String? fallbackAvatarUrl;

  @override
  ConsumerState<_ChatPeerProfileSheet> createState() => _ChatPeerProfileSheetState();
}

class _ChatPeerProfileSheetState extends ConsumerState<_ChatPeerProfileSheet> {
  ChatPeerProfile? _profile;
  bool _loading = true;
  bool _openingChat = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await ref.read(chatRepositoryProvider).getPeerProfile(widget.userId);
      if (mounted) {
        setState(() {
          _profile = res;
          _loading = false;
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  Future<void> _openChat() async {
    setState(() => _openingChat = true);
    try {
      final thread = await ref.read(chatRepositoryProvider).openThread(
            peerUserId: widget.userId,
            category: ChatCategory.services,
          );
      ref.invalidate(chatThreadsProvider);
      if (mounted) {
        Navigator.pop(context);
        context.push('/chat/${thread.id}');
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _openingChat = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final profile = _profile;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
        child: _loading
            ? SizedBox(
                height: 220,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      UserAvatar(
                        name: widget.fallbackName ?? 'Foydalanuvchi',
                        url: widget.fallbackAvatarUrl,
                        radius: 34,
                      ),
                      const SizedBox(height: 16),
                      const CircularProgressIndicator(),
                    ],
                  ),
                ),
              )
            : _error != null || profile == null
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error ?? 'Profil topilmadi'),
                        const SizedBox(height: 12),
                        FilledButton(onPressed: _load, child: const Text('Qayta urinish')),
                      ],
                    ),
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 38,
                          height: 4,
                          margin: const EdgeInsets.only(bottom: 14),
                          decoration: BoxDecoration(
                            color: isDark ? Colors.white24 : const Color(0xFFCBD5E1),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          Stack(
                            children: [
                              UserAvatar(
                                name: profile.fullName,
                                url: profile.avatarUrl,
                                radius: 34,
                              ),
                              if (profile.online)
                                Positioned(
                                  right: 1,
                                  bottom: 1,
                                  child: Container(
                                    width: 14,
                                    height: 14,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF22C55E),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: isDark ? const Color(0xFF141820) : Colors.white,
                                        width: 2.5,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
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
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                                      ),
                                    ),
                                    if (profile.verified) ...[
                                      const SizedBox(width: 5),
                                      const Icon(Icons.verified_rounded, size: 18, color: Color(0xFF0B4DBB)),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 2),
                                if (profile.username != null && profile.username!.isNotEmpty)
                                  Text(
                                    '@${profile.username}',
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF0B4DBB),
                                    ),
                                  ),
                                Text(
                                  profile.phone,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: isDark ? Colors.white60 : const Color(0xFF64748B),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          _InfoChip(
                            icon: profile.role == 'WORKER'
                                ? PhosphorIconsRegular.hardHat
                                : PhosphorIconsRegular.briefcase,
                            label: profile.role == 'WORKER' ? 'Ishchi / Usta' : 'Ish beruvchi',
                          ),
                          if (profile.regionName != null)
                            _InfoChip(
                              icon: PhosphorIconsRegular.mapPin,
                              label: [
                                profile.regionName,
                                if (profile.districtName != null) profile.districtName,
                              ].join(', '),
                            ),
                          if (profile.ratingCount > 0 && profile.ratingAverage != null)
                            _InfoChip(
                              icon: Icons.star_rounded,
                              label: '${profile.ratingAverage!.toStringAsFixed(1)} (${profile.ratingCount})',
                              iconColor: const Color(0xFFF59E0B),
                            ),
                          if (profile.experienceYears != null && profile.experienceYears! > 0)
                            _InfoChip(
                              icon: PhosphorIconsRegular.medal,
                              label: '${profile.experienceYears} yil tajriba',
                            ),
                        ],
                      ),
                      if (profile.professions.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text(
                          profile.professions.join(' · '),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF0B4DBB),
                          ),
                        ),
                      ],
                      if (profile.about != null && profile.about!.trim().isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text(
                          profile.about!.trim(),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.35,
                            color: isDark ? Colors.white70 : const Color(0xFF475569),
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          if (profile.phone.isNotEmpty) ...[
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => launchUrl(Uri.parse('tel:${profile.phone}')),
                                icon: const Icon(PhosphorIconsRegular.phone, size: 18),
                                label: const Text("Qo'ng'iroq"),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size.fromHeight(46),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                          ],
                          Expanded(
                            flex: 2,
                            child: FilledButton.icon(
                              onPressed: _openingChat ? null : _openChat,
                              icon: _openingChat
                                  ? const SizedBox(
                                      width: 17,
                                      height: 17,
                                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                    )
                                  : const Icon(PhosphorIconsRegular.chatCircleDots, size: 19),
                              label: const Text('Xabar yozish'),
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFF0B4DBB),
                                minimumSize: const Size.fromHeight(46),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.icon, required this.label, this.iconColor});

  final IconData icon;
  final String label;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: iconColor ?? const Color(0xFF0B4DBB)),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: isDark ? Colors.white : const Color(0xFF334155),
            ),
          ),
        ],
      ),
    );
  }
}
