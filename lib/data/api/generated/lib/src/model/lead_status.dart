//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:json_annotation/json_annotation.dart';

enum LeadStatus {
  @JsonValue(r'new')
  new_(r'new'),
  @JsonValue(r'contacted')
  contacted(r'contacted'),
  @JsonValue(r'interested')
  interested(r'interested'),
  @JsonValue(r'callback_pending')
  callbackPending(r'callback_pending'),
  @JsonValue(r'converted')
  converted(r'converted'),
  @JsonValue(r'not_interested')
  notInterested(r'not_interested'),
  @JsonValue(r'wrong_number')
  wrongNumber(r'wrong_number'),
  @JsonValue(r'unknown_default_open_api')
  unknownDefaultOpenApi(r'unknown_default_open_api');

  const LeadStatus(this.value);

  final String value;

  @override
  String toString() => value;
}
