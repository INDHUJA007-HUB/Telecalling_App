import 'package:myconnect_api/myconnect_api.dart';

import '../../core/errors.dart';
import '../../core/result.dart';
import '../api/dio_client.dart';
import 'response_sanity.dart';

/// Repository for personal activity counts and recent call history.
abstract interface class ActivityRepository {
  /// Fetches activity metrics and recent calls (`GET /me/activity?range=`).
  Future<Result<Activity>> getActivity({String range = 'week'});
}

/// Live [ActivityRepository] backed by [TasksApi].
class LiveActivityRepository implements ActivityRepository {
  /// Creates a [LiveActivityRepository].
  const LiveActivityRepository({required this._tasksApi});

  final TasksApi _tasksApi;

  @override
  Future<Result<Activity>> getActivity({String range = 'week'}) =>
      runApiCall(() async {
        final response = await _tasksApi.meActivityGet(range: range);
        final data = response.data;
        if (data == null) {
          throw const AppError(
            code: AppErrorCode.serverError,
            message: 'Empty activity response.',
          );
        }
        return sanitizeActivity(data);
      });
}

/// Synthetic [ActivityRepository] for `API_MODE=mock`.
class MockActivityRepository implements ActivityRepository {
  /// Creates a [MockActivityRepository].
  const MockActivityRepository();

  @override
  Future<Result<Activity>> getActivity({String range = 'week'}) async {
    final now = DateTime.now().toUtc();
    final counts = switch (range) {
      'today' => ActivityCounts(
          outboundCalls: 14,
          answeredCalls: 9,
          completedFollowUps: 4,
          conversions: 2,
        ),
      'month' => ActivityCounts(
          outboundCalls: 248,
          answeredCalls: 162,
          completedFollowUps: 71,
          conversions: 23,
        ),
      _ => ActivityCounts(
          outboundCalls: 64,
          answeredCalls: 42,
          completedFollowUps: 19,
          conversions: 6,
        ),
    };

    return Success(
      Activity(
        range: range,
        counts: counts,
        recentCalls: [
          Call(
            id: 'call_401',
            direction: CallDirection.outbound,
            status: CallStatus.ended,
            leadId: 'lead_102',
            customerId: 'cust_102',
            customerName: 'Priya Nair',
            counterpartyPhoneMasked: '+91 97••• ••415',
            startedAt: now.subtract(const Duration(hours: 2)),
            endedAt: now.subtract(const Duration(hours: 2) - const Duration(minutes: 2)),
            durationSeconds: 115,
            dispositionRequired: false,
            disposition: Disposition.interested,
          ),
          Call(
            id: 'call_400',
            direction: CallDirection.outbound,
            status: CallStatus.unanswered,
            leadId: 'lead_103',
            customerId: 'cust_103',
            customerName: 'Rohan Kulkarni',
            counterpartyPhoneMasked: '+91 99••• ••801',
            startedAt: now.subtract(const Duration(hours: 4)),
            endedAt: now.subtract(const Duration(hours: 4) - const Duration(seconds: 25)),
            dispositionRequired: false,
          ),
        ],
      ),
    );
  }
}
