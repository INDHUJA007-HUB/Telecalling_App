import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:myconnect/core/errors.dart';
import 'package:myconnect/core/result.dart';
import 'package:myconnect/data/providers.dart';
import 'package:myconnect/data/repositories/call_repository.dart';
import 'package:myconnect/features/calls/application/call_controller.dart';
import 'package:myconnect_api/myconnect_api.dart';

class _MockCallRepository extends Mock implements CallRepository {}

void main() {
  group('CallController', () {
    test('reuses the exact same client_request_id on retry after timeout', () async {
      final repo = _MockCallRepository();
      final capturedRequestIds = <String>[];
      var attempt = 0;

      when(
        () => repo.startCall(
          clientRequestId: any(named: 'clientRequestId'),
          leadId: any(named: 'leadId'),
          followUpId: any(named: 'followUpId'),
          phone: any(named: 'phone'),
        ),
      ).thenAnswer((invocation) async {
        final reqId =
            invocation.namedArguments[#clientRequestId] as String;
        capturedRequestIds.add(reqId);
        attempt++;
        if (attempt == 1) {
          return const Failure<StartCallResult>(
            AppError(
              code: AppErrorCode.timeout,
              message: 'Request timed out.',
            ),
          );
        }
        return Success<StartCallResult>(
          StartCallResult(
            call: Call(
              id: 'call_88',
              direction: CallDirection.outbound,
              status: CallStatus.connecting,
              leadId: 'lead_101',
              dispositionRequired: false,
            ),
            alreadyExisted: true,
          ),
        );
      });

      final container = ProviderContainer(
        overrides: [callRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      final firstState = await container.read(callControllerProvider.notifier).startCall(
            leadId: 'lead_101',
            displayName: 'Aarav Sharma',
          );

      expect(firstState.phase, CallPhase.failed);
      expect(firstState.canRetrySameRequest, isTrue);

      final retried =
          await container.read(callControllerProvider.notifier).retrySameRequest();

      expect(retried.phase, CallPhase.connecting);
      expect(retried.alreadyExisted, isTrue);
      expect(capturedRequestIds.length, 2);
      expect(capturedRequestIds[0], capturedRequestIds[1]);
    });

    test('routes 409 DISPOSITION_REQUIRED and handles 409 EMPLOYEE_BUSY', () async {
      final repo = _MockCallRepository();
      var callNum = 0;

      when(
        () => repo.startCall(
          clientRequestId: any(named: 'clientRequestId'),
          leadId: any(named: 'leadId'),
          followUpId: any(named: 'followUpId'),
          phone: any(named: 'phone'),
        ),
      ).thenAnswer((_) async {
        callNum++;
        if (callNum == 1) {
          return const Failure<StartCallResult>(
            AppError(
              code: AppErrorCode.dispositionRequired,
              message: 'Save pending outcome first.',
              details: {'pending_call_id': 'call_pending_409'},
              statusCode: 409,
            ),
          );
        }
        return const Failure<StartCallResult>(
          AppError(
            code: AppErrorCode.employeeBusy,
            message: 'Employee already has an active call.',
            statusCode: 409,
          ),
        );
      });

      final container = ProviderContainer(
        overrides: [callRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      final pendingState =
          await container.read(callControllerProvider.notifier).startCall(
                leadId: 'lead_101',
              );
      expect(pendingState.pendingOutcomeCallId, 'call_pending_409');
      expect(pendingState.phase, CallPhase.idle);

      final busyState =
          await container.read(callControllerProvider.notifier).startCall(
                leadId: 'lead_102',
              );
      expect(busyState.pendingOutcomeCallId, isNull);
      expect(busyState.phase, CallPhase.failed);
      expect(busyState.error?.code, AppErrorCode.employeeBusy);
    });

    testWidgets('polls every 2 seconds while active and stops on terminal state', (
      WidgetTester tester,
    ) async {
      final repo = MockCallRepository();
      final container = ProviderContainer(
        overrides: [callRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      await container.read(callControllerProvider.notifier).startCall(
            leadId: 'lead_101',
            displayName: 'Aarav Sharma',
          );
      expect(container.read(callControllerProvider).phase, CallPhase.connecting);

      // First 2s poll -> answered.
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      expect(container.read(callControllerProvider).phase, CallPhase.answered);
      expect(container.read(callControllerProvider).isActive, isTrue);

      // Second 2s poll -> ended (needsOutcome = true), polling stops.
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      final ended = container.read(callControllerProvider);
      expect(ended.phase, CallPhase.ended);
      expect(ended.needsOutcome, isTrue);
      expect(ended.isActive, isFalse);

      // Verify no further state changes occur after terminal state.
      await tester.pump(const Duration(seconds: 10));
      expect(container.read(callControllerProvider).phase, CallPhase.ended);
    });

    testWidgets('stops polling on terminal busy status', (
      WidgetTester tester,
    ) async {
      final repo = _MockCallRepository();
      var getCallCount = 0;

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
              id: 'call_busy_1',
              direction: CallDirection.outbound,
              status: CallStatus.connecting,
              dispositionRequired: false,
            ),
            alreadyExisted: false,
          ),
        ),
      );

      when(() => repo.getCall('call_busy_1')).thenAnswer((_) async {
        getCallCount++;
        return Success(
          Call(
            id: 'call_busy_1',
            direction: CallDirection.outbound,
            status: CallStatus.busy,
            dispositionRequired: false,
          ),
        );
      });

      final container = ProviderContainer(
        overrides: [callRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      await container.read(callControllerProvider.notifier).startCall(
            phone: '+919876500000',
          );

      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      expect(container.read(callControllerProvider).phase, CallPhase.busy);
      expect(getCallCount, 1);

      // Timer must stay stopped after terminal busy status.
      await tester.pump(const Duration(seconds: 10));
      expect(getCallCount, 1);
    });
  });
}
