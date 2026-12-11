//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:json_annotation/json_annotation.dart';

part 'me_devices_post_request.g.dart';


@JsonSerializable(
  checked: true,
  createToJson: true,
  disallowUnrecognizedKeys: false,
  explicitToJson: true,
)
class MeDevicesPostRequest {
  /// Returns a new [MeDevicesPostRequest] instance.
  MeDevicesPostRequest({

    required  this.fcmToken,

    required  this.platform,
  });

  @JsonKey(
    
    name: r'fcm_token',
    required: true,
    includeIfNull: false,
  )


  final String fcmToken;



  @JsonKey(
    
    name: r'platform',
    required: true,
    includeIfNull: false,
  unknownEnumValue: MeDevicesPostRequestPlatformEnum.unknownDefaultOpenApi,
  )


  final MeDevicesPostRequestPlatformEnum platform;





    @override
    bool operator ==(Object other) => identical(this, other) || other is MeDevicesPostRequest &&
      other.fcmToken == fcmToken &&
      other.platform == platform;

    @override
    int get hashCode =>
        fcmToken.hashCode +
        platform.hashCode;

  factory MeDevicesPostRequest.fromJson(Map<String, dynamic> json) => _$MeDevicesPostRequestFromJson(json);

  Map<String, dynamic> toJson() => _$MeDevicesPostRequestToJson(this);

  @override
  String toString() {
    return toJson().toString();
  }

}

enum MeDevicesPostRequestPlatformEnum {
@JsonValue(r'android')
android(r'android'),
@JsonValue(r'ios')
ios(r'ios'),
@JsonValue(r'unknown_default_open_api')
unknownDefaultOpenApi(r'unknown_default_open_api');

const MeDevicesPostRequestPlatformEnum(this.value);

final String value;

@override
String toString() => value;
}


