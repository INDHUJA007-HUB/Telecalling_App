import 'package:myconnect_api/myconnect_api.dart';

import '../../core/errors.dart';
import '../../core/result.dart';
import '../../services/session_store.dart';
import '../api/dio_client.dart';
import 'auth_repository.dart';
import 'response_sanity.dart';

/// Live [AuthRepository] backed by [AccountApi].
class LiveAuthRepository implements AuthRepository {
  /// Creates a [LiveAuthRepository].
  const LiveAuthRepository({
    required this._accountApi,
    required this._sessionStore,
  });

  final AccountApi _accountApi;
  final SessionStore _sessionStore;

  @override
  Future<Result<AuthActivatePost200Response>> activate({
    required String employeeIdentifier,
    required String activationCode,
    required String password,
    String? deviceName,
  }) async {
    final result = await runApiCall(() async {
      final response = await _accountApi.authActivatePost(
        authActivatePostRequest: AuthActivatePostRequest(
          employeeIdentifier: employeeIdentifier,
          activationCode: activationCode,
          password: password,
          deviceName: deviceName,
        ),
      );
      final data = response.data;
      if (data == null) {
        throw const AppError(
          code: AppErrorCode.serverError,
          message: 'Empty activation response.',
        );
      }
      return AuthActivatePost200Response(
        token: data.token,
        profile: sanitizeProfile(data.profile),
      );
    });
    if (result case Success<AuthActivatePost200Response>(:final value)) {
      await _sessionStore.saveSession(
        token: value.token,
        profileId: value.profile.id,
      );
    }
    return result;
  }

  @override
  Future<Result<AuthActivatePost200Response>> login({
    required String employeeIdentifier,
    required String password,
    String? deviceName,
  }) async {
    final result = await runApiCall(() async {
      final response = await _accountApi.authLoginPost(
        authLoginPostRequest: AuthLoginPostRequest(
          employeeIdentifier: employeeIdentifier,
          password: password,
          deviceName: deviceName,
        ),
      );
      final data = response.data;
      if (data == null) {
        throw const AppError(
          code: AppErrorCode.serverError,
          message: 'Empty login response.',
        );
      }
      return AuthActivatePost200Response(
        token: data.token,
        profile: sanitizeProfile(data.profile),
      );
    });
    if (result case Success<AuthActivatePost200Response>(:final value)) {
      await _sessionStore.saveSession(
        token: value.token,
        profileId: value.profile.id,
      );
    }
    return result;
  }

  @override
  Future<Result<void>> logout() async {
    final result = await runApiCall(() => _accountApi.authLogoutPost());
    await _sessionStore.clear();
    return result;
  }
}
