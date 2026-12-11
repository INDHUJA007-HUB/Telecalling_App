//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:myconnect_api/src/model/call.dart';
import 'package:myconnect_api/src/model/follow_up.dart';
import 'package:myconnect_api/src/model/lead.dart';
import 'package:json_annotation/json_annotation.dart';

part 'today.g.dart';


@JsonSerializable(
  checked: true,
  createToJson: true,
  disallowUnrecognizedKeys: false,
  explicitToJson: true,
)
class Today {
  /// Returns a new [Today] instance.
  Today({

     this.pendingOutcome,

    required  this.assignedLeads,

    required  this.callbacksDueToday,

    required  this.overdueFollowUps,
  });

  @JsonKey(
    
    name: r'pending_outcome',
    required: false,
    includeIfNull: false,
  )


  final Call? pendingOutcome;



  @JsonKey(
    
    name: r'assigned_leads',
    required: true,
    includeIfNull: false,
  )


  final List<Lead> assignedLeads;



  @JsonKey(
    
    name: r'callbacks_due_today',
    required: true,
    includeIfNull: false,
  )


  final List<FollowUp> callbacksDueToday;



  @JsonKey(
    
    name: r'overdue_follow_ups',
    required: true,
    includeIfNull: false,
  )


  final List<FollowUp> overdueFollowUps;





    @override
    bool operator ==(Object other) => identical(this, other) || other is Today &&
      other.pendingOutcome == pendingOutcome &&
      other.assignedLeads == assignedLeads &&
      other.callbacksDueToday == callbacksDueToday &&
      other.overdueFollowUps == overdueFollowUps;

    @override
    int get hashCode =>
        (pendingOutcome == null ? 0 : pendingOutcome.hashCode) +
        assignedLeads.hashCode +
        callbacksDueToday.hashCode +
        overdueFollowUps.hashCode;

  factory Today.fromJson(Map<String, dynamic> json) => _$TodayFromJson(json);

  Map<String, dynamic> toJson() => _$TodayToJson(this);

  @override
  String toString() {
    return toJson().toString();
  }

}

