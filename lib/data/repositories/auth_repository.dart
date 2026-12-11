import 'package:myconnect_api/myconnect_api.dart';

import '../../core/result.dart';

/// Repository for account activation, sign-in, and sign-out.
abstract interface class AuthRepository {
  /// Activates an employee account using a one-time activation code.
  Future<Result<AuthActivatePost200Response>> activate({
    required String employeeIdentifier,
    required String activationCode,
    required String password,
    String? deviceName,
  });

  /// Signs in with employee email/code and password.
  Future<Result<AuthActivatePost200Response>> login({
    required String employeeIdentifier,
    required String password,
    String? deviceName,
  });

  /// Revokes the active session token.
  Future<Result<void>> logout();
}
