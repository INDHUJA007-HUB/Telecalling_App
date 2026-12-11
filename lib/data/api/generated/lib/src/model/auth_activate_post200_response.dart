//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:myconnect_api/src/model/profile.dart';
import 'package:json_annotation/json_annotation.dart';

part 'auth_activate_post200_response.g.dart';


@JsonSerializable(
  checked: true,
  createToJson: true,
  disallowUnrecognizedKeys: false,
  explicitToJson: true,
)
class AuthActivatePost200Response {
  /// Returns a new [AuthActivatePost200Response] instance.
  AuthActivatePost200Response({

    required  this.token,

    required  this.profile,
  });

  @JsonKey(
    
    name: r'token',
    required: true,
    includeIfNull: false,
  )


  final String token;



  @JsonKey(
    
    name: r'profile',
    required: true,
    includeIfNull: false,
  )


  final Profile profile;





    @override
    bool operator ==(Object other) => identical(this, other) || other is AuthActivatePost200Response &&
      other.token == token &&
      other.profile == profile;

    @override
    int get hashCode =>
        token.hashCode +
        profile.hashCode;

  factory AuthActivatePost200Response.fromJson(Map<String, dynamic> json) => _$AuthActivatePost200ResponseFromJson(json);

  Map<String, dynamic> toJson() => _$AuthActivatePost200ResponseToJson(this);

  @override
  String toString() {
    return toJson().toString();
  }

}

