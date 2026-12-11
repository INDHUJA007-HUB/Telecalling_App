//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:json_annotation/json_annotation.dart';

enum Disposition {
  @JsonValue(r'interested')
  interested(r'interested'),
  @JsonValue(r'not_interested')
  notInterested(r'not_interested'),
  @JsonValue(r'converted')
  converted(r'converted'),
  @JsonValue(r'wrong_number')
  wrongNumber(r'wrong_number'),
  @JsonValue(r'callback_requested')
  callbackRequested(r'callback_requested'),
  @JsonValue(r'unknown_default_open_api')
  unknownDefaultOpenApi(r'unknown_default_open_api');

  const Disposition(this.value);

  final String value;

  @override
  String toString() => value;
}
