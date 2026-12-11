# myconnect_api.api.TasksApi

## Load the API package
```dart
import 'package:myconnect_api/api.dart';
```

All URIs are relative to *https://staging.example.com/api/v1*

Method | HTTP request | Description
------------- | ------------- | -------------
[**followUpsGet**](TasksApi.md#followupsget) | **GET** /follow-ups | Follow-ups and callback tasks (sorted by due_at asc)
[**followUpsIdPatch**](TasksApi.md#followupsidpatch) | **PATCH** /follow-ups/{id} | Complete or reschedule a follow-up
[**meActivityGet**](TasksApi.md#meactivityget) | **GET** /me/activity | Personal activity counts and recent calls (same definitions as web reports)


# **followUpsGet**
> FollowUpsGet200Response followUpsGet(status, limit, cursor)

Follow-ups and callback tasks (sorted by due_at asc)

### Example
```dart
import 'package:myconnect_api/api.dart';

final api = MyconnectApi().getTasksApi();
final FollowUpStatus status = ; // FollowUpStatus | 
final int limit = 56; // int | 
final String cursor = cursor_example; // String | 

try {
    final response = api.followUpsGet(status, limit, cursor);
    print(response);
} on DioException catch (e) {
    print('Exception when calling TasksApi->followUpsGet: $e\n');
}
```

### Parameters

Name | Type | Description  | Notes
------------- | ------------- | ------------- | -------------
 **status** | [**FollowUpStatus**](.md)|  | [optional] 
 **limit** | **int**|  | [optional] [default to 20]
 **cursor** | **String**|  | [optional] 

### Return type

[**FollowUpsGet200Response**](FollowUpsGet200Response.md)

### Authorization

[bearerAuth](../README.md#bearerAuth)

### HTTP request headers

 - **Content-Type**: Not defined
 - **Accept**: application/json

[[Back to top]](#) [[Back to API list]](../README.md#documentation-for-api-endpoints) [[Back to Model list]](../README.md#documentation-for-models) [[Back to README]](../README.md)

# **followUpsIdPatch**
> FollowUp followUpsIdPatch(id, followUpPatch)

Complete or reschedule a follow-up

### Example
```dart
import 'package:myconnect_api/api.dart';

final api = MyconnectApi().getTasksApi();
final String id = id_example; // String | 
final FollowUpPatch followUpPatch = ; // FollowUpPatch | 

try {
    final response = api.followUpsIdPatch(id, followUpPatch);
    print(response);
} on DioException catch (e) {
    print('Exception when calling TasksApi->followUpsIdPatch: $e\n');
}
```

### Parameters

Name | Type | Description  | Notes
------------- | ------------- | ------------- | -------------
 **id** | **String**|  | 
 **followUpPatch** | [**FollowUpPatch**](FollowUpPatch.md)|  | 

### Return type

[**FollowUp**](FollowUp.md)

### Authorization

[bearerAuth](../README.md#bearerAuth)

### HTTP request headers

 - **Content-Type**: application/json
 - **Accept**: application/json

[[Back to top]](#) [[Back to API list]](../README.md#documentation-for-api-endpoints) [[Back to Model list]](../README.md#documentation-for-models) [[Back to README]](../README.md)

# **meActivityGet**
> Activity meActivityGet(range)

Personal activity counts and recent calls (same definitions as web reports)

### Example
```dart
import 'package:myconnect_api/api.dart';

final api = MyconnectApi().getTasksApi();
final String range = range_example; // String | 

try {
    final response = api.meActivityGet(range);
    print(response);
} on DioException catch (e) {
    print('Exception when calling TasksApi->meActivityGet: $e\n');
}
```

### Parameters

Name | Type | Description  | Notes
------------- | ------------- | ------------- | -------------
 **range** | **String**|  | [optional] [default to 'week']

### Return type

[**Activity**](Activity.md)

### Authorization

[bearerAuth](../README.md#bearerAuth)

### HTTP request headers

 - **Content-Type**: Not defined
 - **Accept**: application/json

[[Back to top]](#) [[Back to API list]](../README.md#documentation-for-api-endpoints) [[Back to Model list]](../README.md#documentation-for-models) [[Back to README]](../README.md)

