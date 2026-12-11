import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:myconnect/app/app.dart';
import 'package:myconnect/core/errors.dart';
import 'package:myconnect/core/result.dart';
import 'package:myconnect/core/services/notification_service.dart';
import 'package:myconnect/core/services/realtime_service.dart';
import 'package:myconnect/data/providers.dart';
import 'package:myconnect/data/repositories/activity_repository.dart';
import 'package:myconnect/data/repositories/call_repository.dart';
import 'package:myconnect/data/repositories/followup_repository.dart';
import 'package:myconnect/data/repositories/lead_repository.dart';
import 'package:myconnect/data/repositories/profile_repository.dart';
import 'package:myconnect/features/activity/application/activity_controller.dart';
import 'package:myconnect/features/followups/application/followups_controller.dart';
import 'package:myconnect/features/inbound/application/inbound_controller.dart';
import 'package:myconnect/features/leads/application/leads_controller.dart';
import 'package:myconnect/features/today/application/today_controller.dart';
import 'package:myconnect/services/session_store.dart';
import 'package:myconnect_api/myconnect_api.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockCallRepository extends Mock implements CallRepository {}

class _MockProfileRepository extends Mock implements ProfileRepository {}

class _MockActivityRepository extends Mock implements ActivityRepository {}

class _MockLeadRepository extends Mock implements LeadRepository {}

class _MockFollowUpRepository extends Mock implements FollowUpRepository {}

class _MockNotificationService extends Mock implements NotificationService {}

class _MockRealtimeService extends Mock implements RealtimeService {}

class _FakeSessionStore implements SessionStore {
  _FakeSessionStore([this._token]);
  String? _token;
  String? _profileId;

  @override
  Future<String?> readToken() async => _token;

  @override
  Future<String?> readProfileId() async => _profileId;

  @override
  Future<void> saveSession({
    required String token,
    required String profileId,
  }) async {
    _token = token;
    _profileId = profileId;
  }

  @override
  Future<void> clear() async {
    _token = null;
    _profileId = null;
  }
}

class _FakeHttpAdapter implements HttpClientAdapter {
  _FakeHttpAdapter(this._handler);

  final Future<ResponseBody> Function(RequestOptions options) _handler;
  final List<RequestOptions> requests = [];

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    requests.add(options);
    return _handler(options);
  }
}

ResponseBody _jsonResponse(Object body, int statusCode) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

class _FakeWebSocket extends Fake implements WebSocket {
  final StreamController<dynamic> _inbound = StreamController<dynamic>();
  final List<Map<String, dynamic>> sentFrames = [];
  bool isClosed = false;
  int closeCount = 0;

  void emitRaw(Object frame) {
    if (!_inbound.isClosed) {
      _inbound.add(frame is String ? frame : jsonEncode(frame));
    }
  }

  Future<void> drop() async {
    await _inbound.close();
  }

  @override
  StreamSubscription<dynamic> listen(
    void Function(dynamic event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return _inbound.stream.listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  void add(Object? data) {
    if (data is String) {
      sentFrames.add(Map<String, dynamic>.from(jsonDecode(data) as Map));
    }
  }

  @override
  Future<void> close([int? code, String? reason]) async {
    isClosed = true;
    closeCount++;
    if (!_inbound.isClosed) {
      await _inbound.close();
    }
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('RealtimeService', () {
    test('builds Reverb URI and parses auth URL and event IDs cleanly', () {
      final wsUri = buildReverbWebSocketUri(
        host: '10.0.2.2',
        port: 8080,
        appKey: 'local-reverb-key',
        useTls: false,
      );
      expect(wsUri.scheme, 'ws');
      expect(wsUri.host, '10.0.2.2');
      expect(wsUri.port, 8080);
      expect(wsUri.path, '/app/local-reverb-key');
      expect(wsUri.queryParameters['protocol'], '7');

      final wssUri = buildReverbWebSocketUri(
        host: 'my-connect-api.onrender.com',
        port: 443,
        appKey: 'prod-key',
        useTls: true,
      );
      expect(wssUri.scheme, 'wss');

      expect(
        broadcastingAuthUrl('https://my-connect-api.onrender.com/api'),
        'https://my-connect-api.onrender.com/broadcasting/auth',
      );
      expect(
        broadcastingAuthUrl('https://my-connect-api.onrender.com/api/v1'),
        'https://my-connect-api.onrender.com/broadcasting/auth',
      );
      expect(parseRealtimeEventId('{"id":"call_42"}'), 'call_42');
      expect(parseRealtimeEventId('bad-json'), isNull);
      expect(parseRealtimeEventId(null), isNull);
    });

    test('invalidates Today, Activity, Leads, FollowUps, and Inbound providers per event', () async {
      final mockProfileDelegate = MockProfileRepository();
      final mockActivityDelegate = MockActivityRepository();
      final mockLeadDelegate = MockLeadRepository();
      final mockFollowUpDelegate = MockFollowUpRepository();

      final profileRepo = _MockProfileRepository();
      final activityRepo = _MockActivityRepository();
      final leadRepo = _MockLeadRepository();
      final followUpRepo = _MockFollowUpRepository();
      final callRepo = _MockCallRepository();

      when(() => profileRepo.getToday())
          .thenAnswer((_) => mockProfileDelegate.getToday());
      when(() => activityRepo.getActivity(range: any(named: 'range')))
          .thenAnswer((inv) => mockActivityDelegate.getActivity(
                range: inv.namedArguments[#range] as String,
              ));
      when(() => leadRepo.getLeads(
            query: any(named: 'query'),
            status: any(named: 'status'),
            limit: any(named: 'limit'),
            cursor: any(named: 'cursor'),
          )).thenAnswer((_) => mockLeadDelegate.getLeads());
      when(() => leadRepo.getLeadDetail(any()))
          .thenAnswer((inv) => mockLeadDelegate.getLeadDetail(inv.positionalArguments.first as String));
      when(() => followUpRepo.getFollowUps(
            status: any(named: 'status'),
            limit: any(named: 'limit'),
            cursor: any(named: 'cursor'),
          )).thenAnswer((_) => mockFollowUpDelegate.getFollowUps());
      when(() => callRepo.getCalls(pendingOnly: true, limit: 1)).thenAnswer(
        (_) async => const Success(CursorPage<Call>(items: [], nextCursor: null)),
      );
      when(() => callRepo.getCall(any())).thenAnswer(
        (inv) async => Failure(
          AppError(
            code: AppErrorCode.notFound,
            message: 'Missing ${inv.positionalArguments.first}',
            statusCode: 404,
          ),
        ),
      );

      final container = ProviderContainer(
        overrides: [
          profileRepositoryProvider.overrideWithValue(profileRepo),
          activityRepositoryProvider.overrideWithValue(activityRepo),
          leadRepositoryProvider.overrideWithValue(leadRepo),
          followUpRepositoryProvider.overrideWithValue(followUpRepo),
          callRepositoryProvider.overrideWithValue(callRepo),
        ],
      );
      addTearDown(container.dispose);

      // Attach listeners so invalidated providers automatically rebuild.
      final subToday = container.listen(todayControllerProvider, (_, _) {});
      final subActivity = container.listen(activityControllerProvider, (_, _) {});
      final subLeads = container.listen(leadsControllerProvider, (_, _) {});
      final subLeadDetail =
          container.listen(leadDetailProvider('lead_101'), (_, _) {});
      final subFollowUps =
          container.listen(followUpsControllerProvider, (_, _) {});
      final subInbound = container.listen(
        inboundAlertControllerProvider('call_in_1'),
        (_, _) {},
      );
      addTearDown(() {
        subToday.close();
        subActivity.close();
        subLeads.close();
        subLeadDetail.close();
        subFollowUps.close();
        subInbound.close();
      });

      final service = container.read(realtimeServiceProvider);
      final emitted = <RealtimeEvent>[];
      final eventSub = service.eventStream.listen(emitted.add);
      addTearDown(eventSub.cancel);

      await Future<void>.delayed(const Duration(milliseconds: 50));

      verify(() => profileRepo.getToday()).called(1);
      verify(() => activityRepo.getActivity(range: any(named: 'range'))).called(1);
      verify(() => leadRepo.getLeads(
            query: any(named: 'query'),
            status: any(named: 'status'),
            limit: any(named: 'limit'),
            cursor: any(named: 'cursor'),
          )).called(1);
      verify(() => leadRepo.getLeadDetail('lead_101')).called(1);
      verify(() => followUpRepo.getFollowUps(
            status: any(named: 'status'),
            limit: any(named: 'limit'),
            cursor: any(named: 'cursor'),
          )).called(1);
      verify(() => callRepo.getCall('call_in_1')).called(1);

      // 1) call.updated -> invalidates Today AND Activity
      service.handleEvent(
        eventName: 'call.updated',
        channelName: 'private-employee.emp_01',
        data: '{"id":"call_1"}',
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
      verify(() => profileRepo.getToday()).called(1);
      verify(() => activityRepo.getActivity(range: any(named: 'range'))).called(1);

      // 2) call.disposition_required -> invalidates Today & checks pending
      service.handleEvent(
        eventName: 'call.disposition_required',
        channelName: 'private-employee.emp_01',
        data: '{"id":"call_77"}',
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
      verify(() => profileRepo.getToday()).called(1);
      verify(() => callRepo.getCalls(pendingOnly: true, limit: 1)).called(1);

      // 3) follow_up.changed -> invalidates Today & FollowUps
      service.handleEvent(
        eventName: 'follow_up.changed',
        channelName: 'private-employee.emp_01',
        data: '{"id":"fu_201"}',
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
      verify(() => profileRepo.getToday()).called(1);
      verify(() => followUpRepo.getFollowUps(
            status: any(named: 'status'),
            limit: any(named: 'limit'),
            cursor: any(named: 'cursor'),
          )).called(1);

      // 4) lead.assigned -> invalidates Today, Leads list, and Lead detail
      service.handleEvent(
        eventName: 'lead.assigned',
        channelName: 'private-employee.emp_01',
        data: '{"id":"lead_101"}',
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
      verify(() => profileRepo.getToday()).called(1);
      verify(() => leadRepo.getLeads(
            query: any(named: 'query'),
            status: any(named: 'status'),
            limit: any(named: 'limit'),
            cursor: any(named: 'cursor'),
          )).called(1);
      verify(() => leadRepo.getLeadDetail('lead_101')).called(1);

      // 5) inbound.alert -> invalidates Today and InboundAlertController
      service.handleEvent(
        eventName: 'inbound.alert',
        channelName: 'private-employee.emp_01',
        data: '{"id":"call_in_1"}',
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
      verify(() => profileRepo.getToday()).called(1);
      verify(() => callRepo.getCall('call_in_1')).called(1);

      expect(emitted.map((e) => e.eventName), [
        'call.updated',
        'call.disposition_required',
        'follow_up.changed',
        'lead.assigned',
        'inbound.alert',
      ]);
    });

    test('authorizes private channel, re-syncs after reconnect, and closes cleanly on logout', () async {
      final profileRepo = _MockProfileRepository();
      final callRepo = _MockCallRepository();
      when(() => profileRepo.getToday())
          .thenAnswer((_) => MockProfileRepository().getToday());
      when(() => callRepo.getCalls(pendingOnly: true, limit: 1)).thenAnswer(
        (_) async => const Success(CursorPage<Call>(items: [], nextCursor: null)),
      );

      final adapter = _FakeHttpAdapter((options) async {
        return _jsonResponse({'auth': 'reverb-key:signed-hmac'}, 200);
      });
      final authDio = Dio()..httpClientAdapter = adapter;

      final sockets = <_FakeWebSocket>[];
      late RealtimeService service;

      final container = ProviderContainer(
        overrides: [
          sessionStoreProvider.overrideWithValue(_FakeSessionStore('tok_secret')),
          profileRepositoryProvider.overrideWithValue(profileRepo),
          callRepositoryProvider.overrideWithValue(callRepo),
          realtimeServiceProvider.overrideWith((ref) {
            service = RealtimeService(
              ref,
              webSocketConnector: (_) async {
                final socket = _FakeWebSocket();
                sockets.add(socket);
                return socket;
              },
              authDio: authDio,
              isConfiguredOverride: true,
              apiBaseOverride: 'https://api.example.com/api/v1',
              disconnectBannerDelay: const Duration(seconds: 4),
              random: Random(0),
            );
            ref.onDispose(service.dispose);
            return service;
          }),
        ],
      );
      addTearDown(container.dispose);

      final subToday = container.listen(todayControllerProvider, (_, _) {});
      addTearDown(subToday.close);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      verify(() => profileRepo.getToday()).called(1);

      service = container.read(realtimeServiceProvider);
      await service.connect('42');
      expect(sockets, hasLength(1));

      sockets.first.emitRaw({
        'event': 'pusher:connection_established',
        'data': jsonEncode({'socket_id': '111.222', 'activity_timeout': 30}),
      });
      for (var i = 0; i < 20 && sockets.first.sentFrames.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }

      expect(service.isConnected, isTrue);
      expect(service.connectionStatus, RealtimeConnectionStatus.connected);
      expect(adapter.requests, hasLength(1));
      expect(
        adapter.requests.first.uri.toString(),
        'https://api.example.com/broadcasting/auth',
      );
      expect(
        adapter.requests.first.headers['Authorization'],
        'Bearer tok_secret',
      );
      expect(sockets.first.sentFrames.first['event'], 'pusher:subscribe');
      expect(
        (sockets.first.sentFrames.first['data'] as Map)['channel'],
        'private-employee.42',
      );

      // Socket drops briefly: banner must NOT appear immediately before 4s.
      await sockets.first.drop();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(service.isConnected, isFalse);
      expect(service.connectionStatus, RealtimeConnectionStatus.connected);

      // Reconnect succeeds via retryNow() (same flow as backoff timer).
      await service.retryNow();
      expect(sockets, hasLength(2));
      sockets.last.emitRaw({
        'event': 'pusher:connection_established',
        'data': jsonEncode({'socket_id': '333.444', 'activity_timeout': 30}),
      });
      for (var i = 0; i < 20 && sockets.last.sentFrames.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(service.isConnected, isTrue);
      expect(service.connectionStatus, RealtimeConnectionStatus.connected);
      verify(() => profileRepo.getToday()).called(1);
      verify(() => callRepo.getCalls(pendingOnly: true, limit: 1)).called(1);

      // Logout closes socket and clears session subscription state.
      await service.disconnect(clearSessionState: true);
      expect(sockets.last.isClosed, isTrue);
      expect(service.isConnected, isFalse);
      expect(service.connectionStatus, RealtimeConnectionStatus.disconnected);
    });

    test('stops without infinite retry when /broadcasting/auth returns 403', () async {
      final adapter = _FakeHttpAdapter((_) async {
        return _jsonResponse({'message': 'Forbidden'}, 403);
      });
      final authDio = Dio()..httpClientAdapter = adapter;
      final sockets = <_FakeWebSocket>[];

      final container = ProviderContainer(
        overrides: [
          sessionStoreProvider.overrideWithValue(_FakeSessionStore('tok_bad')),
          realtimeServiceProvider.overrideWith((ref) {
            final service = RealtimeService(
              ref,
              webSocketConnector: (_) async {
                final socket = _FakeWebSocket();
                sockets.add(socket);
                return socket;
              },
              authDio: authDio,
              isConfiguredOverride: true,
              apiBaseOverride: 'https://api.example.com/api/v1',
              disconnectBannerDelay: Duration.zero,
              random: Random(0),
            );
            ref.onDispose(service.dispose);
            return service;
          }),
        ],
      );
      addTearDown(container.dispose);

      final service = container.read(realtimeServiceProvider);
      await service.connect('42');
      sockets.first.emitRaw({
        'event': 'pusher:connection_established',
        'data': jsonEncode({'socket_id': '111.222', 'activity_timeout': 30}),
      });
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(service.connectionStatus, RealtimeConnectionStatus.disconnected);
      expect(service.isConnected, isFalse);
      expect(sockets.first.isClosed, isTrue);
      expect(sockets.first.sentFrames, isEmpty);

      // Wait longer than initial 2s backoff window; no reconnect should happen.
      await Future<void>.delayed(const Duration(milliseconds: 2200));
      expect(sockets, hasLength(1));
    });

    testWidgets('AppShell disconnects after >30s in background and reconnects on resume', (tester) async {
      final mockNotification = _MockNotificationService();
      final mockRealtime = _MockRealtimeService();
      final profileRepo = _MockProfileRepository();
      final callRepo = _MockCallRepository();
      final mockProfileDelegate = MockProfileRepository();
      final eventController = StreamController<RealtimeEvent>.broadcast();
      final statusController =
          StreamController<RealtimeConnectionStatus>.broadcast();
      addTearDown(() async {
        await eventController.close();
        await statusController.close();
      });

      when(() => mockNotification.initialize()).thenAnswer((_) async {});
      when(() => mockNotification.syncTokenAfterSignIn())
          .thenAnswer((_) async {});
      when(() => mockNotification.flushPendingTapNavigation()).thenReturn(null);
      when(() => mockNotification.shouldShowPermissionPrompt())
          .thenAnswer((_) async => false);
      when(() => mockNotification.shouldShowPushTroubleshootingHint())
          .thenAnswer((_) async => false);
      when(() => mockNotification.areNotificationsEnabled())
          .thenAnswer((_) async => true);

      when(() => mockRealtime.eventStream)
          .thenAnswer((_) => eventController.stream);
      when(() => mockRealtime.statusStream)
          .thenAnswer((_) => statusController.stream);
      when(() => mockRealtime.connectionStatus)
          .thenReturn(RealtimeConnectionStatus.connected);
      when(() => mockRealtime.connect(any())).thenAnswer((_) async {});
      when(() => mockRealtime.disconnect()).thenAnswer((_) async {});
      when(() => mockRealtime.disconnect(clearSessionState: any(named: 'clearSessionState')))
          .thenAnswer((_) async {});

      when(() => profileRepo.getMe())
          .thenAnswer((_) => mockProfileDelegate.getMe());
      when(() => profileRepo.getToday())
          .thenAnswer((_) => mockProfileDelegate.getToday());
      when(() => callRepo.getCalls(pendingOnly: true, limit: 1)).thenAnswer(
        (_) async => const Success(CursorPage<Call>(items: [], nextCursor: null)),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionStoreProvider.overrideWithValue(_FakeSessionStore('tok_1')),
            profileRepositoryProvider.overrideWithValue(profileRepo),
            callRepositoryProvider.overrideWithValue(callRepo),
            notificationServiceProvider.overrideWithValue(mockNotification),
            realtimeServiceProvider.overrideWithValue(mockRealtime),
          ],
          child: const MyConnectApp(),
        ),
      );
      await tester.pumpAndSettle();

      verify(() => mockRealtime.connect('emp_01'))
          .called(greaterThanOrEqualTo(1));
      clearInteractions(mockRealtime);

      // Background for 20s -> under 30s threshold, must NOT disconnect yet.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump(const Duration(seconds: 20));
      verifyNever(() => mockRealtime.disconnect());

      // Cross 30s threshold -> disconnects.
      await tester.pump(const Duration(seconds: 11));
      verify(() => mockRealtime.disconnect()).called(1);

      // Resume -> reconnects for signed-in employee.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      verify(() => mockRealtime.connect('emp_01')).called(1);
    });
  });
}
