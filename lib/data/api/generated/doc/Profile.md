# myconnect_api.model.Profile

## Load the model package
```dart
import 'package:myconnect_api/api.dart';
```

## Properties
Name | Type | Description | Notes
------------ | ------------- | ------------- | -------------
**id** | **String** |  | 
**name** | **String** |  | 
**role** | **String** |  | 
**branch** | [**ProfileBranch**](ProfileBranch.md) |  | 
**team** | [**ProfileTeam**](ProfileTeam.md) |  | [optional] 
**extension_** | **String** |  | 
**registeredPhone** | **String** | E.164; the number Plivo rings first | [optional] 
**availability** | [**Availability**](Availability.md) |  | 
**pendingCallId** | **String** | Set when an outcome is waiting | [optional] 

[[Back to Model list]](../README.md#documentation-for-models) [[Back to API list]](../README.md#documentation-for-api-endpoints) [[Back to README]](../README.md)


