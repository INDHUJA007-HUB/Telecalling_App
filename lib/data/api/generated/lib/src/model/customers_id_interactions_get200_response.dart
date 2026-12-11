//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:myconnect_api/src/model/interaction.dart';
import 'package:json_annotation/json_annotation.dart';

part 'customers_id_interactions_get200_response.g.dart';


@JsonSerializable(
  checked: true,
  createToJson: true,
  disallowUnrecognizedKeys: false,
  explicitToJson: true,
)
class CustomersIdInteractionsGet200Response {
  /// Returns a new [CustomersIdInteractionsGet200Response] instance.
  CustomersIdInteractionsGet200Response({

    required  this.data,

    required  this.nextCursor,
  });

  @JsonKey(
    
    name: r'data',
    required: true,
    includeIfNull: false,
  )


  final List<Interaction> data;



  @JsonKey(
    
    name: r'next_cursor',
    required: true,
    includeIfNull: true,
  )


  final String? nextCursor;





    @override
    bool operator ==(Object other) => identical(this, other) || other is CustomersIdInteractionsGet200Response &&
      other.data == data &&
      other.nextCursor == nextCursor;

    @override
    int get hashCode =>
        data.hashCode +
        (nextCursor == null ? 0 : nextCursor.hashCode);

  factory CustomersIdInteractionsGet200Response.fromJson(Map<String, dynamic> json) => _$CustomersIdInteractionsGet200ResponseFromJson(json);

  Map<String, dynamic> toJson() => _$CustomersIdInteractionsGet200ResponseToJson(this);

  @override
  String toString() {
    return toJson().toString();
  }

}

