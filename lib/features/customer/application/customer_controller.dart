import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:myconnect_api/myconnect_api.dart';

import '../../../core/errors.dart';
import '../../../core/result.dart';
import '../../../data/providers.dart';

/// Provider fetching a [Customer] profile (`GET /customers/{id}`).
final customerProvider = FutureProvider.autoDispose.family<Customer, String>(
  (ref, id) async {
    final result = await ref.read(customerRepositoryProvider).getCustomer(id);
    return switch (result) {
      Success<Customer>(:final value) => value,
      Failure<Customer>(:final error) => throw error,
    };
  },
  retry: (_, _) => null,
);

/// State for a customer's cursor-paginated interaction timeline.
class CustomerTimelineState {
  /// Creates a [CustomerTimelineState].
  const CustomerTimelineState({
    this.items = const [],
    this.nextCursor,
    this.isLoadingInitial = false,
    this.isLoadingMore = false,
    this.error,
    this.loadMoreError,
  });

  /// Loaded interactions (newest first).
  final List<Interaction> items;

  /// Cursor for the next page, or `null` at the end.
  final String? nextCursor;

  /// Whether the first page is loading.
  final bool isLoadingInitial;

  /// Whether a subsequent page is loading.
  final bool isLoadingMore;

  /// Initial load error.
  final AppError? error;

  /// Next-page load error.
  final AppError? loadMoreError;

  /// Whether more interactions are available.
  bool get hasMore => nextCursor != null && nextCursor!.isNotEmpty;

  /// Returns a copy with updated fields.
  CustomerTimelineState copyWith({
    List<Interaction>? items,
    String? nextCursor,
    bool clearNextCursor = false,
    bool? isLoadingInitial,
    bool? isLoadingMore,
    AppError? error,
    bool clearError = false,
    AppError? loadMoreError,
    bool clearLoadMoreError = false,
  }) {
    return CustomerTimelineState(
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

/// Manages paginated timeline loading for [customerId].
class CustomerTimelineController extends Notifier<CustomerTimelineState> {
  /// Creates a [CustomerTimelineController].
  CustomerTimelineController(this.customerId);

  /// Customer identifier.
  final String customerId;

  static const int pageLimit = 20;

  @override
  CustomerTimelineState build() {
    Future.microtask(loadFirstPage);
    return const CustomerTimelineState(isLoadingInitial: true);
  }

  /// Loads or refreshes the first page of timeline interactions.
  Future<void> loadFirstPage() async {
    state = state.copyWith(
      isLoadingInitial: true,
      isLoadingMore: false,
      clearError: true,
      clearLoadMoreError: true,
    );
    final result = await ref.read(customerRepositoryProvider).getInteractions(
          customerId,
          limit: pageLimit,
        );
    switch (result) {
      case Success<CursorPage<Interaction>>(:final value):
        state = state.copyWith(
          items: value.items,
          nextCursor: value.nextCursor,
          clearNextCursor: value.nextCursor == null,
          isLoadingInitial: false,
        );
      case Failure<CursorPage<Interaction>>(:final error):
        state = state.copyWith(
          isLoadingInitial: false,
          error: error,
        );
    }
  }

  /// Appends the next page of timeline interactions.
  Future<void> loadMore() async {
    if (state.isLoadingInitial || state.isLoadingMore || !state.hasMore) {
      return;
    }
    final cursor = state.nextCursor;
    state = state.copyWith(isLoadingMore: true, clearLoadMoreError: true);

    final result = await ref.read(customerRepositoryProvider).getInteractions(
          customerId,
          limit: pageLimit,
          cursor: cursor,
        );
    switch (result) {
      case Success<CursorPage<Interaction>>(:final value):
        state = state.copyWith(
          items: [...state.items, ...value.items],
          nextCursor: value.nextCursor,
          clearNextCursor: value.nextCursor == null,
          isLoadingMore: false,
        );
      case Failure<CursorPage<Interaction>>(:final error):
        state = state.copyWith(
          isLoadingMore: false,
          loadMoreError: error,
        );
    }
  }
}

/// Provider for a customer's paginated interaction timeline.
final customerTimelineProvider = NotifierProvider.autoDispose.family<
    CustomerTimelineController, CustomerTimelineState, String>(
  CustomerTimelineController.new,
);
