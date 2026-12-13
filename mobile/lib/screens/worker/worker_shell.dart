import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../l10n/l10n_x.dart';
import '../../state/chat_provider.dart';
import '../../widgets/app_bottom_nav.dart';
import '../messages_screen.dart';
import '../profile_screen.dart';
import 'worker_home_screen.dart';
import 'worker_jobs_screen.dart';

class WorkerShell extends ConsumerStatefulWidget {
  const WorkerShell({super.key});

  @override
  ConsumerState<WorkerShell> createState() => _WorkerShellState();
}

class _WorkerShellState extends ConsumerState<WorkerShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final unreadMessages = ref.watch(totalUnreadMessagesProvider);
    final screens = [
      WorkerHomeScreen(onSeeAllJobs: () => setState(() => _index = 1)),
      const WorkerJobsScreen(),
      const MessagesScreen(),
      const ProfileScreen(),
    ];
    final items = [
      NavItem(
        icon: PhosphorIcons.house(),
        activeIcon: PhosphorIcons.house(PhosphorIconsStyle.fill),
        label: context.l10n.homeTabLabel,
      ),
      NavItem(
        icon: PhosphorIcons.listChecks(),
        activeIcon: PhosphorIcons.listChecks(PhosphorIconsStyle.fill),
        label: 'Buyurtmalar',
      ),
      NavItem(
        icon: PhosphorIcons.chatCircleDots(),
        activeIcon: PhosphorIcons.chatCircleDots(PhosphorIconsStyle.fill),
        label: 'Xabarlar',
        badgeCount: unreadMessages,
      ),
      NavItem(
        icon: PhosphorIcons.user(),
        activeIcon: PhosphorIcons.user(PhosphorIconsStyle.fill),
        label: context.l10n.profileTitle,
      ),
    ];

    return Scaffold(
      // The floating pill nav is a frosted-glass shape with gaps around it by
      // design; extendBody lets the actual page content (not a flat scaffold
      // color) show/blur through those gaps instead of a bare rectangle.
      extendBody: true,
      body: IndexedStack(index: _index, children: screens),
      bottomNavigationBar: AppBottomNav(
        currentIndex: _index,
        onTap: (i) => setState(() => _index = i),
        items: items,
      ),
    );
  }
}
