import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:myconnect/app/app.dart';
import 'package:myconnect/core/errors.dart';
import 'package:myconnect/core/result.dart';
import 'package:myconnect/data/providers.dart';
import 'package:myconnect/data/repositories/auth_repository.dart';
import 'package:myconnect/data/repositories/mock_auth_repository.dart';
import 'package:myconnect/services/session_store.dart';
import 'package:myconnect_api/myconnect_api.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

void main() {
  group('LoginScreen', () {
    testWidgets('validates empty fields client-side before calling repository', (
      WidgetTester tester,
    ) async {
      final authRepo = _MockAuthRepository();
      final sessionStore = MemorySessionStore();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionStoreProvider.overrideWithValue(sessionStore),
            authRepositoryProvider.overrideWithValue(authRepo),
          ],
          child: const MyConnectApp(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('login_submit_button')));
      await tester.pump();

      expect(find.text('Enter your email or employee code'), findsOneWidget);
      expect(find.text('Enter your password'), findsOneWidget);
      verifyNever(
        () => authRepo.login(
          employeeIdentifier: any(named: 'employeeIdentifier'),
          password: any(named: 'password'),
          deviceName: any(named: 'deviceName'),
        ),
      );
    });

    testWidgets('displays server VALIDATION_FAILED errors per field', (
      WidgetTester tester,
    ) async {
      final authRepo = _MockAuthRepository();
      final sessionStore = MemorySessionStore();

      when(
        () => authRepo.login(
          employeeIdentifier: 'EMP001',
          password: 'secret-password',
          deviceName: null,
        ),
      ).thenAnswer(
        (_) async => const Failure(
          AppError(
            code: AppErrorCode.validationFailed,
            message: 'Validation failed.',
            details: {
              'fields': {
                'employee_identifier': ['Unknown employee code.'],
                'password': ['Password needs reset.'],
              },
            },
            statusCode: 422,
          ),
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionStoreProvider.overrideWithValue(sessionStore),
            authRepositoryProvider.overrideWithValue(authRepo),
          ],
          child: const MyConnectApp(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('login_identifier_field')),
        'EMP001',
      );
      await tester.enterText(
        find.byKey(const Key('login_password_field')),
        'secret-password',
      );
      await tester.tap(find.byKey(const Key('login_submit_button')));
      await tester.pumpAndSettle();

      expect(find.text('Unknown employee code.'), findsOneWidget);
      expect(find.text('Password needs reset.'), findsOneWidget);
    });

    testWidgets('signs in and navigates to home screen on success', (
      WidgetTester tester,
    ) async {
      final authRepo = _MockAuthRepository();
      final sessionStore = MemorySessionStore();
      final profile = buildMockProfile();

      when(
        () => authRepo.login(
          employeeIdentifier: 'ananya@example.com',
          password: 'password123',
          deviceName: null,
        ),
      ).thenAnswer(
        (_) async => Success(
          AuthActivatePost200Response(
            token: 'token-abc',
            profile: profile,
          ),
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionStoreProvider.overrideWithValue(sessionStore),
            authRepositoryProvider.overrideWithValue(authRepo),
          ],
          child: const MyConnectApp(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('login_identifier_field')),
        'ananya@example.com',
      );
      await tester.enterText(
        find.byKey(const Key('login_password_field')),
        'password123',
      );
      await tester.tap(find.byKey(const Key('login_submit_button')));
      await tester.pumpAndSettle();

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byKey(const Key('profile_avatar_button')), findsOneWidget);
      expect(find.text('Today'), findsWidgets);
    });
  });
}
