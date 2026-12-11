//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:json_annotation/json_annotation.dart';

enum CallStatus {
  @JsonValue(r'reserved')
  reserved(r'reserved'),
  @JsonValue(r'connecting')
  connecting(r'connecting'),
  @JsonValue(r'answered')
  answered(r'answered'),
  @JsonValue(r'busy')
  busy(r'busy'),
  @JsonValue(r'unanswered')
  unanswered(r'unanswered'),
  @JsonValue(r'failed')
  failed(r'failed'),
  @JsonValue(r'ended')
  ended(r'ended'),
  @JsonValue(r'unknown_default_open_api')
  unknownDefaultOpenApi(r'unknown_default_open_api');

  const CallStatus(this.value);

  final String value;

  @override
  String toString() => value;
}
