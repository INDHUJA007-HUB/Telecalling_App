import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:myconnect/app/app.dart';
import 'package:myconnect/core/result.dart';
import 'package:myconnect/data/providers.dart';
import 'package:myconnect/data/repositories/call_repository.dart';
import 'package:myconnect/features/calls/application/call_controller.dart';
import 'package:myconnect/features/calls/application/pending_outcome_controller.dart';
import 'package:myconnect/features/calls/presentation/outcome_form_screen.dart';
import 'package:myconnect/services/session_store.dart';
import 'package:myconnect_api/myconnect_api.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockCallRepository extends Mock implements CallRepository {}

void main() {
  group('PendingOutcomeController recovery', () {
    test('checks GET /calls?disposition=pending on checkPending and onNetworkReconnect', () async {
      final repo = _MockCallRepository();
      var calls = 0;

      when(() => repo.getCalls(pendingOnly: true, limit: 1)).thenAnswer((
        _,
      ) async {
        calls++;
        if (calls == 1) {
          return const Success(CursorPage<Call>(items: [], nextCursor: null));
        }
        return Success(
          CursorPage<Call>(
            items: [
              Call(
                id: 'call_rec_2',
                direction: CallDirection.outbound,
                status: CallStatus.ended,
                dispositionRequired: true,
              ),
            ],
            nextCursor: null,
          ),
        );
      });

      final container = ProviderContainer(
        overrides: [callRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      await container
          .read(pendingOutcomeControllerProvider.notifier)
          .checkPending();
      expect(container.read(pendingOutcomeControllerProvider).pendingCall, isNull);

      await container
          .read(pendingOutcomeControllerProvider.notifier)
          .onNetworkReconnect();
      expect(
        container.read(pendingOutcomeControllerProvider).pendingCall?.id,
        'call_rec_2',
      );
    });

    testWidgets('shows Today banner on startup when pending call exists and opens form on resume after call', (
      WidgetTester tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final sessionStore = MemorySessionStore();
      await sessionStore.saveSession(token: 'mock-token', profileId: 'emp_01');
      final repo = _MockCallRepository();
      var pollPhase = 0;

      when(() => repo.getCalls(pendingOnly: true, limit: 1)).thenAnswer((
        _,
      ) async {
        return Success(
          CursorPage<Call>(
            items: [
              Call(
                id: 'call_pending_resume',
                direction: CallDirection.outbound,
                status: CallStatus.ended,
                customerName: 'Vikram Desai',
                dispositionRequired: true,
              ),
            ],
            nextCursor: null,
          ),
        );
      });

      when(
        () => repo.startCall(
          clientRequestId: any(named: 'clientRequestId'),
          leadId: any(named: 'leadId'),
          followUpId: any(named: 'followUpId'),
          phone: any(named: 'phone'),
        ),
      ).thenAnswer(
        (_) async => Success(
          StartCallResult(
            call: Call(
              id: 'call_pending_resume',
              direction: CallDirection.outbound,
              status: CallStatus.connecting,
              customerName: 'Vikram Desai',
              dispositionRequired: false,
            ),
            alreadyExisted: false,
          ),
        ),
      );

      when(() => repo.getCall('call_pending_resume')).thenAnswer((_) async {
        pollPhase++;
        if (pollPhase == 1) {
          return Success(
            Call(
              id: 'call_pending_resume',
              direction: CallDirection.outbound,
              status: CallStatus.ended,
              customerName: 'Vikram Desai',
              dispositionRequired: true,
            ),
          );
        }
        return Success(
          Call(
            id: 'call_pending_resume',
            direction: CallDirection.outbound,
            status: CallStatus.ended,
            customerName: 'Vikram Desai',
            dispositionRequired: true,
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

      // Startup check shows pending outcome banner on Today screen.
      expect(find.byKey(const Key('pending_outcome_banner')), findsOneWidget);
      expect(find.textContaining('Vikram Desai'), findsOneWidget);

      // Simulate an active call in progress when app goes to background & resumes.
      await container
          .read(callControllerProvider.notifier)
          .startCall(leadId: 'lead_101', displayName: 'Vikram Desai');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      // Outcome form opens automatically on resume.
      expect(find.text('Call Outcome'), findsOneWidget);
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
      expect(find.byKey(const Key('outcome_save_button')), findsOneWidget);
    });
  });
}
