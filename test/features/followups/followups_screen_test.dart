import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:myconnect/app/app.dart';
import 'package:myconnect/app/router.dart';
import 'package:myconnect/core/errors.dart';
import 'package:myconnect/core/formatters.dart';
import 'package:myconnect/core/result.dart';
import 'package:myconnect/data/providers.dart';
import 'package:myconnect/data/repositories/call_repository.dart';
import 'package:myconnect/data/repositories/followup_repository.dart';
import 'package:myconnect/features/followups/application/followups_controller.dart';
import 'package:myconnect/services/session_store.dart';
import 'package:myconnect_api/myconnect_api.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockCallRepository extends Mock implements CallRepository {}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('groupFollowUps', () {
    test('buckets overdue, today (IST), and upcoming tasks accurately', () {
      // 2026-12-10T06:00:00Z = 2026-12-10 11:30 AM IST.
      final nowUtc = DateTime.utc(2026, 12, 10, 6, 0);
      final grouped = groupFollowUps(
        [
          FollowUp(
            id: '1',
            status: FollowUpStatus.overdue,
            dueAt: nowUtc.subtract(const Duration(hours: 2)),
          ),
          FollowUp(
            id: '2',
            status: FollowUpStatus.scheduled,
            dueAt: nowUtc.add(const Duration(hours: 3)),
          ),
          FollowUp(
            id: '3',
            status: FollowUpStatus.scheduled,
            dueAt: nowUtc.add(const Duration(days: 2)),
          ),
        ],
        nowUtc: nowUtc,
      );

      expect(grouped.overdue.map((e) => e.id).toList(), ['1']);
      expect(grouped.today.map((e) => e.id).toList(), ['2']);
      expect(grouped.upcoming.map((e) => e.id).toList(), ['3']);
    });
  });

  group('Follow-ups tab & detail flows', () {
    testWidgets('groups by Overdue/Today/Upcoming, filters by status, and paginates on scroll', (
      WidgetTester tester,
    ) async {
      final sessionStore = MemorySessionStore();
      await sessionStore.saveSession(token: 'mock-token', profileId: 'emp_01');

      final now = DateTime.now().toUtc();
      final nowIst = toIst(now);
      final dueLaterTodayUtc = DateTime.utc(
        nowIst.year,
        nowIst.month,
        nowIst.day,
        23,
        59,
        59,
      ).subtract(const Duration(hours: 5, minutes: 30));
      final seed = <FollowUp>[
        FollowUp(
          id: 'fu_over_1',
          status: FollowUpStatus.overdue,
          dueAt: now.subtract(const Duration(hours: 2)),
          customerName: 'Overdue Customer',
          reason: FollowUpReasonEnum.missedCall,
        ),
        FollowUp(
          id: 'fu_today_1',
          status: FollowUpStatus.scheduled,
          dueAt: dueLaterTodayUtc,
          customerName: 'Today Customer',
          reason: FollowUpReasonEnum.callbackRequested,
        ),
        for (var i = 1; i <= 24; i++)
          FollowUp(
            id: 'fu_up_$i',
            status: FollowUpStatus.scheduled,
            dueAt: now.add(Duration(days: 1, minutes: i)),
            customerName: 'Upcoming Caller $i',
            reason: FollowUpReasonEnum.scheduled,
          ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionStoreProvider.overrideWithValue(sessionStore),
            followUpRepositoryProvider.overrideWithValue(
              MockFollowUpRepository(seed: seed),
            ),
          ],
          child: const MyConnectApp(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Follow-ups'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('followups_section_overdue')), findsOneWidget);
      expect(find.byKey(const Key('followups_section_today')), findsOneWidget);
      expect(find.byKey(const Key('followups_section_upcoming')), findsOneWidget);
      expect(find.text('Overdue Customer'), findsOneWidget);
      expect(find.text('Upcoming Caller 24'), findsNothing);

      // Scroll down to trigger cursor pagination for page 2.
      await tester.scrollUntilVisible(
        find.text('Upcoming Caller 24'),
        400,
        scrollable: find.descendant(
          of: find.byKey(const Key('followups_list_view')),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Upcoming Caller 24'), findsOneWidget);

      // Filter to Overdue only.
      await tester.tap(find.byKey(const Key('followup_filter_overdue')));
      await tester.pumpAndSettle();
      expect(find.text('Overdue Customer'), findsOneWidget);
      expect(find.text('Today Customer'), findsNothing);
    });

    testWidgets('completes overdue task and reschedules unmatched callback in mock mode', (
      WidgetTester tester,
    ) async {
      final sessionStore = MemorySessionStore();
      await sessionStore.saveSession(token: 'mock-token', profileId: 'emp_01');
      final now = DateTime.now().toUtc();
      final repo = MockFollowUpRepository(
        seed: [
          FollowUp(
            id: 'fu_match_1',
            status: FollowUpStatus.overdue,
            dueAt: now.subtract(const Duration(hours: 1)),
            leadId: 'lead_103',
            customerId: 'cust_103',
            customerName: 'Rohan Kulkarni',
            reason: FollowUpReasonEnum.missedCall,
            notes: 'Missed inbound call on central number.',
          ),
          FollowUp(
            id: 'fu_unmatched_1',
            status: FollowUpStatus.scheduled,
            dueAt: now.add(const Duration(days: 1)),
            callbackPhoneMasked: '+91 96••• ••119',
            reason: FollowUpReasonEnum.missedCall,
            notes: 'Unmatched inbound caller.',
          ),
        ],
      );

      late ProviderContainer container;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionStoreProvider.overrideWithValue(sessionStore),
            followUpRepositoryProvider.overrideWithValue(repo),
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

      await tester.tap(find.text('Follow-ups'));
      await tester.pumpAndSettle();

      // Open matched overdue task -> verify detail & Complete.
      await tester.tap(find.byKey(const Key('followup_card_fu_match_1')));
      await tester.pumpAndSettle();

      expect(find.text('Rohan Kulkarni'), findsOneWidget);
      expect(find.text('Missed call'), findsOneWidget);
      expect(find.byKey(const Key('followup_open_lead')), findsOneWidget);
      expect(find.byKey(const Key('followup_open_customer')), findsOneWidget);

      await tester.tap(find.byKey(const Key('followup_complete_button')));
      await tester.pumpAndSettle();

      expect(find.text('Follow-up completed'), findsOneWidget);
      expect(find.text('Completed'), findsOneWidget);
      final updatedMatch = container
          .read(followUpsControllerProvider)
          .items
          .firstWhere((f) => f.id == 'fu_match_1');
      expect(updatedMatch.status, FollowUpStatus.completed);

      // Go back and open unmatched caller follow-up -> verify masked phone & Reschedule.
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('followup_card_fu_unmatched_1')));
      await tester.pumpAndSettle();

      expect(find.text('Unmatched caller'), findsOneWidget);
      expect(find.text('+91 96••• ••119'), findsWidgets);
      expect(find.byKey(const Key('followup_open_lead')), findsNothing);
      expect(find.byKey(const Key('followup_open_customer')), findsNothing);

      await tester.tap(find.byKey(const Key('followup_reschedule_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      expect(find.text('Follow-up rescheduled'), findsOneWidget);
      expect(find.text('Rescheduled'), findsOneWidget);
      final updatedUnmatched = container
          .read(followUpsControllerProvider)
          .items
          .firstWhere((f) => f.id == 'fu_unmatched_1');
      expect(updatedUnmatched.status, FollowUpStatus.rescheduled);
    });

    testWidgets('Call back sends follow_up_id and opens outcome form on 409 DISPOSITION_REQUIRED', (
      WidgetTester tester,
    ) async {
      final sessionStore = MemorySessionStore();
      await sessionStore.saveSession(token: 'mock-token', profileId: 'emp_01');
      final callRepo = _MockCallRepository();

      when(() => callRepo.getCalls(pendingOnly: true, limit: 1)).thenAnswer(
        (_) async => const Success(CursorPage<Call>(items: [], nextCursor: null)),
      );
      when(
        () => callRepo.startCall(
          clientRequestId: any(named: 'clientRequestId'),
          leadId: any(named: 'leadId'),
          followUpId: 'fu_202',
          phone: any(named: 'phone'),
        ),
      ).thenAnswer(
        (_) async => const Failure(
          AppError(
            code: AppErrorCode.dispositionRequired,
            message: 'Save pending outcome first.',
            details: {'pending_call_id': 'call_blocked_9'},
            statusCode: 409,
          ),
        ),
      );
      when(() => callRepo.getCall('call_blocked_9')).thenAnswer(
        (_) async => Success(
          Call(
            id: 'call_blocked_9',
            direction: CallDirection.outbound,
            status: CallStatus.ended,
            customerName: 'Prior Caller',
            dispositionRequired: true,
          ),
        ),
      );

      late ProviderContainer container;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionStoreProvider.overrideWithValue(sessionStore),
            callRepositoryProvider.overrideWithValue(callRepo),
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

      container.read(routerProvider).push('/follow-ups/fu_202');
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('followup_callback_button')));
      await tester.pumpAndSettle();

      verify(
        () => callRepo.startCall(
          clientRequestId: any(named: 'clientRequestId'),
          leadId: null,
          followUpId: 'fu_202',
          phone: null,
        ),
      ).called(1);
      expect(find.text('Call Outcome'), findsOneWidget);
      expect(find.text('Prior Caller'), findsOneWidget);
    });
  });
}
