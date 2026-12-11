//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:myconnect_api/src/model/profile_branch.dart';
import 'package:myconnect_api/src/model/profile_team.dart';
import 'package:myconnect_api/src/model/availability.dart';
import 'package:json_annotation/json_annotation.dart';

part 'profile.g.dart';


@JsonSerializable(
  checked: true,
  createToJson: true,
  disallowUnrecognizedKeys: false,
  explicitToJson: true,
)
class Profile {
  /// Returns a new [Profile] instance.
  Profile({

    required  this.id,

    required  this.name,

    required  this.role,

    required  this.branch,

     this.team,

    required  this.extension_,

     this.registeredPhone,

    required  this.availability,

     this.pendingCallId,
  });

  @JsonKey(
    
    name: r'id',
    required: true,
    includeIfNull: false,
  )


  final String id;



  @JsonKey(
    
    name: r'name',
    required: true,
    includeIfNull: false,
  )


  final String name;



  @JsonKey(
    
    name: r'role',
    required: true,
    includeIfNull: false,
  unknownEnumValue: ProfileRoleEnum.unknownDefaultOpenApi,
  )


  final ProfileRoleEnum role;



  @JsonKey(
    
    name: r'branch',
    required: true,
    includeIfNull: false,
  )


  final ProfileBranch branch;



  @JsonKey(
    
    name: r'team',
    required: false,
    includeIfNull: false,
  )


  final ProfileTeam? team;



  @JsonKey(
    
    name: r'extension',
    required: true,
    includeIfNull: false,
  )


  final String extension_;



      /// E.164; the number Plivo rings first
  @JsonKey(
    
    name: r'registered_phone',
    required: false,
    includeIfNull: false,
  )


  final String? registeredPhone;



  @JsonKey(
    
    name: r'availability',
    required: true,
    includeIfNull: false,
  unknownEnumValue: Availability.unknownDefaultOpenApi,
  )


  final Availability availability;



      /// Set when an outcome is waiting
  @JsonKey(
    
    name: r'pending_call_id',
    required: false,
    includeIfNull: false,
  )


  final String? pendingCallId;





    @override
    bool operator ==(Object other) => identical(this, other) || other is Profile &&
      other.id == id &&
      other.name == name &&
      other.role == role &&
      other.branch == branch &&
      other.team == team &&
      other.extension_ == extension_ &&
      other.registeredPhone == registeredPhone &&
      other.availability == availability &&
      other.pendingCallId == pendingCallId;

    @override
    int get hashCode =>
        id.hashCode +
        name.hashCode +
        role.hashCode +
        branch.hashCode +
        (team == null ? 0 : team.hashCode) +
        extension_.hashCode +
        registeredPhone.hashCode +
        availability.hashCode +
        (pendingCallId == null ? 0 : pendingCallId.hashCode);

  factory Profile.fromJson(Map<String, dynamic> json) => _$ProfileFromJson(json);

  Map<String, dynamic> toJson() => _$ProfileToJson(this);

  @override
  String toString() {
    return toJson().toString();
  }

}

enum ProfileRoleEnum {
@JsonValue(r'super_admin')
superAdmin(r'super_admin'),
@JsonValue(r'branch_admin')
branchAdmin(r'branch_admin'),
@JsonValue(r'team_leader')
teamLeader(r'team_leader'),
@JsonValue(r'employee')
employee(r'employee'),
@JsonValue(r'unknown_default_open_api')
unknownDefaultOpenApi(r'unknown_default_open_api');

const ProfileRoleEnum(this.value);

final String value;

@override
String toString() => value;
}


