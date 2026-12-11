// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'lead.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Lead _$LeadFromJson(Map<String, dynamic> json) => $checkedCreate(
  'Lead',
  json,
  ($checkedConvert) {
    $checkKeys(
      json,
      requiredKeys: const ['id', 'customer_name', 'phone_masked', 'status'],
    );
    final val = Lead(
      id: $checkedConvert('id', (v) => v as String),
      customerId: $checkedConvert('customer_id', (v) => v as String?),
      customerName: $checkedConvert('customer_name', (v) => v as String),
      phoneMasked: $checkedConvert('phone_masked', (v) => v as String),
      status: $checkedConvert(
        'status',
        (v) => $enumDecode(
          _$LeadStatusEnumMap,
          v,
          unknownValue: LeadStatus.unknownDefaultOpenApi,
        ),
      ),
      nextAction: $checkedConvert('next_action', (v) => v as String?),
      nextActionAt: $checkedConvert(
        'next_action_at',
        (v) => v == null ? null : DateTime.parse(v as String),
      ),
      lastContactedAt: $checkedConvert(
        'last_contacted_at',
        (v) => v == null ? null : DateTime.parse(v as String),
      ),
    );
    return val;
  },
  fieldKeyMap: const {
    'customerId': 'customer_id',
    'customerName': 'customer_name',
    'phoneMasked': 'phone_masked',
    'nextAction': 'next_action',
    'nextActionAt': 'next_action_at',
    'lastContactedAt': 'last_contacted_at',
  },
);

Map<String, dynamic> _$LeadToJson(Lead instance) => <String, dynamic>{
  'id': instance.id,
  'customer_id': ?instance.customerId,
  'customer_name': instance.customerName,
  'phone_masked': instance.phoneMasked,
  'status': _$LeadStatusEnumMap[instance.status]!,
  'next_action': ?instance.nextAction,
  'next_action_at': ?instance.nextActionAt?.toIso8601String(),
  'last_contacted_at': ?instance.lastContactedAt?.toIso8601String(),
};

const _$LeadStatusEnumMap = {
  LeadStatus.new_: 'new',
  LeadStatus.contacted: 'contacted',
  LeadStatus.interested: 'interested',
  LeadStatus.callbackPending: 'callback_pending',
  LeadStatus.converted: 'converted',
  LeadStatus.notInterested: 'not_interested',
  LeadStatus.wrongNumber: 'wrong_number',
  LeadStatus.unknownDefaultOpenApi: 'unknown_default_open_api',
};
