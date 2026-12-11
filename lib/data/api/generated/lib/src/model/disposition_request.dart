//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:myconnect_api/src/model/disposition.dart';
import 'package:json_annotation/json_annotation.dart';

part 'disposition_request.g.dart';


@JsonSerializable(
  checked: true,
  createToJson: true,
  disallowUnrecognizedKeys: false,
  explicitToJson: true,
)
class DispositionRequest {
  /// Returns a new [DispositionRequest] instance.
  DispositionRequest({

    required  this.disposition,

     this.notes,

     this.callbackAt,
  });

  @JsonKey(
    
    name: r'disposition',
    required: true,
    includeIfNull: false,
  unknownEnumValue: Disposition.unknownDefaultOpenApi,
  )


  final Disposition disposition;



  @JsonKey(
    
    name: r'notes',
    required: false,
    includeIfNull: false,
  )


  final String? notes;



      /// Required when disposition is callback_requested
  @JsonKey(
    
    name: r'callback_at',
    required: false,
    includeIfNull: false,
  )


  final DateTime? callbackAt;





    @override
    bool operator ==(Object other) => identical(this, other) || other is DispositionRequest &&
      other.disposition == disposition &&
      other.notes == notes &&
      other.callbackAt == callbackAt;

    @override
    int get hashCode =>
        disposition.hashCode +
        notes.hashCode +
        callbackAt.hashCode;

  factory DispositionRequest.fromJson(Map<String, dynamic> json) => _$DispositionRequestFromJson(json);

  Map<String, dynamic> toJson() => _$DispositionRequestToJson(this);

  @override
  String toString() {
    return toJson().toString();
  }

}

