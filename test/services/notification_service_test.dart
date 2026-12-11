import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:myconnect/app/router.dart';
import 'package:myconnect/core/result.dart';
import 'package:myconnect/core/services/notification_service.dart';
import 'package:myconnect/data/providers.dart';
import 'package:myconnect/data/repositories/device_repository.dart';
import 'package:myconnect/data/repositories/mock_auth_repository.dart';
import 'package:myconnect/features/auth/application/auth_controller.dart';
import 'package:myconnect/services/session_store.dart';

class _MockDeviceRepository extends Mock implements DeviceRepository {}

class _SignedInAuthController extends AuthController {
  @override
  AuthState build() => AuthState.signedIn(buildMockProfile());
}

void main() {
  group('NotificationService', () {
    test('registers FCM token via DeviceRepository on login / token refresh', () async {
      final deviceRepo = _MockDeviceRepository();
      when(
        () => deviceRepo.registerDevice(
          fcmToken: any(named: 'fcmToken'),
          platform: any(named: 'platform'),
        ),
      ).thenAnswer((_) async => const Success<void>(null));

      final sessionStore = MemorySessionStore();
      await sessionStore.saveSession(token: 'tok_test', profileId: 'emp_01');

      final container = ProviderContainer(
        overrides: [
          sessionStoreProvider.overrideWithValue(sessionStore),
          deviceRepositoryProvider.overrideWithValue(deviceRepo),
        ],
      );
      addTearDown(container.dispose);

      final service = container.read(notificationServiceProvider);
      await service.registerToken('fcm_test_token_123');

      expect(service.currentToken, 'fcm_test_token_123');
      expect(service.registerEndpointPath, '/me/devices');
      verify(
        () => deviceRepo.registerDevice(
          fcmToken: 'fcm_test_token_123',
          platform: any(named: 'platform'),
        ),
      ).called(1);
    });

    test('parses explicit route payloads alongside standard event payloads', () {
      final customPayload = parsePushPayload({'route': '/calls/history'});
      expect(customPayload, isNotNull);
      expect(routeForPushPayload(customPayload!), '/calls/history');

      final explicitOverride = parsePushPayload({
        'type': 'lead_assigned',
        'id': 'lead_99',
        'route': '/leads/lead_99',
      });
      expect(explicitOverride, isNotNull);
      expect(routeForPushPayload(explicitOverride!), '/leads/lead_99');
    });

    testWidgets('notification tap deep-links to target screen via GoRouter', (
      tester,
    ) async {
      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const Scaffold(body: Text('Home')),
          ),
          GoRoute(
            path: '/leads/:id',
            builder: (_, state) =>
                Scaffold(body: Text('Lead ${state.pathParameters['id']}')),
          ),
          GoRoute(
            path: '/calls/:id/outcome',
            builder: (_, state) =>
                Scaffold(body: Text('Outcome ${state.pathParameters['id']}')),
          ),
        ],
      );

      final container = ProviderContainer(
        overrides: [
          routerProvider.overrideWithValue(router),
          authControllerProvider.overrideWith(_SignedInAuthController.new),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      container.read(notificationServiceProvider).handleNotificationTapData({
        'type': 'lead_assigned',
        'id': 'lead_42',
      });
      await tester.pumpAndSettle();
      expect(find.text('Lead lead_42'), findsOneWidget);

      container.read(notificationServiceProvider).handleNotificationTapData({
        'type': 'pending_outcome',
        'id': 'call_88',
      });
      await tester.pumpAndSettle();
      expect(find.text('Outcome call_88'), findsOneWidget);
    });
  });
}
