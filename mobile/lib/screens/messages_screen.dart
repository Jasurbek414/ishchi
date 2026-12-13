import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../models/chat_models.dart';
import '../state/chat_provider.dart';
import '../state/core_providers.dart';
import '../widgets/app_bottom_nav.dart';
import '../widgets/async_view.dart';
import '../widgets/brand_header.dart';
import '../widgets/user_avatar.dart';

class MessagesScreen extends ConsumerStatefulWidget {
  const MessagesScreen({super.key});

  @override
  ConsumerState<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends ConsumerState<MessagesScreen> {
  final _searchController = TextEditingController();
  int _tabIndex = 0; // 0=Hammasi, 1=Buyurtmalar, 2=Xizmatlar, 3=Arxiv
  bool _onlyUnread = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openNewChatSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _NewChatContactsSheet(
        onPickContact: (contact) async {
          try {
            final thread = await ref.read(chatThreadsProvider.notifier).openThread(
                  peerUserId: contact.userId,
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
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final threadsAsync = ref.watch(chatThreadsProvider);
    final unreadTotal = ref.watch(totalUnreadMessagesProvider);
    final query = _searchController.text.trim().toLowerCase();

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
                tooltip: 'Yangi suhbat boshlash',
                icon: Icon(
                  PhosphorIconsRegular.notePencil,
                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                ),
                onPressed: _openNewChatSheet,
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
          // Search Bar + Unread Filter Toggle
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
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
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: 'Suhbat, foydalanuvchi yoki buyurtma...',
                        hintStyle: TextStyle(
                          fontSize: 13,
                          color: isDark ? Colors.white54 : const Color(0xFF64748B),
                        ),
                        prefixIcon: Icon(
                          PhosphorIconsRegular.magnifyingGlass,
                          size: 18,
                          color: isDark ? Colors.white60 : const Color(0xFF334155),
                        ),
                        suffixIcon: query.isNotEmpty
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
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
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
          const SizedBox(height: 8),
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
                  selected: _tabIndex == 3,
                  onTap: () => setState(() => _tabIndex = 3),
                ),
              ],
            ),
          ),
          // Conversations List
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => ref.read(chatThreadsProvider.notifier).refresh(),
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
                      final matchesName = t.peerName.toLowerCase().contains(query);
                      final matchesPreview = t.lastMessagePreview.toLowerCase().contains(query);
                      final matchesOrder = (t.orderTitle ?? '').toLowerCase().contains(query) ||
                          (t.orderCode ?? '').toLowerCase().contains(query);
                      return matchesName || matchesPreview || matchesOrder;
                    }
                    return true;
                  }).toList();

                  if (filtered.isEmpty) {
                    return ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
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
                                    _tabIndex == 3 ? "Arxivlangan suhbatlar yo'q" : "Hozircha suhbatlar yo'q",
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: isDark ? Colors.white70 : const Color(0xFF334155),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    "Ustalar yoki ish beruvchilar bilan bog'lanish uchun yangi suhbat boshlang.",
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: isDark ? Colors.white54 : const Color(0xFF64748B),
                                    ),
                                  ),
                                  if (_tabIndex != 3) ...[
                                    const SizedBox(height: 16),
                                    FilledButton.icon(
                                      style: FilledButton.styleFrom(
                                        backgroundColor: const Color(0xFF0B4DBB),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                      ),
                                      onPressed: _openNewChatSheet,
                                      icon: const Icon(PhosphorIconsRegular.notePencil, size: 18),
                                      label: const Text('Yangi suhbat boshlash'),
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

                  return ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(0, 4, 0, 16 + bottomNavClearance(context)),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => Divider(
                      height: 1,
                      indent: 84,
                      endIndent: 16,
                      color: isDark ? Colors.white10 : const Color(0xFFF1F5F9),
                    ),
                    itemBuilder: (_, i) {
                      final thread = filtered[i];
                      return _ThreadTile(
                        thread: thread,
                        onTap: () {
                          ref.read(chatThreadsProvider.notifier).markThreadRead(thread.id);
                          context.push('/chat/${thread.id}');
                        },
                        onToggleArchive: () {
                          ref.read(chatThreadsProvider.notifier).toggleArchive(thread.id);
                        },
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ],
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
  });

  final ChatThread thread;
  final VoidCallback onTap;
  final VoidCallback onToggleArchive;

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

class _NewChatContactsSheet extends ConsumerStatefulWidget {
  const _NewChatContactsSheet({required this.onPickContact});

  final ValueChanged<ChatContact> onPickContact;

  @override
  ConsumerState<_NewChatContactsSheet> createState() => _NewChatContactsSheetState();
}

class _NewChatContactsSheetState extends ConsumerState<_NewChatContactsSheet> {
  final _queryController = TextEditingController();
  List<ChatContact> _contacts = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _search('');
  }

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  Future<void> _search(String q) async {
    setState(() => _loading = true);
    try {
      final list = await ref.read(chatRepositoryProvider).searchContacts(q);
      if (mounted) {
        setState(() {
          _contacts = list;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.78),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: isDark ? Colors.white24 : const Color(0xFFCBD5E1),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 14, 20, 10),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Yangi suhbat boshlash',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _queryController,
                onChanged: (v) => _search(v.trim()),
                decoration: const InputDecoration(
                  hintText: 'Ism yoki telefon raqam...',
                  prefixIcon: Icon(PhosphorIconsRegular.magnifyingGlass),
                ),
              ),
            ),
            const SizedBox(height: 10),
            const Divider(height: 1),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _contacts.isEmpty
                      ? const Center(child: Text('Foydalanuvchilar topilmadi'))
                      : ListView.separated(
                          padding: EdgeInsets.fromLTRB(0, 4, 0, MediaQuery.viewInsetsOf(context).bottom + 16),
                          itemCount: _contacts.length,
                          separatorBuilder: (_, __) => const Divider(height: 1, indent: 74),
                          itemBuilder: (_, i) {
                            final c = _contacts[i];
                            return ListTile(
                              leading: UserAvatar(name: c.fullName, url: c.avatarUrl, radius: 22),
                              title: Text(c.fullName, style: const TextStyle(fontWeight: FontWeight.w700)),
                              subtitle: Text(c.subtitle?.isNotEmpty == true ? c.subtitle! : c.phone),
                              trailing: c.online
                                  ? Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFDCFCE7),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: const Text(
                                        'Onlayn',
                                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF15803D)),
                                      ),
                                    )
                                  : null,
                              onTap: () {
                                Navigator.pop(context);
                                widget.onPickContact(c);
                              },
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}
