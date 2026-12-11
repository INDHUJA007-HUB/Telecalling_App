// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'auth_activate_post200_response.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AuthActivatePost200Response _$AuthActivatePost200ResponseFromJson(
  Map<String, dynamic> json,
) => $checkedCreate('AuthActivatePost200Response', json, ($checkedConvert) {
  $checkKeys(json, requiredKeys: const ['token', 'profile']);
  final val = AuthActivatePost200Response(
    token: $checkedConvert('token', (v) => v as String),
    profile: $checkedConvert(
      'profile',
      (v) => Profile.fromJson(v as Map<String, dynamic>),
    ),
  );
  return val;
});

Map<String, dynamic> _$AuthActivatePost200ResponseToJson(
  AuthActivatePost200Response instance,
) => <String, dynamic>{
  'token': instance.token,
  'profile': instance.profile.toJson(),
};
