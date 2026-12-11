// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'auth_login_post_request.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AuthLoginPostRequest _$AuthLoginPostRequestFromJson(
  Map<String, dynamic> json,
) => $checkedCreate(
  'AuthLoginPostRequest',
  json,
  ($checkedConvert) {
    $checkKeys(json, requiredKeys: const ['employee_identifier', 'password']);
    final val = AuthLoginPostRequest(
      employeeIdentifier: $checkedConvert(
        'employee_identifier',
        (v) => v as String,
      ),
      password: $checkedConvert('password', (v) => v as String),
      deviceName: $checkedConvert('device_name', (v) => v as String?),
    );
    return val;
  },
  fieldKeyMap: const {
    'employeeIdentifier': 'employee_identifier',
    'deviceName': 'device_name',
  },
);

Map<String, dynamic> _$AuthLoginPostRequestToJson(
  AuthLoginPostRequest instance,
) => <String, dynamic>{
  'employee_identifier': instance.employeeIdentifier,
  'password': instance.password,
  'device_name': ?instance.deviceName,
};
