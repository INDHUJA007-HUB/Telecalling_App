// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'follow_up_patch.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

FollowUpPatch _$FollowUpPatchFromJson(Map<String, dynamic> json) =>
    $checkedCreate('FollowUpPatch', json, ($checkedConvert) {
      $checkKeys(json, requiredKeys: const ['action']);
      final val = FollowUpPatch(
        action: $checkedConvert(
          'action',
          (v) => $enumDecode(
            _$FollowUpPatchActionEnumEnumMap,
            v,
            unknownValue: FollowUpPatchActionEnum.unknownDefaultOpenApi,
          ),
        ),
        dueAt: $checkedConvert(
          'due_at',
          (v) => v == null ? null : DateTime.parse(v as String),
        ),
        notes: $checkedConvert('notes', (v) => v as String?),
      );
      return val;
    }, fieldKeyMap: const {'dueAt': 'due_at'});

Map<String, dynamic> _$FollowUpPatchToJson(FollowUpPatch instance) =>
    <String, dynamic>{
      'action': _$FollowUpPatchActionEnumEnumMap[instance.action]!,
      'due_at': ?instance.dueAt?.toIso8601String(),
      'notes': ?instance.notes,
    };

const _$FollowUpPatchActionEnumEnumMap = {
  FollowUpPatchActionEnum.complete: 'complete',
  FollowUpPatchActionEnum.reschedule: 'reschedule',
  FollowUpPatchActionEnum.unknownDefaultOpenApi: 'unknown_default_open_api',
};
