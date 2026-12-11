import 'package:flutter_test/flutter_test.dart';
import 'package:myconnect/core/errors.dart';
import 'package:myconnect/core/result.dart';
import 'package:myconnect/data/repositories/call_repository.dart';
import 'package:myconnect_api/myconnect_api.dart';

void main() {
  group('MockCallRepository', () {
    test('progresses call through connecting -> answered -> ended with pending disposition', () async {
      final repo = MockCallRepository();

      final startResult = await repo.startCall(
        clientRequestId: 'req-1',
        leadId: 'lead_101',
      );
      expect(startResult.isSuccess, isTrue);
      final started = startResult.valueOrNull!;
      expect(started.alreadyExisted, isFalse);
      expect(started.call.status, CallStatus.connecting);
      expect(started.call.dispositionRequired, isFalse);

      final poll1 = await repo.getCall(started.call.id);
      expect(poll1.valueOrNull?.status, CallStatus.answered);
      expect(poll1.valueOrNull?.dispositionRequired, isFalse);

      final poll2 = await repo.getCall(started.call.id);
      expect(poll2.valueOrNull?.status, CallStatus.ended);
      expect(poll2.valueOrNull?.dispositionRequired, isTrue);
    });

    test('reuses existing call on repeated client_request_id (idempotency)', () async {
      final repo = MockCallRepository();

      final first = await repo.startCall(
        clientRequestId: 'same-req-uuid',
        leadId: 'lead_101',
      );
      final second = await repo.startCall(
        clientRequestId: 'same-req-uuid',
        leadId: 'lead_101',
      );

      expect(first.valueOrNull?.alreadyExisted, isFalse);
      expect(second.valueOrNull?.alreadyExisted, isTrue);
      expect(second.valueOrNull?.call.id, first.valueOrNull?.call.id);

      // Even after the call ends with a pending disposition, retrying the same
      // client_request_id still returns the existing call instead of 409.
      await repo.getCall(first.valueOrNull!.call.id);
      await repo.getCall(first.valueOrNull!.call.id);

      final retryAfterEnd = await repo.startCall(
        clientRequestId: 'same-req-uuid',
        leadId: 'lead_101',
      );
      expect(retryAfterEnd.isSuccess, isTrue);
      expect(retryAfterEnd.valueOrNull?.alreadyExisted, isTrue);
      expect(retryAfterEnd.valueOrNull?.call.id, first.valueOrNull?.call.id);
    });

    test('blocks new outbound calls with 409 DISPOSITION_REQUIRED until outcome is saved', () async {
      final repo = MockCallRepository(
        initialCalls: [
          Call(
            id: 'call_pending_99',
            direction: CallDirection.outbound,
            status: CallStatus.ended,
            leadId: 'lead_101',
            dispositionRequired: true,
          ),
        ],
      );

      final blocked = await repo.startCall(
        clientRequestId: 'req-new',
        leadId: 'lead_102',
      );

      expect(blocked, isA<Failure<StartCallResult>>());
      final error = blocked.errorOrNull!;
      expect(error.code, AppErrorCode.dispositionRequired);
      expect(error.statusCode, 409);
      expect(error.pendingCallId, 'call_pending_99');

      // Saving a valid disposition unlocks outbound calling.
      final saved = await repo.saveDisposition(
        callId: 'call_pending_99',
        disposition: Disposition.interested,
        notes: 'Send brochure.',
      );
      expect(saved.isSuccess, isTrue);
      expect(saved.valueOrNull?.dispositionRequired, isFalse);

      final unlocked = await repo.startCall(
        clientRequestId: 'req-after-save',
        leadId: 'lead_102',
      );
      expect(unlocked.isSuccess, isTrue);
    });

    test('blocks concurrent outbound call with 409 EMPLOYEE_BUSY', () async {
      final repo = MockCallRepository();

      final first = await repo.startCall(
        clientRequestId: 'req-active',
        leadId: 'lead_101',
      );
      expect(first.isSuccess, isTrue);

      final second = await repo.startCall(
        clientRequestId: 'req-concurrent',
        leadId: 'lead_102',
      );
      expect(second.errorOrNull?.code, AppErrorCode.employeeBusy);
      expect(second.errorOrNull?.statusCode, 409);
    });

    test('requires future callback_at when disposition is callback_requested', () async {
      final repo = MockCallRepository(
        initialCalls: [
          Call(
            id: 'call_pending_100',
            direction: CallDirection.outbound,
            status: CallStatus.ended,
            dispositionRequired: true,
          ),
        ],
      );

      final missingTime = await repo.saveDisposition(
        callId: 'call_pending_100',
        disposition: Disposition.callbackRequested,
      );
      expect(missingTime.errorOrNull?.code, AppErrorCode.validationFailed);
      expect(missingTime.errorOrNull?.fieldErrors['callback_at'], isNotEmpty);

      final valid = await repo.saveDisposition(
        callId: 'call_pending_100',
        disposition: Disposition.callbackRequested,
        callbackAt: DateTime.now().toUtc().add(const Duration(hours: 2)),
      );
      expect(valid.isSuccess, isTrue);
      expect(valid.valueOrNull?.dispositionRequired, isFalse);
    });
  });
}
