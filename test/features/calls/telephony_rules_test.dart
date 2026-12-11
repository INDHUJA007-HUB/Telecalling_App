import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myconnect/app/app.dart';
import 'package:myconnect/core/errors.dart';
import 'package:myconnect/core/services/realtime_service.dart';
import 'package:myconnect/data/api/dio_client.dart';
import 'package:myconnect/data/providers.dart';
import 'package:myconnect/data/repositories/call_repository.dart';
import 'package:myconnect/data/repositories/live_auth_repository.dart';
import 'package:myconnect/data/repositories/profile_repository.dart';
import 'package:myconnect/features/calls/application/call_controller.dart';
import 'package:myconnect/features/calls/application/outcome_controller.dart';
import 'package:myconnect/features/calls/application/pending_outcome_controller.dart';
import 'package:myconnect/services/session_store.dart';
import 'package:myconnect_api/myconnect_api.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeDioAdapter implements HttpClientAdapter {
  _FakeDioAdapter(this._handler);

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

ResponseBody _json(Object body, [int statusCode = 200]) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Telephony Backend Integration Rules (Fake Dio)', () {
    test(
      'reuses identical client_request_id on retry across all 3 targets and handles 409 both kinds',
      () async {
        final sessionStore = MemorySessionStore();
        final postBodies = <Map<String, dynamic>>[];
        var mode = 'timeout_once';
        var attempts = 0;

        final adapter = _FakeDioAdapter((options) async {
          if (options.method == 'POST' && options.path == '/calls') {
            final raw = options.data;
            final body = raw is String
                ? Map<String, dynamic>.from(jsonDecode(raw) as Map)
                : Map<String, dynamic>.from(raw as Map);
            postBodies.add(body);
            attempts++;

            if (mode == 'timeout_once' && attempts == 1) {
              throw DioException(
                requestOptions: options,
                type: DioExceptionType.receiveTimeout,
              );
            }
            if (mode == '409_disposition') {
              return _json(
                {
                  'error': {
                    'code': 'DISPOSITION_REQUIRED',
                    'message': 'Complete pending call outcome first.',
                    'details': {'pending_call_id': '999'},
                  },
                },
                409,
              );
            }
            if (mode == '409_busy') {
              return _json(
                {
                  'error': {
                    'code': 'EMPLOYEE_BUSY',
                    'message': 'Employee already has an active call.',
                  },
                },
                409,
              );
            }
            return _json(
              {
                'id': '301',
                'direction': 'outbound',
                'status': 'reserved',
                'disposition_required': false,
              },
              attempts == 2 ? 200 : 201,
            );
          }
          throw StateError('Unexpected ${options.method} ${options.path}');
        });

        final api = createMyconnectApi(
          sessionStore: sessionStore,
          baseUrl: 'https://api.test.local/api/v1',
          httpClientAdapter: adapter,
        );

        final container = ProviderContainer(
          overrides: [
            callRepositoryProvider.overrideWithValue(
              LiveCallRepository(callsApi: api.getCallsApi()),
            ),
          ],
        );
        addTearDown(container.dispose);

        final controller = container.read(callControllerProvider.notifier);

        // 1. Timeout then retry same request -> identical client_request_id
        final failed = await controller.startCall(leadId: '101');
        expect(failed.phase, CallPhase.failed);
        expect(failed.canRetrySameRequest, isTrue);

        final retried = await controller.retrySameRequest();
        expect(retried.phase, CallPhase.connecting);
        expect(retried.alreadyExisted, isTrue);
        expect(postBodies[0]['lead_id'], '101');
        expect(postBodies[0]['client_request_id'], postBodies[1]['client_request_id']);

        // 2. Follow-up & manual phone targets
        controller.reset();
        await controller.startCall(followUpId: '202');
        expect(postBodies.last['follow_up_id'], '202');
        expect(postBodies.last['lead_id'], isNull);

        controller.reset();
        await controller.startCall(phone: '+919876543210');
        expect(postBodies.last['phone'], '+919876543210');

        // 3. 409 DISPOSITION_REQUIRED
        mode = '409_disposition';
        final pendingBlocked = await controller.startCall(leadId: '101');
        expect(pendingBlocked.pendingOutcomeCallId, '999');
        expect(pendingBlocked.error?.code, AppErrorCode.dispositionRequired);

        // 4. 409 EMPLOYEE_BUSY
        mode = '409_busy';
        final busyBlocked = await controller.startCall(leadId: '101');
        expect(busyBlocked.phase, CallPhase.failed);
        expect(busyBlocked.error?.code, AppErrorCode.employeeBusy);
      },
    );

    test(
      'maps every backend CallStatus string and maps unknown status to Connecting without crashing',
      () async {
        final sessionStore = MemorySessionStore();
        final statuses = <String>[
          'reserved',
          'connecting',
          'answered',
          'brand_new_telephony_state', // unknown -> stays Connecting safely
          'busy',
          'unanswered',
          'failed',
          'ended',
        ];
        var nextStatus = 'reserved';

        final adapter = _FakeDioAdapter((options) async {
          if (options.method == 'POST' && options.path == '/calls') {
            return _json(
              {
                'id': '401',
                'direction': 'outbound',
                'status': 'reserved',
                'disposition_required': false,
              },
              201,
            );
          }
          if (options.method == 'GET' && options.path == '/calls/401') {
            return _json({
              'id': '401',
              'direction': 'outbound',
              'status': nextStatus,
              'disposition_required': nextStatus == 'ended',
            });
          }
          throw StateError('Unexpected ${options.method} ${options.path}');
        });

        final api = createMyconnectApi(
          sessionStore: sessionStore,
          baseUrl: 'https://api.test.local/api/v1',
          httpClientAdapter: adapter,
        );

        final container = ProviderContainer(
          overrides: [
            callRepositoryProvider.overrideWithValue(
              LiveCallRepository(callsApi: api.getCallsApi()),
            ),
          ],
        );
        addTearDown(container.dispose);

        final controller = container.read(callControllerProvider.notifier);

        for (final wire in statuses) {
          if (!container.read(callControllerProvider).isActive) {
            await controller.startCall(leadId: '101');
          }
          nextStatus = wire;
          await controller.pollOnce();
          final phase = container.read(callControllerProvider).phase;
          final expected = switch (wire) {
            'reserved' ||
            'connecting' ||
            'brand_new_telephony_state' =>
              CallPhase.connecting,
            'answered' => CallPhase.answered,
            'busy' => CallPhase.busy,
            'unanswered' => CallPhase.unanswered,
            'failed' => CallPhase.failed,
            'ended' => CallPhase.ended,
            _ => throw StateError('Unmapped $wire'),
          };
          expect(phase, expected, reason: 'Failed for wire status $wire');
          if (!container.read(callControllerProvider).isActive) {
            controller.reset();
          }
        }
      },
    );

    test(
      'OutcomeController enforces future callback_at, submits PUT /calls/{id}/disposition, and keeps draft on network failure until 200',
      () async {
        final sessionStore = MemorySessionStore();
        var shouldFail = true;
        Map<String, dynamic>? lastSavedBody;

        final adapter = _FakeDioAdapter((options) async {
          if (options.method == 'GET' && options.path == '/calls/505') {
            return _json({
              'id': '505',
              'direction': 'outbound',
              'status': 'ended',
              'disposition_required': true,
            });
          }
          if (options.method == 'PUT' &&
              options.path == '/calls/505/disposition') {
            final raw = options.data;
            lastSavedBody = raw is String
                ? Map<String, dynamic>.from(jsonDecode(raw) as Map)
                : Map<String, dynamic>.from(raw as Map);
            if (shouldFail) {
              throw DioException(
                requestOptions: options,
                type: DioExceptionType.connectionError,
              );
            }
            return _json({
              'id': '505',
              'direction': 'outbound',
              'status': 'ended',
              'disposition_required': false,
              'disposition': lastSavedBody!['disposition'],
              'notes': lastSavedBody!['notes'],
            });
          }
          throw StateError('Unexpected ${options.method} ${options.path}');
        });

        final api = createMyconnectApi(
          sessionStore: sessionStore,
          baseUrl: 'https://api.test.local/api/v1',
          httpClientAdapter: adapter,
        );

        final container = ProviderContainer(
          overrides: [
            callRepositoryProvider.overrideWithValue(
              LiveCallRepository(callsApi: api.getCallsApi()),
            ),
          ],
        );
        addTearDown(container.dispose);

        final sub = container.listen(outcomeControllerProvider('505'), (_, _) {});
        addTearDown(sub.close);
        final notifier = container.read(outcomeControllerProvider('505').notifier);
        await Future<void>.delayed(Duration.zero);

        await notifier.setDisposition(Disposition.callbackRequested);
        await notifier.setNotes('Call back tomorrow morning');

        // Missing callback_at -> validation error locally
        expect(await notifier.save(), isFalse);
        expect(
          container.read(outcomeControllerProvider('505')).error?.fieldErrors['callback_at'],
          isNotEmpty,
        );

        // Set future callback_at, fail network -> draft must survive!
        await notifier.setCallbackAt(
          DateTime.now().toUtc().add(const Duration(hours: 3)),
        );
        expect(await notifier.save(), isFalse);
        expect(
          container.read(outcomeControllerProvider('505')).savedOfflinePendingRetry,
          isTrue,
        );
        final persistedDraft =
            await container.read(outcomeDraftStoreProvider).readDraft('505');
        expect(persistedDraft?.disposition, Disposition.callbackRequested);
        expect(persistedDraft?.notes, 'Call back tomorrow morning');

        // Server recovers -> save succeeds and draft is cleared
        shouldFail = false;
        expect(await notifier.save(), isTrue);
        expect(lastSavedBody?['disposition'], 'callback_requested');
        expect(lastSavedBody?['callback_at'], isNotNull);
        expect(
          await container.read(outcomeDraftStoreProvider).readDraft('505'),
          isNull,
        );
      },
    );

    test(
      'PendingOutcomeController checks GET /calls?disposition=pending on onNetworkReconnect',
      () async {
        final sessionStore = MemorySessionStore();
        final adapter = _FakeDioAdapter((options) async {
          expect(options.uri.queryParameters['disposition'], 'pending');
          return _json({
            'data': [
              {
                'id': '707',
                'direction': 'outbound',
                'status': 'ended',
                'disposition_required': true,
              },
            ],
            'next_cursor': null,
          });
        });

        final api = createMyconnectApi(
          sessionStore: sessionStore,
          baseUrl: 'https://api.test.local/api/v1',
          httpClientAdapter: adapter,
        );
        final container = ProviderContainer(
          overrides: [
            callRepositoryProvider.overrideWithValue(
              LiveCallRepository(callsApi: api.getCallsApi()),
            ),
          ],
        );
        addTearDown(container.dispose);

        await container
            .read(pendingOutcomeControllerProvider.notifier)
            .onNetworkReconnect();

        expect(
          container.read(pendingOutcomeControllerProvider).pendingCall?.id,
          '707',
        );
      },
    );

    testWidgets(
      'Realtime inbound.alert opens /inbound/:callId and renders Unknown caller when unmatched',
      (tester) async {
        final sessionStore = MemorySessionStore();
        await sessionStore.saveSession(token: 'live_tok', profileId: '1');

        final adapter = _FakeDioAdapter((options) async {
          switch (options.path) {
            case '/me':
              return _json({
                'id': '1',
                'name': 'Ananya Verma',
                'role': 'employee',
                'branch': {'id': '1', 'name': 'Mumbai'},
                'extension': '101',
                'availability': 'available',
              });
            case '/me/today':
              return _json({
                'pending_outcome': null,
                'assigned_leads': [],
                'callbacks_due_today': [],
                'overdue_follow_ups': [],
              });
            case '/calls':
              return _json({'data': [], 'next_cursor': null});
            case '/calls/808':
              return _json({
                'id': '808',
                'direction': 'inbound',
                'status': 'connecting',
                'customer_id': null,
                'customer_name': null,
                'counterparty_phone_masked': '+91 98••• ••123',
                'disposition_required': false,
              });
            default:
              throw StateError('Unexpected ${options.method} ${options.path}');
          }
        });

        final api = createMyconnectApi(
          sessionStore: sessionStore,
          baseUrl: 'https://api.test.local/api/v1',
          httpClientAdapter: adapter,
        );

        final container = ProviderContainer(
          overrides: [
            sessionStoreProvider.overrideWithValue(sessionStore),
            isMockModeProvider.overrideWithValue(false),
            authRepositoryProvider.overrideWithValue(
              LiveAuthRepository(
                accountApi: api.getAccountApi(),
                sessionStore: sessionStore,
              ),
            ),
            profileRepositoryProvider.overrideWithValue(
              LiveProfileRepository(
                accountApi: api.getAccountApi(),
                crmApi: api.getCRMApi(),
              ),
            ),
            callRepositoryProvider.overrideWithValue(
              LiveCallRepository(callsApi: api.getCallsApi()),
            ),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MyConnectApp(),
          ),
        );
        await tester.pumpAndSettle();

        container.read(realtimeServiceProvider).handleEvent(
          eventName: 'inbound.alert',
          channelName: 'private-employee.1',
          data: '{"id":"808"}',
        );

        // Allow GoRouter navigation and initial GET /calls/808 without hanging on 2s periodic poll.
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.text('Inbound Call'), findsOneWidget);
        expect(find.text('Unknown caller'), findsOneWidget);
        expect(find.text('+91 98••• ••123'), findsOneWidget);
      },
    );
  });
}
