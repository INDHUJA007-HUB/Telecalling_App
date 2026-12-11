//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:json_annotation/json_annotation.dart';

part 'auth_login_post_request.g.dart';


@JsonSerializable(
  checked: true,
  createToJson: true,
  disallowUnrecognizedKeys: false,
  explicitToJson: true,
)
class AuthLoginPostRequest {
  /// Returns a new [AuthLoginPostRequest] instance.
  AuthLoginPostRequest({

    required  this.employeeIdentifier,

    required  this.password,

     this.deviceName,
  });

  @JsonKey(
    
    name: r'employee_identifier',
    required: true,
    includeIfNull: false,
  )


  final String employeeIdentifier;



  @JsonKey(
    
    name: r'password',
    required: true,
    includeIfNull: false,
  )


  final String password;



  @JsonKey(
    
    name: r'device_name',
    required: false,
    includeIfNull: false,
  )


  final String? deviceName;





    @override
    bool operator ==(Object other) => identical(this, other) || other is AuthLoginPostRequest &&
      other.employeeIdentifier == employeeIdentifier &&
      other.password == password &&
      other.deviceName == deviceName;

    @override
    int get hashCode =>
        employeeIdentifier.hashCode +
        password.hashCode +
        deviceName.hashCode;

  factory AuthLoginPostRequest.fromJson(Map<String, dynamic> json) => _$AuthLoginPostRequestFromJson(json);

  Map<String, dynamic> toJson() => _$AuthLoginPostRequestToJson(this);

  @override
  String toString() {
    return toJson().toString();
  }

}

