# myconnect_api.api.CallsApi

## Load the API package
```dart
import 'package:myconnect_api/api.dart';
```

All URIs are relative to *https://staging.example.com/api/v1*

Method | HTTP request | Description
------------- | ------------- | -------------
[**callsGet**](CallsApi.md#callsget) | **GET** /calls | Call history; use disposition&#x3D;pending to find calls awaiting an outcome
[**callsIdDispositionPut**](CallsApi.md#callsiddispositionput) | **PUT** /calls/{id}/disposition | Save the business outcome (one transaction: outcome, timeline entry, callback)
[**callsIdGet**](CallsApi.md#callsidget) | **GET** /calls/{id} | Call detail and current technical status
[**callsPost**](CallsApi.md#callspost) | **POST** /calls | Start an outbound call (lead call or manual dial)


# **callsGet**
> CallsGet200Response callsGet(disposition, limit, cursor)

Call history; use disposition=pending to find calls awaiting an outcome

### Example
```dart
import 'package:myconnect_api/api.dart';

final api = MyconnectApi().getCallsApi();
final String disposition = disposition_example; // String | 
final int limit = 56; // int | 
final String cursor = cursor_example; // String | 

try {
    final response = api.callsGet(disposition, limit, cursor);
    print(response);
} on DioException catch (e) {
    print('Exception when calling CallsApi->callsGet: $e\n');
}
```

### Parameters

Name | Type | Description  | Notes
------------- | ------------- | ------------- | -------------
 **disposition** | **String**|  | [optional] 
 **limit** | **int**|  | [optional] [default to 20]
 **cursor** | **String**|  | [optional] 

### Return type

[**CallsGet200Response**](CallsGet200Response.md)

### Authorization

[bearerAuth](../README.md#bearerAuth)

### HTTP request headers

 - **Content-Type**: Not defined
 - **Accept**: application/json

[[Back to top]](#) [[Back to API list]](../README.md#documentation-for-api-endpoints) [[Back to Model list]](../README.md#documentation-for-models) [[Back to README]](../README.md)

# **callsIdDispositionPut**
> Call callsIdDispositionPut(id, dispositionRequest)

Save the business outcome (one transaction: outcome, timeline entry, callback)

### Example
```dart
import 'package:myconnect_api/api.dart';

final api = MyconnectApi().getCallsApi();
final String id = id_example; // String | 
final DispositionRequest dispositionRequest = ; // DispositionRequest | 

try {
    final response = api.callsIdDispositionPut(id, dispositionRequest);
    print(response);
} on DioException catch (e) {
    print('Exception when calling CallsApi->callsIdDispositionPut: $e\n');
}
```

### Parameters

Name | Type | Description  | Notes
------------- | ------------- | ------------- | -------------
 **id** | **String**|  | 
 **dispositionRequest** | [**DispositionRequest**](DispositionRequest.md)|  | 

### Return type

[**Call**](Call.md)

### Authorization

[bearerAuth](../README.md#bearerAuth)

### HTTP request headers

 - **Content-Type**: application/json
 - **Accept**: application/json

[[Back to top]](#) [[Back to API list]](../README.md#documentation-for-api-endpoints) [[Back to Model list]](../README.md#documentation-for-models) [[Back to README]](../README.md)

# **callsIdGet**
> Call callsIdGet(id)

Call detail and current technical status

### Example
```dart
import 'package:myconnect_api/api.dart';

final api = MyconnectApi().getCallsApi();
final String id = id_example; // String | 

try {
    final response = api.callsIdGet(id);
    print(response);
} on DioException catch (e) {
    print('Exception when calling CallsApi->callsIdGet: $e\n');
}
```

### Parameters

Name | Type | Description  | Notes
------------- | ------------- | ------------- | -------------
 **id** | **String**|  | 

### Return type

[**Call**](Call.md)

### Authorization

[bearerAuth](../README.md#bearerAuth)

### HTTP request headers

 - **Content-Type**: Not defined
 - **Accept**: application/json

[[Back to top]](#) [[Back to API list]](../README.md#documentation-for-api-endpoints) [[Back to Model list]](../README.md#documentation-for-models) [[Back to README]](../README.md)

# **callsPost**
> Call callsPost(callCreate)

Start an outbound call (lead call or manual dial)

Atomic on the server. Same client_request_id returns the existing call with 200. Blocked with 409 DISPOSITION_REQUIRED while an outcome is pending. 

### Example
```dart
import 'package:myconnect_api/api.dart';

final api = MyconnectApi().getCallsApi();
final CallCreate callCreate = ; // CallCreate | 

try {
    final response = api.callsPost(callCreate);
    print(response);
} on DioException catch (e) {
    print('Exception when calling CallsApi->callsPost: $e\n');
}
```

### Parameters

Name | Type | Description  | Notes
------------- | ------------- | ------------- | -------------
 **callCreate** | [**CallCreate**](CallCreate.md)|  | 

### Return type

[**Call**](Call.md)

### Authorization

[bearerAuth](../README.md#bearerAuth)

### HTTP request headers

 - **Content-Type**: application/json
 - **Accept**: application/json

[[Back to top]](#) [[Back to API list]](../README.md#documentation-for-api-endpoints) [[Back to Model list]](../README.md#documentation-for-models) [[Back to README]](../README.md)

