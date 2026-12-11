//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:json_annotation/json_annotation.dart';

part 'activity_counts.g.dart';


@JsonSerializable(
  checked: true,
  createToJson: true,
  disallowUnrecognizedKeys: false,
  explicitToJson: true,
)
class ActivityCounts {
  /// Returns a new [ActivityCounts] instance.
  ActivityCounts({

    required  this.outboundCalls,

    required  this.answeredCalls,

    required  this.completedFollowUps,

    required  this.conversions,
  });

  @JsonKey(
    
    name: r'outbound_calls',
    required: true,
    includeIfNull: false,
  )


  final int outboundCalls;



  @JsonKey(
    
    name: r'answered_calls',
    required: true,
    includeIfNull: false,
  )


  final int answeredCalls;



  @JsonKey(
    
    name: r'completed_follow_ups',
    required: true,
    includeIfNull: false,
  )


  final int completedFollowUps;



  @JsonKey(
    
    name: r'conversions',
    required: true,
    includeIfNull: false,
  )


  final int conversions;





    @override
    bool operator ==(Object other) => identical(this, other) || other is ActivityCounts &&
      other.outboundCalls == outboundCalls &&
      other.answeredCalls == answeredCalls &&
      other.completedFollowUps == completedFollowUps &&
      other.conversions == conversions;

    @override
    int get hashCode =>
        outboundCalls.hashCode +
        answeredCalls.hashCode +
        completedFollowUps.hashCode +
        conversions.hashCode;

  factory ActivityCounts.fromJson(Map<String, dynamic> json) => _$ActivityCountsFromJson(json);

  Map<String, dynamic> toJson() => _$ActivityCountsToJson(this);

  @override
  String toString() {
    return toJson().toString();
  }

}

