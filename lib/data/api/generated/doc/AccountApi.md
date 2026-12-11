# myconnect_api.api.AccountApi

## Load the API package
```dart
import 'package:myconnect_api/api.dart';
```

All URIs are relative to *https://staging.example.com/api/v1*

Method | HTTP request | Description
------------- | ------------- | -------------
[**authActivatePost**](AccountApi.md#authactivatepost) | **POST** /auth/activate | Activate an account with a one-time code and set a password
[**authLoginPost**](AccountApi.md#authloginpost) | **POST** /auth/login | Sign in
[**authLogoutPost**](AccountApi.md#authlogoutpost) | **POST** /auth/logout | Revoke the current token
[**meAvailabilityPatch**](AccountApi.md#meavailabilitypatch) | **PATCH** /me/availability | Set Available or Unavailable (on_a_call is backend-only)
[**meGet**](AccountApi.md#meget) | **GET** /me | Current employee profile


# **authActivatePost**
> AuthActivatePost200Response authActivatePost(authActivatePostRequest)

Activate an account with a one-time code and set a password

### Example
```dart
import 'package:myconnect_api/api.dart';

final api = MyconnectApi().getAccountApi();
final AuthActivatePostRequest authActivatePostRequest = ; // AuthActivatePostRequest | 

try {
    final response = api.authActivatePost(authActivatePostRequest);
    print(response);
} on DioException catch (e) {
    print('Exception when calling AccountApi->authActivatePost: $e\n');
}
```

### Parameters

Name | Type | Description  | Notes
------------- | ------------- | ------------- | -------------
 **authActivatePostRequest** | [**AuthActivatePostRequest**](AuthActivatePostRequest.md)|  | 

### Return type

[**AuthActivatePost200Response**](AuthActivatePost200Response.md)

### Authorization

No authorization required

### HTTP request headers

 - **Content-Type**: application/json
 - **Accept**: application/json

[[Back to top]](#) [[Back to API list]](../README.md#documentation-for-api-endpoints) [[Back to Model list]](../README.md#documentation-for-models) [[Back to README]](../README.md)

# **authLoginPost**
> AuthActivatePost200Response authLoginPost(authLoginPostRequest)

Sign in

### Example
```dart
import 'package:myconnect_api/api.dart';

final api = MyconnectApi().getAccountApi();
final AuthLoginPostRequest authLoginPostRequest = ; // AuthLoginPostRequest | 

try {
    final response = api.authLoginPost(authLoginPostRequest);
    print(response);
} on DioException catch (e) {
    print('Exception when calling AccountApi->authLoginPost: $e\n');
}
```

### Parameters

Name | Type | Description  | Notes
------------- | ------------- | ------------- | -------------
 **authLoginPostRequest** | [**AuthLoginPostRequest**](AuthLoginPostRequest.md)|  | 

### Return type

[**AuthActivatePost200Response**](AuthActivatePost200Response.md)

### Authorization

No authorization required

### HTTP request headers

 - **Content-Type**: application/json
 - **Accept**: application/json

[[Back to top]](#) [[Back to API list]](../README.md#documentation-for-api-endpoints) [[Back to Model list]](../README.md#documentation-for-models) [[Back to README]](../README.md)

# **authLogoutPost**
> authLogoutPost()

Revoke the current token

### Example
```dart
import 'package:myconnect_api/api.dart';

final api = MyconnectApi().getAccountApi();

try {
    api.authLogoutPost();
} on DioException catch (e) {
    print('Exception when calling AccountApi->authLogoutPost: $e\n');
}
```

### Parameters
This endpoint does not need any parameter.

### Return type

void (empty response body)

### Authorization

[bearerAuth](../README.md#bearerAuth)

### HTTP request headers

 - **Content-Type**: Not defined
 - **Accept**: application/json

[[Back to top]](#) [[Back to API list]](../README.md#documentation-for-api-endpoints) [[Back to Model list]](../README.md#documentation-for-models) [[Back to README]](../README.md)

# **meAvailabilityPatch**
> Profile meAvailabilityPatch(meAvailabilityPatchRequest)

Set Available or Unavailable (on_a_call is backend-only)

### Example
```dart
import 'package:myconnect_api/api.dart';

final api = MyconnectApi().getAccountApi();
final MeAvailabilityPatchRequest meAvailabilityPatchRequest = ; // MeAvailabilityPatchRequest | 

try {
    final response = api.meAvailabilityPatch(meAvailabilityPatchRequest);
    print(response);
} on DioException catch (e) {
    print('Exception when calling AccountApi->meAvailabilityPatch: $e\n');
}
```

### Parameters

Name | Type | Description  | Notes
------------- | ------------- | ------------- | -------------
 **meAvailabilityPatchRequest** | [**MeAvailabilityPatchRequest**](MeAvailabilityPatchRequest.md)|  | 

### Return type

[**Profile**](Profile.md)

### Authorization

[bearerAuth](../README.md#bearerAuth)

### HTTP request headers

 - **Content-Type**: application/json
 - **Accept**: application/json

[[Back to top]](#) [[Back to API list]](../README.md#documentation-for-api-endpoints) [[Back to Model list]](../README.md#documentation-for-models) [[Back to README]](../README.md)

# **meGet**
> Profile meGet()

Current employee profile

### Example
```dart
import 'package:myconnect_api/api.dart';

final api = MyconnectApi().getAccountApi();

try {
    final response = api.meGet();
    print(response);
} on DioException catch (e) {
    print('Exception when calling AccountApi->meGet: $e\n');
}
```

### Parameters
This endpoint does not need any parameter.

### Return type

[**Profile**](Profile.md)

### Authorization

[bearerAuth](../README.md#bearerAuth)

### HTTP request headers

 - **Content-Type**: Not defined
 - **Accept**: application/json

[[Back to top]](#) [[Back to API list]](../README.md#documentation-for-api-endpoints) [[Back to Model list]](../README.md#documentation-for-models) [[Back to README]](../README.md)

