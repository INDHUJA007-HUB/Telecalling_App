//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:myconnect_api/src/model/call_status.dart';
import 'package:myconnect_api/src/model/call_direction.dart';
import 'package:myconnect_api/src/model/disposition.dart';
import 'package:json_annotation/json_annotation.dart';

part 'call.g.dart';


@JsonSerializable(
  checked: true,
  createToJson: true,
  disallowUnrecognizedKeys: false,
  explicitToJson: true,
)
class Call {
  /// Returns a new [Call] instance.
  Call({

    required  this.id,

    required  this.direction,

    required  this.status,

     this.leadId,

     this.customerId,

     this.customerName,

     this.counterpartyPhoneMasked,

     this.startedAt,

     this.answeredAt,

     this.endedAt,

     this.durationSeconds,

    required  this.dispositionRequired,

     this.disposition,

     this.notes,
  });

  @JsonKey(
    
    name: r'id',
    required: true,
    includeIfNull: false,
  )


  final String id;



  @JsonKey(
    
    name: r'direction',
    required: true,
    includeIfNull: false,
  unknownEnumValue: CallDirection.unknownDefaultOpenApi,
  )


  final CallDirection direction;



  @JsonKey(
    
    name: r'status',
    required: true,
    includeIfNull: false,
  unknownEnumValue: CallStatus.unknownDefaultOpenApi,
  )


  final CallStatus status;



  @JsonKey(
    
    name: r'lead_id',
    required: false,
    includeIfNull: false,
  )


  final String? leadId;



  @JsonKey(
    
    name: r'customer_id',
    required: false,
    includeIfNull: false,
  )


  final String? customerId;



  @JsonKey(
    
    name: r'customer_name',
    required: false,
    includeIfNull: false,
  )


  final String? customerName;



  @JsonKey(
    
    name: r'counterparty_phone_masked',
    required: false,
    includeIfNull: false,
  )


  final String? counterpartyPhoneMasked;



  @JsonKey(
    
    name: r'started_at',
    required: false,
    includeIfNull: false,
  )


  final DateTime? startedAt;



  @JsonKey(
    
    name: r'answered_at',
    required: false,
    includeIfNull: false,
  )


  final DateTime? answeredAt;



  @JsonKey(
    
    name: r'ended_at',
    required: false,
    includeIfNull: false,
  )


  final DateTime? endedAt;



  @JsonKey(
    
    name: r'duration_seconds',
    required: false,
    includeIfNull: false,
  )


  final int? durationSeconds;



  @JsonKey(
    
    name: r'disposition_required',
    required: true,
    includeIfNull: false,
  )


  final bool dispositionRequired;



  @JsonKey(
    
    name: r'disposition',
    required: false,
    includeIfNull: false,
  unknownEnumValue: Disposition.unknownDefaultOpenApi,
  )


  final Disposition? disposition;



  @JsonKey(
    
    name: r'notes',
    required: false,
    includeIfNull: false,
  )


  final String? notes;





    @override
    bool operator ==(Object other) => identical(this, other) || other is Call &&
      other.id == id &&
      other.direction == direction &&
      other.status == status &&
      other.leadId == leadId &&
      other.customerId == customerId &&
      other.customerName == customerName &&
      other.counterpartyPhoneMasked == counterpartyPhoneMasked &&
      other.startedAt == startedAt &&
      other.answeredAt == answeredAt &&
      other.endedAt == endedAt &&
      other.durationSeconds == durationSeconds &&
      other.dispositionRequired == dispositionRequired &&
      other.disposition == disposition &&
      other.notes == notes;

    @override
    int get hashCode =>
        id.hashCode +
        direction.hashCode +
        status.hashCode +
        (leadId == null ? 0 : leadId.hashCode) +
        (customerId == null ? 0 : customerId.hashCode) +
        (customerName == null ? 0 : customerName.hashCode) +
        (counterpartyPhoneMasked == null ? 0 : counterpartyPhoneMasked.hashCode) +
        (startedAt == null ? 0 : startedAt.hashCode) +
        (answeredAt == null ? 0 : answeredAt.hashCode) +
        (endedAt == null ? 0 : endedAt.hashCode) +
        (durationSeconds == null ? 0 : durationSeconds.hashCode) +
        dispositionRequired.hashCode +
        (disposition == null ? 0 : disposition.hashCode) +
        (notes == null ? 0 : notes.hashCode);

  factory Call.fromJson(Map<String, dynamic> json) => _$CallFromJson(json);

  Map<String, dynamic> toJson() => _$CallToJson(this);

  @override
  String toString() {
    return toJson().toString();
  }

}

