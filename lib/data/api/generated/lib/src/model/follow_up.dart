//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:myconnect_api/src/model/follow_up_status.dart';
import 'package:json_annotation/json_annotation.dart';

part 'follow_up.g.dart';


@JsonSerializable(
  checked: true,
  createToJson: true,
  disallowUnrecognizedKeys: false,
  explicitToJson: true,
)
class FollowUp {
  /// Returns a new [FollowUp] instance.
  FollowUp({

    required  this.id,

    required  this.status,

    required  this.dueAt,

     this.leadId,

     this.customerId,

     this.customerName,

     this.callbackPhoneMasked,

     this.reason,

     this.notes,
  });

  @JsonKey(
    
    name: r'id',
    required: true,
    includeIfNull: false,
  )


  final String id;



  @JsonKey(
    
    name: r'status',
    required: true,
    includeIfNull: false,
  unknownEnumValue: FollowUpStatus.unknownDefaultOpenApi,
  )


  final FollowUpStatus status;



  @JsonKey(
    
    name: r'due_at',
    required: true,
    includeIfNull: false,
  )


  final DateTime dueAt;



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



      /// For unmatched callers
  @JsonKey(
    
    name: r'callback_phone_masked',
    required: false,
    includeIfNull: false,
  )


  final String? callbackPhoneMasked;



  @JsonKey(
    
    name: r'reason',
    required: false,
    includeIfNull: false,
  unknownEnumValue: FollowUpReasonEnum.unknownDefaultOpenApi,
  )


  final FollowUpReasonEnum? reason;



  @JsonKey(
    
    name: r'notes',
    required: false,
    includeIfNull: false,
  )


  final String? notes;





    @override
    bool operator ==(Object other) => identical(this, other) || other is FollowUp &&
      other.id == id &&
      other.status == status &&
      other.dueAt == dueAt &&
      other.leadId == leadId &&
      other.customerId == customerId &&
      other.customerName == customerName &&
      other.callbackPhoneMasked == callbackPhoneMasked &&
      other.reason == reason &&
      other.notes == notes;

    @override
    int get hashCode =>
        id.hashCode +
        status.hashCode +
        dueAt.hashCode +
        (leadId == null ? 0 : leadId.hashCode) +
        (customerId == null ? 0 : customerId.hashCode) +
        (customerName == null ? 0 : customerName.hashCode) +
        (callbackPhoneMasked == null ? 0 : callbackPhoneMasked.hashCode) +
        reason.hashCode +
        (notes == null ? 0 : notes.hashCode);

  factory FollowUp.fromJson(Map<String, dynamic> json) => _$FollowUpFromJson(json);

  Map<String, dynamic> toJson() => _$FollowUpToJson(this);

  @override
  String toString() {
    return toJson().toString();
  }

}

enum FollowUpReasonEnum {
@JsonValue(r'callback_requested')
callbackRequested(r'callback_requested'),
@JsonValue(r'missed_call')
missedCall(r'missed_call'),
@JsonValue(r'scheduled')
scheduled(r'scheduled'),
@JsonValue(r'manual')
manual(r'manual'),
@JsonValue(r'unknown_default_open_api')
unknownDefaultOpenApi(r'unknown_default_open_api');

const FollowUpReasonEnum(this.value);

final String value;

@override
String toString() => value;
}


