// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'error_error.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ErrorError _$ErrorErrorFromJson(Map<String, dynamic> json) =>
    $checkedCreate('ErrorError', json, ($checkedConvert) {
      $checkKeys(json, requiredKeys: const ['code', 'message']);
      final val = ErrorError(
        code: $checkedConvert(
          'code',
          (v) => $enumDecode(
            _$ErrorErrorCodeEnumEnumMap,
            v,
            unknownValue: ErrorErrorCodeEnum.unknownDefaultOpenApi,
          ),
        ),
        message: $checkedConvert('message', (v) => v as String),
        details: $checkedConvert(
          'details',
          (v) => (v as Map<String, dynamic>?)?.map(
            (k, e) => MapEntry(k, e as Object),
          ),
        ),
      );
      return val;
    });

Map<String, dynamic> _$ErrorErrorToJson(ErrorError instance) =>
    <String, dynamic>{
      'code': _$ErrorErrorCodeEnumEnumMap[instance.code]!,
      'message': instance.message,
      'details': ?instance.details,
    };

const _$ErrorErrorCodeEnumEnumMap = {
  ErrorErrorCodeEnum.UNAUTHENTICATED: 'UNAUTHENTICATED',
  ErrorErrorCodeEnum.FORBIDDEN: 'FORBIDDEN',
  ErrorErrorCodeEnum.NOT_FOUND: 'NOT_FOUND',
  ErrorErrorCodeEnum.DISPOSITION_REQUIRED: 'DISPOSITION_REQUIRED',
  ErrorErrorCodeEnum.EMPLOYEE_BUSY: 'EMPLOYEE_BUSY',
  ErrorErrorCodeEnum.VALIDATION_FAILED: 'VALIDATION_FAILED',
  ErrorErrorCodeEnum.RATE_LIMITED: 'RATE_LIMITED',
  ErrorErrorCodeEnum.SERVER_ERROR: 'SERVER_ERROR',
  ErrorErrorCodeEnum.unknownDefaultOpenApi: 'unknown_default_open_api',
};
