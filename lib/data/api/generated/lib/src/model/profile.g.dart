// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'profile.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Profile _$ProfileFromJson(Map<String, dynamic> json) => $checkedCreate(
  'Profile',
  json,
  ($checkedConvert) {
    $checkKeys(
      json,
      requiredKeys: const [
        'id',
        'name',
        'role',
        'branch',
        'extension',
        'availability',
      ],
    );
    final val = Profile(
      id: $checkedConvert('id', (v) => v as String),
      name: $checkedConvert('name', (v) => v as String),
      role: $checkedConvert(
        'role',
        (v) => $enumDecode(
          _$ProfileRoleEnumEnumMap,
          v,
          unknownValue: ProfileRoleEnum.unknownDefaultOpenApi,
        ),
      ),
      branch: $checkedConvert(
        'branch',
        (v) => ProfileBranch.fromJson(v as Map<String, dynamic>),
      ),
      team: $checkedConvert(
        'team',
        (v) =>
            v == null ? null : ProfileTeam.fromJson(v as Map<String, dynamic>),
      ),
      extension_: $checkedConvert('extension', (v) => v as String),
      registeredPhone: $checkedConvert('registered_phone', (v) => v as String?),
      availability: $checkedConvert(
        'availability',
        (v) => $enumDecode(
          _$AvailabilityEnumMap,
          v,
          unknownValue: Availability.unknownDefaultOpenApi,
        ),
      ),
      pendingCallId: $checkedConvert('pending_call_id', (v) => v as String?),
    );
    return val;
  },
  fieldKeyMap: const {
    'extension_': 'extension',
    'registeredPhone': 'registered_phone',
    'pendingCallId': 'pending_call_id',
  },
);

Map<String, dynamic> _$ProfileToJson(Profile instance) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'role': _$ProfileRoleEnumEnumMap[instance.role]!,
  'branch': instance.branch.toJson(),
  'team': ?instance.team?.toJson(),
  'extension': instance.extension_,
  'registered_phone': ?instance.registeredPhone,
  'availability': _$AvailabilityEnumMap[instance.availability]!,
  'pending_call_id': ?instance.pendingCallId,
};

const _$ProfileRoleEnumEnumMap = {
  ProfileRoleEnum.superAdmin: 'super_admin',
  ProfileRoleEnum.branchAdmin: 'branch_admin',
  ProfileRoleEnum.teamLeader: 'team_leader',
  ProfileRoleEnum.employee: 'employee',
  ProfileRoleEnum.unknownDefaultOpenApi: 'unknown_default_open_api',
};

const _$AvailabilityEnumMap = {
  Availability.available: 'available',
  Availability.unavailable: 'unavailable',
  Availability.onACall: 'on_a_call',
  Availability.unknownDefaultOpenApi: 'unknown_default_open_api',
};
