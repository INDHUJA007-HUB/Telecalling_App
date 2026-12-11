// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'interaction.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Interaction _$InteractionFromJson(Map<String, dynamic> json) => $checkedCreate(
  'Interaction',
  json,
  ($checkedConvert) {
    $checkKeys(json, requiredKeys: const ['id', 'type', 'occurred_at']);
    final val = Interaction(
      id: $checkedConvert('id', (v) => v as String),
      type: $checkedConvert(
        'type',
        (v) => $enumDecode(
          _$InteractionTypeEnumEnumMap,
          v,
          unknownValue: InteractionTypeEnum.unknownDefaultOpenApi,
        ),
      ),
      occurredAt: $checkedConvert(
        'occurred_at',
        (v) => DateTime.parse(v as String),
      ),
      summary: $checkedConvert('summary', (v) => v as String?),
      callStatus: $checkedConvert(
        'call_status',
        (v) => $enumDecodeNullable(
          _$CallStatusEnumMap,
          v,
          unknownValue: CallStatus.unknownDefaultOpenApi,
        ),
      ),
      disposition: $checkedConvert(
        'disposition',
        (v) => $enumDecodeNullable(
          _$DispositionEnumMap,
          v,
          unknownValue: Disposition.unknownDefaultOpenApi,
        ),
      ),
      employeeName: $checkedConvert('employee_name', (v) => v as String?),
    );
    return val;
  },
  fieldKeyMap: const {
    'occurredAt': 'occurred_at',
    'callStatus': 'call_status',
    'employeeName': 'employee_name',
  },
);

Map<String, dynamic> _$InteractionToJson(Interaction instance) =>
    <String, dynamic>{
      'id': instance.id,
      'type': _$InteractionTypeEnumEnumMap[instance.type]!,
      'occurred_at': instance.occurredAt.toIso8601String(),
      'summary': ?instance.summary,
      'call_status': ?_$CallStatusEnumMap[instance.callStatus],
      'disposition': ?_$DispositionEnumMap[instance.disposition],
      'employee_name': ?instance.employeeName,
    };

const _$InteractionTypeEnumEnumMap = {
  InteractionTypeEnum.call: 'call',
  InteractionTypeEnum.note: 'note',
  InteractionTypeEnum.followUp: 'follow_up',
  InteractionTypeEnum.statusChange: 'status_change',
  InteractionTypeEnum.unknownDefaultOpenApi: 'unknown_default_open_api',
};

const _$CallStatusEnumMap = {
  CallStatus.reserved: 'reserved',
  CallStatus.connecting: 'connecting',
  CallStatus.answered: 'answered',
  CallStatus.busy: 'busy',
  CallStatus.unanswered: 'unanswered',
  CallStatus.failed: 'failed',
  CallStatus.ended: 'ended',
  CallStatus.unknownDefaultOpenApi: 'unknown_default_open_api',
};

const _$DispositionEnumMap = {
  Disposition.interested: 'interested',
  Disposition.notInterested: 'not_interested',
  Disposition.converted: 'converted',
  Disposition.wrongNumber: 'wrong_number',
  Disposition.callbackRequested: 'callback_requested',
  Disposition.unknownDefaultOpenApi: 'unknown_default_open_api',
};
