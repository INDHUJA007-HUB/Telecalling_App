import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:myconnect_api/myconnect_api.dart';

import '../../../core/errors.dart';
import '../../../core/result.dart';
import '../../../data/providers.dart';
import '../../auth/application/auth_controller.dart';

/// Loads and updates the signed-in employee's [Profile].
class ProfileController extends AsyncNotifier<Profile> {
  @override
  Future<Profile> build() => _fetchProfile();

  Future<Profile> _fetchProfile() async {
    final result = await ref.read(profileRepositoryProvider).getMe();
    return switch (result) {
      Success<Profile>(:final value) => value,
      Failure<Profile>(:final error) => throw error,
    };
  }

  /// Reloads the employee profile from `GET /me`.
  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(_fetchProfile);
    if (state case AsyncData<Profile>(:final value)) {
      ref.read(authControllerProvider.notifier).updateProfile(value);
    }
  }

  /// Updates availability (`available` / `unavailable`) via `PATCH /me/availability`.
  Future<AppError?> setAvailability(Availability availability) async {
    final previous = state.value;
    if (previous != null && previous.availability == Availability.onACall) {
      return const AppError(
        code: AppErrorCode.validationFailed,
        message: 'Availability cannot be changed while on a call.',
        statusCode: 422,
      );
    }

    final result =
        await ref.read(profileRepositoryProvider).setAvailability(availability);
    switch (result) {
      case Success<Profile>(:final value):
        state = AsyncData(value);
        ref.read(authControllerProvider.notifier).updateProfile(value);
        return null;
      case Failure<Profile>(:final error):
        return error;
    }
  }
}

/// Provider for the signed-in employee's [Profile].
final profileControllerProvider =
    AsyncNotifierProvider<ProfileController, Profile>(
  ProfileController.new,
  retry: (_, _) => null,
);
