//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:json_annotation/json_annotation.dart';

part 'me_availability_patch_request.g.dart';


@JsonSerializable(
  checked: true,
  createToJson: true,
  disallowUnrecognizedKeys: false,
  explicitToJson: true,
)
class MeAvailabilityPatchRequest {
  /// Returns a new [MeAvailabilityPatchRequest] instance.
  MeAvailabilityPatchRequest({

    required  this.availability,
  });

  @JsonKey(
    
    name: r'availability',
    required: true,
    includeIfNull: false,
  unknownEnumValue: MeAvailabilityPatchRequestAvailabilityEnum.unknownDefaultOpenApi,
  )


  final MeAvailabilityPatchRequestAvailabilityEnum availability;





    @override
    bool operator ==(Object other) => identical(this, other) || other is MeAvailabilityPatchRequest &&
      other.availability == availability;

    @override
    int get hashCode =>
        availability.hashCode;

  factory MeAvailabilityPatchRequest.fromJson(Map<String, dynamic> json) => _$MeAvailabilityPatchRequestFromJson(json);

  Map<String, dynamic> toJson() => _$MeAvailabilityPatchRequestToJson(this);

  @override
  String toString() {
    return toJson().toString();
  }

}

enum MeAvailabilityPatchRequestAvailabilityEnum {
@JsonValue(r'available')
available(r'available'),
@JsonValue(r'unavailable')
unavailable(r'unavailable'),
@JsonValue(r'unknown_default_open_api')
unknownDefaultOpenApi(r'unknown_default_open_api');

const MeAvailabilityPatchRequestAvailabilityEnum(this.value);

final String value;

@override
String toString() => value;
}


