//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:myconnect_api/src/model/lead.dart';
import 'package:json_annotation/json_annotation.dart';

part 'leads_get200_response.g.dart';


@JsonSerializable(
  checked: true,
  createToJson: true,
  disallowUnrecognizedKeys: false,
  explicitToJson: true,
)
class LeadsGet200Response {
  /// Returns a new [LeadsGet200Response] instance.
  LeadsGet200Response({

    required  this.data,

    required  this.nextCursor,
  });

  @JsonKey(
    
    name: r'data',
    required: true,
    includeIfNull: false,
  )


  final List<Lead> data;



  @JsonKey(
    
    name: r'next_cursor',
    required: true,
    includeIfNull: true,
  )


  final String? nextCursor;





    @override
    bool operator ==(Object other) => identical(this, other) || other is LeadsGet200Response &&
      other.data == data &&
      other.nextCursor == nextCursor;

    @override
    int get hashCode =>
        data.hashCode +
        (nextCursor == null ? 0 : nextCursor.hashCode);

  factory LeadsGet200Response.fromJson(Map<String, dynamic> json) => _$LeadsGet200ResponseFromJson(json);

  Map<String, dynamic> toJson() => _$LeadsGet200ResponseToJson(this);

  @override
  String toString() {
    return toJson().toString();
  }

}

