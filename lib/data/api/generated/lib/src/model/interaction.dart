//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:myconnect_api/src/model/call_status.dart';
import 'package:myconnect_api/src/model/disposition.dart';
import 'package:json_annotation/json_annotation.dart';

part 'interaction.g.dart';


@JsonSerializable(
  checked: true,
  createToJson: true,
  disallowUnrecognizedKeys: false,
  explicitToJson: true,
)
class Interaction {
  /// Returns a new [Interaction] instance.
  Interaction({

    required  this.id,

    required  this.type,

    required  this.occurredAt,

     this.summary,

     this.callStatus,

     this.disposition,

     this.employeeName,
  });

  @JsonKey(
    
    name: r'id',
    required: true,
    includeIfNull: false,
  )


  final String id;



  @JsonKey(
    
    name: r'type',
    required: true,
    includeIfNull: false,
  unknownEnumValue: InteractionTypeEnum.unknownDefaultOpenApi,
  )


  final InteractionTypeEnum type;



  @JsonKey(
    
    name: r'occurred_at',
    required: true,
    includeIfNull: false,
  )


  final DateTime occurredAt;



  @JsonKey(
    
    name: r'summary',
    required: false,
    includeIfNull: false,
  )


  final String? summary;



  @JsonKey(
    
    name: r'call_status',
    required: false,
    includeIfNull: false,
  unknownEnumValue: CallStatus.unknownDefaultOpenApi,
  )


  final CallStatus? callStatus;



  @JsonKey(
    
    name: r'disposition',
    required: false,
    includeIfNull: false,
  unknownEnumValue: Disposition.unknownDefaultOpenApi,
  )


  final Disposition? disposition;



  @JsonKey(
    
    name: r'employee_name',
    required: false,
    includeIfNull: false,
  )


  final String? employeeName;





    @override
    bool operator ==(Object other) => identical(this, other) || other is Interaction &&
      other.id == id &&
      other.type == type &&
      other.occurredAt == occurredAt &&
      other.summary == summary &&
      other.callStatus == callStatus &&
      other.disposition == disposition &&
      other.employeeName == employeeName;

    @override
    int get hashCode =>
        id.hashCode +
        type.hashCode +
        occurredAt.hashCode +
        summary.hashCode +
        callStatus.hashCode +
        disposition.hashCode +
        employeeName.hashCode;

  factory Interaction.fromJson(Map<String, dynamic> json) => _$InteractionFromJson(json);

  Map<String, dynamic> toJson() => _$InteractionToJson(this);

  @override
  String toString() {
    return toJson().toString();
  }

}

enum InteractionTypeEnum {
@JsonValue(r'call')
call(r'call'),
@JsonValue(r'note')
note(r'note'),
@JsonValue(r'follow_up')
followUp(r'follow_up'),
@JsonValue(r'status_change')
statusChange(r'status_change'),
@JsonValue(r'unknown_default_open_api')
unknownDefaultOpenApi(r'unknown_default_open_api');

const InteractionTypeEnum(this.value);

final String value;

@override
String toString() => value;
}


