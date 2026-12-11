import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:myconnect_api/myconnect_api.dart';

import '../../../core/result.dart';
import '../../../data/providers.dart';
import 'call_controller.dart';
import 'outcome_draft_store.dart';

/// State for pending outcome recovery (`GET /calls?disposition=pending`).
class PendingOutcomeState {
  /// Creates a [PendingOutcomeState].
  const PendingOutcomeState({
    this.pendingCall,
    this.openFormCallId,
    this.isChecking = false,
  });

  /// Call currently awaiting an outcome, if any.
  final Call? pendingCall;

  /// One-shot call ID requesting immediate navigation to `/calls/:id/outcome`.
  final String? openFormCallId;

  /// Whether a `GET /calls?disposition=pending` check is running.
  final bool isChecking;

  /// Returns a copy with updated fields.
  PendingOutcomeState copyWith({
    Call? pendingCall,
    bool clearPendingCall = false,
    String? openFormCallId,
    bool clearOpenFormCallId = false,
    bool? isChecking,
  }) {
    return PendingOutcomeState(
      pendingCall: clearPendingCall ? null : (pendingCall ?? this.pendingCall),
      openFormCallId:
          clearOpenFormCallId ? null : (openFormCallId ?? this.openFormCallId),
      isChecking: isChecking ?? this.isChecking,
    );
  }
}

/// Checks `GET /calls?disposition=pending` on app start, resume, and reconnect.
class PendingOutcomeController extends Notifier<PendingOutcomeState> {
  bool _wasInCallBeforePause = false;

  @override
  PendingOutcomeState build() => const PendingOutcomeState();

  /// Marks that the app went to background while a call was active.
  void noteAppPaused() {
    final callState = ref.read(callControllerProvider);
    if (callState.isActive || callState.phase == CallPhase.requesting) {
      _wasInCallBeforePause = true;
    }
  }

  /// Checks `GET /calls?disposition=pending`.
  ///
  /// When [fromResume] is `true` and the app was paused during a call, sets
  /// [PendingOutcomeState.openFormCallId] so the shell opens the outcome form.
  Future<void> checkPending({bool fromResume = false}) async {
    state = state.copyWith(isChecking: true);
    final result = await ref
        .read(callRepositoryProvider)
        .getCalls(pendingOnly: true, limit: 1);

    switch (result) {
      case Success<CursorPage<Call>>(:final value):
        final pending = value.items.isNotEmpty ? value.items.first : null;
        final shouldOpen = fromResume &&
            _wasInCallBeforePause &&
            pending != null;
        if (fromResume) {
          _wasInCallBeforePause = false;
        }
        state = state.copyWith(
          pendingCall: pending,
          clearPendingCall: pending == null,
          openFormCallId: shouldOpen ? pending.id : null,
          clearOpenFormCallId: !shouldOpen,
          isChecking: false,
        );
      case Failure<CursorPage<Call>>():
        state = state.copyWith(isChecking: false);
    }
  }

  /// Triggered when network connectivity returns after an offline error.
  Future<void> onNetworkReconnect() => checkPending(fromResume: false);

  /// Clears the one-shot navigation trigger after the shell opens the form.
  void consumeOpenFormNavigation() {
    if (state.openFormCallId != null) {
      state = state.copyWith(clearOpenFormCallId: true);
    }
  }

  /// Clears pending state once an outcome has been saved.
  void clearPending() {
    _wasInCallBeforePause = false;
    state = const PendingOutcomeState();
  }
}

/// Provider for [OutcomeDraftStore].
final outcomeDraftStoreProvider = Provider<OutcomeDraftStore>((ref) {
  return const SharedPreferencesOutcomeDraftStore();
});

/// Provider for [PendingOutcomeController].
final pendingOutcomeControllerProvider =
    NotifierProvider<PendingOutcomeController, PendingOutcomeState>(
  PendingOutcomeController.new,
);
