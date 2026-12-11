import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/activity/presentation/activity_screen.dart';
import '../features/auth/application/auth_controller.dart';
import '../features/auth/presentation/activation_screen.dart';
import '../features/auth/presentation/login_screen.dart';
import '../features/auth/presentation/splash_screen.dart';
import '../features/calls/presentation/call_status_screen.dart';
import '../features/calls/presentation/outcome_form_screen.dart';
import '../features/customer/presentation/customer_profile_screen.dart';
import '../features/documents/presentation/documents_screen.dart';
import '../features/followups/presentation/follow_up_detail_screen.dart';
import '../features/followups/presentation/followups_screen.dart';
import '../features/inbound/presentation/inbound_alert_screen.dart';
import '../features/leads/presentation/lead_detail_screen.dart';
import '../features/leads/presentation/leads_screen.dart';
import '../features/notifications/presentation/notification_permission_screen.dart';
import '../features/notifications/presentation/oem_push_hint_screen.dart';
import '../features/profile/presentation/profile_screen.dart';
import '../features/telephony/presentation/call_history_screen.dart';
import '../features/today/presentation/today_screen.dart';
import 'app_shell.dart';

/// Pure redirect guard enforcing auth routes per [AuthStatus].
String? authRedirect({
  required AuthStatus status,
  required String location,
}) {
  switch (status) {
    case AuthStatus.unknown:
      return location == '/splash' ? null : '/splash';
    case AuthStatus.signedOut:
      if (location == '/login' || location == '/activate') {
        return null;
      }
      return '/login';
    case AuthStatus.signedIn:
      if (location == '/splash' ||
          location == '/login' ||
          location == '/activate' ||
          location == '/') {
        return '/today';
      }
      return null;
  }
}

/// Application router provider configured with [authRedirect] and the 4-tab shell.
final routerProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouterRefreshNotifier(ref);
  ref.onDispose(refreshNotifier.dispose);

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final status = ref.read(authControllerProvider).status;
      return authRedirect(
        status: status,
        location: state.matchedLocation,
      );
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/activate',
        builder: (context, state) => const ActivationScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AppShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/today',
                builder: (context, state) => const TodayScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/leads',
                builder: (context, state) => const LeadsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/follow-ups',
                builder: (context, state) => const FollowUpsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/activity',
                builder: (context, state) => const ActivityScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/profile',
        builder: (context, state) => const ProfileScreen(),
      ),
      GoRoute(
        path: '/leads/:id',
        builder: (context, state) => LeadDetailScreen(
          leadId: state.pathParameters['id']!,
        ),
      ),
      GoRoute(
        path: '/customers/:id',
        builder: (context, state) => CustomerProfileScreen(
          customerId: state.pathParameters['id']!,
        ),
      ),
      GoRoute(
        path: '/follow-ups/:id',
        builder: (context, state) => FollowUpDetailScreen(
          followUpId: state.pathParameters['id']!,
        ),
      ),
      GoRoute(
        path: '/calls/active',
        builder: (context, state) => const CallStatusScreen(),
      ),
      GoRoute(
        path: '/calls/history',
        builder: (context, state) => const CallHistoryScreen(),
      ),
      GoRoute(
        path: '/calls/:id/outcome',
        builder: (context, state) => OutcomeFormScreen(
          callId: state.pathParameters['id']!,
        ),
      ),
      GoRoute(
        path: '/notifications/permission',
        builder: (context, state) => const NotificationPermissionScreen(),
      ),
      GoRoute(
        path: '/notifications/troubleshoot',
        builder: (context, state) => const OemPushHintScreen(),
      ),
      GoRoute(
        path: '/documents',
        builder: (context, state) => const DocumentsScreen(),
      ),
      GoRoute(
        path: '/inbound/:callId',
        builder: (context, state) => InboundAlertScreen(
          callId: state.pathParameters['callId']!,
        ),
      ),
    ],
  );
});

class _RouterRefreshNotifier extends ChangeNotifier {
  _RouterRefreshNotifier(Ref ref) {
    ref.listen<AuthStatus>(
      authControllerProvider.select((s) => s.status),
      (_, _) => notifyListeners(),
    );
  }
}
