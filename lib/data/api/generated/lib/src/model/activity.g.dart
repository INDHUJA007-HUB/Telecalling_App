// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'activity.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Activity _$ActivityFromJson(Map<String, dynamic> json) =>
    $checkedCreate('Activity', json, ($checkedConvert) {
      $checkKeys(json, requiredKeys: const ['range', 'counts', 'recent_calls']);
      final val = Activity(
        range: $checkedConvert('range', (v) => v as String),
        counts: $checkedConvert(
          'counts',
          (v) => ActivityCounts.fromJson(v as Map<String, dynamic>),
        ),
        recentCalls: $checkedConvert(
          'recent_calls',
          (v) => (v as List<dynamic>)
              .map((e) => Call.fromJson(e as Map<String, dynamic>))
              .toList(),
        ),
      );
      return val;
    }, fieldKeyMap: const {'recentCalls': 'recent_calls'});

Map<String, dynamic> _$ActivityToJson(Activity instance) => <String, dynamic>{
  'range': instance.range,
  'counts': instance.counts.toJson(),
  'recent_calls': instance.recentCalls.map((e) => e.toJson()).toList(),
};
