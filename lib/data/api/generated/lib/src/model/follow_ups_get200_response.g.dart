// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'follow_ups_get200_response.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

FollowUpsGet200Response _$FollowUpsGet200ResponseFromJson(
  Map<String, dynamic> json,
) => $checkedCreate('FollowUpsGet200Response', json, ($checkedConvert) {
  $checkKeys(json, requiredKeys: const ['data', 'next_cursor']);
  final val = FollowUpsGet200Response(
    data: $checkedConvert(
      'data',
      (v) => (v as List<dynamic>)
          .map((e) => FollowUp.fromJson(e as Map<String, dynamic>))
          .toList(),
    ),
    nextCursor: $checkedConvert('next_cursor', (v) => v as String?),
  );
  return val;
}, fieldKeyMap: const {'nextCursor': 'next_cursor'});

Map<String, dynamic> _$FollowUpsGet200ResponseToJson(
  FollowUpsGet200Response instance,
) => <String, dynamic>{
  'data': instance.data.map((e) => e.toJson()).toList(),
  'next_cursor': instance.nextCursor,
};
