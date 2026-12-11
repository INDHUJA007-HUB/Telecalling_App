// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'profile_team.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ProfileTeam _$ProfileTeamFromJson(Map<String, dynamic> json) =>
    $checkedCreate('ProfileTeam', json, ($checkedConvert) {
      final val = ProfileTeam(
        id: $checkedConvert('id', (v) => v as String?),
        name: $checkedConvert('name', (v) => v as String?),
      );
      return val;
    });

Map<String, dynamic> _$ProfileTeamToJson(ProfileTeam instance) =>
    <String, dynamic>{'id': ?instance.id, 'name': ?instance.name};
