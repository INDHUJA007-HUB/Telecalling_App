//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:json_annotation/json_annotation.dart';

part 'call_create.g.dart';


@JsonSerializable(
  checked: true,
  createToJson: true,
  disallowUnrecognizedKeys: false,
  explicitToJson: true,
)
class CallCreate {
  /// Returns a new [CallCreate] instance.
  CallCreate({

    required  this.clientRequestId,

     this.leadId,

     this.followUpId,

     this.phone,
  });

  @JsonKey(
    
    name: r'client_request_id',
    required: true,
    includeIfNull: false,
  )


  final String clientRequestId;



  @JsonKey(
    
    name: r'lead_id',
    required: false,
    includeIfNull: false,
  )


  final String? leadId;



      /// Call back a follow-up or missed-call task; the server resolves the number
  @JsonKey(
    
    name: r'follow_up_id',
    required: false,
    includeIfNull: false,
  )


  final String? followUpId;



      /// E.164 for manual dial
  @JsonKey(
    
    name: r'phone',
    required: false,
    includeIfNull: false,
  )


  final String? phone;





    @override
    bool operator ==(Object other) => identical(this, other) || other is CallCreate &&
      other.clientRequestId == clientRequestId &&
      other.leadId == leadId &&
      other.followUpId == followUpId &&
      other.phone == phone;

    @override
    int get hashCode =>
        clientRequestId.hashCode +
        leadId.hashCode +
        followUpId.hashCode +
        phone.hashCode;

  factory CallCreate.fromJson(Map<String, dynamic> json) => _$CallCreateFromJson(json);

  Map<String, dynamic> toJson() => _$CallCreateToJson(this);

  @override
  String toString() {
    return toJson().toString();
  }

}

