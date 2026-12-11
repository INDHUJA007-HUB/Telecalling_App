// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'activity_counts.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ActivityCounts _$ActivityCountsFromJson(Map<String, dynamic> json) =>
    $checkedCreate(
      'ActivityCounts',
      json,
      ($checkedConvert) {
        $checkKeys(
          json,
          requiredKeys: const [
            'outbound_calls',
            'answered_calls',
            'completed_follow_ups',
            'conversions',
          ],
        );
        final val = ActivityCounts(
          outboundCalls: $checkedConvert(
            'outbound_calls',
            (v) => (v as num).toInt(),
          ),
          answeredCalls: $checkedConvert(
            'answered_calls',
            (v) => (v as num).toInt(),
          ),
          completedFollowUps: $checkedConvert(
            'completed_follow_ups',
            (v) => (v as num).toInt(),
          ),
          conversions: $checkedConvert(
            'conversions',
            (v) => (v as num).toInt(),
          ),
        );
        return val;
      },
      fieldKeyMap: const {
        'outboundCalls': 'outbound_calls',
        'answeredCalls': 'answered_calls',
        'completedFollowUps': 'completed_follow_ups',
      },
    );

Map<String, dynamic> _$ActivityCountsToJson(ActivityCounts instance) =>
    <String, dynamic>{
      'outbound_calls': instance.outboundCalls,
      'answered_calls': instance.answeredCalls,
      'completed_follow_ups': instance.completedFollowUps,
      'conversions': instance.conversions,
    };
