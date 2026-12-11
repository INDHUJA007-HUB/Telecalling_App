//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:json_annotation/json_annotation.dart';

enum Availability {
  @JsonValue(r'available')
  available(r'available'),
  @JsonValue(r'unavailable')
  unavailable(r'unavailable'),
  @JsonValue(r'on_a_call')
  onACall(r'on_a_call'),
  @JsonValue(r'unknown_default_open_api')
  unknownDefaultOpenApi(r'unknown_default_open_api');

  const Availability(this.value);

  final String value;

  @override
  String toString() => value;
}
