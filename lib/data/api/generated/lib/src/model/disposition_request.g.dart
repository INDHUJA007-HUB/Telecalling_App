// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'disposition_request.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

DispositionRequest _$DispositionRequestFromJson(Map<String, dynamic> json) =>
    $checkedCreate('DispositionRequest', json, ($checkedConvert) {
      $checkKeys(json, requiredKeys: const ['disposition']);
      final val = DispositionRequest(
        disposition: $checkedConvert(
          'disposition',
          (v) => $enumDecode(
            _$DispositionEnumMap,
            v,
            unknownValue: Disposition.unknownDefaultOpenApi,
          ),
        ),
        notes: $checkedConvert('notes', (v) => v as String?),
        callbackAt: $checkedConvert(
          'callback_at',
          (v) => v == null ? null : DateTime.parse(v as String),
        ),
      );
      return val;
    }, fieldKeyMap: const {'callbackAt': 'callback_at'});

Map<String, dynamic> _$DispositionRequestToJson(DispositionRequest instance) =>
    <String, dynamic>{
      'disposition': _$DispositionEnumMap[instance.disposition]!,
      'notes': ?instance.notes,
      'callback_at': ?instance.callbackAt?.toIso8601String(),
    };

const _$DispositionEnumMap = {
  Disposition.interested: 'interested',
  Disposition.notInterested: 'not_interested',
  Disposition.converted: 'converted',
  Disposition.wrongNumber: 'wrong_number',
  Disposition.callbackRequested: 'callback_requested',
  Disposition.unknownDefaultOpenApi: 'unknown_default_open_api',
};
