// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'calls_get200_response.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

CallsGet200Response _$CallsGet200ResponseFromJson(Map<String, dynamic> json) =>
    $checkedCreate('CallsGet200Response', json, ($checkedConvert) {
      $checkKeys(json, requiredKeys: const ['data', 'next_cursor']);
      final val = CallsGet200Response(
        data: $checkedConvert(
          'data',
          (v) => (v as List<dynamic>)
              .map((e) => Call.fromJson(e as Map<String, dynamic>))
              .toList(),
        ),
        nextCursor: $checkedConvert('next_cursor', (v) => v as String?),
      );
      return val;
    }, fieldKeyMap: const {'nextCursor': 'next_cursor'});

Map<String, dynamic> _$CallsGet200ResponseToJson(
  CallsGet200Response instance,
) => <String, dynamic>{
  'data': instance.data.map((e) => e.toJson()).toList(),
  'next_cursor': instance.nextCursor,
};
