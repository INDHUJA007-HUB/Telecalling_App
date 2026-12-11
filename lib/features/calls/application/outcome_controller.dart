import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:myconnect_api/myconnect_api.dart';

import '../../../core/errors.dart';
import '../../../core/result.dart';
import '../../../data/providers.dart';
import '../../followups/application/followups_controller.dart';
import '../../leads/application/leads_controller.dart';
import '../../today/application/today_controller.dart';
import 'call_controller.dart';
import 'outcome_draft_store.dart';
import 'pending_outcome_controller.dart';

/// Immutable state for the call outcome form (`/calls/:id/outcome`).
class OutcomeFormState {
  /// Creates an [OutcomeFormState].
  const OutcomeFormState({
    required this.callId,
    this.call,
    this.disposition,
    this.notes = '',
    this.callbackAt,
    this.isLoading = true,
    this.isSaving = false,
    this.savedOfflinePendingRetry = false,
    this.error,
  });

  /// Identifier of the call whose outcome is being saved.
  final String callId;

  /// Optional call metadata loaded from `GET /calls/{id}`.
  final Call? call;

  /// Selected disposition.
  final Disposition? disposition;

  /// Notes text (max 2000 characters).
  final String notes;

  /// Future callback timestamp when [disposition] is `callback_requested`.
  final DateTime? callbackAt;

  /// Whether draft/call details are loading.
  final bool isLoading;

  /// Whether `PUT /calls/:id/disposition` is in flight.
  final bool isSaving;

  /// True when saving failed due to connection/timeout and draft is kept locally.
  final bool savedOfflinePendingRetry;

  /// Latest validation or server error.
  final AppError? error;

  /// Returns a copy with updated fields.
  OutcomeFormState copyWith({
    Call? call,
    Disposition? disposition,
    String? notes,
    DateTime? callbackAt,
    bool clearCallbackAt = false,
    bool? isLoading,
    bool? isSaving,
    bool? savedOfflinePendingRetry,
    AppError? error,
    bool clearError = false,
  }) {
    return OutcomeFormState(
      callId: callId,
      call: call ?? this.call,
      disposition: disposition ?? this.disposition,
      notes: notes ?? this.notes,
      callbackAt: clearCallbackAt ? null : (callbackAt ?? this.callbackAt),
      isLoading: isLoading ?? this.isLoading,
      isSaving: isSaving ?? this.isSaving,
      savedOfflinePendingRetry:
          savedOfflinePendingRetry ?? this.savedOfflinePendingRetry,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

/// Manages draft persistence, validation, and submission for `/calls/:id/outcome`.
class OutcomeController extends Notifier<OutcomeFormState> {
  /// Creates an [OutcomeController] for [callId].
  OutcomeController(this.callId);

  /// Target call ID.
  final String callId;

  @override
  OutcomeFormState build() {
    Future.microtask(_loadInitial);
    return OutcomeFormState(callId: callId, isLoading: true);
  }

  Future<void> _loadInitial() async {
    final draft = await ref.read(outcomeDraftStoreProvider).readDraft(callId);
    final activeCall = ref.read(callControllerProvider).call;
    final Call? resolvedCall;
    if (activeCall != null && activeCall.id == callId) {
      resolvedCall = activeCall;
    } else {
      resolvedCall = (await ref.read(callRepositoryProvider).getCall(callId))
          .valueOrNull;
    }
    if (!ref.mounted) {
      return;
    }
    state = state.copyWith(
      call: resolvedCall,
      disposition: draft?.disposition,
      notes: draft?.notes ?? '',
      callbackAt: draft?.callbackAt,
      isLoading: false,
    );
  }

  /// Updates the selected disposition and persists the draft immediately.
  Future<void> setDisposition(Disposition disposition) async {
    final clearCallback = disposition != Disposition.callbackRequested;
    state = state.copyWith(
      disposition: disposition,
      clearCallbackAt: clearCallback,
      clearError: true,
      savedOfflinePendingRetry: false,
    );
    await _persistDraft();
  }

  /// Updates notes text and persists the draft immediately.
  Future<void> setNotes(String notes) async {
    state = state.copyWith(
      notes: notes,
      clearError: true,
      savedOfflinePendingRetry: false,
    );
    await _persistDraft();
  }

  /// Updates scheduled callback timestamp and persists the draft immediately.
  Future<void> setCallbackAt(DateTime callbackAt) async {
    state = state.copyWith(
      callbackAt: callbackAt.toUtc(),
      clearError: true,
      savedOfflinePendingRetry: false,
    );
    await _persistDraft();
  }

  Future<void> _persistDraft() {
    return ref.read(outcomeDraftStoreProvider).saveDraft(
          callId,
          OutcomeDraft(
            disposition: state.disposition,
            notes: state.notes,
            callbackAt: state.callbackAt,
          ),
        );
  }

  /// Validates and submits `PUT /calls/{id}/disposition`.
  ///
  /// Deletes the local draft ONLY after the server confirms success.
  Future<bool> save() async {
    final validationError = _validate();
    if (validationError != null) {
      state = state.copyWith(error: validationError);
      return false;
    }

    state = state.copyWith(
      isSaving: true,
      clearError: true,
      savedOfflinePendingRetry: false,
    );

    final trimmedNotes = state.notes.trim();
    final result = await ref.read(callRepositoryProvider).saveDisposition(
          callId: callId,
          disposition: state.disposition!,
          notes: trimmedNotes.isEmpty ? null : trimmedNotes,
          callbackAt: state.disposition == Disposition.callbackRequested
              ? state.callbackAt
              : null,
        );

    switch (result) {
      case Success<Call>():
        await ref.read(outcomeDraftStoreProvider).deleteDraft(callId);
        ref.read(pendingOutcomeControllerProvider.notifier).clearPending();
        ref.read(callControllerProvider.notifier).reset();
        ref.invalidate(todayControllerProvider);
        ref.invalidate(leadsControllerProvider);
        ref.invalidate(followUpsControllerProvider);
        if (!ref.mounted) {
          return true;
        }
        state = state.copyWith(isSaving: false);
        return true;
      case Failure<Call>(:final error):
        final isOffline = error.code == AppErrorCode.network ||
            error.code == AppErrorCode.timeout;
        if (!ref.mounted) {
          return false;
        }
        state = state.copyWith(
          isSaving: false,
          savedOfflinePendingRetry: isOffline,
          error: error,
        );
        return false;
    }
  }

  AppError? _validate() {
    if (state.disposition == null) {
      return const AppError(
        code: AppErrorCode.validationFailed,
        message: 'Select a call outcome.',
      );
    }
    if (state.notes.length > 2000) {
      return const AppError(
        code: AppErrorCode.validationFailed,
        message: 'Notes must be at most 2000 characters.',
      );
    }
    if (state.disposition == Disposition.callbackRequested) {
      final cb = state.callbackAt;
      if (cb == null || !cb.toUtc().isAfter(DateTime.now().toUtc())) {
        return const AppError(
          code: AppErrorCode.validationFailed,
          message: 'Please choose a future callback date and time.',
          details: {
            'fields': {
              'callback_at': ['A future callback date and time is required.'],
            },
          },
        );
      }
    }
    return null;
  }
}

/// Family provider for [OutcomeController] keyed by `callId`.
final outcomeControllerProvider = NotifierProvider.autoDispose
    .family<OutcomeController, OutcomeFormState, String>(
  OutcomeController.new,
);
