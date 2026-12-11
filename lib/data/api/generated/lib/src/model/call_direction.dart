//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:json_annotation/json_annotation.dart';

enum CallDirection {
  @JsonValue(r'outbound')
  outbound(r'outbound'),
  @JsonValue(r'inbound')
  inbound(r'inbound'),
  @JsonValue(r'unknown_default_open_api')
  unknownDefaultOpenApi(r'unknown_default_open_api');

  const CallDirection(this.value);

  final String value;

  @override
  String toString() => value;
}
