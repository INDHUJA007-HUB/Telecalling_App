// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'me_availability_patch_request.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

MeAvailabilityPatchRequest _$MeAvailabilityPatchRequestFromJson(
  Map<String, dynamic> json,
) => $checkedCreate('MeAvailabilityPatchRequest', json, ($checkedConvert) {
  $checkKeys(json, requiredKeys: const ['availability']);
  final val = MeAvailabilityPatchRequest(
    availability: $checkedConvert(
      'availability',
      (v) => $enumDecode(
        _$MeAvailabilityPatchRequestAvailabilityEnumEnumMap,
        v,
        unknownValue:
            MeAvailabilityPatchRequestAvailabilityEnum.unknownDefaultOpenApi,
      ),
    ),
  );
  return val;
});

Map<String, dynamic> _$MeAvailabilityPatchRequestToJson(
  MeAvailabilityPatchRequest instance,
) => <String, dynamic>{
  'availability':
      _$MeAvailabilityPatchRequestAvailabilityEnumEnumMap[instance
          .availability]!,
};

const _$MeAvailabilityPatchRequestAvailabilityEnumEnumMap = {
  MeAvailabilityPatchRequestAvailabilityEnum.available: 'available',
  MeAvailabilityPatchRequestAvailabilityEnum.unavailable: 'unavailable',
  MeAvailabilityPatchRequestAvailabilityEnum.unknownDefaultOpenApi:
      'unknown_default_open_api',
};
