// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'follow_up.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

FollowUp _$FollowUpFromJson(Map<String, dynamic> json) => $checkedCreate(
  'FollowUp',
  json,
  ($checkedConvert) {
    $checkKeys(json, requiredKeys: const ['id', 'status', 'due_at']);
    final val = FollowUp(
      id: $checkedConvert('id', (v) => v as String),
      status: $checkedConvert(
        'status',
        (v) => $enumDecode(
          _$FollowUpStatusEnumMap,
          v,
          unknownValue: FollowUpStatus.unknownDefaultOpenApi,
        ),
      ),
      dueAt: $checkedConvert('due_at', (v) => DateTime.parse(v as String)),
      leadId: $checkedConvert('lead_id', (v) => v as String?),
      customerId: $checkedConvert('customer_id', (v) => v as String?),
      customerName: $checkedConvert('customer_name', (v) => v as String?),
      callbackPhoneMasked: $checkedConvert(
        'callback_phone_masked',
        (v) => v as String?,
      ),
      reason: $checkedConvert(
        'reason',
        (v) => $enumDecodeNullable(
          _$FollowUpReasonEnumEnumMap,
          v,
          unknownValue: FollowUpReasonEnum.unknownDefaultOpenApi,
        ),
      ),
      notes: $checkedConvert('notes', (v) => v as String?),
    );
    return val;
  },
  fieldKeyMap: const {
    'dueAt': 'due_at',
    'leadId': 'lead_id',
    'customerId': 'customer_id',
    'customerName': 'customer_name',
    'callbackPhoneMasked': 'callback_phone_masked',
  },
);

Map<String, dynamic> _$FollowUpToJson(FollowUp instance) => <String, dynamic>{
  'id': instance.id,
  'status': _$FollowUpStatusEnumMap[instance.status]!,
  'due_at': instance.dueAt.toIso8601String(),
  'lead_id': ?instance.leadId,
  'customer_id': ?instance.customerId,
  'customer_name': ?instance.customerName,
  'callback_phone_masked': ?instance.callbackPhoneMasked,
  'reason': ?_$FollowUpReasonEnumEnumMap[instance.reason],
  'notes': ?instance.notes,
};

const _$FollowUpStatusEnumMap = {
  FollowUpStatus.scheduled: 'scheduled',
  FollowUpStatus.overdue: 'overdue',
  FollowUpStatus.completed: 'completed',
  FollowUpStatus.rescheduled: 'rescheduled',
  FollowUpStatus.unknownDefaultOpenApi: 'unknown_default_open_api',
};

const _$FollowUpReasonEnumEnumMap = {
  FollowUpReasonEnum.callbackRequested: 'callback_requested',
  FollowUpReasonEnum.missedCall: 'missed_call',
  FollowUpReasonEnum.scheduled: 'scheduled',
  FollowUpReasonEnum.manual: 'manual',
  FollowUpReasonEnum.unknownDefaultOpenApi: 'unknown_default_open_api',
};
