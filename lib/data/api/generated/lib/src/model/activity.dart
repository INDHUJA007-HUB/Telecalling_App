//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:myconnect_api/src/model/call.dart';
import 'package:myconnect_api/src/model/activity_counts.dart';
import 'package:json_annotation/json_annotation.dart';

part 'activity.g.dart';


@JsonSerializable(
  checked: true,
  createToJson: true,
  disallowUnrecognizedKeys: false,
  explicitToJson: true,
)
class Activity {
  /// Returns a new [Activity] instance.
  Activity({

    required  this.range,

    required  this.counts,

    required  this.recentCalls,
  });

  @JsonKey(
    
    name: r'range',
    required: true,
    includeIfNull: false,
  )


  final String range;



  @JsonKey(
    
    name: r'counts',
    required: true,
    includeIfNull: false,
  )


  final ActivityCounts counts;



  @JsonKey(
    
    name: r'recent_calls',
    required: true,
    includeIfNull: false,
  )


  final List<Call> recentCalls;





    @override
    bool operator ==(Object other) => identical(this, other) || other is Activity &&
      other.range == range &&
      other.counts == counts &&
      other.recentCalls == recentCalls;

    @override
    int get hashCode =>
        range.hashCode +
        counts.hashCode +
        recentCalls.hashCode;

  factory Activity.fromJson(Map<String, dynamic> json) => _$ActivityFromJson(json);

  Map<String, dynamic> toJson() => _$ActivityToJson(this);

  @override
  String toString() {
    return toJson().toString();
  }

}

