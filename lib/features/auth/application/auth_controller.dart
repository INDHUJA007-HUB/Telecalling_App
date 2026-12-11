import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:myconnect_api/myconnect_api.dart';

import '../../../core/errors.dart';
import '../../../core/result.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/services/realtime_service.dart';
import '../../../data/providers.dart';

/// Authentication lifecycle state.
enum AuthStatus {
  /// Startup check in progress.
  unknown,

  /// No valid session; user must activate or sign in.
  signedOut,

  /// Authenticated with an active employee [Profile].
  signedIn,
}

/// Immutable state exposed by [AuthController].
class AuthState {
  /// Creates an [AuthState].
  const AuthState({
    required this.status,
    this.profile,
    this.isSubmitting = false,
    this.error,
  });

  /// Initial splash state while checking secure storage.
  const AuthState.unknown() : this(status: AuthStatus.unknown);

  /// Signed-out state.
  const AuthState.signedOut({AppError? error})
      : this(status: AuthStatus.signedOut, error: error);

  /// Signed-in state with [profile].
  const AuthState.signedIn(Profile profile)
      : this(status: AuthStatus.signedIn, profile: profile);

  /// Current authentication status.
  final AuthStatus status;

  /// Active employee profile when [status] is [AuthStatus.signedIn].
  final Profile? profile;

  /// Whether an auth request is currently in flight.
  final bool isSubmitting;

  /// Latest submission error, if any.
  final AppError? error;

  /// Returns a copy with updated fields.
  AuthState copyWith({
    AuthStatus? status,
    Profile? profile,
    bool clearProfile = false,
    bool? isSubmitting,
    AppError? error,
    bool clearError = false,
  }) {
    return AuthState(
      status: status ?? this.status,
      profile: clearProfile ? null : (profile ?? this.profile),
      isSubmitting: isSubmitting ?? this.isSubmitting,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

/// Manages session restoration, activation, sign-in, and logout.
class AuthController extends Notifier<AuthState> {
  bool _restoreScheduled = false;
  bool _handlingSessionExpired = false;

  @override
  AuthState build() {
    if (!_restoreScheduled) {
      _restoreScheduled = true;
      Future.microtask(restoreSession);
    }
    return const AuthState.unknown();
  }

  /// Restores an existing session from [SessionStore] via `GET /me`.
  Future<void> restoreSession() async {
    final sessionStore = ref.read(sessionStoreProvider);
    final token = await sessionStore.readToken();
    if (token == null || token.isEmpty) {
      state = const AuthState.signedOut();
      return;
    }

    final result = await ref.read(profileRepositoryProvider).getMe();
    switch (result) {
      case Success<Profile>(:final value):
        state = AuthState.signedIn(value);
        await _syncPushOnSignIn();
        await ref.read(realtimeServiceProvider).connect(value.id);
      case Failure<Profile>(:final error):
        if (error.code == AppErrorCode.unauthenticated) {
          await sessionStore.clear();
          state = const AuthState.signedOut();
        } else {
          state = AuthState.signedOut(error: error);
        }
    }
  }

  /// Signs in and updates auth state on success.
  Future<Result<AuthActivatePost200Response>> login({
    required String employeeIdentifier,
    required String password,
    String? deviceName,
  }) async {
    state = state.copyWith(isSubmitting: true, clearError: true);
    final result = await ref.read(authRepositoryProvider).login(
          employeeIdentifier: employeeIdentifier,
          password: password,
          deviceName: deviceName,
        );
    switch (result) {
      case Success<AuthActivatePost200Response>(:final value):
        state = AuthState.signedIn(value.profile);
        await _syncPushOnSignIn();
        await ref.read(realtimeServiceProvider).connect(value.profile.id);
      case Failure<AuthActivatePost200Response>(:final error):
        state = state.copyWith(isSubmitting: false, error: error);
    }
    return result;
  }

  /// Activates an employee account and signs in on success.
  Future<Result<AuthActivatePost200Response>> activate({
    required String employeeIdentifier,
    required String activationCode,
    required String password,
    String? deviceName,
  }) async {
    state = state.copyWith(isSubmitting: true, clearError: true);
    final result = await ref.read(authRepositoryProvider).activate(
          employeeIdentifier: employeeIdentifier,
          activationCode: activationCode,
          password: password,
          deviceName: deviceName,
        );
    switch (result) {
      case Success<AuthActivatePost200Response>(:final value):
        state = AuthState.signedIn(value.profile);
        await _syncPushOnSignIn();
        await ref.read(realtimeServiceProvider).connect(value.profile.id);
      case Failure<AuthActivatePost200Response>(:final error):
        state = state.copyWith(isSubmitting: false, error: error);
    }
    return result;
  }

  Future<void> _syncPushOnSignIn() async {
    final push = ref.read(notificationServiceProvider);
    if (!await push.shouldShowPermissionPrompt()) {
      await push.syncTokenAfterSignIn();
    }
    push.flushPendingTapNavigation();
  }

  /// Revokes the token via `POST /auth/logout` and clears [SessionStore].
  Future<void> logout() async {
    state = state.copyWith(isSubmitting: true, clearError: true);
    await ref.read(realtimeServiceProvider).disconnect(clearSessionState: true);
    await ref.read(notificationServiceProvider).unregisterOnLogout();
    await ref.read(authRepositoryProvider).logout();
    state = const AuthState.signedOut();
  }

  /// Signs out locally when the server returns `401 UNAUTHENTICATED`.
  Future<void> handleSessionExpired() async {
    if (_handlingSessionExpired || state.status != AuthStatus.signedIn) {
      return;
    }
    _handlingSessionExpired = true;
    try {
      try {
        await ref.read(notificationServiceProvider).unregisterOnLogout();
      } catch (_) {
        // Best-effort device token removal on 401; never block sign-out.
      }
      await ref.read(sessionStoreProvider).clear();
      state = const AuthState.signedOut();
      await ref.read(realtimeServiceProvider).disconnect(clearSessionState: true);
    } finally {
      _handlingSessionExpired = false;
    }
  }

  /// Clears any displayed auth error.
  void clearError() {
    if (state.error != null) {
      state = state.copyWith(clearError: true);
    }
  }

  /// Syncs an updated [Profile] into the signed-in auth state.
  void updateProfile(Profile profile) {
    if (state.status == AuthStatus.signedIn) {
      state = state.copyWith(profile: profile);
    }
  }
}

/// Global authentication state provider.
final authControllerProvider =
    NotifierProvider<AuthController, AuthState>(AuthController.new);
