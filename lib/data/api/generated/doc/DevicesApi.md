# myconnect_api.api.DevicesApi

## Load the API package
```dart
import 'package:myconnect_api/api.dart';
```

All URIs are relative to *https://staging.example.com/api/v1*

Method | HTTP request | Description
------------- | ------------- | -------------
[**meDevicesDelete**](DevicesApi.md#medevicesdelete) | **DELETE** /me/devices | Remove this device&#39;s FCM token (call on logout)
[**meDevicesPost**](DevicesApi.md#medevicespost) | **POST** /me/devices | Register or refresh this device&#39;s FCM token


# **meDevicesDelete**
> meDevicesDelete(fcmToken)

Remove this device's FCM token (call on logout)

### Example
```dart
import 'package:myconnect_api/api.dart';

final api = MyconnectApi().getDevicesApi();
final String fcmToken = fcmToken_example; // String | 

try {
    api.meDevicesDelete(fcmToken);
} on DioException catch (e) {
    print('Exception when calling DevicesApi->meDevicesDelete: $e\n');
}
```

### Parameters

Name | Type | Description  | Notes
------------- | ------------- | ------------- | -------------
 **fcmToken** | **String**|  | 

### Return type

void (empty response body)

### Authorization

[bearerAuth](../README.md#bearerAuth)

### HTTP request headers

 - **Content-Type**: Not defined
 - **Accept**: Not defined

[[Back to top]](#) [[Back to API list]](../README.md#documentation-for-api-endpoints) [[Back to Model list]](../README.md#documentation-for-models) [[Back to README]](../README.md)

# **meDevicesPost**
> meDevicesPost(meDevicesPostRequest)

Register or refresh this device's FCM token

### Example
```dart
import 'package:myconnect_api/api.dart';

final api = MyconnectApi().getDevicesApi();
final MeDevicesPostRequest meDevicesPostRequest = ; // MeDevicesPostRequest | 

try {
    api.meDevicesPost(meDevicesPostRequest);
} on DioException catch (e) {
    print('Exception when calling DevicesApi->meDevicesPost: $e\n');
}
```

### Parameters

Name | Type | Description  | Notes
------------- | ------------- | ------------- | -------------
 **meDevicesPostRequest** | [**MeDevicesPostRequest**](MeDevicesPostRequest.md)|  | 

### Return type

void (empty response body)

### Authorization

[bearerAuth](../README.md#bearerAuth)

### HTTP request headers

 - **Content-Type**: application/json
 - **Accept**: Not defined

[[Back to top]](#) [[Back to API list]](../README.md#documentation-for-api-endpoints) [[Back to Model list]](../README.md#documentation-for-models) [[Back to README]](../README.md)

