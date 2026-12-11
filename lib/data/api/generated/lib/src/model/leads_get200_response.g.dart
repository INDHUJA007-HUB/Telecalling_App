// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'leads_get200_response.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

LeadsGet200Response _$LeadsGet200ResponseFromJson(Map<String, dynamic> json) =>
    $checkedCreate('LeadsGet200Response', json, ($checkedConvert) {
      $checkKeys(json, requiredKeys: const ['data', 'next_cursor']);
      final val = LeadsGet200Response(
        data: $checkedConvert(
          'data',
          (v) => (v as List<dynamic>)
              .map((e) => Lead.fromJson(e as Map<String, dynamic>))
              .toList(),
        ),
        nextCursor: $checkedConvert('next_cursor', (v) => v as String?),
      );
      return val;
    }, fieldKeyMap: const {'nextCursor': 'next_cursor'});

Map<String, dynamic> _$LeadsGet200ResponseToJson(
  LeadsGet200Response instance,
) => <String, dynamic>{
  'data': instance.data.map((e) => e.toJson()).toList(),
  'next_cursor': instance.nextCursor,
};
