// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'auth_activate_post_request.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AuthActivatePostRequest _$AuthActivatePostRequestFromJson(
  Map<String, dynamic> json,
) => $checkedCreate(
  'AuthActivatePostRequest',
  json,
  ($checkedConvert) {
    $checkKeys(
      json,
      requiredKeys: const [
        'employee_identifier',
        'activation_code',
        'password',
      ],
    );
    final val = AuthActivatePostRequest(
      employeeIdentifier: $checkedConvert(
        'employee_identifier',
        (v) => v as String,
      ),
      activationCode: $checkedConvert('activation_code', (v) => v as String),
      password: $checkedConvert('password', (v) => v as String),
      deviceName: $checkedConvert('device_name', (v) => v as String?),
    );
    return val;
  },
  fieldKeyMap: const {
    'employeeIdentifier': 'employee_identifier',
    'activationCode': 'activation_code',
    'deviceName': 'device_name',
  },
);

Map<String, dynamic> _$AuthActivatePostRequestToJson(
  AuthActivatePostRequest instance,
) => <String, dynamic>{
  'employee_identifier': instance.employeeIdentifier,
  'activation_code': instance.activationCode,
  'password': instance.password,
  'device_name': ?instance.deviceName,
};
