import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:myconnect/app/app.dart';
import 'package:myconnect/core/errors.dart';
import 'package:myconnect/core/result.dart';
import 'package:myconnect/data/providers.dart';
import 'package:myconnect/data/repositories/mock_auth_repository.dart';
import 'package:myconnect/data/repositories/profile_repository.dart';
import 'package:myconnect/features/today/application/today_controller.dart';
import 'package:myconnect/services/session_store.dart';
import 'package:myconnect_api/myconnect_api.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockProfileRepository extends Mock implements ProfileRepository {}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('todayControllerProvider', () {
    test('loads pending_outcome and sections from mock repository', () async {
      final pendingCall = Call(
        id: 'call_pending_1',
        direction: CallDirection.outbound,
        status: CallStatus.ended,
        customerName: 'Vikram Desai',
        dispositionRequired: true,
      );
      final container = ProviderContainer(
        overrides: [
          profileRepositoryProvider.overrideWithValue(
            MockProfileRepository(pendingOutcome: pendingCall),
          ),
        ],
      );
      addTearDown(container.dispose);

      final today = await container.read(todayControllerProvider.future);
      expect(today.pendingOutcome?.id, 'call_pending_1');
      expect(today.assignedLeads, isNotEmpty);
      expect(today.callbacksDueToday, isNotEmpty);
      expect(today.overdueFollowUps, isNotEmpty);
    });
  });

  group('TodayScreen', () {
    testWidgets('places pending outcome banner first and opens outcome route on tap', (
      WidgetTester tester,
    ) async {
      final sessionStore = MemorySessionStore();
      await sessionStore.saveSession(token: 'mock-token', profileId: 'emp_01');
      final pendingCall = Call(
        id: 'call_pending_7',
        direction: CallDirection.outbound,
        status: CallStatus.ended,
        customerName: 'Meera Iyer',
        counterpartyPhoneMasked: '+91 98••• ••901',
        dispositionRequired: true,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionStoreProvider.overrideWithValue(sessionStore),
            profileRepositoryProvider.overrideWithValue(
              MockProfileRepository(pendingOutcome: pendingCall),
            ),
          ],
          child: const MyConnectApp(),
        ),
      );
      await tester.pumpAndSettle();

      final bannerFinder = find.byKey(const Key('pending_outcome_banner'));
      final leadsHeaderFinder = find.text('Assigned leads');
      final dueHeaderFinder = find.text('Callbacks due today');
      expect(bannerFinder, findsOneWidget);
      expect(leadsHeaderFinder, findsOneWidget);
      expect(dueHeaderFinder, findsOneWidget);

      expect(
        tester.getTopLeft(bannerFinder).dy,
        lessThan(tester.getTopLeft(leadsHeaderFinder).dy),
      );
      expect(
        tester.getTopLeft(leadsHeaderFinder).dy,
        lessThan(tester.getTopLeft(dueHeaderFinder).dy),
      );

      await tester.tap(bannerFinder);
      await tester.pumpAndSettle();
      expect(find.text('Call Outcome'), findsOneWidget);
      expect(find.text('Call #call_pending_7'), findsOneWidget);
    });

    testWidgets('opens lead detail and follow-up detail when tapped', (
      WidgetTester tester,
    ) async {
      final sessionStore = MemorySessionStore();
      await sessionStore.saveSession(token: 'mock-token', profileId: 'emp_01');

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionStoreProvider.overrideWithValue(sessionStore),
          ],
          child: const MyConnectApp(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Aarav Sharma'));
      await tester.pumpAndSettle();
      expect(find.text('Lead Detail'), findsOneWidget);
      expect(find.byKey(const Key('lead_call_button')), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.text('Rohan Kulkarni'), 200);
      await tester.tap(find.text('Rohan Kulkarni'));
      await tester.pumpAndSettle();
      expect(find.text('Follow-up Detail'), findsOneWidget);
      expect(find.byKey(const Key('followup_callback_button')), findsOneWidget);
    });

    testWidgets('shows empty states for each section when lists are empty', (
      WidgetTester tester,
    ) async {
      final sessionStore = MemorySessionStore();
      await sessionStore.saveSession(token: 'mock-token', profileId: 'emp_01');
      final repo = _MockProfileRepository();

      when(repo.getMe).thenAnswer((_) async => Success(buildMockProfile()));
      when(repo.getToday).thenAnswer(
        (_) async => Success(
          Today(
            assignedLeads: const [],
            callbacksDueToday: const [],
            overdueFollowUps: const [],
          ),
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionStoreProvider.overrideWithValue(sessionStore),
            profileRepositoryProvider.overrideWithValue(repo),
          ],
          child: const MyConnectApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('pending_outcome_banner')), findsNothing);
      expect(find.text('No assigned leads right now.'), findsOneWidget);
      expect(find.text('No callbacks due today.'), findsOneWidget);
      expect(find.text('No overdue follow-ups.'), findsOneWidget);
    });

    testWidgets('shows error with retry and refreshes on app resume', (
      WidgetTester tester,
    ) async {
      final sessionStore = MemorySessionStore();
      await sessionStore.saveSession(token: 'mock-token', profileId: 'emp_01');
      final repo = _MockProfileRepository();
      var todayCalls = 0;

      when(repo.getMe).thenAnswer((_) async => Success(buildMockProfile()));
      when(repo.getToday).thenAnswer((_) async {
        todayCalls++;
        if (todayCalls == 1) {
          return const Failure<Today>(
            AppError(
              code: AppErrorCode.network,
              message: 'No internet connection.',
            ),
          );
        }
        return Success(
          Today(
            assignedLeads: const [],
            callbacksDueToday: const [],
            overdueFollowUps: const [],
          ),
        );
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionStoreProvider.overrideWithValue(sessionStore),
            profileRepositoryProvider.overrideWithValue(repo),
          ],
          child: const MyConnectApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No internet connection.'), findsOneWidget);

      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('No assigned leads right now.'), findsOneWidget);
      expect(todayCalls, 2);

      // Resuming the app triggers another GET /me/today refresh.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(todayCalls, 3);
    });
  });
}
