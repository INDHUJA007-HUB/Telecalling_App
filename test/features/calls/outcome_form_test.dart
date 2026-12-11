import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:myconnect/app/app.dart';
import 'package:myconnect/app/router.dart';
import 'package:myconnect/core/errors.dart';
import 'package:myconnect/core/result.dart';
import 'package:myconnect/data/providers.dart';
import 'package:myconnect/data/repositories/call_repository.dart';
import 'package:myconnect/features/calls/application/outcome_controller.dart';
import 'package:myconnect/features/calls/application/pending_outcome_controller.dart';
import 'package:myconnect/features/calls/presentation/outcome_form_screen.dart';
import 'package:myconnect/services/session_store.dart';
import 'package:myconnect_api/myconnect_api.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockCallRepository extends Mock implements CallRepository {}

void main() {
  setUpAll(() {
    registerFallbackValue(Disposition.interested);
  });

  group('OutcomeFormScreen and OutcomeController', () {
    testWidgets('requires future callback_at only for callback_requested', (
      WidgetTester tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final sessionStore = MemorySessionStore();
      await sessionStore.saveSession(token: 'mock-token', profileId: 'emp_01');
      final repo = _MockCallRepository();

      when(() => repo.getCalls(pendingOnly: true, limit: 1)).thenAnswer(
        (_) async => const Success(
          CursorPage<Call>(items: [], nextCursor: null),
        ),
      );
      when(() => repo.getCall('call_10')).thenAnswer(
        (_) async => Success(
          Call(
            id: 'call_10',
            direction: CallDirection.outbound,
            status: CallStatus.ended,
            customerName: 'Aarav Sharma',
            dispositionRequired: true,
          ),
        ),
      );
      when(
        () => repo.saveDisposition(
          callId: 'call_10',
          disposition: Disposition.callbackRequested,
          notes: any(named: 'notes'),
          callbackAt: any(named: 'callbackAt'),
        ),
      ).thenAnswer(
        (_) async => Success(
          Call(
            id: 'call_10',
            direction: CallDirection.outbound,
            status: CallStatus.ended,
            dispositionRequired: false,
            disposition: Disposition.callbackRequested,
          ),
        ),
      );

      late ProviderContainer container;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionStoreProvider.overrideWithValue(sessionStore),
            callRepositoryProvider.overrideWithValue(repo),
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

      container.read(routerProvider).push('/calls/call_10/outcome');
      await tester.pumpAndSettle();

      // Picker is hidden before selecting callback_requested.
      expect(find.byKey(const Key('outcome_callback_picker')), findsNothing);

      await tester.tap(
        find.byKey(const Key('disposition_radio_callback_requested')),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('outcome_callback_picker')), findsOneWidget);

      // Saving without callback time fails validation and does not hit API.
      await tester.scrollUntilVisible(
        find.byKey(const Key('outcome_save_button')),
        200,
        scrollable: find
            .descendant(
              of: find.byType(OutcomeFormScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.tap(find.byKey(const Key('outcome_save_button')));
      await tester.pumpAndSettle();
      expect(
        find.text('A future callback date and time is required.'),
        findsOneWidget,
      );
      verifyNever(
        () => repo.saveDisposition(
          callId: any(named: 'callId'),
          disposition: any(named: 'disposition'),
          notes: any(named: 'notes'),
          callbackAt: any(named: 'callbackAt'),
        ),
      );

      // Past callback time also fails validation.
      await container
          .read(outcomeControllerProvider('call_10').notifier)
          .setCallbackAt(DateTime.now().toUtc().subtract(const Duration(hours: 1)));
      await tester.tap(find.byKey(const Key('outcome_save_button')));
      await tester.pumpAndSettle();
      expect(
        find.text('A future callback date and time is required.'),
        findsOneWidget,
      );

      // Future callback time allows saving.
      await container
          .read(outcomeControllerProvider('call_10').notifier)
          .setCallbackAt(DateTime.now().toUtc().add(const Duration(hours: 3)));
      await tester.tap(find.byKey(const Key('outcome_save_button')));
      await tester.pumpAndSettle();

      verify(
        () => repo.saveDisposition(
          callId: 'call_10',
          disposition: Disposition.callbackRequested,
          notes: null,
          callbackAt: any(named: 'callbackAt'),
        ),
      ).called(1);
    });

    testWidgets('persists draft on change and restores it after simulated app kill/reopen', (
      WidgetTester tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final sessionStore = MemorySessionStore();
      await sessionStore.saveSession(token: 'mock-token', profileId: 'emp_01');
      final repo = MockCallRepository(
        initialCalls: [
          Call(
            id: 'call_draft_1',
            direction: CallDirection.outbound,
            status: CallStatus.ended,
            customerName: 'Priya Nair',
            dispositionRequired: true,
          ),
        ],
      );

      // First run: enter disposition + notes, then "kill" widget tree.
      late ProviderContainer firstContainer;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionStoreProvider.overrideWithValue(sessionStore),
            callRepositoryProvider.overrideWithValue(repo),
          ],
          child: Consumer(
            builder: (context, ref, _) {
              firstContainer = ProviderScope.containerOf(context);
              return const MyConnectApp();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      firstContainer.read(routerProvider).push('/calls/call_draft_1/outcome');
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('disposition_radio_interested')));
      await tester.enterText(
        find.byKey(const Key('outcome_notes_field')),
        'Call back with enterprise quote',
      );
      await tester.pumpAndSettle();

      // Replace widget tree completely to simulate app kill + fresh launch.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();

      late ProviderContainer secondContainer;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionStoreProvider.overrideWithValue(sessionStore),
            callRepositoryProvider.overrideWithValue(repo),
          ],
          child: Consumer(
            builder: (context, ref, _) {
              secondContainer = ProviderScope.containerOf(context);
              return const MyConnectApp();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      secondContainer.read(routerProvider).push('/calls/call_draft_1/outcome');
      await tester.pumpAndSettle();

      final restoredState =
          secondContainer.read(outcomeControllerProvider('call_draft_1'));
      expect(restoredState.disposition, Disposition.interested);
      expect(restoredState.notes, 'Call back with enterprise quote');
      expect(
        find.text('Call back with enterprise quote'),
        findsOneWidget,
      );
    });

    testWidgets('does not delete draft on network failure and deletes after retry succeeds', (
      WidgetTester tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final sessionStore = MemorySessionStore();
      await sessionStore.saveSession(token: 'mock-token', profileId: 'emp_01');
      final repo = _MockCallRepository();
      var saveAttempts = 0;

      when(() => repo.getCalls(pendingOnly: true, limit: 1)).thenAnswer(
        (_) async => const Success(
          CursorPage<Call>(items: [], nextCursor: null),
        ),
      );
      when(() => repo.getCall('call_fail_1')).thenAnswer(
        (_) async => Success(
          Call(
            id: 'call_fail_1',
            direction: CallDirection.outbound,
            status: CallStatus.ended,
            customerName: 'Rohan Kulkarni',
            dispositionRequired: true,
          ),
        ),
      );
      when(
        () => repo.saveDisposition(
          callId: 'call_fail_1',
          disposition: Disposition.converted,
          notes: 'Signed annual plan',
          callbackAt: null,
        ),
      ).thenAnswer((_) async {
        saveAttempts++;
        if (saveAttempts == 1) {
          return const Failure<Call>(
            AppError(
              code: AppErrorCode.network,
              message: 'No internet connection.',
            ),
          );
        }
        return Success(
          Call(
            id: 'call_fail_1',
            direction: CallDirection.outbound,
            status: CallStatus.ended,
            dispositionRequired: false,
            disposition: Disposition.converted,
          ),
        );
      });

      late ProviderContainer container;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionStoreProvider.overrideWithValue(sessionStore),
            callRepositoryProvider.overrideWithValue(repo),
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

      container.read(routerProvider).push('/calls/call_fail_1/outcome');
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('disposition_radio_converted')));
      await tester.enterText(
        find.byKey(const Key('outcome_notes_field')),
        'Signed annual plan',
      );
      await tester.scrollUntilVisible(
        find.byKey(const Key('outcome_save_button')),
        200,
        scrollable: find
            .descendant(
              of: find.byType(OutcomeFormScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.tap(find.byKey(const Key('outcome_save_button')));
      await tester.pumpAndSettle();

      // Failure keeps form open with offline banner and preserves draft.
      expect(find.byKey(const Key('outcome_offline_banner')), findsOneWidget);
      expect(find.text('Saved on this phone, will retry'), findsOneWidget);
      final draftWhileOffline = await container
          .read(outcomeDraftStoreProvider)
          .readDraft('call_fail_1');
      expect(draftWhileOffline, isNotNull);
      expect(draftWhileOffline?.notes, 'Signed annual plan');

      // Retry succeeds, deletes draft, pops back, and shows confirmation.
      await tester.tap(find.byKey(const Key('outcome_retry_button')));
      await tester.pumpAndSettle();

      expect(find.text('Outcome saved'), findsOneWidget);
      expect(find.text('Today'), findsWidgets);
      final draftAfterSave = await container
          .read(outcomeDraftStoreProvider)
          .readDraft('call_fail_1');
      expect(draftAfterSave, isNull);
    });
  });
}
