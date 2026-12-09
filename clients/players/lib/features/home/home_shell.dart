import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/push.dart';
import '../../l10n/app_localizations.dart';
import '../../state.dart';

/// The signed-in app: five tabs (play, my clubs, messages, find a club, profile), each with its own
/// navigation stack. The unread messages badge refreshes every [_unreadEvery].
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  static const _unreadEvery = Duration(seconds: 30);
  Timer? _timer;
  PushService? _push;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(_unreadEvery, (_) => ref.invalidate(unreadCountsProvider));
    _push = PushService(
      register: (token) => ref.read(pushApiProvider).registerDevice(token, _language()),
      // App open: no system notification, just fresh data (badge, lists).
      onForeground: _refresh,
      onOpen: (target) {
        _refresh();
        final route = target.route;
        if (route != null && mounted) context.push(route);
      },
    );
    _push!.start();
  }

  String _language() =>
      ref.read(localeProvider)?.languageCode ?? WidgetsBinding.instance.platformDispatcher.locale.languageCode;

  void _refresh() {
    ref.invalidate(unreadCountsProvider);
    ref.invalidate(conversationsProvider);
    ref.invalidate(announcementsProvider);
    refreshBookings(ref);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _push?.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shell = widget.shell;
    final l10n = AppLocalizations.of(context);
    final pendingInvitations = ref.watch(invitationsProvider).value?.length ?? 0;
    final unread = ref.watch(unreadCountsProvider).value?.total ?? 0;

    return Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: (index) {
          if (index == 2) {
            ref.invalidate(conversationsProvider);
            ref.invalidate(announcementsProvider);
          }
          shell.goBranch(index, initialLocation: index == shell.currentIndex);
        },
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.sports_tennis_outlined),
            selectedIcon: const Icon(Icons.sports_tennis),
            label: l10n.tabPlay,
          ),
          NavigationDestination(
            icon: _withBadge(pendingInvitations, const Icon(Icons.groups_outlined)),
            selectedIcon: _withBadge(pendingInvitations, const Icon(Icons.groups)),
            label: l10n.tabClubs,
          ),
          NavigationDestination(
            icon: _withBadge(unread, const Icon(Icons.forum_outlined)),
            selectedIcon: _withBadge(unread, const Icon(Icons.forum)),
            label: l10n.tabMessages,
          ),
          NavigationDestination(icon: const Icon(Icons.search), label: l10n.tabFind),
          NavigationDestination(
            icon: const Icon(Icons.person_outline),
            selectedIcon: const Icon(Icons.person),
            label: l10n.tabProfile,
          ),
        ],
      ),
    );
  }

  /// Pending invitations on the Clubs tab, selected or not.
  static Widget _withBadge(int count, Widget icon) =>
      Badge(isLabelVisible: count > 0, label: Text('$count'), child: icon);
}
