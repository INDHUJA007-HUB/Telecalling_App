// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'today.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Today _$TodayFromJson(Map<String, dynamic> json) => $checkedCreate(
  'Today',
  json,
  ($checkedConvert) {
    $checkKeys(
      json,
      requiredKeys: const [
        'assigned_leads',
        'callbacks_due_today',
        'overdue_follow_ups',
      ],
    );
    final val = Today(
      pendingOutcome: $checkedConvert(
        'pending_outcome',
        (v) => v == null ? null : Call.fromJson(v as Map<String, dynamic>),
      ),
      assignedLeads: $checkedConvert(
        'assigned_leads',
        (v) => (v as List<dynamic>)
            .map((e) => Lead.fromJson(e as Map<String, dynamic>))
            .toList(),
      ),
      callbacksDueToday: $checkedConvert(
        'callbacks_due_today',
        (v) => (v as List<dynamic>)
            .map((e) => FollowUp.fromJson(e as Map<String, dynamic>))
            .toList(),
      ),
      overdueFollowUps: $checkedConvert(
        'overdue_follow_ups',
        (v) => (v as List<dynamic>)
            .map((e) => FollowUp.fromJson(e as Map<String, dynamic>))
            .toList(),
      ),
    );
    return val;
  },
  fieldKeyMap: const {
    'pendingOutcome': 'pending_outcome',
    'assignedLeads': 'assigned_leads',
    'callbacksDueToday': 'callbacks_due_today',
    'overdueFollowUps': 'overdue_follow_ups',
  },
);

Map<String, dynamic> _$TodayToJson(Today instance) => <String, dynamic>{
  'pending_outcome': ?instance.pendingOutcome?.toJson(),
  'assigned_leads': instance.assignedLeads.map((e) => e.toJson()).toList(),
  'callbacks_due_today': instance.callbacksDueToday
      .map((e) => e.toJson())
      .toList(),
  'overdue_follow_ups': instance.overdueFollowUps
      .map((e) => e.toJson())
      .toList(),
};
