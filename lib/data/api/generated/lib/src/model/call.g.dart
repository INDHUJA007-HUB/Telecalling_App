// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'call.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Call _$CallFromJson(Map<String, dynamic> json) => $checkedCreate(
  'Call',
  json,
  ($checkedConvert) {
    $checkKeys(
      json,
      requiredKeys: const ['id', 'direction', 'status', 'disposition_required'],
    );
    final val = Call(
      id: $checkedConvert('id', (v) => v as String),
      direction: $checkedConvert(
        'direction',
        (v) => $enumDecode(
          _$CallDirectionEnumMap,
          v,
          unknownValue: CallDirection.unknownDefaultOpenApi,
        ),
      ),
      status: $checkedConvert(
        'status',
        (v) => $enumDecode(
          _$CallStatusEnumMap,
          v,
          unknownValue: CallStatus.unknownDefaultOpenApi,
        ),
      ),
      leadId: $checkedConvert('lead_id', (v) => v as String?),
      customerId: $checkedConvert('customer_id', (v) => v as String?),
      customerName: $checkedConvert('customer_name', (v) => v as String?),
      counterpartyPhoneMasked: $checkedConvert(
        'counterparty_phone_masked',
        (v) => v as String?,
      ),
      startedAt: $checkedConvert(
        'started_at',
        (v) => v == null ? null : DateTime.parse(v as String),
      ),
      answeredAt: $checkedConvert(
        'answered_at',
        (v) => v == null ? null : DateTime.parse(v as String),
      ),
      endedAt: $checkedConvert(
        'ended_at',
        (v) => v == null ? null : DateTime.parse(v as String),
      ),
      durationSeconds: $checkedConvert(
        'duration_seconds',
        (v) => (v as num?)?.toInt(),
      ),
      dispositionRequired: $checkedConvert(
        'disposition_required',
        (v) => v as bool,
      ),
      disposition: $checkedConvert(
        'disposition',
        (v) => $enumDecodeNullable(
          _$DispositionEnumMap,
          v,
          unknownValue: Disposition.unknownDefaultOpenApi,
        ),
      ),
      notes: $checkedConvert('notes', (v) => v as String?),
    );
    return val;
  },
  fieldKeyMap: const {
    'leadId': 'lead_id',
    'customerId': 'customer_id',
    'customerName': 'customer_name',
    'counterpartyPhoneMasked': 'counterparty_phone_masked',
    'startedAt': 'started_at',
    'answeredAt': 'answered_at',
    'endedAt': 'ended_at',
    'durationSeconds': 'duration_seconds',
    'dispositionRequired': 'disposition_required',
  },
);

Map<String, dynamic> _$CallToJson(Call instance) => <String, dynamic>{
  'id': instance.id,
  'direction': _$CallDirectionEnumMap[instance.direction]!,
  'status': _$CallStatusEnumMap[instance.status]!,
  'lead_id': ?instance.leadId,
  'customer_id': ?instance.customerId,
  'customer_name': ?instance.customerName,
  'counterparty_phone_masked': ?instance.counterpartyPhoneMasked,
  'started_at': ?instance.startedAt?.toIso8601String(),
  'answered_at': ?instance.answeredAt?.toIso8601String(),
  'ended_at': ?instance.endedAt?.toIso8601String(),
  'duration_seconds': ?instance.durationSeconds,
  'disposition_required': instance.dispositionRequired,
  'disposition': ?_$DispositionEnumMap[instance.disposition],
  'notes': ?instance.notes,
};

const _$CallDirectionEnumMap = {
  CallDirection.outbound: 'outbound',
  CallDirection.inbound: 'inbound',
  CallDirection.unknownDefaultOpenApi: 'unknown_default_open_api',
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
