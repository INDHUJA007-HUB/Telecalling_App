/// Contract and transport error codes mapped into [AppError].
enum AppErrorCode {
  unauthenticated('UNAUTHENTICATED'),
  forbidden('FORBIDDEN'),
  notFound('NOT_FOUND'),
  dispositionRequired('DISPOSITION_REQUIRED'),
  employeeBusy('EMPLOYEE_BUSY'),
  validationFailed('VALIDATION_FAILED'),
  rateLimited('RATE_LIMITED'),
  serverError('SERVER_ERROR'),
  network('NETWORK_ERROR'),
  timeout('TIMEOUT'),
  unknown('UNKNOWN');

  const AppErrorCode(this.wireValue);

  /// Exact wire string from `contract/CONVENTIONS.md` section 1.
  final String wireValue;

  /// Parses an error code string (or infers from [statusCode]).
  static AppErrorCode fromWire(String? code, {int? statusCode}) {
    if (code != null) {
      for (final value in AppErrorCode.values) {
        if (value.wireValue == code) {
          return value;
        }
      }
    }
    return switch (statusCode) {
      401 => AppErrorCode.unauthenticated,
      403 => AppErrorCode.forbidden,
      404 => AppErrorCode.notFound,
      422 => AppErrorCode.validationFailed,
      429 => AppErrorCode.rateLimited,
      final int status when status >= 500 => AppErrorCode.serverError,
      _ => AppErrorCode.unknown,
    };
  }
}

/// Normalized application error mapped from the API contract envelope or Dio.
class AppError implements Exception {
  /// Creates an [AppError].
  const AppError({
    required this.code,
    required this.message,
    this.details = const <String, Object?>{},
    this.statusCode,
  });

  /// Parses `{ "error": { "code": ..., "message": ..., "details": ... } }`.
  factory AppError.fromEnvelope(
    Map<String, dynamic> json, {
    int? statusCode,
  }) {
    final rawError = json['error'];
    if (rawError is Map) {
      final map = Map<String, Object?>.from(rawError);
      final rawDetails = map['details'];
      return AppError(
        code: AppErrorCode.fromWire(
          map['code']?.toString(),
          statusCode: statusCode,
        ),
        message: map['message']?.toString() ?? 'Request failed.',
        details: rawDetails is Map
            ? Map<String, Object?>.from(rawDetails)
            : const <String, Object?>{},
        statusCode: statusCode,
      );
    }
    return AppError(
      code: AppErrorCode.fromWire(null, statusCode: statusCode),
      message: 'Unexpected server response.',
      statusCode: statusCode,
    );
  }

  /// Contract or transport error code.
  final AppErrorCode code;

  /// Human-readable error message.
  final String message;

  /// Optional structured details from the server error envelope.
  final Map<String, Object?> details;

  /// HTTP status code if the error came from an HTTP response.
  final int? statusCode;

  /// Pending call ID when [code] is [AppErrorCode.dispositionRequired].
  String? get pendingCallId => details['pending_call_id']?.toString();

  /// Per-field validation errors when [code] is [AppErrorCode.validationFailed].
  Map<String, List<String>> get fieldErrors {
    final raw = details['fields'];
    if (raw is! Map) {
      return const {};
    }
    final result = <String, List<String>>{};
    raw.forEach((key, value) {
      if (value is List) {
        result[key.toString()] = value.map((e) => e.toString()).toList();
      } else if (value != null) {
        result[key.toString()] = [value.toString()];
      }
    });
    return result;
  }

  /// Whether 403/404 should be presented as "This record is not available".
  bool get isNotAvailable =>
      code == AppErrorCode.forbidden || code == AppErrorCode.notFound;

  /// First per-field validation error if available, otherwise [message].
  String get primaryValidationMessage {
    for (final messages in fieldErrors.values) {
      if (messages.isNotEmpty) {
        return messages.first;
      }
    }
    return message;
  }

  @override
  String toString() => 'AppError(${code.wireValue}, $message)';
}
