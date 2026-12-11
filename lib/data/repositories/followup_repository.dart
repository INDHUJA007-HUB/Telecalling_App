import 'package:myconnect_api/myconnect_api.dart';

import '../../core/errors.dart';
import '../../core/result.dart';
import '../api/dio_client.dart';
import 'response_sanity.dart';

/// Repository for follow-up and callback tasks.
abstract interface class FollowUpRepository {
  /// Lists cursor-paginated follow-ups (`GET /follow-ups`).
  Future<Result<CursorPage<FollowUp>>> getFollowUps({
    FollowUpStatus? status,
    int limit = 20,
    String? cursor,
  });

  /// Marks a follow-up completed (`PATCH /follow-ups/{id}` with `action=complete`).
  Future<Result<FollowUp>> completeFollowUp(String id, {String? notes});

  /// Reschedules a follow-up (`PATCH /follow-ups/{id}` with `action=reschedule`).
  Future<Result<FollowUp>> rescheduleFollowUp(
    String id, {
    required DateTime dueAt,
    String? notes,
  });
}

/// Live [FollowUpRepository] backed by [TasksApi].
class LiveFollowUpRepository implements FollowUpRepository {
  /// Creates a [LiveFollowUpRepository].
  const LiveFollowUpRepository({required this._tasksApi});

  final TasksApi _tasksApi;

  @override
  Future<Result<CursorPage<FollowUp>>> getFollowUps({
    FollowUpStatus? status,
    int limit = 20,
    String? cursor,
  }) =>
      runApiCall(() async {
        final response = await _tasksApi.followUpsGet(
          status: status,
          limit: limit,
          cursor: cursor,
        );
        final data = response.data;
        if (data == null) {
          throw const AppError(
            code: AppErrorCode.serverError,
            message: 'Empty follow-ups response.',
          );
        }
        return CursorPage<FollowUp>(
          items: [for (final item in data.data) sanitizeFollowUp(item)],
          nextCursor: data.nextCursor,
        );
      });

  @override
  Future<Result<FollowUp>> completeFollowUp(String id, {String? notes}) =>
      runApiCall(() async {
        final response = await _tasksApi.followUpsIdPatch(
          id: id,
          followUpPatch: FollowUpPatch(
            action: FollowUpPatchActionEnum.complete,
            notes: notes,
          ),
        );
        final data = response.data;
        if (data == null) {
          throw const AppError(
            code: AppErrorCode.serverError,
            message: 'Empty follow-up patch response.',
          );
        }
        return sanitizeFollowUp(data);
      });

  @override
  Future<Result<FollowUp>> rescheduleFollowUp(
    String id, {
    required DateTime dueAt,
    String? notes,
  }) {
    if (!dueAt.toUtc().isAfter(DateTime.now().toUtc())) {
      return Future.value(
        const Failure(
          AppError(
            code: AppErrorCode.validationFailed,
            message: 'Due date and time must be in the future.',
            details: {
              'fields': {
                'due_at': ['Must be a date and time in the future.'],
              },
            },
            statusCode: 422,
          ),
        ),
      );
    }

    return runApiCall(() async {
      final response = await _tasksApi.followUpsIdPatch(
        id: id,
        followUpPatch: FollowUpPatch(
          action: FollowUpPatchActionEnum.reschedule,
          dueAt: dueAt.toUtc(),
          notes: notes,
        ),
      );
      final data = response.data;
      if (data == null) {
        throw const AppError(
          code: AppErrorCode.serverError,
          message: 'Empty follow-up patch response.',
        );
      }
      return sanitizeFollowUp(data);
    });
  }
}

/// Synthetic [FollowUpRepository] for `API_MODE=mock`.
class MockFollowUpRepository implements FollowUpRepository {
  /// Creates a [MockFollowUpRepository].
  MockFollowUpRepository({List<FollowUp>? seed})
      : _items = List<FollowUp>.of(seed ?? _defaultFollowUps());

  final List<FollowUp> _items;

  static List<FollowUp> _defaultFollowUps() {
    final now = DateTime.now().toUtc();
    return [
      FollowUp(
        id: 'fu_200',
        status: FollowUpStatus.overdue,
        dueAt: now.subtract(const Duration(hours: 3)),
        leadId: 'lead_103',
        customerId: 'cust_103',
        customerName: 'Rohan Kulkarni',
        reason: FollowUpReasonEnum.missedCall,
        notes: 'Missed inbound call on central number.',
      ),
      FollowUp(
        id: 'fu_201',
        status: FollowUpStatus.scheduled,
        dueAt: now.add(const Duration(hours: 2)),
        leadId: 'lead_102',
        customerId: 'cust_102',
        customerName: 'Priya Nair',
        reason: FollowUpReasonEnum.callbackRequested,
        notes: 'Call back after 4 PM IST.',
      ),
      FollowUp(
        id: 'fu_202',
        status: FollowUpStatus.scheduled,
        dueAt: now.add(const Duration(days: 1)),
        callbackPhoneMasked: '+91 96••• ••119',
        reason: FollowUpReasonEnum.missedCall,
        notes: 'Unmatched inbound caller.',
      ),
    ];
  }

  @override
  Future<Result<CursorPage<FollowUp>>> getFollowUps({
    FollowUpStatus? status,
    int limit = 20,
    String? cursor,
  }) async {
    final filtered = status == null
        ? List<FollowUp>.of(_items)
        : _items.where((f) => f.status == status).toList();
    filtered.sort((a, b) => a.dueAt.compareTo(b.dueAt));

    final offset = int.tryParse(cursor ?? '0') ?? 0;
    final safeOffset = offset.clamp(0, filtered.length);
    final end = (safeOffset + limit).clamp(0, filtered.length);
    final nextCursor = end < filtered.length ? '$end' : null;
    return Success(
      CursorPage<FollowUp>(
        items: filtered.sublist(safeOffset, end),
        nextCursor: nextCursor,
      ),
    );
  }

  @override
  Future<Result<FollowUp>> completeFollowUp(String id, {String? notes}) async {
    final index = _items.indexWhere((f) => f.id == id);
    if (index == -1) {
      return const Failure(
        AppError(
          code: AppErrorCode.notFound,
          message: 'Follow-up not found.',
          statusCode: 404,
        ),
      );
    }
    final current = _items[index];
    final updated = FollowUp(
      id: current.id,
      status: FollowUpStatus.completed,
      dueAt: current.dueAt,
      leadId: current.leadId,
      customerId: current.customerId,
      customerName: current.customerName,
      callbackPhoneMasked: current.callbackPhoneMasked,
      reason: current.reason,
      notes: notes ?? current.notes,
    );
    _items[index] = updated;
    return Success(updated);
  }

  @override
  Future<Result<FollowUp>> rescheduleFollowUp(
    String id, {
    required DateTime dueAt,
    String? notes,
  }) async {
    if (!dueAt.toUtc().isAfter(DateTime.now().toUtc())) {
      return const Failure(
        AppError(
          code: AppErrorCode.validationFailed,
          message: 'Due date and time must be in the future.',
          details: {
            'fields': {
              'due_at': ['Must be a date and time in the future.'],
            },
          },
          statusCode: 422,
        ),
      );
    }
    final index = _items.indexWhere((f) => f.id == id);
    if (index == -1) {
      return const Failure(
        AppError(
          code: AppErrorCode.notFound,
          message: 'Follow-up not found.',
          statusCode: 404,
        ),
      );
    }
    final current = _items[index];
    final updated = FollowUp(
      id: current.id,
      status: FollowUpStatus.rescheduled,
      dueAt: dueAt.toUtc(),
      leadId: current.leadId,
      customerId: current.customerId,
      customerName: current.customerName,
      callbackPhoneMasked: current.callbackPhoneMasked,
      reason: current.reason,
      notes: notes ?? current.notes,
    );
    _items[index] = updated;
    return Success(updated);
  }
}
