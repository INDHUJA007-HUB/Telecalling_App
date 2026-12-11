import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:myconnect/core/errors.dart';
import 'package:myconnect/core/result.dart';
import 'package:myconnect/core/services/notification_service.dart';
import 'package:myconnect/core/services/realtime_service.dart';
import 'package:myconnect/core/widgets/realtime_connection_banner.dart';
import 'package:myconnect/data/providers.dart';
import 'package:myconnect/data/repositories/call_repository.dart';
import 'package:myconnect/features/calls/application/call_controller.dart';
import 'package:myconnect/features/calls/presentation/call_status_screen.dart';
import 'package:myconnect/features/documents/application/document_service.dart';
import 'package:myconnect/features/telephony/application/telephony_service.dart';
import 'package:myconnect_api/myconnect_api.dart';

class _MockCallRepository extends Mock implements CallRepository {}

void main() {
  group('Phase 5 Integration & Offline Retry', () {
    test('wires all 4 platform services cleanly inside ProviderContainer', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(container.read(realtimeServiceProvider), isA<RealtimeService>());
      expect(
        container.read(notificationServiceProvider),
        isA<NotificationService>(),
      );
      expect(container.read(telephonyServiceProvider), isA<TelephonyService>());
      expect(container.read(documentServiceProvider), isA<DocumentService>());
      await container.read(notificationServiceProvider).initialize();
    });

    testWidgets(
      'RealtimeConnectionBanner displays offline/reconnecting and retry button',
      (tester) async {
        final container = ProviderContainer();
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(
              home: Scaffold(body: RealtimeConnectionBanner()),
            ),
          ),
        );
        await tester.pump();

        expect(find.byKey(const Key('realtime_offline_banner')), findsNothing);

        final realtime = container.read(realtimeServiceProvider);
        realtime.debugEmitStatus(RealtimeConnectionStatus.reconnecting);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('realtime_offline_banner')),
          findsOneWidget,
        );
        expect(find.text('Reconnecting live updates...'), findsOneWidget);
        expect(find.byKey(const Key('realtime_retry_button')), findsOneWidget);

        realtime.debugEmitStatus(RealtimeConnectionStatus.offline);
        await tester.pumpAndSettle();
        expect(
          find.text('Live updates offline — using automatic fallback sync.'),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('realtime_retry_button')));
        await tester.pumpAndSettle();

        realtime.debugEmitStatus(RealtimeConnectionStatus.connected);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('realtime_offline_banner')), findsNothing);
      },
    );

    testWidgets(
      'CallStatusScreen renders Retry sync button when active poll fails offline',
      (tester) async {
        final repo = _MockCallRepository();
        when(
          () => repo.startCall(
            clientRequestId: any(named: 'clientRequestId'),
            leadId: 'lead_offline',
            followUpId: any(named: 'followUpId'),
            phone: any(named: 'phone'),
          ),
        ).thenAnswer(
          (_) async => Success(
            StartCallResult(
              call: Call(
                id: 'call_offline_1',
                direction: CallDirection.outbound,
                status: CallStatus.connecting,
                leadId: 'lead_offline',
                customerName: 'Vikram Rao',
                dispositionRequired: false,
              ),
              alreadyExisted: false,
            ),
          ),
        );

        var pollAttempts = 0;
        when(() => repo.getCall('call_offline_1')).thenAnswer((_) async {
          pollAttempts++;
          if (pollAttempts == 1) {
            return const Failure(
              AppError(
                code: AppErrorCode.network,
                message: 'No internet connection.',
              ),
            );
          }
          return Success(
            Call(
              id: 'call_offline_1',
              direction: CallDirection.outbound,
              status: CallStatus.answered,
              leadId: 'lead_offline',
              customerName: 'Vikram Rao',
              dispositionRequired: true,
            ),
          );
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [callRepositoryProvider.overrideWithValue(repo)],
            child: const MaterialApp(home: CallStatusScreen()),
          ),
        );

        final element = tester.element(find.byType(CallStatusScreen));
        final container = ProviderScope.containerOf(element);
        await container
            .read(callControllerProvider.notifier)
            .startCall(leadId: 'lead_offline', displayName: 'Vikram Rao');
        await container.read(callControllerProvider.notifier).pollOnce();
        await tester.pump();

        expect(find.text('No internet connection.'), findsOneWidget);
        expect(find.byKey(const Key('call_poll_retry_button')), findsOneWidget);

        await tester.tap(find.byKey(const Key('call_poll_retry_button')));
        await tester.pump();

        expect(find.text('No internet connection.'), findsNothing);
        expect(find.text('Answered'), findsOneWidget);
      },
    );
  });
}
