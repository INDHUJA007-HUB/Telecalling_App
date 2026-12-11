import 'package:myconnect_api/myconnect_api.dart';

import '../../core/errors.dart';
import '../../core/result.dart';
import '../../services/session_store.dart';
import 'auth_repository.dart';

/// Shared synthetic employee profile for mock mode.
Profile buildMockProfile({
  Availability availability = Availability.available,
  String? pendingCallId,
}) {
  return Profile(
    id: 'emp_01',
    name: 'Ananya Verma',
    role: ProfileRoleEnum.employee,
    branch: ProfileBranch(id: 'br_blr_01', name: 'Bengaluru Central'),
    team: ProfileTeam(id: 'team_01', name: 'Inbound & Outbound Desk'),
    extension_: '104',
    registeredPhone: '+919876543210',
    availability: availability,
    pendingCallId: pendingCallId,
  );
}

/// Synthetic [AuthRepository] for `API_MODE=mock`.
class MockAuthRepository implements AuthRepository {
  /// Creates a [MockAuthRepository].
  const MockAuthRepository({required this._sessionStore});

  final SessionStore _sessionStore;

  @override
  Future<Result<AuthActivatePost200Response>> activate({
    required String employeeIdentifier,
    required String activationCode,
    required String password,
    String? deviceName,
  }) async {
    final fields = <String, List<String>>{};
    if (employeeIdentifier.trim().isEmpty) {
      fields['employee_identifier'] = ['Employee identifier is required.'];
    }
    if (activationCode.trim() != '123456' && activationCode.trim().length < 4) {
      fields['activation_code'] = ['Activation code is invalid.'];
    }
    if (password.length < 8) {
      fields['password'] = ['Password must be at least 8 characters.'];
    }
    if (fields.isNotEmpty) {
      return Failure(
        AppError(
          code: AppErrorCode.validationFailed,
          message: 'Validation failed.',
          details: {'fields': fields},
          statusCode: 422,
        ),
      );
    }

    const token = 'mock-sanctum-token-emp_01';
    final profile = buildMockProfile();
    await _sessionStore.saveSession(token: token, profileId: profile.id);
    return Success(AuthActivatePost200Response(token: token, profile: profile));
  }

  @override
  Future<Result<AuthActivatePost200Response>> login({
    required String employeeIdentifier,
    required String password,
    String? deviceName,
  }) async {
    if (employeeIdentifier.trim().isEmpty || password.isEmpty) {
      return const Failure(
        AppError(
          code: AppErrorCode.validationFailed,
          message: 'Validation failed.',
          details: {
            'fields': {
              'employee_identifier': ['Identifier and password are required.'],
            },
          },
          statusCode: 422,
        ),
      );
    }
    if (password == 'wrongpass') {
      return const Failure(
        AppError(
          code: AppErrorCode.unauthenticated,
          message: 'Invalid credentials.',
          statusCode: 401,
        ),
      );
    }

    const token = 'mock-sanctum-token-emp_01';
    final profile = buildMockProfile();
    await _sessionStore.saveSession(token: token, profileId: profile.id);
    return Success(AuthActivatePost200Response(token: token, profile: profile));
  }

  @override
  Future<Result<void>> logout() async {
    await _sessionStore.clear();
    return const Success<void>(null);
  }
}
