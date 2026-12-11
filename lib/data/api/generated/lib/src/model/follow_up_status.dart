//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:json_annotation/json_annotation.dart';

enum FollowUpStatus {
  @JsonValue(r'scheduled')
  scheduled(r'scheduled'),
  @JsonValue(r'overdue')
  overdue(r'overdue'),
  @JsonValue(r'completed')
  completed(r'completed'),
  @JsonValue(r'rescheduled')
  rescheduled(r'rescheduled'),
  @JsonValue(r'unknown_default_open_api')
  unknownDefaultOpenApi(r'unknown_default_open_api');

  const FollowUpStatus(this.value);

  final String value;

  @override
  String toString() => value;
}
