//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:json_annotation/json_annotation.dart';

part 'auth_activate_post_request.g.dart';


@JsonSerializable(
  checked: true,
  createToJson: true,
  disallowUnrecognizedKeys: false,
  explicitToJson: true,
)
class AuthActivatePostRequest {
  /// Returns a new [AuthActivatePostRequest] instance.
  AuthActivatePostRequest({

    required  this.employeeIdentifier,

    required  this.activationCode,

    required  this.password,

     this.deviceName,
  });

      /// Email or employee code
  @JsonKey(
    
    name: r'employee_identifier',
    required: true,
    includeIfNull: false,
  )


  final String employeeIdentifier;



  @JsonKey(
    
    name: r'activation_code',
    required: true,
    includeIfNull: false,
  )


  final String activationCode;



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
    bool operator ==(Object other) => identical(this, other) || other is AuthActivatePostRequest &&
      other.employeeIdentifier == employeeIdentifier &&
      other.activationCode == activationCode &&
      other.password == password &&
      other.deviceName == deviceName;

    @override
    int get hashCode =>
        employeeIdentifier.hashCode +
        activationCode.hashCode +
        password.hashCode +
        deviceName.hashCode;

  factory AuthActivatePostRequest.fromJson(Map<String, dynamic> json) => _$AuthActivatePostRequestFromJson(json);

  Map<String, dynamic> toJson() => _$AuthActivatePostRequestToJson(this);

  @override
  String toString() {
    return toJson().toString();
  }

}

