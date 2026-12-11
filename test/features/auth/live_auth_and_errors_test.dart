import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myconnect/app/app.dart';
import 'package:myconnect/data/api/dio_client.dart';
import 'package:myconnect/data/providers.dart';
import 'package:myconnect/data/repositories/live_auth_repository.dart';
import 'package:myconnect/data/repositories/profile_repository.dart';
import 'package:myconnect/features/auth/application/auth_controller.dart';
import 'package:myconnect/features/auth/presentation/login_screen.dart';
import 'package:myconnect/services/session_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this._handler);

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

ResponseBody _jsonResponse(
  Object body,
  int statusCode, {
  Map<String, List<String>> extraHeaders = const {},
}) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
      ...extraHeaders,
    },
  );
}

Map<String, dynamic> _sampleProfileJson({String id = '101'}) => {
      'id': id,
      'name': 'Ananya Verma',
      'role': 'employee',
      'branch': {'id': '1', 'name': 'Mumbai Central'},
      'team': {'id': '3', 'name': 'Inbound Sales'},
      'extension': '101',
      'availability': 'available',
      'pending_call_id': null,
    };

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Live Auth, 401 Session Handling & Mock Gate', () {
    test(
      'LiveAuthRepository login saves token to SessionStore and logout clears it',
      () async {
        final sessionStore = MemorySessionStore();
        final adapter = _FakeAdapter((options) async {
          if (options.path.endsWith('/auth/login')) {
            return _jsonResponse(
              {
                'token': 'pat_live_token_123',
                'profile': _sampleProfileJson(),
              },
              200,
            );
          }
          if (options.path.endsWith('/auth/logout')) {
            return _jsonResponse({}, 204);
          }
          throw StateError('Unexpected path ${options.path}');
        });

        final api = createMyconnectApi(
          sessionStore: sessionStore,
          baseUrl: 'https://api.test.local/api/v1',
          httpClientAdapter: adapter,
        );
        final repo = LiveAuthRepository(
          accountApi: api.getAccountApi(),
          sessionStore: sessionStore,
        );

        final loginResult = await repo.login(
          employeeIdentifier: 'EMP101',
          password: 'secret-password',
        );
        expect(loginResult.isSuccess, isTrue);
        expect(await sessionStore.readToken(), 'pat_live_token_123');
        expect(await sessionStore.readProfileId(), '101');

        final logoutResult = await repo.logout();
        expect(logoutResult.isSuccess, isTrue);
        expect(await sessionStore.readToken(), isNull);
        expect(await sessionStore.readProfileId(), isNull);
      },
    );

    testWidgets(
      'LoginScreen renders 401 invalid credentials, 422 per-field errors, 429 retry-after, and network failures',
      (tester) async {
        var scenario = '401';
        final sessionStore = MemorySessionStore();
        final adapter = _FakeAdapter((options) async {
          switch (scenario) {
            case '401':
              return _jsonResponse(
                {
                  'error': {
                    'code': 'UNAUTHENTICATED',
                    'message': 'Invalid credentials.',
                  },
                },
                401,
              );
            case '422':
              return _jsonResponse(
                {
                  'error': {
                    'code': 'VALIDATION_FAILED',
                    'message': 'The given data was invalid.',
                    'details': {
                      'fields': {
                        'employee_identifier': ['Employee code not found.'],
                      },
                    },
                  },
                },
                422,
              );
            case '429':
              return _jsonResponse(
                {
                  'error': {
                    'code': 'RATE_LIMITED',
                    'message': 'Too many attempts.',
                  },
                },
                429,
                extraHeaders: {
                  'retry-after': ['30'],
                },
              );
            default:
              throw DioException(
                requestOptions: options,
                type: DioExceptionType.connectionError,
              );
          }
        });

        final api = createMyconnectApi(
          sessionStore: sessionStore,
          baseUrl: 'https://api.test.local/api/v1',
          httpClientAdapter: adapter,
        );

        await tester.pumpWidget(
          ProviderScope(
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
            ],
            child: const MaterialApp(home: LoginScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('mock_quick_enter_button')), findsNothing);

        await tester.enterText(
          find.byKey(const Key('login_identifier_field')),
          'EMP101',
        );
        await tester.enterText(
          find.byKey(const Key('login_password_field')),
          'wrongpass',
        );

        // 401
        await tester.tap(find.byKey(const Key('login_submit_button')));
        await tester.pumpAndSettle();
        expect(find.text('Invalid credentials.'), findsOneWidget);

        // 422 per-field error
        scenario = '422';
        await tester.tap(find.byKey(const Key('login_submit_button')));
        await tester.pumpAndSettle();
        expect(find.text('Employee code not found.'), findsOneWidget);

        // 429 rate-limited
        scenario = '429';
        await tester.tap(find.byKey(const Key('login_submit_button')));
        await tester.pumpAndSettle();
        expect(
          find.text('Too many requests. Retry after 30s.'),
          findsOneWidget,
        );

        // Network failure
        scenario = 'network';
        await tester.tap(find.byKey(const Key('login_submit_button')));
        await tester.pumpAndSettle();
        expect(find.text('No internet connection.'), findsOneWidget);
      },
    );

    testWidgets(
      'Startup GET /me 401 clears SessionStore and routes to /login once without loops',
      (tester) async {
        final sessionStore = MemorySessionStore();
        await sessionStore.saveSession(
          token: 'expired_token',
          profileId: '101',
        );
        var meCalls = 0;

        final adapter = _FakeAdapter((options) async {
          if (options.path.endsWith('/me')) {
            meCalls++;
            return _jsonResponse(
              {
                'error': {
                  'code': 'UNAUTHENTICATED',
                  'message': 'Unauthenticated.',
                },
              },
              401,
            );
          }
          throw StateError('Unexpected path ${options.path}');
        });

        late ProviderContainer container;
        final api = createMyconnectApi(
          sessionStore: sessionStore,
          baseUrl: 'https://api.test.local/api/v1',
          httpClientAdapter: adapter,
          onUnauthenticated: () =>
              container.read(authControllerProvider.notifier).handleSessionExpired(),
        );

        container = ProviderContainer(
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

        expect(meCalls, 1);
        expect(await sessionStore.readToken(), isNull);
        expect(
          container.read(authControllerProvider).status,
          AuthStatus.signedOut,
        );
        expect(find.text('Sign in'), findsOneWidget);
        expect(find.byKey(const Key('mock_quick_enter_button')), findsNothing);
      },
    );

    testWidgets(
      'One-tap mock shortcut exists ONLY when isMockModeProvider is true',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [isMockModeProvider.overrideWithValue(true)],
            child: const MaterialApp(home: LoginScreen()),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('mock_quick_enter_button')), findsOneWidget);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [isMockModeProvider.overrideWithValue(false)],
            child: const MaterialApp(home: LoginScreen()),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('mock_quick_enter_button')), findsNothing);
      },
    );
  });
}
