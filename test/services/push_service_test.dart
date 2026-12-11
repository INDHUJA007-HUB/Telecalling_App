import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:myconnect/app/app.dart';
import 'package:myconnect/app/router.dart';
import 'package:myconnect/core/errors.dart';
import 'package:myconnect/core/result.dart';
import 'package:myconnect/core/services/notification_service.dart';
import 'package:myconnect/core/services/realtime_service.dart';
import 'package:myconnect/data/providers.dart';
import 'package:myconnect/data/repositories/auth_repository.dart';
import 'package:myconnect/data/repositories/call_repository.dart';
import 'package:myconnect/data/repositories/device_repository.dart';
import 'package:myconnect/data/repositories/followup_repository.dart';
import 'package:myconnect/data/repositories/lead_repository.dart';
import 'package:myconnect/data/repositories/profile_repository.dart';
import 'package:myconnect/features/auth/application/auth_controller.dart';
import 'package:myconnect/features/followups/application/followups_controller.dart';
import 'package:myconnect/features/inbound/application/inbound_controller.dart';
import 'package:myconnect/features/leads/application/leads_controller.dart';
import 'package:myconnect/features/today/application/today_controller.dart';
import 'package:myconnect/services/session_store.dart';
import 'package:myconnect_api/myconnect_api.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockDeviceRepository extends Mock implements DeviceRepository {}

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockProfileRepository extends Mock implements ProfileRepository {}

class _MockLeadRepository extends Mock implements LeadRepository {}

class _MockFollowUpRepository extends Mock implements FollowUpRepository {}

class _MockCallRepository extends Mock implements CallRepository {}

class _MockRouter extends Mock implements GoRouter {}

class _MockRealtimeService extends Mock implements RealtimeService {}

class _SpySessionStore implements SessionStore {
  _SpySessionStore({this.token, this.profileId, this.events});

  String? token;
  String? profileId;
  final List<String>? events;

  @override
  Future<String?> readToken() async => token;

  @override
  Future<String?> readProfileId() async => profileId;

  @override
  Future<void> saveSession({
    required String token,
    required String profileId,
  }) async {
    this.token = token;
    this.profileId = profileId;
    events?.add('session:save');
  }

  @override
  Future<void> clear() async {
    token = null;
    profileId = null;
    events?.add('session:clear');
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('NotificationService payload, routing, and token security', () {
    test('never prints full FCM token — summarizes length and first 6 chars only', () {
      const fullToken = 'fcm_live_secret_token_9876543210abcdef';
      final summary = summarizeFcmToken(fullToken);

      expect(summary, contains('len=${fullToken.length}'));
      expect(summary, contains('prefix=fcm_li'));
      expect(summary, isNot(contains(fullToken)));
    });

    test('parses data-only payload and maps all 5 push types to routes and titles', () {
      expect(parsePushPayload({'type': 'lead_assigned'}), isNull);
      expect(parsePushPayload({'id': '123'}), isNull);
      expect(kCallsNotificationChannelId, 'myconnect_calls');

      final cases = <String, String>{
        'lead_assigned': '/leads/rec_1',
        'follow_up_due': '/follow-ups/rec_1',
        'missed_call': '/follow-ups/rec_1',
        'pending_outcome': '/calls/rec_1/outcome',
        'inbound_call': '/inbound/rec_1',
      };

      for (final entry in cases.entries) {
        final payload = parsePushPayload({'type': entry.key, 'id': 'rec_1'});
        expect(payload, isNotNull);
        expect(routeForPushPayload(payload!), entry.value);
        expect(notificationTitleForType(entry.key), isNot('MY CONNECT update'));
      }

      expect(
        routeForPushPayload(const PushPayload(type: 'unknown_type', id: '1')),
        isNull,
      );
    });

    test('foreground message shows local notification even with notification block and routes all 5 types with REST refetch', () async {
      PushPayload? capturedPayload;
      String? capturedTitle;
      String? capturedBody;

      final mockProfileDelegate = MockProfileRepository();
      final mockLeadDelegate = MockLeadRepository();
      final mockFollowUpDelegate = MockFollowUpRepository();

      final profileRepo = _MockProfileRepository();
      final leadRepo = _MockLeadRepository();
      final followUpRepo = _MockFollowUpRepository();
      final callRepo = _MockCallRepository();
      final router = _MockRouter();

      when(() => profileRepo.getMe()).thenAnswer((_) => mockProfileDelegate.getMe());
      when(() => profileRepo.getToday())
          .thenAnswer((_) => mockProfileDelegate.getToday());
      when(() => leadRepo.getLeads(
            query: any(named: 'query'),
            status: any(named: 'status'),
            limit: any(named: 'limit'),
            cursor: any(named: 'cursor'),
          )).thenAnswer((_) => mockLeadDelegate.getLeads());
      when(() => leadRepo.getLeadDetail(any()))
          .thenAnswer((_) => mockLeadDelegate.getLeadDetail('lead_101'));
      when(() => followUpRepo.getFollowUps(
            status: any(named: 'status'),
            limit: any(named: 'limit'),
            cursor: any(named: 'cursor'),
          )).thenAnswer((_) => mockFollowUpDelegate.getFollowUps());
      when(() => callRepo.getCalls(pendingOnly: true, limit: 1)).thenAnswer(
        (_) async => const Success(CursorPage<Call>(items: [], nextCursor: null)),
      );
      when(() => callRepo.getCall(any())).thenAnswer(
        (_) async => const Failure(
          AppError(code: AppErrorCode.notFound, message: 'none', statusCode: 404),
        ),
      );
      when(() => router.push(any())).thenAnswer((_) async => null);

      final fgController = StreamController<RemoteMessage>.broadcast();
      final openedController = StreamController<RemoteMessage>.broadcast();
      final refreshController = StreamController<String>.broadcast();
      addTearDown(() async {
        await fgController.close();
        await openedController.close();
        await refreshController.close();
      });

      final deviceRepo = _MockDeviceRepository();
      when(() => deviceRepo.registerDevice(
            fcmToken: any(named: 'fcmToken'),
            platform: any(named: 'platform'),
          )).thenAnswer((_) async => const Success<void>(null));

      final container = ProviderContainer(
        overrides: [
          sessionStoreProvider.overrideWithValue(
            _SpySessionStore(token: 'bearer_tok', profileId: 'emp_01'),
          ),
          profileRepositoryProvider.overrideWithValue(profileRepo),
          leadRepositoryProvider.overrideWithValue(leadRepo),
          followUpRepositoryProvider.overrideWithValue(followUpRepo),
          callRepositoryProvider.overrideWithValue(callRepo),
          deviceRepositoryProvider.overrideWithValue(deviceRepo),
          routerProvider.overrideWithValue(router),
          realtimeServiceProvider.overrideWith((ref) {
            final rt = _MockRealtimeService();
            when(() => rt.connect(any())).thenAnswer((_) async {});
            when(() => rt.disconnect(clearSessionState: any(named: 'clearSessionState')))
                .thenAnswer((_) async {});
            return rt;
          }),
          notificationServiceProvider.overrideWith((ref) {
            final service = NotificationService(
              ref,
              isLiveModeOverride: true,
              firebaseReadyOverride: true,
              tokenProvider: () async => 'fcm_init_tok_abcdef123456',
              tokenRefreshStream: refreshController.stream,
              foregroundMessageStream: fgController.stream,
              openedAppMessageStream: openedController.stream,
              initialMessageDataProvider: () async => null,
              notificationsEnabledChecker: () async => true,
              localNotificationShower: (_, {payload, required title, required body}) async {
                capturedPayload = payload;
                capturedTitle = title;
                capturedBody = body;
              },
            );
            ref.onDispose(service.dispose);
            return service;
          }),
        ],
      );
      addTearDown(container.dispose);

      // Keep REST providers active so invalidations trigger re-fetches.
      final subToday = container.listen(todayControllerProvider, (_, _) {});
      final subLeads = container.listen(leadsControllerProvider, (_, _) {});
      final subLeadDetail = container.listen(leadDetailProvider('lead_101'), (_, _) {});
      final subFollowUps = container.listen(followUpsControllerProvider, (_, _) {});
      final subInbound =
          container.listen(inboundAlertControllerProvider('call_99'), (_, _) {});
      addTearDown(() {
        subToday.close();
        subLeads.close();
        subLeadDetail.close();
        subFollowUps.close();
        subInbound.close();
      });

      await container.read(authControllerProvider.notifier).restoreSession();
      final push = container.read(notificationServiceProvider);
      await push.initialize();
      await Future<void>.delayed(const Duration(milliseconds: 50));

      verify(() => profileRepo.getToday()).called(1);
      verify(() => leadRepo.getLeadDetail('lead_101')).called(1);
      verify(() => callRepo.getCall('call_99')).called(1);

      // Foreground message with notification block + data payload
      fgController.add(
        const RemoteMessage(
          notification: RemoteNotification(
            title: 'Assigned Lead Alert',
            body: 'Open lead #101',
          ),
          data: {'type': 'lead_assigned', 'id': 'lead_101'},
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(capturedTitle, 'Assigned Lead Alert');
      expect(capturedBody, 'Open lead #101');
      expect(capturedPayload?.type, 'lead_assigned');
      expect(capturedPayload?.id, 'lead_101');
      verify(() => leadRepo.getLeadDetail('lead_101')).called(1);

      // Background/system-tray taps across all 5 push types
      final tapRoutes = <Map<String, String>, String>{
        {'type': 'lead_assigned', 'id': 'lead_101'}: '/leads/lead_101',
        {'type': 'follow_up_due', 'id': 'fu_201'}: '/follow-ups/fu_201',
        {'type': 'missed_call', 'id': 'fu_202'}: '/follow-ups/fu_202',
        {'type': 'pending_outcome', 'id': 'call_77'}: '/calls/call_77/outcome',
        {'type': 'inbound_call', 'id': 'call_99'}: '/inbound/call_99',
      };
      for (final entry in tapRoutes.entries) {
        openedController.add(
          RemoteMessage(
            notification: const RemoteNotification(title: 'Alert'),
            data: entry.key,
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 30));
        verify(() => router.push(entry.value)).called(1);
      }
      verify(() => callRepo.getCalls(pendingOnly: true, limit: 1)).called(1);
      verify(() => callRepo.getCall('call_99')).called(1);
    });

    test('terminated launch tap (getInitialMessage) defers while auth unknown then routes once signed in', () async {
      final mockProfileDelegate = MockProfileRepository();
      final profileRepo = _MockProfileRepository();
      final deviceRepo = _MockDeviceRepository();
      final router = _MockRouter();

      when(() => profileRepo.getMe()).thenAnswer((_) => mockProfileDelegate.getMe());
      when(() => deviceRepo.registerDevice(
            fcmToken: any(named: 'fcmToken'),
            platform: any(named: 'platform'),
          )).thenAnswer((_) async => const Success<void>(null));
      when(() => router.push(any())).thenAnswer((_) async => null);

      final container = ProviderContainer(
        overrides: [
          sessionStoreProvider.overrideWithValue(
            _SpySessionStore(token: 'bearer_tok', profileId: 'emp_01'),
          ),
          profileRepositoryProvider.overrideWithValue(profileRepo),
          deviceRepositoryProvider.overrideWithValue(deviceRepo),
          routerProvider.overrideWithValue(router),
          realtimeServiceProvider.overrideWith((ref) {
            final rt = _MockRealtimeService();
            when(() => rt.connect(any())).thenAnswer((_) async {});
            return rt;
          }),
          notificationServiceProvider.overrideWith((ref) {
            final service = NotificationService(
              ref,
              isLiveModeOverride: true,
              firebaseReadyOverride: true,
              tokenProvider: () async => 'fcm_init_tok_abcdef123456',
              tokenRefreshStream: const Stream<String>.empty(),
              foregroundMessageStream: const Stream<RemoteMessage>.empty(),
              openedAppMessageStream: const Stream<RemoteMessage>.empty(),
              initialMessageDataProvider: () async =>
                  const {'type': 'inbound_call', 'id': 'call_888'},
              notificationsEnabledChecker: () async => true,
              localNotificationShower: (_, {payload, required title, required body}) async {},
            );
            ref.onDispose(service.dispose);
            return service;
          }),
        ],
      );
      addTearDown(container.dispose);

      final push = container.read(notificationServiceProvider);
      await push.initialize();

      // Still AuthStatus.unknown -> must NOT push before splash/auth finishes.
      expect(push.pendingTapPayload?.id, 'call_888');
      verifyNever(() => router.push('/inbound/call_888'));

      await container.read(authControllerProvider.notifier).restoreSession();
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(push.pendingTapPayload, isNull);
      verify(() => router.push('/inbound/call_888')).called(1);
    });

    test('registration on refresh and DELETE /me/devices BEFORE clearing session on logout and 401', () async {
      final events = <String>[];
      final spyStore = _SpySessionStore(
        token: 'tok_active',
        profileId: 'emp_01',
        events: events,
      );
      final deviceRepo = _MockDeviceRepository();
      final authRepo = _MockAuthRepository();
      final profileRepo = _MockProfileRepository();
      final refreshController = StreamController<String>.broadcast();
      addTearDown(refreshController.close);

      when(() => profileRepo.getMe())
          .thenAnswer((_) => MockProfileRepository().getMe());
      when(() => deviceRepo.registerDevice(
            fcmToken: any(named: 'fcmToken'),
            platform: any(named: 'platform'),
          )).thenAnswer((inv) async {
        events.add('device:register:${inv.namedArguments[#fcmToken]}');
        return const Success<void>(null);
      });
      when(() => deviceRepo.removeDevice(fcmToken: any(named: 'fcmToken')))
          .thenAnswer((inv) async {
        events.add('device:delete:${inv.namedArguments[#fcmToken]}');
        return const Success<void>(null);
      });
      when(() => authRepo.logout()).thenAnswer((_) async {
        events.add('auth:logout');
        await spyStore.clear();
        return const Success<void>(null);
      });

      final container = ProviderContainer(
        overrides: [
          sessionStoreProvider.overrideWithValue(spyStore),
          deviceRepositoryProvider.overrideWithValue(deviceRepo),
          authRepositoryProvider.overrideWithValue(authRepo),
          profileRepositoryProvider.overrideWithValue(profileRepo),
          realtimeServiceProvider.overrideWith((ref) {
            final rt = _MockRealtimeService();
            when(() => rt.connect(any())).thenAnswer((_) async {});
            when(() => rt.disconnect(clearSessionState: any(named: 'clearSessionState')))
                .thenAnswer((_) async {});
            return rt;
          }),
          notificationServiceProvider.overrideWith((ref) {
            final service = NotificationService(
              ref,
              isLiveModeOverride: true,
              firebaseReadyOverride: true,
              tokenProvider: () async => 'fcm_tok_initial_123456',
              tokenRefreshStream: refreshController.stream,
              foregroundMessageStream: const Stream<RemoteMessage>.empty(),
              openedAppMessageStream: const Stream<RemoteMessage>.empty(),
              initialMessageDataProvider: () async => null,
              notificationsEnabledChecker: () async => true,
              localNotificationShower: (_, {payload, required title, required body}) async {},
            );
            ref.onDispose(service.dispose);
            return service;
          }),
        ],
      );
      addTearDown(container.dispose);

      await container.read(authControllerProvider.notifier).restoreSession();
      expect(events, contains('device:register:fcm_tok_initial_123456'));

      // Token refresh re-registers via POST /me/devices
      refreshController.add('fcm_tok_refreshed_654321');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(events, contains('device:register:fcm_tok_refreshed_654321'));

      // Logout removes refreshed token BEFORE clearing session / logging out
      events.clear();
      await container.read(authControllerProvider.notifier).logout();
      expect(events, [
        'device:delete:fcm_tok_refreshed_654321',
        'auth:logout',
        'session:clear',
      ]);
      expect(container.read(authControllerProvider).status, AuthStatus.signedOut);

      // 401 expiry: best-effort DELETE /me/devices BEFORE clearing session, never blocks even on failure
      events.clear();
      await spyStore.saveSession(token: 'tok_second', profileId: 'emp_01');
      when(() => deviceRepo.removeDevice(fcmToken: any(named: 'fcmToken')))
          .thenAnswer((_) async {
        events.add('device:delete:401-best-effort');
        return const Failure<void>(
          AppError(
            code: AppErrorCode.unauthenticated,
            message: 'Already expired',
            statusCode: 401,
          ),
        );
      });

      await container.read(authControllerProvider.notifier).restoreSession();
      events.clear();
      await container.read(authControllerProvider.notifier).handleSessionExpired();

      expect(events, [
        'device:delete:401-best-effort',
        'session:clear',
      ]);
      expect(container.read(authControllerProvider).status, AuthStatus.signedOut);
    });

    test('troubleshooting hint triggers once after grace period with no pushes, then stops', () async {
      var now = DateTime.utc(2026, 12, 11, 10, 0, 0);
      final deviceRepo = _MockDeviceRepository();
      when(() => deviceRepo.registerDevice(
            fcmToken: any(named: 'fcmToken'),
            platform: any(named: 'platform'),
          )).thenAnswer((_) async => const Success<void>(null));

      final container = ProviderContainer(
        overrides: [
          sessionStoreProvider.overrideWithValue(
            _SpySessionStore(token: 'bearer_tok', profileId: 'emp_01'),
          ),
          deviceRepositoryProvider.overrideWithValue(deviceRepo),
          notificationServiceProvider.overrideWith((ref) {
            final service = NotificationService(
              ref,
              isLiveModeOverride: true,
              firebaseReadyOverride: true,
              clock: () => now,
              tokenProvider: () async => 'fcm_tok_initial_123456',
              permissionRequester: () async => true,
              notificationsEnabledChecker: () async => true,
              tokenRefreshStream: const Stream<String>.empty(),
              foregroundMessageStream: const Stream<RemoteMessage>.empty(),
              openedAppMessageStream: const Stream<RemoteMessage>.empty(),
              initialMessageDataProvider: () async => null,
              localNotificationShower: (_, {payload, required title, required body}) async {},
            );
            ref.onDispose(service.dispose);
            return service;
          }),
        ],
      );
      addTearDown(container.dispose);

      final push = container.read(notificationServiceProvider);
      await push.requestPermission();

      // Within grace period -> false
      expect(await push.shouldShowPushTroubleshootingHint(), isFalse);

      // Past 2-minute grace period with zero pushes -> true
      now = now.add(const Duration(minutes: 3));
      expect(await push.shouldShowPushTroubleshootingHint(), isTrue);

      // Once marked shown -> false forever
      await push.markPushTroubleshootingHintShown();
      expect(await push.shouldShowPushTroubleshootingHint(), isFalse);

      // Reset shown flag, then receive a foreground push -> stays false
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('oem_push_hint_shown_v1', false);
      await push.handleForegroundData({'type': 'lead_assigned', 'id': 'lead_101'});
      expect(await push.shouldShowPushTroubleshootingHint(), isFalse);
    });

    testWidgets('NotificationPermissionScreen allows, registers POST /me/devices, or opens settings when disabled', (
      WidgetTester tester,
    ) async {
      final deviceRepo = _MockDeviceRepository();
      when(() => deviceRepo.registerDevice(
            fcmToken: any(named: 'fcmToken'),
            platform: any(named: 'platform'),
          )).thenAnswer((_) async => const Success<void>(null));

      var permissionResult = false;
      var openedSettingsCount = 0;

      final sessionStore = _SpySessionStore(token: 'tok_live', profileId: 'emp_01');
      final profileRepo = _MockProfileRepository();
      final callRepo = _MockCallRepository();
      when(() => profileRepo.getMe())
          .thenAnswer((_) => MockProfileRepository().getMe());
      when(() => profileRepo.getToday())
          .thenAnswer((_) => MockProfileRepository().getToday());
      when(() => callRepo.getCalls(pendingOnly: true, limit: 1)).thenAnswer(
        (_) async => const Success(CursorPage<Call>(items: [], nextCursor: null)),
      );

      late ProviderContainer container;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionStoreProvider.overrideWithValue(sessionStore),
            deviceRepositoryProvider.overrideWithValue(deviceRepo),
            profileRepositoryProvider.overrideWithValue(profileRepo),
            callRepositoryProvider.overrideWithValue(callRepo),
            realtimeServiceProvider.overrideWith((ref) {
              final rt = _MockRealtimeService();
              when(() => rt.eventStream).thenAnswer((_) => const Stream.empty());
              when(() => rt.statusStream).thenAnswer((_) => const Stream.empty());
              when(() => rt.connectionStatus)
                  .thenReturn(RealtimeConnectionStatus.disconnected);
              when(() => rt.connect(any())).thenAnswer((_) async {});
              return rt;
            }),
            notificationServiceProvider.overrideWith((ref) {
              final service = NotificationService(
                ref,
                isLiveModeOverride: true,
                firebaseReadyOverride: true,
                tokenProvider: () async => 'fcm_tok_screen_123456',
                permissionRequester: () async => permissionResult,
                notificationsEnabledChecker: () async => permissionResult,
                openSettingsLauncher: () async {
                  openedSettingsCount++;
                  return true;
                },
                tokenRefreshStream: const Stream<String>.empty(),
                foregroundMessageStream: const Stream<RemoteMessage>.empty(),
                openedAppMessageStream: const Stream<RemoteMessage>.empty(),
                initialMessageDataProvider: () async => null,
                localNotificationShower: (_, {payload, required title, required body}) async {},
              );
              ref.onDispose(service.dispose);
              return service;
            }),
          ],
          child: Consumer(
            builder: (context, ref, _) {
              container = ProviderScope.containerOf(context);
              return const MyConnectApp();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Auto-pushed to /notifications/permission since notifications disabled & prompt unseen
      expect(find.text('Never miss an inbound call or callback'), findsOneWidget);
      expect(find.byKey(const Key('notifications_open_settings_button')), findsOneWidget);

      await tester.tap(find.byKey(const Key('notifications_open_settings_button')));
      await tester.pumpAndSettle();
      expect(openedSettingsCount, 1);

      // Now simulate user granting permission & tapping Allow notifications
      permissionResult = true;
      await tester.tap(find.byKey(const Key('notifications_allow_button')));
      await tester.pumpAndSettle();

      verify(() => deviceRepo.registerDevice(
            fcmToken: 'fcm_tok_screen_123456',
            platform: 'android',
          )).called(1);

      // Open OEM push hint screen and verify Vivo/Oppo/Xiaomi guidance + Got it
      container.read(routerProvider).push('/notifications/troubleshoot');
      await tester.pumpAndSettle();

      expect(find.textContaining('Vivo / iQOO'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.textContaining('Oppo / Realme'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.textContaining('Oppo / Realme'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.textContaining('Xiaomi / Redmi'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.textContaining('Xiaomi / Redmi'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byKey(const Key('oem_open_settings_button')),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.byKey(const Key('oem_open_settings_button')));
      await tester.pumpAndSettle();
      expect(openedSettingsCount, 2);

      await tester.scrollUntilVisible(
        find.byKey(const Key('oem_hint_got_it_button')),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.byKey(const Key('oem_hint_got_it_button')));
      await tester.pumpAndSettle();

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('oem_push_hint_shown_v1'), isTrue);
    });
  });
}
