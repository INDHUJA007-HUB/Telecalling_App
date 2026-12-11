import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:myconnect_api/myconnect_api.dart';

import '../../../core/errors.dart';
import '../../../core/result.dart';
import '../../../data/providers.dart';

/// State for the paginated, searchable, filterable My Leads list.
class LeadsState {
  /// Creates a [LeadsState].
  const LeadsState({
    this.items = const [],
    this.nextCursor,
    this.query = '',
    this.statusFilter,
    this.isLoadingInitial = false,
    this.isLoadingMore = false,
    this.error,
    this.loadMoreError,
  });

  /// Loaded leads across fetched pages.
  final List<Lead> items;

  /// Cursor for the next page, or `null` when at the end.
  final String? nextCursor;

  /// Active search query.
  final String query;

  /// Active status filter, or `null` for all statuses.
  final LeadStatus? statusFilter;

  /// Whether the first page is currently loading.
  final bool isLoadingInitial;

  /// Whether a subsequent page is currently loading.
  final bool isLoadingMore;

  /// Error for initial load.
  final AppError? error;

  /// Error when loading the next page.
  final AppError? loadMoreError;

  /// Whether more pages can be fetched.
  bool get hasMore => nextCursor != null && nextCursor!.isNotEmpty;

  /// Returns a copy with updated fields.
  LeadsState copyWith({
    List<Lead>? items,
    String? nextCursor,
    bool clearNextCursor = false,
    String? query,
    LeadStatus? statusFilter,
    bool clearStatusFilter = false,
    bool? isLoadingInitial,
    bool? isLoadingMore,
    AppError? error,
    bool clearError = false,
    AppError? loadMoreError,
    bool clearLoadMoreError = false,
  }) {
    return LeadsState(
      items: items ?? this.items,
      nextCursor: clearNextCursor ? null : (nextCursor ?? this.nextCursor),
      query: query ?? this.query,
      statusFilter:
          clearStatusFilter ? null : (statusFilter ?? this.statusFilter),
      isLoadingInitial: isLoadingInitial ?? this.isLoadingInitial,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      error: clearError ? null : (error ?? this.error),
      loadMoreError:
          clearLoadMoreError ? null : (loadMoreError ?? this.loadMoreError),
    );
  }
}

/// Manages searching, filtering, and cursor pagination for My Leads.
class LeadsController extends Notifier<LeadsState> {
  static const int pageLimit = 20;

  int _requestToken = 0;

  @override
  LeadsState build() {
    Future.microtask(() => loadFirstPage());
    return const LeadsState(isLoadingInitial: true);
  }

  /// Updates the search query and reloads from the first page.
  Future<void> setQuery(String query) async {
    final normalized = query.trim();
    if (normalized == state.query && !state.isLoadingInitial) {
      return;
    }
    state = state.copyWith(query: normalized);
    await loadFirstPage();
  }

  /// Updates the [LeadStatus] filter and reloads from the first page.
  Future<void> setStatusFilter(LeadStatus? status) async {
    if (status == state.statusFilter) {
      return;
    }
    state = status == null
        ? state.copyWith(clearStatusFilter: true)
        : state.copyWith(statusFilter: status);
    await loadFirstPage();
  }

  /// Loads (or refreshes) the first page of leads.
  Future<void> loadFirstPage() async {
    final token = ++_requestToken;
    state = state.copyWith(
      isLoadingInitial: true,
      isLoadingMore: false,
      clearError: true,
      clearLoadMoreError: true,
    );

    final result = await ref.read(leadRepositoryProvider).getLeads(
          query: state.query.isEmpty ? null : state.query,
          status: state.statusFilter,
          limit: pageLimit,
        );
    if (token != _requestToken) {
      return;
    }

    switch (result) {
      case Success<CursorPage<Lead>>(:final value):
        state = state.copyWith(
          items: value.items,
          nextCursor: value.nextCursor,
          clearNextCursor: value.nextCursor == null,
          isLoadingInitial: false,
          clearError: true,
        );
      case Failure<CursorPage<Lead>>(:final error):
        state = state.copyWith(
          isLoadingInitial: false,
          error: error,
        );
    }
  }

  /// Appends the next page of leads if available.
  Future<void> loadMore() async {
    if (state.isLoadingInitial || state.isLoadingMore || !state.hasMore) {
      return;
    }
    final token = _requestToken;
    final cursor = state.nextCursor;
    state = state.copyWith(isLoadingMore: true, clearLoadMoreError: true);

    final result = await ref.read(leadRepositoryProvider).getLeads(
          query: state.query.isEmpty ? null : state.query,
          status: state.statusFilter,
          limit: pageLimit,
          cursor: cursor,
        );
    if (token != _requestToken) {
      return;
    }

    switch (result) {
      case Success<CursorPage<Lead>>(:final value):
        state = state.copyWith(
          items: [...state.items, ...value.items],
          nextCursor: value.nextCursor,
          clearNextCursor: value.nextCursor == null,
          isLoadingMore: false,
        );
      case Failure<CursorPage<Lead>>(:final error):
        state = state.copyWith(
          isLoadingMore: false,
          loadMoreError: error,
        );
    }
  }
}

/// Provider for the My Leads tab state.
final leadsControllerProvider =
    NotifierProvider<LeadsController, LeadsState>(LeadsController.new);

/// Provider fetching a single [LeadDetail] by ID.
final leadDetailProvider = FutureProvider.autoDispose.family<LeadDetail, String>(
  (ref, id) async {
    final result = await ref.read(leadRepositoryProvider).getLeadDetail(id);
    return switch (result) {
      Success<LeadDetail>(:final value) => value,
      Failure<LeadDetail>(:final error) => throw error,
    };
  },
  retry: (_, _) => null,
);
