# myconnect_api.model.Call

## Load the model package
```dart
import 'package:myconnect_api/api.dart';
```

## Properties
Name | Type | Description | Notes
------------ | ------------- | ------------- | -------------
**id** | **String** |  | 
**direction** | [**CallDirection**](CallDirection.md) |  | 
**status** | [**CallStatus**](CallStatus.md) |  | 
**leadId** | **String** |  | [optional] 
**customerId** | **String** |  | [optional] 
**customerName** | **String** |  | [optional] 
**counterpartyPhoneMasked** | **String** |  | [optional] 
**startedAt** | [**DateTime**](DateTime.md) |  | [optional] 
**answeredAt** | [**DateTime**](DateTime.md) |  | [optional] 
**endedAt** | [**DateTime**](DateTime.md) |  | [optional] 
**durationSeconds** | **int** |  | [optional] 
**dispositionRequired** | **bool** |  | 
**disposition** | [**Disposition**](Disposition.md) |  | [optional] 
**notes** | **String** |  | [optional] 

[[Back to Model list]](../README.md#documentation-for-models) [[Back to API list]](../README.md#documentation-for-api-endpoints) [[Back to README]](../README.md)


