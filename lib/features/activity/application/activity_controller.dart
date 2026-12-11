import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:myconnect_api/myconnect_api.dart';

import '../../../core/result.dart';
import '../../../data/providers.dart';

/// Time range options for `GET /me/activity?range=`.
enum ActivityRange {
  /// Today's metrics (`today`).
  today('today', 'Today'),

  /// Current week metrics (`week`).
  week('week', 'Week'),

  /// Current month metrics (`month`).
  month('month', 'Month');

  const ActivityRange(this.apiValue, this.label);

  /// Query parameter sent to `GET /me/activity`.
  final String apiValue;

  /// Human-readable label for the segmented selector.
  final String label;
}

/// Manages the selected [ActivityRange].
class ActivityRangeNotifier extends Notifier<ActivityRange> {
  @override
  ActivityRange build() => ActivityRange.week;

  /// Updates the active range.
  void setRange(ActivityRange range) {
    state = range;
  }
}

/// Selected range provider for the Activity tab.
final activityRangeProvider =
    NotifierProvider<ActivityRangeNotifier, ActivityRange>(
  ActivityRangeNotifier.new,
);

/// Fetches personal activity counts and recent calls for [activityRangeProvider].
class ActivityController extends AsyncNotifier<Activity> {
  @override
  Future<Activity> build() async {
    final range = ref.watch(activityRangeProvider);
    final result = await ref
        .read(activityRepositoryProvider)
        .getActivity(range: range.apiValue);
    return switch (result) {
      Success<Activity>(:final value) => value,
      Failure<Activity>(:final error) => throw error,
    };
  }

  /// Refreshes activity data for the current range.
  Future<void> refresh() async {
    ref.invalidateSelf();
    await future;
  }
}

/// Provider for the Activity tab state.
final activityControllerProvider =
    AsyncNotifierProvider<ActivityController, Activity>(
  ActivityController.new,
  retry: (_, _) => null,
);
