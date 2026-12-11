import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:myconnect_api/myconnect_api.dart';

import '../../../core/errors.dart';
import '../../../core/formatters.dart';
import '../../../core/result.dart';
import '../../../data/providers.dart';
import '../../today/application/today_controller.dart';

/// Time buckets displayed on the Follow-ups screen.
enum FollowUpBucket {
  /// Tasks marked `overdue` or whose due time has passed while still open.
  overdue,

  /// Open or completed tasks due today in IST (UTC+05:30).
  today,

  /// Tasks due on a future IST calendar day.
  upcoming,
}

/// Follow-ups grouped into Overdue, Today, and Upcoming sections.
class GroupedFollowUps {
  /// Creates a [GroupedFollowUps].
  const GroupedFollowUps({
    this.overdue = const [],
    this.today = const [],
    this.upcoming = const [],
  });

  /// Tasks requiring overdue attention.
  final List<FollowUp> overdue;

  /// Tasks due today in IST.
  final List<FollowUp> today;

  /// Tasks scheduled for future IST dates.
  final List<FollowUp> upcoming;

  /// Whether all three buckets are empty.
  bool get isEmpty => overdue.isEmpty && today.isEmpty && upcoming.isEmpty;
}

/// Groups [items] into Overdue, Today, and Upcoming using IST (UTC+05:30).
GroupedFollowUps groupFollowUps(
  List<FollowUp> items, {
  DateTime? nowUtc,
}) {
  final now = (nowUtc ?? DateTime.now()).toUtc();
  final nowIst = toIst(now);
  final todayIst = DateTime(nowIst.year, nowIst.month, nowIst.day);

  final overdue = <FollowUp>[];
  final today = <FollowUp>[];
  final upcoming = <FollowUp>[];

  for (final item in items) {
    final dueUtc = item.dueAt.toUtc();
    final dueIst = toIst(dueUtc);
    final dueDayIst = DateTime(dueIst.year, dueIst.month, dueIst.day);

    final isOverdue = item.status == FollowUpStatus.overdue ||
        (item.status != FollowUpStatus.completed && dueUtc.isBefore(now));
    if (isOverdue) {
      overdue.add(item);
    } else if (!dueDayIst.isAfter(todayIst)) {
      today.add(item);
    } else {
      upcoming.add(item);
    }
  }

  return GroupedFollowUps(
    overdue: overdue,
    today: today,
    upcoming: upcoming,
  );
}

/// State for the paginated, filterable Follow-ups tab.
class FollowUpsState {
  /// Creates a [FollowUpsState].
  const FollowUpsState({
    this.items = const [],
    this.patchedById = const {},
    this.nextCursor,
    this.statusFilter,
    this.isLoadingInitial = false,
    this.isLoadingMore = false,
    this.error,
    this.loadMoreError,
  });

  /// Loaded follow-ups across fetched pages, sorted by `due_at` ascending.
  final List<FollowUp> items;

  /// Recently patched follow-ups kept accessible even when filtered out of [items].
  final Map<String, FollowUp> patchedById;

  /// Cursor for the next page, or `null` when exhausted.
  final String? nextCursor;

  /// Active [FollowUpStatus] filter, or `null` for all statuses.
  final FollowUpStatus? statusFilter;

  /// Whether the first page is loading.
  final bool isLoadingInitial;

  /// Whether an additional page is loading.
  final bool isLoadingMore;

  /// Error on initial page load.
  final AppError? error;

  /// Error while loading the next page.
  final AppError? loadMoreError;

  /// Whether more pages can be loaded.
  bool get hasMore => nextCursor != null && nextCursor!.isNotEmpty;

  /// Returns a copy with updated fields.
  FollowUpsState copyWith({
    List<FollowUp>? items,
    Map<String, FollowUp>? patchedById,
    String? nextCursor,
    bool clearNextCursor = false,
    FollowUpStatus? statusFilter,
    bool clearStatusFilter = false,
    bool? isLoadingInitial,
    bool? isLoadingMore,
    AppError? error,
    bool clearError = false,
    AppError? loadMoreError,
    bool clearLoadMoreError = false,
  }) {
    return FollowUpsState(
      items: items ?? this.items,
      patchedById: patchedById ?? this.patchedById,
      nextCursor: clearNextCursor ? null : (nextCursor ?? this.nextCursor),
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

/// Manages filtering, cursor pagination, and mutations for Follow-ups.
class FollowUpsController extends Notifier<FollowUpsState> {
  static const int pageLimit = 20;

  int _requestToken = 0;

  @override
  FollowUpsState build() {
    Future.microtask(loadFirstPage);
    return const FollowUpsState(isLoadingInitial: true);
  }

  /// Updates the active [FollowUpStatus] filter and reloads from page 1.
  Future<void> setStatusFilter(FollowUpStatus? status) async {
    if (status == state.statusFilter) {
      return;
    }
    state = status == null
        ? state.copyWith(clearStatusFilter: true)
        : state.copyWith(statusFilter: status);
    await loadFirstPage();
  }

  /// Loads or refreshes the first page of follow-ups.
  Future<void> loadFirstPage() async {
    final token = ++_requestToken;
    state = state.copyWith(
      isLoadingInitial: true,
      isLoadingMore: false,
      clearError: true,
      clearLoadMoreError: true,
    );

    final result = await ref.read(followUpRepositoryProvider).getFollowUps(
          status: state.statusFilter,
          limit: pageLimit,
        );
    if (token != _requestToken) {
      return;
    }

    switch (result) {
      case Success<CursorPage<FollowUp>>(:final value):
        final sorted = List<FollowUp>.of(value.items)
          ..sort((a, b) => a.dueAt.compareTo(b.dueAt));
        state = state.copyWith(
          items: sorted,
          patchedById: const {},
          nextCursor: value.nextCursor,
          clearNextCursor: value.nextCursor == null,
          isLoadingInitial: false,
          clearError: true,
        );
      case Failure<CursorPage<FollowUp>>(:final error):
        state = state.copyWith(
          isLoadingInitial: false,
          error: error,
        );
    }
  }

  /// Appends the next cursor page of follow-ups if available.
  Future<void> loadMore() async {
    if (state.isLoadingInitial || state.isLoadingMore || !state.hasMore) {
      return;
    }
    final token = _requestToken;
    final cursor = state.nextCursor;
    state = state.copyWith(isLoadingMore: true, clearLoadMoreError: true);

    final result = await ref.read(followUpRepositoryProvider).getFollowUps(
          status: state.statusFilter,
          limit: pageLimit,
          cursor: cursor,
        );
    if (token != _requestToken) {
      return;
    }

    switch (result) {
      case Success<CursorPage<FollowUp>>(:final value):
        final combined = [...state.items, ...value.items]
          ..sort((a, b) => a.dueAt.compareTo(b.dueAt));
        state = state.copyWith(
          items: combined,
          nextCursor: value.nextCursor,
          clearNextCursor: value.nextCursor == null,
          isLoadingMore: false,
        );
      case Failure<CursorPage<FollowUp>>(:final error):
        state = state.copyWith(
          isLoadingMore: false,
          loadMoreError: error,
        );
    }
  }

  /// Completes a follow-up (`PATCH /follow-ups/{id}` with `action=complete`).
  Future<Result<FollowUp>> completeFollowUp(String id, {String? notes}) async {
    final result = await ref
        .read(followUpRepositoryProvider)
        .completeFollowUp(id, notes: notes);
    if (result case Success<FollowUp>(:final value)) {
      _applyMutation(value);
    }
    return result;
  }

  /// Reschedules a follow-up (`PATCH /follow-ups/{id}` with `action=reschedule`).
  Future<Result<FollowUp>> rescheduleFollowUp(
    String id, {
    required DateTime dueAt,
    String? notes,
  }) async {
    final result = await ref
        .read(followUpRepositoryProvider)
        .rescheduleFollowUp(id, dueAt: dueAt, notes: notes);
    if (result case Success<FollowUp>(:final value)) {
      _applyMutation(value);
    }
    return result;
  }

  void _applyMutation(FollowUp updated) {
    final updatedPatchMap = Map<String, FollowUp>.of(state.patchedById)
      ..[updated.id] = updated;

    final matchesFilter =
        state.statusFilter == null || updated.status == state.statusFilter;
    final nextItems = List<FollowUp>.of(state.items);
    final index = nextItems.indexWhere((f) => f.id == updated.id);
    if (matchesFilter) {
      if (index != -1) {
        nextItems[index] = updated;
      } else {
        nextItems.add(updated);
      }
      nextItems.sort((a, b) => a.dueAt.compareTo(b.dueAt));
    } else if (index != -1) {
      nextItems.removeAt(index);
    }

    state = state.copyWith(
      items: nextItems,
      patchedById: updatedPatchMap,
    );
    ref.invalidate(todayControllerProvider);
    ref.invalidate(followUpDetailProvider(updated.id));
  }
}

/// Provider for the Follow-ups tab state.
final followUpsControllerProvider =
    NotifierProvider<FollowUpsController, FollowUpsState>(
  FollowUpsController.new,
);

/// Resolves a single [FollowUp] by ID from cached lists, Today, or `GET /follow-ups`.
final followUpDetailProvider =
    FutureProvider.autoDispose.family<FollowUp, String>(
  (ref, id) async {
    final followUpsState = ref.read(followUpsControllerProvider);
    final patched = followUpsState.patchedById[id];
    if (patched != null) {
      return patched;
    }
    for (final item in followUpsState.items) {
      if (item.id == id) {
        return item;
      }
    }

    final today = ref.read(todayControllerProvider).value;
    if (today != null) {
      for (final item in today.overdueFollowUps) {
        if (item.id == id) {
          return item;
        }
      }
      for (final item in today.callbacksDueToday) {
        if (item.id == id) {
          return item;
        }
      }
    }

    final repo = ref.read(followUpRepositoryProvider);
    String? cursor;
    for (var page = 0; page < 10; page++) {
      final result = await repo.getFollowUps(limit: 50, cursor: cursor);
      switch (result) {
        case Success<CursorPage<FollowUp>>(:final value):
          for (final item in value.items) {
            if (item.id == id) {
              return item;
            }
          }
          cursor = value.nextCursor;
          if (cursor == null || cursor.isEmpty) {
            throw const AppError(
              code: AppErrorCode.notFound,
              message: 'Follow-up not found.',
              statusCode: 404,
            );
          }
        case Failure<CursorPage<FollowUp>>(:final error):
          throw error;
      }
    }

    throw const AppError(
      code: AppErrorCode.notFound,
      message: 'Follow-up not found.',
      statusCode: 404,
    );
  },
  retry: (_, _) => null,
);
