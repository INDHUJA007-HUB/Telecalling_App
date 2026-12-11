//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:json_annotation/json_annotation.dart';

part 'error_error.g.dart';


@JsonSerializable(
  checked: true,
  createToJson: true,
  disallowUnrecognizedKeys: false,
  explicitToJson: true,
)
class ErrorError {
  /// Returns a new [ErrorError] instance.
  ErrorError({

    required  this.code,

    required  this.message,

     this.details,
  });

  @JsonKey(
    
    name: r'code',
    required: true,
    includeIfNull: false,
  unknownEnumValue: ErrorErrorCodeEnum.unknownDefaultOpenApi,
  )


  final ErrorErrorCodeEnum code;



  @JsonKey(
    
    name: r'message',
    required: true,
    includeIfNull: false,
  )


  final String message;



  @JsonKey(
    
    name: r'details',
    required: false,
    includeIfNull: false,
  )


  final Map<String, Object>? details;





    @override
    bool operator ==(Object other) => identical(this, other) || other is ErrorError &&
      other.code == code &&
      other.message == message &&
      other.details == details;

    @override
    int get hashCode =>
        code.hashCode +
        message.hashCode +
        details.hashCode;

  factory ErrorError.fromJson(Map<String, dynamic> json) => _$ErrorErrorFromJson(json);

  Map<String, dynamic> toJson() => _$ErrorErrorToJson(this);

  @override
  String toString() {
    return toJson().toString();
  }

}

enum ErrorErrorCodeEnum {
@JsonValue(r'UNAUTHENTICATED')
UNAUTHENTICATED(r'UNAUTHENTICATED'),
@JsonValue(r'FORBIDDEN')
FORBIDDEN(r'FORBIDDEN'),
@JsonValue(r'NOT_FOUND')
NOT_FOUND(r'NOT_FOUND'),
@JsonValue(r'DISPOSITION_REQUIRED')
DISPOSITION_REQUIRED(r'DISPOSITION_REQUIRED'),
@JsonValue(r'EMPLOYEE_BUSY')
EMPLOYEE_BUSY(r'EMPLOYEE_BUSY'),
@JsonValue(r'VALIDATION_FAILED')
VALIDATION_FAILED(r'VALIDATION_FAILED'),
@JsonValue(r'RATE_LIMITED')
RATE_LIMITED(r'RATE_LIMITED'),
@JsonValue(r'SERVER_ERROR')
SERVER_ERROR(r'SERVER_ERROR'),
@JsonValue(r'unknown_default_open_api')
unknownDefaultOpenApi(r'unknown_default_open_api');

const ErrorErrorCodeEnum(this.value);

final String value;

@override
String toString() => value;
}


