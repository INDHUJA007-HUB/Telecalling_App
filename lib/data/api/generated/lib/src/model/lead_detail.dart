//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:myconnect_api/src/model/lead_status.dart';
import 'package:myconnect_api/src/model/customer.dart';
import 'package:json_annotation/json_annotation.dart';

part 'lead_detail.g.dart';


@JsonSerializable(
  checked: true,
  createToJson: true,
  disallowUnrecognizedKeys: false,
  explicitToJson: true,
)
class LeadDetail {
  /// Returns a new [LeadDetail] instance.
  LeadDetail({

    required  this.id,

     this.customerId,

    required  this.customerName,

    required  this.phoneMasked,

    required  this.status,

     this.nextAction,

     this.nextActionAt,

     this.lastContactedAt,

     this.source_,

     this.notes,

     this.customer,
  });

  @JsonKey(
    
    name: r'id',
    required: true,
    includeIfNull: false,
  )


  final String id;



  @JsonKey(
    
    name: r'customer_id',
    required: false,
    includeIfNull: false,
  )


  final String? customerId;



  @JsonKey(
    
    name: r'customer_name',
    required: true,
    includeIfNull: false,
  )


  final String customerName;



  @JsonKey(
    
    name: r'phone_masked',
    required: true,
    includeIfNull: false,
  )


  final String phoneMasked;



  @JsonKey(
    
    name: r'status',
    required: true,
    includeIfNull: false,
  unknownEnumValue: LeadStatus.unknownDefaultOpenApi,
  )


  final LeadStatus status;



  @JsonKey(
    
    name: r'next_action',
    required: false,
    includeIfNull: false,
  )


  final String? nextAction;



  @JsonKey(
    
    name: r'next_action_at',
    required: false,
    includeIfNull: false,
  )


  final DateTime? nextActionAt;



  @JsonKey(
    
    name: r'last_contacted_at',
    required: false,
    includeIfNull: false,
  )


  final DateTime? lastContactedAt;



  @JsonKey(
    
    name: r'source',
    required: false,
    includeIfNull: false,
  )


  final String? source_;



  @JsonKey(
    
    name: r'notes',
    required: false,
    includeIfNull: false,
  )


  final String? notes;



  @JsonKey(
    
    name: r'customer',
    required: false,
    includeIfNull: false,
  )


  final Customer? customer;





    @override
    bool operator ==(Object other) => identical(this, other) || other is LeadDetail &&
      other.id == id &&
      other.customerId == customerId &&
      other.customerName == customerName &&
      other.phoneMasked == phoneMasked &&
      other.status == status &&
      other.nextAction == nextAction &&
      other.nextActionAt == nextActionAt &&
      other.lastContactedAt == lastContactedAt &&
      other.source_ == source_ &&
      other.notes == notes &&
      other.customer == customer;

    @override
    int get hashCode =>
        id.hashCode +
        customerId.hashCode +
        customerName.hashCode +
        phoneMasked.hashCode +
        status.hashCode +
        (nextAction == null ? 0 : nextAction.hashCode) +
        (nextActionAt == null ? 0 : nextActionAt.hashCode) +
        (lastContactedAt == null ? 0 : lastContactedAt.hashCode) +
        (source_ == null ? 0 : source_.hashCode) +
        (notes == null ? 0 : notes.hashCode) +
        customer.hashCode;

  factory LeadDetail.fromJson(Map<String, dynamic> json) => _$LeadDetailFromJson(json);

  Map<String, dynamic> toJson() => _$LeadDetailToJson(this);

  @override
  String toString() {
    return toJson().toString();
  }

}

