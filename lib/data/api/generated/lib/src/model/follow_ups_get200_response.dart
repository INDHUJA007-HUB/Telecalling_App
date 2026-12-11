//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:myconnect_api/src/model/follow_up.dart';
import 'package:json_annotation/json_annotation.dart';

part 'follow_ups_get200_response.g.dart';


@JsonSerializable(
  checked: true,
  createToJson: true,
  disallowUnrecognizedKeys: false,
  explicitToJson: true,
)
class FollowUpsGet200Response {
  /// Returns a new [FollowUpsGet200Response] instance.
  FollowUpsGet200Response({

    required  this.data,

    required  this.nextCursor,
  });

  @JsonKey(
    
    name: r'data',
    required: true,
    includeIfNull: false,
  )


  final List<FollowUp> data;



  @JsonKey(
    
    name: r'next_cursor',
    required: true,
    includeIfNull: true,
  )


  final String? nextCursor;





    @override
    bool operator ==(Object other) => identical(this, other) || other is FollowUpsGet200Response &&
      other.data == data &&
      other.nextCursor == nextCursor;

    @override
    int get hashCode =>
        data.hashCode +
        (nextCursor == null ? 0 : nextCursor.hashCode);

  factory FollowUpsGet200Response.fromJson(Map<String, dynamic> json) => _$FollowUpsGet200ResponseFromJson(json);

  Map<String, dynamic> toJson() => _$FollowUpsGet200ResponseToJson(this);

  @override
  String toString() {
    return toJson().toString();
  }

}

