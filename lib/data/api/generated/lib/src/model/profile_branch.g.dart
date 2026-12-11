// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'profile_branch.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ProfileBranch _$ProfileBranchFromJson(Map<String, dynamic> json) =>
    $checkedCreate('ProfileBranch', json, ($checkedConvert) {
      $checkKeys(json, requiredKeys: const ['id', 'name']);
      final val = ProfileBranch(
        id: $checkedConvert('id', (v) => v as String),
        name: $checkedConvert('name', (v) => v as String),
      );
      return val;
    });

Map<String, dynamic> _$ProfileBranchToJson(ProfileBranch instance) =>
    <String, dynamic>{'id': instance.id, 'name': instance.name};
