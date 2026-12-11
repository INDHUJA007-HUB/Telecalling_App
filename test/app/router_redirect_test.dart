import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:myconnect/app/app.dart';
import 'package:myconnect/app/router.dart';
import 'package:myconnect/core/errors.dart';
import 'package:myconnect/core/result.dart';
import 'package:myconnect/data/providers.dart';
import 'package:myconnect/data/repositories/profile_repository.dart';
import 'package:myconnect/features/auth/application/auth_controller.dart';
import 'package:myconnect/services/session_store.dart';
import 'package:myconnect_api/myconnect_api.dart';

class _MockProfileRepository extends Mock implements ProfileRepository {}

void main() {
  group('authRedirect unit rules', () {
    test('unknown always redirects non-splash locations to /splash', () {
      expect(authRedirect(status: AuthStatus.unknown, location: '/'), '/splash');
      expect(
        authRedirect(status: AuthStatus.unknown, location: '/login'),
        '/splash',
      );
      expect(
        authRedirect(status: AuthStatus.unknown, location: '/splash'),
        isNull,
      );
    });

    test('signedOut allows only /login and /activate', () {
      expect(authRedirect(status: AuthStatus.signedOut, location: '/login'), isNull);
      expect(
        authRedirect(status: AuthStatus.signedOut, location: '/activate'),
        isNull,
      );
      expect(authRedirect(status: AuthStatus.signedOut, location: '/'), '/login');
      expect(
        authRedirect(status: AuthStatus.signedOut, location: '/today'),
        '/login',
      );
    });

    test('signedIn redirects auth routes and / to /today', () {
      expect(
        authRedirect(status: AuthStatus.signedIn, location: '/splash'),
        '/today',
      );
      expect(
        authRedirect(status: AuthStatus.signedIn, location: '/login'),
        '/today',
      );
      expect(
        authRedirect(status: AuthStatus.signedIn, location: '/activate'),
        '/today',
      );
      expect(
        authRedirect(status: AuthStatus.signedIn, location: '/'),
        '/today',
      );
      expect(
        authRedirect(status: AuthStatus.signedIn, location: '/today'),
        isNull,
      );
      expect(
        authRedirect(status: AuthStatus.signedIn, location: '/profile'),
        isNull,
      );
    });
  });

  group('go_router auth guard widget tests', () {
    testWidgets('signedOut user cannot reach /today and can navigate to /activate', (
      WidgetTester tester,
    ) async {
      final sessionStore = MemorySessionStore();
      late ProviderContainer container;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionStoreProvider.overrideWithValue(sessionStore),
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

      container.read(routerProvider).go('/today');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('login_submit_button')), findsOneWidget);

      await tester.tap(find.byKey(const Key('go_to_activate_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('activate_submit_button')), findsOneWidget);
    });

    testWidgets('restores persisted session on startup and signs out from Profile', (
      WidgetTester tester,
    ) async {
      final sessionStore = MemorySessionStore();
      await sessionStore.saveSession(token: 'saved-token', profileId: 'emp_01');

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionStoreProvider.overrideWithValue(sessionStore),
          ],
          child: const MyConnectApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(NavigationBar), findsOneWidget);

      await tester.tap(find.byKey(const Key('profile_avatar_button')));
      await tester.pumpAndSettle();

      expect(find.text('Ananya Verma'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byKey(const Key('profile_sign_out_button')),
        200,
      );
      await tester.tap(find.byKey(const Key('profile_sign_out_button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('login_submit_button')), findsOneWidget);
      expect(await sessionStore.readToken(), isNull);
    });

    testWidgets('401 on startup GET /me clears stored session and redirects to /login', (
      WidgetTester tester,
    ) async {
      final sessionStore = MemorySessionStore();
      await sessionStore.saveSession(token: 'expired-token', profileId: 'emp_01');
      final profileRepo = _MockProfileRepository();

      when(profileRepo.getMe).thenAnswer(
        (_) async => const Failure<Profile>(
          AppError(
            code: AppErrorCode.unauthenticated,
            message: 'Unauthenticated.',
            statusCode: 401,
          ),
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionStoreProvider.overrideWithValue(sessionStore),
            profileRepositoryProvider.overrideWithValue(profileRepo),
          ],
          child: const MyConnectApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('login_submit_button')), findsOneWidget);
      expect(await sessionStore.readToken(), isNull);
    });
  });
}
