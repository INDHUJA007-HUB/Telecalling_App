// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'customers_id_interactions_get200_response.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

CustomersIdInteractionsGet200Response
_$CustomersIdInteractionsGet200ResponseFromJson(Map<String, dynamic> json) =>
    $checkedCreate('CustomersIdInteractionsGet200Response', json, (
      $checkedConvert,
    ) {
      $checkKeys(json, requiredKeys: const ['data', 'next_cursor']);
      final val = CustomersIdInteractionsGet200Response(
        data: $checkedConvert(
          'data',
          (v) => (v as List<dynamic>)
              .map((e) => Interaction.fromJson(e as Map<String, dynamic>))
              .toList(),
        ),
        nextCursor: $checkedConvert('next_cursor', (v) => v as String?),
      );
      return val;
    }, fieldKeyMap: const {'nextCursor': 'next_cursor'});

Map<String, dynamic> _$CustomersIdInteractionsGet200ResponseToJson(
  CustomersIdInteractionsGet200Response instance,
) => <String, dynamic>{
  'data': instance.data.map((e) => e.toJson()).toList(),
  'next_cursor': instance.nextCursor,
};
