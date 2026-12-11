import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:myconnect_api/myconnect_api.dart';

import '../../../core/errors.dart';
import '../../../core/result.dart';
import '../../../core/services/realtime_service.dart';
import '../../calls/application/call_controller.dart';
import '../data/telephony_repository.dart';

/// Application service bridging [CallController], [TelephonyRepository], and
/// live [RealtimeService] call status events.
class TelephonyService {
  /// Creates a [TelephonyService].
  TelephonyService(this._ref);

  final Ref _ref;

  /// Stream of call-related Reverb events (`call.updated`, `call.disposition_required`).
  Stream<RealtimeEvent> get liveCallEvents =>
      _ref.read(realtimeServiceProvider).eventStream.where(
            (event) =>
                event.eventName == 'call.updated' ||
                event.eventName == 'call.disposition_required',
          );

  /// Initiates an outbound call through [CallController], reusing idempotent
  /// `client_request_id` semantics and enforcing `409` guards.
  Future<CallState> startCall({
    String? leadId,
    String? followUpId,
    String? phone,
    String? displayName,
  }) {
    return _ref.read(callControllerProvider.notifier).startCall(
          leadId: leadId,
          followUpId: followUpId,
          phone: phone,
          displayName: displayName,
        );
  }

  /// Fetches cursor-paginated call history logs from Laravel.
  Future<Result<CursorPage<Call>>> fetchCallLogs({
    bool pendingOnly = false,
    int limit = 20,
    String? cursor,
  }) {
    return _ref.read(telephonyRepositoryProvider).getCallLogs(
          pendingOnly: pendingOnly,
          limit: limit,
          cursor: cursor,
        );
  }
}

/// Provider exposing [TelephonyService].
final telephonyServiceProvider = Provider<TelephonyService>((ref) {
  return TelephonyService(ref);
});

/// Paginated call history state for [CallHistoryController].
class CallHistoryState {
  /// Creates a [CallHistoryState].
  const CallHistoryState({
    this.items = const [],
    this.nextCursor,
    this.isLoadingInitial = false,
    this.isLoadingMore = false,
    this.error,
    this.loadMoreError,
  });

  /// Loaded call records.
  final List<Call> items;

  /// Next page cursor, or `null` when exhausted.
  final String? nextCursor;

  /// Whether page 1 is loading.
  final bool isLoadingInitial;

  /// Whether an additional page is loading.
  final bool isLoadingMore;

  /// Initial load error.
  final AppError? error;

  /// Pagination error.
  final AppError? loadMoreError;

  /// Whether more pages exist.
  bool get hasMore => nextCursor != null && nextCursor!.isNotEmpty;

  /// Returns a copy with updated fields.
  CallHistoryState copyWith({
    List<Call>? items,
    String? nextCursor,
    bool clearNextCursor = false,
    bool? isLoadingInitial,
    bool? isLoadingMore,
    AppError? error,
    bool clearError = false,
    AppError? loadMoreError,
    bool clearLoadMoreError = false,
  }) {
    return CallHistoryState(
      items: items ?? this.items,
      nextCursor: clearNextCursor ? null : (nextCursor ?? this.nextCursor),
      isLoadingInitial: isLoadingInitial ?? this.isLoadingInitial,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      error: clearError ? null : (error ?? this.error),
      loadMoreError:
          clearLoadMoreError ? null : (loadMoreError ?? this.loadMoreError),
    );
  }
}

/// Manages cursor-paginated call history logs and live refresh on call events.
class CallHistoryController extends Notifier<CallHistoryState> {
  static const int pageLimit = 20;

  @override
  CallHistoryState build() {
    final sub = ref.read(telephonyServiceProvider).liveCallEvents.listen((_) {
      loadFirstPage();
    });
    ref.onDispose(sub.cancel);
    Future.microtask(loadFirstPage);
    return const CallHistoryState(isLoadingInitial: true);
  }

  /// Loads page 1 of call history.
  Future<void> loadFirstPage() async {
    state = state.copyWith(
      isLoadingInitial: true,
      isLoadingMore: false,
      clearError: true,
      clearLoadMoreError: true,
    );

    final result = await ref
        .read(telephonyServiceProvider)
        .fetchCallLogs(limit: pageLimit);

    switch (result) {
      case Success<CursorPage<Call>>(:final value):
        state = state.copyWith(
          items: value.items,
          nextCursor: value.nextCursor,
          clearNextCursor: value.nextCursor == null,
          isLoadingInitial: false,
          clearError: true,
        );
      case Failure<CursorPage<Call>>(:final error):
        state = state.copyWith(
          isLoadingInitial: false,
          error: error,
        );
    }
  }

  /// Appends the next page of call history when available.
  Future<void> loadMore() async {
    if (state.isLoadingInitial || state.isLoadingMore || !state.hasMore) {
      return;
    }
    state = state.copyWith(isLoadingMore: true, clearLoadMoreError: true);

    final result = await ref.read(telephonyServiceProvider).fetchCallLogs(
          limit: pageLimit,
          cursor: state.nextCursor,
        );

    switch (result) {
      case Success<CursorPage<Call>>(:final value):
        state = state.copyWith(
          items: [...state.items, ...value.items],
          nextCursor: value.nextCursor,
          clearNextCursor: value.nextCursor == null,
          isLoadingMore: false,
        );
      case Failure<CursorPage<Call>>(:final error):
        state = state.copyWith(
          isLoadingMore: false,
          loadMoreError: error,
        );
    }
  }
}

/// Provider for [CallHistoryController].
final callHistoryControllerProvider =
    NotifierProvider.autoDispose<CallHistoryController, CallHistoryState>(
  CallHistoryController.new,
);
