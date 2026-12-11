import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:myconnect/core/result.dart';
import 'package:myconnect/core/services/realtime_service.dart';
import 'package:myconnect/data/providers.dart';
import 'package:myconnect/data/repositories/call_repository.dart';
import 'package:myconnect/features/calls/application/call_controller.dart';
import 'package:myconnect/features/telephony/application/telephony_service.dart';
import 'package:myconnect/features/telephony/presentation/call_history_screen.dart';
import 'package:myconnect/features/telephony/presentation/telephony_widgets.dart';
import 'package:myconnect_api/myconnect_api.dart';

class _MockCallRepository extends Mock implements CallRepository {}

void main() {
  group('Phase 2 Telephony', () {
    test(
      'TelephonyService starts calls and CallController polls immediately on call.updated event',
      () async {
        final repo = _MockCallRepository();
        when(
          () => repo.startCall(
            clientRequestId: any(named: 'clientRequestId'),
            leadId: 'lead_1',
            followUpId: any(named: 'followUpId'),
            phone: any(named: 'phone'),
          ),
        ).thenAnswer(
          (_) async => Success(
            StartCallResult(
              call: Call(
                id: 'call_201',
                direction: CallDirection.outbound,
                status: CallStatus.connecting,
                leadId: 'lead_1',
                customerName: 'Priya Nair',
                counterpartyPhoneMasked: '+91 97••• ••415',
                dispositionRequired: false,
              ),
              alreadyExisted: false,
            ),
          ),
        );

        when(() => repo.getCall('call_201')).thenAnswer(
          (_) async => Success(
            Call(
              id: 'call_201',
              direction: CallDirection.outbound,
              status: CallStatus.answered,
              leadId: 'lead_1',
              customerName: 'Priya Nair',
              counterpartyPhoneMasked: '+91 97••• ••415',
              dispositionRequired: true,
            ),
          ),
        );

        final container = ProviderContainer(
          overrides: [callRepositoryProvider.overrideWithValue(repo)],
        );
        addTearDown(container.dispose);

        final callState = await container
            .read(telephonyServiceProvider)
            .startCall(leadId: 'lead_1', displayName: 'Priya Nair');

        expect(callState.phase, CallPhase.connecting);
        expect(callState.call?.id, 'call_201');

        container.read(realtimeServiceProvider).handleEvent(
          eventName: 'call.updated',
          channelName: 'private-employee.emp_1',
          data: '{"id":"call_201"}',
        );

        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);

        final updated = container.read(callControllerProvider);
        expect(updated.phase, CallPhase.answered);
        expect(updated.call?.status, CallStatus.answered);
        verify(() => repo.getCall('call_201')).called(1);
      },
    );

    testWidgets(
      'TelephonyCallButton shows loading state and navigates to /calls/active',
      (tester) async {
        final repo = _MockCallRepository();
        final completer = Completer<Result<StartCallResult>>();

        when(
          () => repo.startCall(
            clientRequestId: any(named: 'clientRequestId'),
            leadId: 'lead_55',
            followUpId: any(named: 'followUpId'),
            phone: any(named: 'phone'),
          ),
        ).thenAnswer((_) => completer.future);

        final router = GoRouter(
          initialLocation: '/',
          routes: [
            GoRoute(
              path: '/',
              builder: (_, _) => const Scaffold(
                body: Column(
                  children: [
                    ActiveCallStatusBanner(),
                    TelephonyCallButton(
                      leadId: 'lead_55',
                      displayName: 'Aarav Sharma',
                    ),
                  ],
                ),
              ),
            ),
            GoRoute(
              path: '/calls/active',
              builder: (_, _) =>
                  const Scaffold(body: Text('Active Call Route')),
            ),
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [callRepositoryProvider.overrideWithValue(repo)],
            child: MaterialApp.router(routerConfig: router),
          ),
        );

        await tester.tap(find.text('Call'));
        await tester.pump();

        expect(find.text('Starting...'), findsOneWidget);
        expect(find.byKey(const Key('active_call_banner')), findsOneWidget);

        completer.complete(
          Success(
            StartCallResult(
              call: Call(
                id: 'call_55',
                direction: CallDirection.outbound,
                status: CallStatus.connecting,
                leadId: 'lead_55',
                customerName: 'Aarav Sharma',
                dispositionRequired: false,
              ),
              alreadyExisted: false,
            ),
          ),
        );

        await tester.pumpAndSettle();
        expect(find.text('Active Call Route'), findsOneWidget);
      },
    );

    testWidgets(
      'ActiveCallStatusBanner routes pending mandatory outcome to /calls/:id/outcome',
      (tester) async {
        final repo = _MockCallRepository();
        when(
          () => repo.startCall(
            clientRequestId: any(named: 'clientRequestId'),
            leadId: 'lead_77',
            followUpId: any(named: 'followUpId'),
            phone: any(named: 'phone'),
          ),
        ).thenAnswer(
          (_) async => Success(
            StartCallResult(
              call: Call(
                id: 'call_77',
                direction: CallDirection.outbound,
                status: CallStatus.ended,
                leadId: 'lead_77',
                customerName: 'Meera Nair',
                dispositionRequired: true,
              ),
              alreadyExisted: false,
            ),
          ),
        );

        final router = GoRouter(
          initialLocation: '/',
          routes: [
            GoRoute(
              path: '/',
              builder: (_, _) => const Scaffold(body: ActiveCallStatusBanner()),
            ),
            GoRoute(
              path: '/calls/:id/outcome',
              builder: (_, state) => Scaffold(
                body: Text('Outcome ${state.pathParameters['id']}'),
              ),
            ),
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [callRepositoryProvider.overrideWithValue(repo)],
            child: MaterialApp.router(routerConfig: router),
          ),
        );

        final element = tester.element(find.byType(ActiveCallStatusBanner));
        final container = ProviderScope.containerOf(element);
        await container
            .read(callControllerProvider.notifier)
            .startCall(leadId: 'lead_77', displayName: 'Meera Nair');
        await tester.pump();

        expect(find.byKey(const Key('pending_outcome_banner')), findsOneWidget);
        await tester.tap(find.byKey(const Key('pending_outcome_banner')));
        await tester.pumpAndSettle();

        expect(find.text('Outcome call_77'), findsOneWidget);
      },
    );

    testWidgets(
      'CallHistoryScreen renders status and disposition chips and paginates on scroll',
      (tester) async {
        final repo = _MockCallRepository();
        final page1 = [
          for (var i = 1; i <= 10; i++)
            Call(
              id: 'call_$i',
              direction: i.isEven
                  ? CallDirection.inbound
                  : CallDirection.outbound,
              status: CallStatus.ended,
              leadId: 'lead_$i',
              customerName: 'Contact $i',
              counterpartyPhoneMasked: '+91 98••• ••0$i',
              startedAt: DateTime.utc(2026, 4, 1, 9, i),
              durationSeconds: 45,
              dispositionRequired: false,
              disposition: Disposition.interested,
            ),
        ];
        final page2 = [
          Call(
            id: 'call_11',
            direction: CallDirection.outbound,
            status: CallStatus.busy,
            leadId: 'lead_11',
            customerName: 'Contact 11',
            counterpartyPhoneMasked: '+91 98••• ••11',
            startedAt: DateTime.utc(2026, 4, 1, 8, 30),
            dispositionRequired: false,
          ),
        ];

        when(
          () => repo.getCalls(
            pendingOnly: false,
            limit: CallHistoryController.pageLimit,
            cursor: null,
          ),
        ).thenAnswer(
          (_) async => Success(
            CursorPage<Call>(items: page1, nextCursor: 'cursor_2'),
          ),
        );
        when(
          () => repo.getCalls(
            pendingOnly: false,
            limit: CallHistoryController.pageLimit,
            cursor: 'cursor_2',
          ),
        ).thenAnswer(
          (_) async => Success(
            CursorPage<Call>(items: page2, nextCursor: null),
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [callRepositoryProvider.overrideWithValue(repo)],
            child: const MaterialApp(home: CallHistoryScreen()),
          ),
        );

        await tester.pumpAndSettle();

        expect(find.text('Contact 1'), findsOneWidget);
        expect(find.text('Ended'), findsWidgets);
        expect(find.text('Interested'), findsWidgets);

        await tester.drag(
          find.byKey(const Key('call_history_list')),
          const Offset(0, -1500),
        );
        await tester.pumpAndSettle();

        expect(find.text('Contact 11'), findsOneWidget);
        verify(
          () => repo.getCalls(
            pendingOnly: false,
            limit: CallHistoryController.pageLimit,
            cursor: 'cursor_2',
          ),
        ).called(1);
      },
    );
  });
}
