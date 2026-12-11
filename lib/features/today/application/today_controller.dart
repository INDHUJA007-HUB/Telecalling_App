import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:myconnect_api/myconnect_api.dart';

import '../../../core/result.dart';
import '../../../data/providers.dart';

/// Loads and refreshes the Today dashboard aggregate (`GET /me/today`).
class TodayController extends AsyncNotifier<Today> {
  @override
  Future<Today> build() => _fetchToday();

  Future<Today> _fetchToday() async {
    final result = await ref.read(profileRepositoryProvider).getToday();
    return switch (result) {
      Success<Today>(:final value) => value,
      Failure<Today>(:final error) => throw error,
    };
  }

  /// Refreshes Today data (used by pull-to-refresh and app resume).
  Future<void> refresh() async {
    if (!state.hasValue) {
      state = const AsyncLoading();
    }
    state = await AsyncValue.guard(_fetchToday);
  }
}

/// Provider for the Today dashboard screen.
final todayControllerProvider = AsyncNotifierProvider<TodayController, Today>(
  TodayController.new,
  retry: (_, _) => null,
);
