//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:json_annotation/json_annotation.dart';

part 'follow_up_patch.g.dart';


@JsonSerializable(
  checked: true,
  createToJson: true,
  disallowUnrecognizedKeys: false,
  explicitToJson: true,
)
class FollowUpPatch {
  /// Returns a new [FollowUpPatch] instance.
  FollowUpPatch({

    required  this.action,

     this.dueAt,

     this.notes,
  });

  @JsonKey(
    
    name: r'action',
    required: true,
    includeIfNull: false,
  unknownEnumValue: FollowUpPatchActionEnum.unknownDefaultOpenApi,
  )


  final FollowUpPatchActionEnum action;



      /// Required for reschedule
  @JsonKey(
    
    name: r'due_at',
    required: false,
    includeIfNull: false,
  )


  final DateTime? dueAt;



  @JsonKey(
    
    name: r'notes',
    required: false,
    includeIfNull: false,
  )


  final String? notes;





    @override
    bool operator ==(Object other) => identical(this, other) || other is FollowUpPatch &&
      other.action == action &&
      other.dueAt == dueAt &&
      other.notes == notes;

    @override
    int get hashCode =>
        action.hashCode +
        dueAt.hashCode +
        notes.hashCode;

  factory FollowUpPatch.fromJson(Map<String, dynamic> json) => _$FollowUpPatchFromJson(json);

  Map<String, dynamic> toJson() => _$FollowUpPatchToJson(this);

  @override
  String toString() {
    return toJson().toString();
  }

}

enum FollowUpPatchActionEnum {
@JsonValue(r'complete')
complete(r'complete'),
@JsonValue(r'reschedule')
reschedule(r'reschedule'),
@JsonValue(r'unknown_default_open_api')
unknownDefaultOpenApi(r'unknown_default_open_api');

const FollowUpPatchActionEnum(this.value);

final String value;

@override
String toString() => value;
}


