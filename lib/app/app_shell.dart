import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/services/notification_service.dart';
import '../core/services/realtime_service.dart';
import '../core/widgets/realtime_connection_banner.dart';
import '../features/auth/application/auth_controller.dart';
import '../features/calls/application/pending_outcome_controller.dart';

/// Persistent 4-tab application shell with header avatar opening Profile and
/// pending-outcome recovery checks on start & resume.
class AppShell extends ConsumerStatefulWidget {
  /// Creates an [AppShell].
  const AppShell({
    super.key,
    required this.navigationShell,
  });

  /// Shell navigation state managed by [StatefulShellRoute].
  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell>
    with WidgetsBindingObserver {
  StreamSubscription<RealtimeEvent>? _realtimeSub;
  Timer? _backgroundDisconnectTimer;
  static const Duration backgroundDisconnectDelay = Duration(seconds: 30);
  static const _tabTitles = [
    'Today',
    'My Leads',
    'Follow-ups',
    'Activity',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _realtimeSub =
        ref.read(realtimeServiceProvider).eventStream.listen((event) {
      if (event.eventName != 'inbound.alert' || !mounted) {
        return;
      }
      final callId = event.payload?['id']?.toString().trim();
      if (callId != null && callId.isNotEmpty) {
        context.push('/inbound/$callId');
      }
    });
    Future.microtask(() async {
      await ref
          .read(pendingOutcomeControllerProvider.notifier)
          .checkPending(fromResume: false);
      final push = ref.read(notificationServiceProvider);
      await push.initialize();
      push.flushPendingTapNavigation();
      final userId = ref.read(authControllerProvider).profile?.id;
      if (userId != null) {
        await ref.read(realtimeServiceProvider).connect(userId);
      }
      if (mounted && await push.shouldShowPermissionPrompt()) {
        if (mounted) {
          context.push('/notifications/permission');
        }
      } else if (mounted && await push.shouldShowPushTroubleshootingHint()) {
        if (mounted) {
          context.push('/notifications/troubleshoot');
        }
      }
    });
  }

  @override
  void dispose() {
    _backgroundDisconnectTimer?.cancel();
    _realtimeSub?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final notifier = ref.read(pendingOutcomeControllerProvider.notifier);
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      notifier.noteAppPaused();
      if (state == AppLifecycleState.paused) {
        _backgroundDisconnectTimer?.cancel();
        _backgroundDisconnectTimer = Timer(backgroundDisconnectDelay, () {
          if (mounted) {
            ref.read(realtimeServiceProvider).disconnect();
          }
        });
      }
    } else if (state == AppLifecycleState.resumed) {
      _backgroundDisconnectTimer?.cancel();
      _backgroundDisconnectTimer = null;
      notifier.checkPending(fromResume: true);
      final userId = ref.read(authControllerProvider).profile?.id;
      if (userId != null) {
        ref.read(realtimeServiceProvider).connect(userId);
      }
    }
  }

  void _onDestinationSelected(int index) {
    widget.navigationShell.goBranch(
      index,
      initialLocation: index == widget.navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<PendingOutcomeState>(pendingOutcomeControllerProvider, (
      previous,
      next,
    ) {
      final openId = next.openFormCallId;
      if (openId != null && openId.isNotEmpty) {
        ref
            .read(pendingOutcomeControllerProvider.notifier)
            .consumeOpenFormNavigation();
        context.push('/calls/$openId/outcome');
      }
    });

    final profile = ref.watch(authControllerProvider).profile;
    final currentIndex = widget.navigationShell.currentIndex;
    final title = currentIndex >= 0 && currentIndex < _tabTitles.length
        ? _tabTitles[currentIndex]
        : 'MY CONNECT';

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: IconButton(
              key: const Key('profile_avatar_button'),
              tooltip: 'Profile',
              onPressed: () => context.push('/profile'),
              icon: CircleAvatar(
                radius: 16,
                child: Text(
                  _initials(profile?.name ?? 'MC'),
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          const RealtimeConnectionBanner(),
          Expanded(child: widget.navigationShell),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: currentIndex,
        onDestinationSelected: _onDestinationSelected,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.today_outlined),
            selectedIcon: Icon(Icons.today),
            label: 'Today',
          ),
          NavigationDestination(
            icon: Icon(Icons.people_outline),
            selectedIcon: Icon(Icons.people),
            label: 'My Leads',
          ),
          NavigationDestination(
            icon: Icon(Icons.event_repeat_outlined),
            selectedIcon: Icon(Icons.event_repeat),
            label: 'Follow-ups',
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart_outlined),
            selectedIcon: Icon(Icons.bar_chart),
            label: 'Activity',
          ),
        ],
      ),
    );
  }
}

String _initials(String name) {
  final parts =
      name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) {
    return 'MC';
  }
  if (parts.length == 1) {
    return parts.first[0].toUpperCase();
  }
  return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
}
