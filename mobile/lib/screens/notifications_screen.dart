import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../models/in_app_notification.dart';
import '../state/in_app_notification_provider.dart';
import '../widgets/brand_header.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  int _filterIndex = 0; // 0=Barchasi, 1=Buyurtmalar, 2=Xabarlar, 3=Tizim

  String _dateGroupLabel(DateTime dt) {
    final local = dt.toLocal();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(local.year, local.month, local.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return 'Bugun';
    if (diff == 1) return 'Kecha';
    return DateFormat('dd.MM.yyyy').format(local);
  }

  ({IconData icon, Color iconColor, Color bgColor}) _visualFor(InAppNotification n, bool isDark) {
    final titleLower = n.title.toLowerCase();
    if (n.type == NotificationType.chat) {
      return (
        icon: PhosphorIconsRegular.chatCircleDots,
        iconColor: const Color(0xFF0B4DBB),
        bgColor: isDark ? const Color(0xFF1E3A8A).withValues(alpha: 0.45) : const Color(0xFFDCE8FD),
      );
    }
    if (titleLower.contains("to'lov") || titleLower.contains('balans')) {
      return (
        icon: PhosphorIconsRegular.wallet,
        iconColor: const Color(0xFF0D9488),
        bgColor: isDark ? const Color(0xFF134E4A).withValues(alpha: 0.45) : const Color(0xFFCCFBF1),
      );
    }
    if (titleLower.contains('baho') || titleLower.contains('reyting')) {
      return (
        icon: PhosphorIconsRegular.star,
        iconColor: const Color(0xFFD97706),
        bgColor: isDark ? const Color(0xFF78350F).withValues(alpha: 0.45) : const Color(0xFFFEF3C7),
      );
    }
    if (n.type == NotificationType.broadcast) {
      return (
        icon: PhosphorIconsRegular.megaphone,
        iconColor: const Color(0xFF7C3AED),
        bgColor: isDark ? const Color(0xFF4C1D95).withValues(alpha: 0.45) : const Color(0xFFEDE9FE),
      );
    }
    if (n.type == NotificationType.application || titleLower.contains('bajarildi')) {
      return (
        icon: PhosphorIconsRegular.checkCircle,
        iconColor: const Color(0xFF16A34A),
        bgColor: isDark ? const Color(0xFF14532D).withValues(alpha: 0.45) : const Color(0xFFDCFCE7),
      );
    }
    if (n.type == NotificationType.job) {
      return (
        icon: PhosphorIconsRegular.briefcase,
        iconColor: const Color(0xFF0B4DBB),
        bgColor: isDark ? const Color(0xFF1E3A8A).withValues(alpha: 0.45) : const Color(0xFFDCE8FD),
      );
    }
    return (
      icon: PhosphorIconsRegular.shieldCheck,
      iconColor: const Color(0xFF0B4DBB),
      bgColor: isDark ? const Color(0xFF1E3A8A).withValues(alpha: 0.45) : const Color(0xFFE0ECFE),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final notifications = ref.watch(inAppNotificationsProvider);

    final totalCount = notifications.length;
    final orderNotifications =
        notifications.where((n) => n.type == NotificationType.job || n.type == NotificationType.application).toList();
    final chatNotifications = notifications.where((n) => n.type == NotificationType.chat).toList();
    final systemNotifications =
        notifications.where((n) => n.type == NotificationType.system || n.type == NotificationType.broadcast).toList();

    final visible = switch (_filterIndex) {
      1 => orderNotifications,
      2 => chatNotifications,
      3 => systemNotifications,
      _ => notifications,
    };

    final unreadCount = notifications.where((n) => !n.isRead).length;

    // Group visible notifications by date label while preserving order.
    final grouped = <String, List<InAppNotification>>{};
    for (final n in visible) {
      final label = _dateGroupLabel(n.createdAt);
      grouped.putIfAbsent(label, () => []).add(n);
    }

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F131A) : Colors.white,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BrandHeader(
            showBell: false,
            trailingActions: [
              IconButton(
                tooltip: 'Orqaga',
                icon: Icon(Icons.close_rounded, color: isDark ? Colors.white : const Color(0xFF0F172A)),
                onPressed: () => Navigator.of(context).pop(),
              ),
              if (notifications.isNotEmpty)
                PopupMenuButton<String>(
                  icon: Icon(Icons.more_vert_rounded, color: isDark ? Colors.white : const Color(0xFF0F172A)),
                  onSelected: (value) {
                    if (value == 'read_all') {
                      ref.read(inAppNotificationsProvider.notifier).markAllAsRead();
                    } else if (value == 'clear_all') {
                      ref.read(inAppNotificationsProvider.notifier).clearAll();
                    }
                  },
                  itemBuilder: (_) => [
                    if (unreadCount > 0)
                      const PopupMenuItem(
                        value: 'read_all',
                        child: Row(
                          children: [
                            Icon(Icons.done_all_rounded, size: 19, color: Color(0xFF0B4DBB)),
                            SizedBox(width: 8),
                            Text("Barchasini o'qilgan qilish"),
                          ],
                        ),
                      ),
                    const PopupMenuItem(
                      value: 'clear_all',
                      child: Row(
                        children: [
                          Icon(Icons.delete_outline_rounded, size: 19, color: Colors.red),
                          SizedBox(width: 8),
                          Text("Hammasini o'chirish"),
                        ],
                      ),
                    ),
                  ],
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Row(
              children: [
                if (Navigator.of(context).canPop()) ...[
                  GestureDetector(
                    onTap: () => Navigator.of(context).pop(),
                    child: Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: Icon(
                        Icons.arrow_back_ios_new_rounded,
                        size: 20,
                        color: isDark ? Colors.white : const Color(0xFF0F172A),
                      ),
                    ),
                  ),
                ],
                Expanded(
                  child: Text(
                    'Bildirishnomalar',
                    style: TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                      color: isDark ? Colors.white : const Color(0xFF0F172A),
                    ),
                  ),
                ),
              ],
            ),
          ),
          // 4 Category Pill Filters
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                _FilterPill(
                  label: 'Barchasi',
                  count: totalCount,
                  selected: _filterIndex == 0,
                  onTap: () => setState(() => _filterIndex = 0),
                ),
                const SizedBox(width: 8),
                _FilterPill(
                  label: 'Buyurtmalar',
                  count: orderNotifications.length,
                  selected: _filterIndex == 1,
                  onTap: () => setState(() => _filterIndex = 1),
                ),
                const SizedBox(width: 8),
                _FilterPill(
                  label: 'Xabarlar',
                  count: chatNotifications.length,
                  selected: _filterIndex == 2,
                  onTap: () => setState(() => _filterIndex = 2),
                ),
                const SizedBox(width: 8),
                _FilterPill(
                  label: 'Tizim',
                  count: systemNotifications.length,
                  selected: _filterIndex == 3,
                  onTap: () => setState(() => _filterIndex = 3),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: SafeArea(
              top: false,
              child: RefreshIndicator(
                onRefresh: () => ref.read(inAppNotificationsProvider.notifier).fetchFromBackend(),
                child: visible.isEmpty
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          SizedBox(
                            height: MediaQuery.sizeOf(context).height * 0.56,
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 32),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 76,
                                      height: 76,
                                      decoration: BoxDecoration(
                                        color: isDark ? const Color(0xFF1A1F29) : const Color(0xFFF1F5F9),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        PhosphorIconsRegular.bellSlash,
                                        size: 36,
                                        color: isDark ? Colors.white38 : const Color(0xFF94A3B8),
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    Text(
                                      "Bildirishnomalar yo'q",
                                      style: TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w700,
                                        color: isDark ? Colors.white : const Color(0xFF0F172A),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      "Yangi buyurtmalar, xabarlar va muhim yangiliklar shu yerda ko'rinadi.",
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: isDark ? Colors.white60 : const Color(0xFF64748B),
                                        fontSize: 13.5,
                                        height: 1.4,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      )
                    : ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                        children: [
                          for (final entry in grouped.entries) ...[
                            Padding(
                              padding: const EdgeInsets.only(top: 8, bottom: 8, left: 2),
                              child: Text(
                                entry.key,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: isDark ? Colors.white60 : const Color(0xFF475569),
                                ),
                              ),
                            ),
                            for (final item in entry.value) ...[
                              _NotificationCard(
                                item: item,
                                visual: _visualFor(item, isDark),
                                onTap: () {
                                  if (!item.isRead) {
                                    ref.read(inAppNotificationsProvider.notifier).markAsRead(item.id);
                                  }
                                  if (item.chatThreadId != null) {
                                    context.push('/chat/${item.chatThreadId}');
                                  } else if (item.jobId != null) {
                                    context.push('/worker/jobs/${item.jobId}');
                                  } else if (item.data['route']?.toString() == '/profile/kyc' ||
                                      item.id.startsWith('kyc_reminder_') ||
                                      (item.data['type']?.toString().startsWith('kyc') ?? false)) {
                                    context.push('/profile/kyc');
                                  }
                                },
                                onDismissed: () {
                                  ref.read(inAppNotificationsProvider.notifier).removeNotification(item.id);
                                },
                              ),
                              const SizedBox(height: 8),
                            ],
                          ],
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

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = selected
        ? const Color(0xFF0B4DBB)
        : (isDark ? const Color(0xFF1A1F29) : const Color(0xFFF3F6FA));
    final textColor = selected ? Colors.white : (isDark ? Colors.white70 : const Color(0xFF334155));

    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: textColor,
                ),
              ),
              if (count > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(
                    color: selected
                        ? Colors.white.withValues(alpha: 0.24)
                        : (isDark ? const Color(0xFF1E3A8A) : const Color(0xFFE0EAFF)),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$count',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: selected ? Colors.white : const Color(0xFF0B4DBB),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({
    required this.item,
    required this.visual,
    required this.onTap,
    required this.onDismissed,
  });

  final InAppNotification item;
  final ({IconData icon, Color iconColor, Color bgColor}) visual;
  final VoidCallback onTap;
  final VoidCallback onDismissed;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = item.isRead
        ? (isDark ? const Color(0xFF161B24) : const Color(0xFFF7F9FC))
        : (isDark ? const Color(0xFF1A2538) : const Color(0xFFEEF4FF));
    final borderColor = item.isRead
        ? (isDark ? Colors.white10 : const Color(0xFFEAEFF7))
        : (isDark ? const Color(0xFF2B4166) : const Color(0xFFD6E5FD));

    return Dismissible(
      key: Key(item.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          color: Colors.red.shade400,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Icon(Icons.delete_outline, color: Colors.white),
      ),
      onDismissed: (_) => onDismissed(),
      child: Material(
        color: cardColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: borderColor),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: visual.bgColor,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(visual.icon, color: visual.iconColor, size: 21),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              item.title,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: isDark ? Colors.white : const Color(0xFF0F172A),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            DateFormat('HH:mm').format(item.createdAt.toLocal()),
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                              color: isDark ? Colors.white54 : const Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Text(
                              item.body,
                              style: TextStyle(
                                fontSize: 13,
                                height: 1.35,
                                color: isDark ? Colors.white70 : const Color(0xFF475569),
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (!item.isRead) ...[
                            const SizedBox(width: 8),
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: Color(0xFF0B4DBB),
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                          const SizedBox(width: 6),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: isDark ? Colors.white54 : const Color(0xFF475569),
                          ),
                        ],
                      ),
                    ],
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
