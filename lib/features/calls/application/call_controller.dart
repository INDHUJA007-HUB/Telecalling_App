import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:myconnect_api/myconnect_api.dart';
import 'package:uuid/uuid.dart';

import '../../../core/errors.dart';
import '../../../core/result.dart';
import '../../../core/services/realtime_service.dart';
import '../../../data/providers.dart';
import '../../../data/repositories/call_repository.dart';

/// Outbound call lifecycle phases tracked by [CallController].
enum CallPhase {
  /// No call active.
  idle,

  /// `POST /calls` is in flight.
  requesting,

  /// Call reserved/connecting (ringing employee/customer).
  connecting,

  /// Customer leg answered.
  answered,

  /// Customer line was busy (terminal, no outcome form).
  busy,

  /// Customer did not answer (terminal, no outcome form).
  unanswered,

  /// Call or request failed (terminal or retryable).
  failed,

  /// Call ended cleanly; check [CallState.needsOutcome].
  ended,
}

/// Target parameters for starting or retrying an outbound call.
class CallTarget {
  /// Creates a [CallTarget].
  const CallTarget({
    this.leadId,
    this.followUpId,
    this.phone,
    this.displayName,
  });

  /// Lead ID when calling from a lead.
  final String? leadId;

  /// Follow-up ID when calling back a follow-up/missed-call task.
  final String? followUpId;

  /// E.164 phone number when manually dialing.
  final String? phone;

  /// Optional customer/display name for the call status screen.
  final String? displayName;
}

/// Immutable state exposed by [CallController].
class CallState {
  /// Creates a [CallState].
  const CallState({
    this.phase = CallPhase.idle,
    this.call,
    this.target,
    this.clientRequestId,
    this.alreadyExisted = false,
    this.pendingOutcomeCallId,
    this.error,
  });

  /// Current call phase.
  final CallPhase phase;

  /// Active or completed [Call] record from the API.
  final Call? call;

  /// Target used to start this call (enables retry / try again).
  final CallTarget? target;

  /// UUID created once per Call tap and reused on retry of lost/timed-out requests.
  final String? clientRequestId;

  /// Whether `POST /calls` returned 200 (idempotent reuse) instead of 201.
  final bool alreadyExisted;

  /// Pending call ID returned on `409 DISPOSITION_REQUIRED`.
  final String? pendingOutcomeCallId;

  /// Latest error if a request or poll failed.
  final AppError? error;

  /// Whether the call ended with `disposition_required = true`.
  bool get needsOutcome =>
      phase == CallPhase.ended && (call?.dispositionRequired ?? false);

  /// Whether the call is in a non-terminal state that should be polled.
  bool get isActive =>
      phase == CallPhase.connecting || phase == CallPhase.answered;

  /// Whether `POST /calls` failed before creating a call and can retry with
  /// the exact same [clientRequestId].
  bool get canRetrySameRequest =>
      phase == CallPhase.failed &&
      call == null &&
      clientRequestId != null &&
      target != null;

  /// Display name shown on the call status screen.
  String get displayTitle =>
      call?.customerName ??
      target?.displayName ??
      call?.counterpartyPhoneMasked ??
      target?.phone ??
      'Outbound Call';

  /// Returns a copy with updated fields.
  CallState copyWith({
    CallPhase? phase,
    Call? call,
    bool clearCall = false,
    CallTarget? target,
    bool clearTarget = false,
    String? clientRequestId,
    bool clearClientRequestId = false,
    bool? alreadyExisted,
    String? pendingOutcomeCallId,
    bool clearPendingOutcomeCallId = false,
    AppError? error,
    bool clearError = false,
  }) {
    return CallState(
      phase: phase ?? this.phase,
      call: clearCall ? null : (call ?? this.call),
      target: clearTarget ? null : (target ?? this.target),
      clientRequestId: clearClientRequestId
          ? null
          : (clientRequestId ?? this.clientRequestId),
      alreadyExisted: alreadyExisted ?? this.alreadyExisted,
      pendingOutcomeCallId: clearPendingOutcomeCallId
          ? null
          : (pendingOutcomeCallId ?? this.pendingOutcomeCallId),
      error: clearError ? null : (error ?? this.error),
    );
  }
}

/// Manages outbound call creation, idempotent request retries, and 2s polling.
class CallController extends Notifier<CallState> {
  static const Duration pollInterval = Duration(seconds: 2);
  static const _uuid = Uuid();

  Timer? _pollTimer;

  @override
  CallState build() {
    final realtimeSub = ref
        .read(realtimeServiceProvider)
        .eventStream
        .listen(_handleRealtimeEvent);
    ref.onDispose(() {
      unawaited(realtimeSub.cancel());
      _stopPolling();
    });
    return const CallState();
  }

  void _handleRealtimeEvent(RealtimeEvent event) {
    if (event.eventName != 'call.updated') {
      return;
    }
    final activeCall = state.call;
    if (activeCall == null || !state.isActive) {
      return;
    }
    final eventCallId = event.payload?['id']?.toString();
    if (eventCallId != null &&
        eventCallId.isNotEmpty &&
        eventCallId != activeCall.id) {
      return;
    }
    unawaited(pollOnce());
  }

  /// Starts a new outbound call tap, generating a `client_request_id` ONCE.
  Future<CallState> startCall({
    String? leadId,
    String? followUpId,
    String? phone,
    String? displayName,
  }) {
    _stopPolling();
    final target = CallTarget(
      leadId: leadId,
      followUpId: followUpId,
      phone: phone,
      displayName: displayName,
    );
    final requestId = _uuid.v4();
    return _submitStartCall(target: target, clientRequestId: requestId);
  }

  /// Retries an interrupted/timed-out `POST /calls` using the SAME
  /// `client_request_id`.
  Future<CallState> retrySameRequest() async {
    final target = state.target;
    final requestId = state.clientRequestId;
    if (target == null || requestId == null) {
      return state;
    }
    return _submitStartCall(target: target, clientRequestId: requestId);
  }

  /// Starts a fresh call attempt after a terminal `busy`/`unanswered`/`failed`
  /// call result.
  Future<CallState> tryAgain() async {
    final target = state.target;
    if (target == null) {
      return state;
    }
    return startCall(
      leadId: target.leadId,
      followUpId: target.followUpId,
      phone: target.phone,
      displayName: target.displayName,
    );
  }

  Future<CallState> _submitStartCall({
    required CallTarget target,
    required String clientRequestId,
  }) async {
    state = CallState(
      phase: CallPhase.requesting,
      target: target,
      clientRequestId: clientRequestId,
    );

    final result = await ref.read(callRepositoryProvider).startCall(
          clientRequestId: clientRequestId,
          leadId: target.leadId,
          followUpId: target.followUpId,
          phone: target.phone,
        );

    switch (result) {
      case Success<StartCallResult>(:final value):
        final phase = _phaseFromStatus(value.call.status);
        state = state.copyWith(
          phase: phase,
          call: value.call,
          alreadyExisted: value.alreadyExisted,
          clearError: true,
          clearPendingOutcomeCallId: true,
        );
        if (state.isActive) {
          _startPolling();
        } else {
          _stopPolling();
        }
      case Failure<StartCallResult>(:final error):
        if (error.code == AppErrorCode.dispositionRequired) {
          state = state.copyWith(
            phase: CallPhase.idle,
            pendingOutcomeCallId: error.pendingCallId,
            error: error,
          );
        } else {
          state = state.copyWith(
            phase: CallPhase.failed,
            error: error,
            clearPendingOutcomeCallId: true,
          );
        }
    }
    return state;
  }

  /// Polls `GET /calls/{id}` once and stops polling on terminal statuses.
  Future<void> pollOnce() async {
    final activeCall = state.call;
    if (activeCall == null || !state.isActive) {
      _stopPolling();
      return;
    }

    final result = await ref.read(callRepositoryProvider).getCall(activeCall.id);
    switch (result) {
      case Success<Call>(:final value):
        final phase = _phaseFromStatus(value.status);
        state = state.copyWith(
          phase: phase,
          call: value,
          clearError: true,
        );
        if (!state.isActive) {
          _stopPolling();
        }
      case Failure<Call>(:final error):
        state = state.copyWith(error: error);
    }
  }

  /// Pauses periodic polling (e.g. while native phone screen is in foreground).
  void pausePolling() => _stopPolling();

  /// Resumes polling immediately when returning to the app.
  Future<void> resumePolling() async {
    if (!state.isActive) {
      return;
    }
    await pollOnce();
    if (state.isActive) {
      _startPolling();
    }
  }

  /// Resets the controller to [CallPhase.idle] and stops any active polling.
  void reset() {
    _stopPolling();
    state = const CallState();
  }

  void _startPolling() {
    _stopPolling();
    _pollTimer = Timer.periodic(pollInterval, (_) {
      pollOnce();
    });
  }

  void _stopPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  static CallPhase _phaseFromStatus(CallStatus status) => switch (status) {
        CallStatus.reserved || CallStatus.connecting => CallPhase.connecting,
        CallStatus.answered => CallPhase.answered,
        CallStatus.busy => CallPhase.busy,
        CallStatus.unanswered => CallPhase.unanswered,
        CallStatus.failed => CallPhase.failed,
        CallStatus.ended => CallPhase.ended,
        CallStatus.unknownDefaultOpenApi => _logUnknownStatus(),
      };

  static CallPhase _logUnknownStatus() {
    if (kDebugMode) {
      debugPrint(
        '[CALL] Unknown CallStatus value received; mapping safely to Connecting.',
      );
    }
    return CallPhase.connecting;
  }
}

/// Global outbound call controller provider.
final callControllerProvider =
    NotifierProvider<CallController, CallState>(CallController.new);
