import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:myconnect_api/myconnect_api.dart';

import '../../../core/errors.dart';
import '../../../core/result.dart';
import '../../../data/providers.dart';

/// State for `/inbound/:callId` showing live inbound caller context.
class InboundAlertState {
  /// Creates an [InboundAlertState].
  const InboundAlertState({
    required this.callId,
    this.call,
    this.lastInteraction,
    this.isLoading = true,
    this.error,
  });

  /// Target inbound call ID.
  final String callId;

  /// Latest call details from `GET /calls/{id}`.
  final Call? call;

  /// Latest customer interaction summary when a matched customer exists.
  final Interaction? lastInteraction;

  /// Whether initial fetch is in flight.
  final bool isLoading;

  /// Fetch error, if any.
  final AppError? error;

  /// Whether the backend returned a matched customer for this employee.
  bool get hasMatchedCustomer =>
      call != null &&
      ((call!.customerId != null && call!.customerId!.isNotEmpty) ||
          (call!.customerName != null && call!.customerName!.isNotEmpty));

  /// Whether the call ended and requires an outcome form.
  bool get needsOutcome =>
      call != null &&
      call!.status == CallStatus.ended &&
      call!.dispositionRequired;

  /// Returns a copy with updated fields.
  InboundAlertState copyWith({
    Call? call,
    Interaction? lastInteraction,
    bool? isLoading,
    AppError? error,
    bool clearError = false,
  }) {
    return InboundAlertState(
      callId: callId,
      call: call ?? this.call,
      lastInteraction: lastInteraction ?? this.lastInteraction,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

/// Fetches `GET /calls/{id}` (plus customer last interaction if matched) and
/// polls every 2 seconds until terminal or `disposition_required = true`.
class InboundAlertController extends Notifier<InboundAlertState> {
  InboundAlertController(this.callId);

  /// Target call ID.
  final String callId;
  Timer? _pollTimer;

  @override
  InboundAlertState build() {
    ref.onDispose(() => _pollTimer?.cancel());
    Future.microtask(refresh);
    return InboundAlertState(callId: callId, isLoading: true);
  }

  /// Re-fetches `GET /calls/{id}` and starts/stops 2s polling as needed.
  Future<void> refresh() async {
    final result = await ref.read(callRepositoryProvider).getCall(callId);
    switch (result) {
      case Success<Call>(:final value):
        Interaction? lastInteraction = state.lastInteraction;
        if (lastInteraction == null &&
            value.customerId != null &&
            value.customerId!.isNotEmpty) {
          final interactionsResult = await ref
              .read(customerRepositoryProvider)
              .getInteractions(value.customerId!, limit: 1);
          if (interactionsResult
              case Success<CursorPage<Interaction>>(:final value)) {
            if (value.items.isNotEmpty) {
              lastInteraction = value.items.first;
            }
          }
        }
        state = state.copyWith(
          call: value,
          lastInteraction: lastInteraction,
          isLoading: false,
          clearError: true,
        );
        _syncPolling(value);
      case Failure<Call>(:final error):
        state = state.copyWith(
          isLoading: false,
          error: error,
        );
    }
  }

  void _syncPolling(Call call) {
    final active = call.status == CallStatus.reserved ||
        call.status == CallStatus.connecting ||
        call.status == CallStatus.answered;
    if (active) {
      _pollTimer ??= Timer.periodic(
        const Duration(seconds: 2),
        (_) => refresh(),
      );
    } else {
      _pollTimer?.cancel();
      _pollTimer = null;
    }
  }
}

/// Family provider for [InboundAlertController] keyed by `callId`.
final inboundAlertControllerProvider = NotifierProvider.autoDispose
    .family<InboundAlertController, InboundAlertState, String>(
  InboundAlertController.new,
);
