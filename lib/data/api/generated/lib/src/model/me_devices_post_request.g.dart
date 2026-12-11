// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'me_devices_post_request.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

MeDevicesPostRequest _$MeDevicesPostRequestFromJson(
  Map<String, dynamic> json,
) => $checkedCreate('MeDevicesPostRequest', json, ($checkedConvert) {
  $checkKeys(json, requiredKeys: const ['fcm_token', 'platform']);
  final val = MeDevicesPostRequest(
    fcmToken: $checkedConvert('fcm_token', (v) => v as String),
    platform: $checkedConvert(
      'platform',
      (v) => $enumDecode(
        _$MeDevicesPostRequestPlatformEnumEnumMap,
        v,
        unknownValue: MeDevicesPostRequestPlatformEnum.unknownDefaultOpenApi,
      ),
    ),
  );
  return val;
}, fieldKeyMap: const {'fcmToken': 'fcm_token'});

Map<String, dynamic> _$MeDevicesPostRequestToJson(
  MeDevicesPostRequest instance,
) => <String, dynamic>{
  'fcm_token': instance.fcmToken,
  'platform': _$MeDevicesPostRequestPlatformEnumEnumMap[instance.platform]!,
};

const _$MeDevicesPostRequestPlatformEnumEnumMap = {
  MeDevicesPostRequestPlatformEnum.android: 'android',
  MeDevicesPostRequestPlatformEnum.ios: 'ios',
  MeDevicesPostRequestPlatformEnum.unknownDefaultOpenApi:
      'unknown_default_open_api',
};
