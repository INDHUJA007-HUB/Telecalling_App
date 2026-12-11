// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'call_create.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

CallCreate _$CallCreateFromJson(Map<String, dynamic> json) => $checkedCreate(
  'CallCreate',
  json,
  ($checkedConvert) {
    $checkKeys(json, requiredKeys: const ['client_request_id']);
    final val = CallCreate(
      clientRequestId: $checkedConvert('client_request_id', (v) => v as String),
      leadId: $checkedConvert('lead_id', (v) => v as String?),
      followUpId: $checkedConvert('follow_up_id', (v) => v as String?),
      phone: $checkedConvert('phone', (v) => v as String?),
    );
    return val;
  },
  fieldKeyMap: const {
    'clientRequestId': 'client_request_id',
    'leadId': 'lead_id',
    'followUpId': 'follow_up_id',
  },
);

Map<String, dynamic> _$CallCreateToJson(CallCreate instance) =>
    <String, dynamic>{
      'client_request_id': instance.clientRequestId,
      'lead_id': ?instance.leadId,
      'follow_up_id': ?instance.followUpId,
      'phone': ?instance.phone,
    };
