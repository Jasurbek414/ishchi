import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../models/chat_models.dart';
import '../state/chat_provider.dart';
import '../state/core_providers.dart';
import '../widgets/app_bottom_nav.dart';
import '../widgets/async_view.dart';
import '../widgets/brand_header.dart';
import '../widgets/chat_contacts_sheet.dart';
import '../widgets/chat_peer_profile_sheet.dart';
import '../widgets/chat_typing_label.dart';
import '../widgets/user_avatar.dart';

class MessagesScreen extends ConsumerStatefulWidget {
  const MessagesScreen({super.key});

  @override
  ConsumerState<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends ConsumerState<MessagesScreen> {
  static const double _searchPullThreshold = 42.0;
  static const double _archivePullThreshold = 96.0;

  final _searchController = TextEditingController();
  final _searchFocusNode = FocusNode();
  final _scrollController = ScrollController();

  int _tabIndex = 0; // 0=Hammasi, 1=Buyurtmalar, 2=Xizmatlar, 3=Arxiv
  bool _onlyUnread = false;
  bool _searchVisible = false;
  bool _pointerDown = false;
  double _pullDistance = 0;
  int _pullStage = 0; // 0=idle, 1=open search, 2=open archive

  List<ChatContact> _globalMatches = const [];
  bool _searchingGlobal = false;
  int _globalSearchSeq = 0;

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _hideSearchBar() {
    _searchFocusNode.unfocus();
    _searchController.clear();
    _globalSearchSeq++;
    setState(() {
      _searchVisible = false;
      _onlyUnread = false;
      _globalMatches = const [];
      _searchingGlobal = false;
    });
  }

  void _finishPullGesture() {
    if (!_pointerDown) return;
    _pointerDown = false;
    final stage = _pullStage;
    final pulled = _pullDistance;
    if (pulled == 0 && stage == 0) return;

    if (stage == 2 || pulled >= _archivePullThreshold) {
      ref.read(chatThreadsProvider.notifier).refresh();
      setState(() {
        _tabIndex = 3;
        _pullDistance = 0;
        _pullStage = 0;
      });
      return;
    }

    if (stage == 1 || pulled >= _searchPullThreshold) {
      ref.read(chatThreadsProvider.notifier).refresh();
      setState(() {
        _searchVisible = true;
        _pullDistance = 0;
        _pullStage = 0;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _searchFocusNode.requestFocus();
      });
      return;
    }

    setState(() {
      _pullDistance = 0;
      _pullStage = 0;
    });
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    if (notification is ScrollUpdateNotification) {
      final pixels = notification.metrics.pixels;
      if (_pointerDown && pixels < 0) {
        final pull = (-pixels).clamp(0.0, 160.0);
        final nextStage = pull >= _archivePullThreshold
            ? 2
            : (pull >= _searchPullThreshold ? 1 : 0);
        if (nextStage != _pullStage) {
          if (nextStage == 1) HapticFeedback.selectionClick();
          if (nextStage == 2) HapticFeedback.mediumImpact();
        }
        setState(() {
          _pullDistance = pull;
          _pullStage = nextStage;
        });
      } else {
        if (_pullDistance > 0 && !_pointerDown) {
          setState(() {
            _pullDistance = 0;
            _pullStage = 0;
          });
        }
        if (pixels > 28 &&
            _searchVisible &&
            _searchController.text.trim().isEmpty &&
            !_onlyUnread) {
          _hideSearchBar();
        }
      }
    } else if (notification is ScrollEndNotification) {
      if (!_pointerDown && (_pullDistance > 0 || _pullStage > 0)) {
        setState(() {
          _pullDistance = 0;
          _pullStage = 0;
        });
      }
    }
    return false;
  }

  void _onSearchQueryChanged(String value) {
    setState(() {});
    final trimmed = value.trim();
    final seq = ++_globalSearchSeq;
    if (trimmed.isEmpty) {
      setState(() {
        _globalMatches = const [];
        _searchingGlobal = false;
      });
      return;
    }
    setState(() => _searchingGlobal = true);
    Future<void>.delayed(const Duration(milliseconds: 300), () async {
      if (!mounted || seq != _globalSearchSeq) return;
      try {
        final list = await ref.read(chatRepositoryProvider).searchContacts(trimmed);
        if (!mounted || seq != _globalSearchSeq) return;
        setState(() {
          _globalMatches = list;
          _searchingGlobal = false;
        });
      } catch (_) {
        if (!mounted || seq != _globalSearchSeq) return;
        setState(() => _searchingGlobal = false);
      }
    });
  }

  Future<void> _openChatWithPeer(int peerUserId) async {
    try {
      final thread = await ref.read(chatThreadsProvider.notifier).openThread(
            peerUserId: peerUserId,
            category: ChatCategory.services,
          );
      if (mounted) {
        context.push('/chat/${thread.id}');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  void _openNewChatSheet({int initialTab = 0}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => ChatContactsSheet(
        initialTab: initialTab,
        onPickContact: (contact) => _openChatWithPeer(contact.userId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final threadsAsync = ref.watch(chatThreadsProvider);
    final unreadTotal = ref.watch(totalUnreadMessagesProvider);
    final query = _searchController.text.trim().toLowerCase();
    final showSearchSection = _searchVisible || query.isNotEmpty || _onlyUnread;
    final archivedCount = (threadsAsync.valueOrNull ?? const <ChatThread>[])
        .where((t) => t.archived)
        .length;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F131A) : Colors.white,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BrandHeader(
            trailingActions: [
              if (unreadTotal > 0)
                IconButton(
                  tooltip: "Barchasini o'qilgan deb belgilash",
                  icon: Icon(
                    PhosphorIconsRegular.checks,
                    color: isDark ? const Color(0xFF60A5FA) : const Color(0xFF0B4DBB),
                  ),
                  onPressed: () async {
                    await ref.read(chatThreadsProvider.notifier).markAllRead();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text("Barcha xabarlar o'qilgan deb belgilandi"),
                          duration: Duration(seconds: 2),
                        ),
                      );
                    }
                  },
                ),
              IconButton(
                tooltip: 'Telefon kontaktlari',
                icon: Icon(
                  PhosphorIconsRegular.addressBook,
                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                ),
                onPressed: () => _openNewChatSheet(initialTab: 1),
              ),
              IconButton(
                tooltip: 'Yangi suhbat boshlash',
                icon: Icon(
                  PhosphorIconsRegular.notePencil,
                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                ),
                onPressed: () => _openNewChatSheet(initialTab: 0),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
            child: Row(
              children: [
                Text(
                  'Xabarlar',
                  style: TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                  ),
                ),
                if (unreadTotal > 0) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1E3A8A).withValues(alpha: 0.5) : const Color(0xFFE6EEFD),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '$unreadTotal yangi',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: isDark ? const Color(0xFF93C5FD) : const Color(0xFF0B4DBB),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          // Collapsible Search Bar + Unread Filter Toggle (revealed by pulling down)
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: showSearchSection
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                        child: Row(
                          children: [
                            Expanded(
                              child: Container(
                                height: 44,
                                decoration: BoxDecoration(
                                  color: isDark ? const Color(0xFF1A1F29) : const Color(0xFFF3F6FA),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: isDark ? Colors.white10 : const Color(0xFFE5EAF2),
                                  ),
                                ),
                                child: TextField(
                                  controller: _searchController,
                                  focusNode: _searchFocusNode,
                                  onChanged: _onSearchQueryChanged,
                                  decoration: InputDecoration(
                                    hintText: "@nick, telefon, ism yoki buyurtma...",
                                    hintStyle: TextStyle(
                                      fontSize: 13,
                                      color: isDark ? Colors.white54 : const Color(0xFF64748B),
                                    ),
                                    prefixIcon: Icon(
                                      PhosphorIconsRegular.magnifyingGlass,
                                      size: 18,
                                      color: isDark ? Colors.white60 : const Color(0xFF334155),
                                    ),
                                    suffixIcon: IconButton(
                                      tooltip: query.isNotEmpty ? 'Tozalash' : 'Qidiruvni yopish',
                                      icon: const Icon(Icons.close_rounded, size: 18),
                                      onPressed: () {
                                        if (query.isNotEmpty) {
                                          _searchController.clear();
                                          _onSearchQueryChanged('');
                                        } else {
                                          _hideSearchBar();
                                        }
                                      },
                                    ),
                                    border: InputBorder.none,
                                    enabledBorder: InputBorder.none,
                                    focusedBorder: InputBorder.none,
                                    filled: false,
                                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Material(
                                  color: _onlyUnread ? const Color(0xFF0B4DBB) : const Color(0xFF0B4DBB).withValues(alpha: 0.92),
                                  borderRadius: BorderRadius.circular(14),
                                  child: InkWell(
                                    onTap: () => setState(() => _onlyUnread = !_onlyUnread),
                                    borderRadius: BorderRadius.circular(14),
                                    child: Container(
                                      width: 44,
                                      height: 44,
                                      decoration: _onlyUnread
                                          ? BoxDecoration(
                                              borderRadius: BorderRadius.circular(14),
                                              border: Border.all(color: const Color(0xFF93C5FD), width: 2),
                                            )
                                          : null,
                                      child: Center(
                                        child: Icon(
                                          _onlyUnread ? PhosphorIconsFill.slidersHorizontal : PhosphorIconsRegular.slidersHorizontal,
                                          color: Colors.white,
                                          size: 20,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                if (_onlyUnread)
                                  const Positioned(
                                    right: -2,
                                    top: -2,
                                    child: CircleAvatar(radius: 5, backgroundColor: Color(0xFF22C55E)),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (_onlyUnread)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: ActionChip(
                              avatar: const Icon(Icons.mark_chat_unread_outlined, size: 15, color: Color(0xFF0B4DBB)),
                              label: const Text(
                                "Faqat o'qilmagan xabarlar  ✕",
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF0B4DBB)),
                              ),
                              backgroundColor: isDark ? const Color(0xFF1E3A8A).withValues(alpha: 0.35) : const Color(0xFFEAF1FE),
                              side: BorderSide.none,
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              onPressed: () => setState(() => _onlyUnread = false),
                            ),
                          ),
                        ),
                      const SizedBox(height: 6),
                    ],
                  )
                : const SizedBox.shrink(),
          ),
          // 4 Category Tabs
          Container(
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: isDark ? Colors.white10 : const Color(0xFFE5EAF2),
                  width: 1,
                ),
              ),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _TabChip(
                  label: 'Hammasi',
                  badge: unreadTotal,
                  selected: _tabIndex == 0,
                  onTap: () => setState(() => _tabIndex = 0),
                ),
                _TabChip(
                  label: 'Buyurtmalar',
                  selected: _tabIndex == 1,
                  onTap: () => setState(() => _tabIndex = 1),
                ),
                _TabChip(
                  label: 'Xizmatlar',
                  selected: _tabIndex == 2,
                  onTap: () => setState(() => _tabIndex = 2),
                ),
                _TabChip(
                  label: 'Arxiv',
                  badge: archivedCount,
                  selected: _tabIndex == 3,
                  onTap: () => setState(() => _tabIndex = 3),
                ),
              ],
            ),
          ),
          // Two-stage pull indicator banner (stage 1: search, stage 2: archive)
          if (_pullDistance > 6)
            _PullStageBanner(
              pullDistance: _pullDistance,
              stage: _pullStage,
              searchThreshold: _searchPullThreshold,
              archiveThreshold: _archivePullThreshold,
              isDark: isDark,
            ),
          // Conversations List (2-stage pull from top)
          Expanded(
            child: Listener(
              onPointerDown: (_) {
                _pointerDown = true;
              },
              onPointerUp: (_) => _finishPullGesture(),
              onPointerCancel: (_) => _finishPullGesture(),
              child: NotificationListener<ScrollNotification>(
                onNotification: _handleScrollNotification,
                child: AsyncView(
                  value: threadsAsync,
                  onRetry: () => ref.read(chatThreadsProvider.notifier).refresh(),
                  data: (threads) {
                  final filtered = threads.where((t) {
                    if (_tabIndex == 3) {
                      if (!t.archived) return false;
                    } else {
                      if (t.archived) return false;
                      if (_tabIndex == 1 && t.category != ChatCategory.orders) return false;
                      if (_tabIndex == 2 && t.category != ChatCategory.services) return false;
                    }
                    if (_onlyUnread && t.unreadCount == 0) return false;
                    if (query.isNotEmpty) {
                      final stripped = query.startsWith('@') ? query.substring(1) : query;
                      final digitsQuery = query.replaceAll(RegExp(r'\D+'), '');
                      final matchesName = t.peerName.toLowerCase().contains(query);
                      final matchesUsername = stripped.isNotEmpty &&
                          (t.peerUsername ?? '').toLowerCase().contains(stripped);
                      final matchesPhone = t.peerPhone.toLowerCase().contains(query) ||
                          (digitsQuery.isNotEmpty &&
                              t.peerPhone.replaceAll(RegExp(r'\D+'), '').contains(digitsQuery));
                      final matchesPreview = t.lastMessagePreview.toLowerCase().contains(query);
                      final matchesOrder = (t.orderTitle ?? '').toLowerCase().contains(query) ||
                          (t.orderCode ?? '').toLowerCase().contains(query);
                      return matchesName ||
                          matchesUsername ||
                          matchesPhone ||
                          matchesPreview ||
                          matchesOrder;
                    }
                    return true;
                  }).toList();

                  final existingPeerIds = filtered.map((t) => t.peerUserId).toSet();
                  final extraContacts = query.isEmpty
                      ? const <ChatContact>[]
                      : _globalMatches.where((c) => !existingPeerIds.contains(c.userId)).toList();

                  if (filtered.isEmpty && extraContacts.isEmpty && !_searchingGlobal) {
                    return ListView(
                      controller: _scrollController,
                      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                      children: [
                        SizedBox(
                          height: MediaQuery.sizeOf(context).height * 0.52,
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.all(32),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    PhosphorIconsRegular.chatCircleDots,
                                    size: 52,
                                    color: isDark ? Colors.white30 : const Color(0xFF94A3B8),
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    query.isNotEmpty
                                        ? "Mos foydalanuvchi yoki suhbat topilmadi"
                                        : (_tabIndex == 3 ? "Arxivlangan suhbatlar yo'q" : "Hozircha suhbatlar yo'q"),
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: isDark ? Colors.white70 : const Color(0xFF334155),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    query.isNotEmpty
                                        ? "@nick yoki telefon raqami orqali qidiring yo kontaktlarni oching."
                                        : "Ustalar yoki ish beruvchilar bilan bog'lanish uchun yangi suhbat boshlang.",
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: isDark ? Colors.white54 : const Color(0xFF64748B),
                                    ),
                                  ),
                                  if (_tabIndex != 3) ...[
                                    const SizedBox(height: 16),
                                    Wrap(
                                      spacing: 10,
                                      runSpacing: 8,
                                      alignment: WrapAlignment.center,
                                      children: [
                                        FilledButton.icon(
                                          style: FilledButton.styleFrom(
                                            backgroundColor: const Color(0xFF0B4DBB),
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                          ),
                                          onPressed: () => _openNewChatSheet(initialTab: 0),
                                          icon: const Icon(PhosphorIconsRegular.notePencil, size: 18),
                                          label: const Text('Yangi suhbat'),
                                        ),
                                        OutlinedButton.icon(
                                          style: OutlinedButton.styleFrom(
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                          ),
                                          onPressed: () => _openNewChatSheet(initialTab: 1),
                                          icon: const Icon(PhosphorIconsRegular.addressBook, size: 18),
                                          label: const Text('Kontaktlar'),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  }

                  return ListView(
                    controller: _scrollController,
                    physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                    padding: EdgeInsets.fromLTRB(0, 4, 0, 16 + bottomNavClearance(context)),
                    children: [
                      for (int i = 0; i < filtered.length; i++) ...[
                        _ThreadTile(
                          thread: filtered[i],
                          onTap: () {
                            ref.read(chatThreadsProvider.notifier).markThreadRead(filtered[i].id);
                            context.push('/chat/${filtered[i].id}');
                          },
                          onViewProfile: () {
                            showChatPeerProfileSheet(
                              context,
                              ref,
                              userId: filtered[i].peerUserId,
                              fallbackName: filtered[i].peerName,
                              fallbackAvatarUrl: filtered[i].peerAvatarUrl,
                            );
                          },
                          onToggleArchive: () {
                            ref.read(chatThreadsProvider.notifier).toggleArchive(filtered[i].id);
                          },
                        ),
                        if (i < filtered.length - 1)
                          Divider(
                            height: 1,
                            indent: 84,
                            endIndent: 16,
                            color: isDark ? Colors.white10 : const Color(0xFFF1F5F9),
                          ),
                      ],
                      if (query.isNotEmpty && (_searchingGlobal || extraContacts.isNotEmpty)) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                          child: Row(
                            children: [
                              const Text(
                                "Global qidiruv (@nick / telefon)",
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF0B4DBB),
                                ),
                              ),
                              if (_searchingGlobal) ...[
                                const SizedBox(width: 8),
                                const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                ),
                              ],
                            ],
                          ),
                        ),
                        for (final c in extraContacts)
                          ListTile(
                            onTap: () => _openChatWithPeer(c.userId),
                            leading: GestureDetector(
                              onTap: () => showChatPeerProfileSheet(
                                context,
                                ref,
                                userId: c.userId,
                                fallbackName: c.fullName,
                                fallbackAvatarUrl: c.avatarUrl,
                              ),
                              child: UserAvatar(name: c.fullName, url: c.avatarUrl, radius: 22),
                            ),
                            title: Text(
                              c.fullName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                            ),
                            subtitle: Text(
                              [
                                if ((c.username ?? '').isNotEmpty) '@${c.username}',
                                c.phone,
                                if ((c.subtitle ?? '').isNotEmpty) c.subtitle!,
                              ].join(' • '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: isDark ? Colors.white60 : const Color(0xFF64748B),
                              ),
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: "Profilni ko'rish",
                                  icon: const Icon(PhosphorIconsRegular.userCircle, size: 22, color: Color(0xFF0B4DBB)),
                                  onPressed: () => showChatPeerProfileSheet(
                                    context,
                                    ref,
                                    userId: c.userId,
                                    fallbackName: c.fullName,
                                    fallbackAvatarUrl: c.avatarUrl,
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Xabar yozish',
                                  icon: const Icon(PhosphorIconsRegular.chatText, size: 21, color: Color(0xFF0B4DBB)),
                                  onPressed: () => _openChatWithPeer(c.userId),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ],
                  );
                },
              ),
            ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PullStageBanner extends StatelessWidget {
  const _PullStageBanner({
    required this.pullDistance,
    required this.stage,
    required this.searchThreshold,
    required this.archiveThreshold,
    required this.isDark,
  });

  final double pullDistance;
  final int stage;
  final double searchThreshold;
  final double archiveThreshold;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final height = ((pullDistance - 6) * 0.62).clamp(0.0, 56.0);
    final isArchive = stage == 2;
    final isSearch = stage == 1;

    final Color bg;
    final Color fg;
    final IconData icon;
    final String label;

    if (isArchive) {
      bg = const Color(0xFF0B4DBB);
      fg = Colors.white;
      icon = PhosphorIconsFill.archive;
      label = "Arxiv chatlarni ochish!";
    } else if (isSearch) {
      bg = isDark ? const Color(0xFF1E3A8A).withValues(alpha: 0.45) : const Color(0xFFE6EEFD);
      fg = isDark ? const Color(0xFF93C5FD) : const Color(0xFF0B4DBB);
      icon = PhosphorIconsRegular.magnifyingGlass;
      label = "Qidiruv (arxiv uchun qattiqroq torting)";
    } else {
      bg = isDark ? const Color(0xFF1A1F29) : const Color(0xFFF3F6FA);
      fg = isDark ? Colors.white70 : const Color(0xFF475569);
      icon = PhosphorIconsRegular.arrowDown;
      label = "Qidiruv uchun pastga torting";
    }

    final progress = isArchive
        ? 1.0
        : isSearch
            ? ((pullDistance - searchThreshold) / (archiveThreshold - searchThreshold)).clamp(0.0, 1.0)
            : (pullDistance / searchThreshold).clamp(0.0, 1.0);

    return Container(
      height: height,
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      alignment: Alignment.center,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                value: progress,
                strokeWidth: 2,
                color: fg,
                backgroundColor: fg.withValues(alpha: 0.2),
              ),
            ),
            const SizedBox(width: 8),
            Icon(icon, size: 16, color: fg),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: fg,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TabChip extends StatelessWidget {
  const _TabChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.badge = 0,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int badge;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const activeBlue = Color(0xFF0B4DBB);
    final textColor = selected
        ? (isDark ? const Color(0xFF60A5FA) : activeBlue)
        : (isDark ? Colors.white60 : const Color(0xFF475569));

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    color: textColor,
                  ),
                ),
                if (badge > 0) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0B4DBB),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '$badge',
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
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            height: 2.5,
            width: selected ? 44 : 0,
            decoration: BoxDecoration(
              color: const Color(0xFF0B4DBB),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ],
      ),
    );
  }
}

class _ThreadTile extends StatelessWidget {
  const _ThreadTile({
    required this.thread,
    required this.onTap,
    required this.onToggleArchive,
    required this.onViewProfile,
  });

  final ChatThread thread;
  final VoidCallback onTap;
  final VoidCallback onToggleArchive;
  final VoidCallback onViewProfile;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasUnread = thread.unreadCount > 0;
    final rowBg = hasUnread
        ? (isDark ? const Color(0xFF1A2538) : const Color(0xFFF3F7FD))
        : Colors.transparent;
    final titleColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final subColor = isDark ? Colors.white60 : const Color(0xFF475569);

    return Material(
      color: rowBg,
      child: InkWell(
        onTap: onTap,
        onLongPress: () {
          showModalBottomSheet(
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
                    leading: const Icon(
                      PhosphorIconsRegular.userCircle,
                      color: Color(0xFF0B4DBB),
                    ),
                    title: const Text("Profilni ko'rish"),
                    onTap: () {
                      Navigator.pop(ctx);
                      onViewProfile();
                    },
                  ),
                  ListTile(
                    leading: Icon(
                      thread.archived ? PhosphorIconsRegular.trayArrowUp : PhosphorIconsRegular.archive,
                      color: const Color(0xFF0B4DBB),
                    ),
                    title: Text(thread.archived ? 'Arxivdan chiqarish' : "Arxivga o'tkazish"),
                    onTap: () {
                      Navigator.pop(ctx);
                      onToggleArchive();
                    },
                  ),
                ],
              ),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Stack(
                children: [
                  UserAvatar(name: thread.peerName, url: thread.peerAvatarUrl, radius: 26),
                  if (thread.isOnline)
                    Positioned(
                      right: 1,
                      bottom: 1,
                      child: Container(
                        width: 11,
                        height: 11,
                        decoration: BoxDecoration(
                          color: const Color(0xFF22C55E),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isDark ? const Color(0xFF141820) : Colors.white,
                            width: 2,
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
                        Expanded(
                          child: Text(
                            thread.peerName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                              color: titleColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          thread.timeLabel,
                          style: TextStyle(
                            fontSize: 12,
                            color: hasUnread ? const Color(0xFF0B4DBB) : subColor,
                            fontWeight: hasUnread ? FontWeight.w600 : FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        if (thread.peerTyping)
                          const Expanded(child: ChatTypingLabel(fontSize: 13.5))
                        else ...[
                          if (thread.lastMessageIsImage) ...[
                            Icon(PhosphorIconsRegular.image, size: 15, color: subColor),
                            const SizedBox(width: 5),
                          ] else if (thread.lastMessageIsLocation) ...[
                            Icon(PhosphorIconsRegular.mapPin, size: 15, color: subColor),
                            const SizedBox(width: 5),
                          ] else if (thread.lastMessageFromMe) ...[
                            Icon(
                              thread.lastMessageRead ? Icons.done_all_rounded : Icons.done_rounded,
                              size: 16,
                              color: thread.lastMessageRead ? const Color(0xFF16A34A) : subColor,
                            ),
                            const SizedBox(width: 4),
                          ],
                          Expanded(
                            child: Text(
                              thread.lastMessagePreview.isEmpty
                                  ? (thread.orderTitle ?? 'Suhbat ochildi')
                                  : thread.lastMessagePreview,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                color: hasUnread ? titleColor : subColor,
                                fontWeight: hasUnread ? FontWeight.w500 : FontWeight.w400,
                              ),
                            ),
                          ),
                        ],
                        if (hasUnread) ...[
                          const SizedBox(width: 8),
                          Container(
                            width: 22,
                            height: 22,
                            decoration: const BoxDecoration(
                              color: Color(0xFF0B4DBB),
                              shape: BoxShape.circle,
                            ),
                            child: Center(
                              child: Text(
                                '${thread.unreadCount}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
