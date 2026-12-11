# myconnect_api.api.CRMApi

## Load the API package
```dart
import 'package:myconnect_api/api.dart';
```

All URIs are relative to *https://staging.example.com/api/v1*

Method | HTTP request | Description
------------- | ------------- | -------------
[**customersIdGet**](CRMApi.md#customersidget) | **GET** /customers/{id} | Customer profile (only if the employee has access)
[**customersIdInteractionsGet**](CRMApi.md#customersidinteractionsget) | **GET** /customers/{id}/interactions | Customer timeline (calls, notes, follow-ups), newest first
[**leadsGet**](CRMApi.md#leadsget) | **GET** /leads | Assigned leads (sorted by next_action_at asc, then id)
[**leadsIdGet**](CRMApi.md#leadsidget) | **GET** /leads/{id} | Lead detail
[**meTodayGet**](CRMApi.md#metodayget) | **GET** /me/today | Dashboard aggregate


# **customersIdGet**
> Customer customersIdGet(id)

Customer profile (only if the employee has access)

### Example
```dart
import 'package:myconnect_api/api.dart';

final api = MyconnectApi().getCRMApi();
final String id = id_example; // String | 

try {
    final response = api.customersIdGet(id);
    print(response);
} on DioException catch (e) {
    print('Exception when calling CRMApi->customersIdGet: $e\n');
}
```

### Parameters

Name | Type | Description  | Notes
------------- | ------------- | ------------- | -------------
 **id** | **String**|  | 

### Return type

[**Customer**](Customer.md)

### Authorization

[bearerAuth](../README.md#bearerAuth)

### HTTP request headers

 - **Content-Type**: Not defined
 - **Accept**: application/json

[[Back to top]](#) [[Back to API list]](../README.md#documentation-for-api-endpoints) [[Back to Model list]](../README.md#documentation-for-models) [[Back to README]](../README.md)

# **customersIdInteractionsGet**
> CustomersIdInteractionsGet200Response customersIdInteractionsGet(id, limit, cursor)

Customer timeline (calls, notes, follow-ups), newest first

### Example
```dart
import 'package:myconnect_api/api.dart';

final api = MyconnectApi().getCRMApi();
final String id = id_example; // String | 
final int limit = 56; // int | 
final String cursor = cursor_example; // String | 

try {
    final response = api.customersIdInteractionsGet(id, limit, cursor);
    print(response);
} on DioException catch (e) {
    print('Exception when calling CRMApi->customersIdInteractionsGet: $e\n');
}
```

### Parameters

Name | Type | Description  | Notes
------------- | ------------- | ------------- | -------------
 **id** | **String**|  | 
 **limit** | **int**|  | [optional] [default to 20]
 **cursor** | **String**|  | [optional] 

### Return type

[**CustomersIdInteractionsGet200Response**](CustomersIdInteractionsGet200Response.md)

### Authorization

[bearerAuth](../README.md#bearerAuth)

### HTTP request headers

 - **Content-Type**: Not defined
 - **Accept**: application/json

[[Back to top]](#) [[Back to API list]](../README.md#documentation-for-api-endpoints) [[Back to Model list]](../README.md#documentation-for-models) [[Back to README]](../README.md)

# **leadsGet**
> LeadsGet200Response leadsGet(q, status, limit, cursor)

Assigned leads (sorted by next_action_at asc, then id)

### Example
```dart
import 'package:myconnect_api/api.dart';

final api = MyconnectApi().getCRMApi();
final String q = q_example; // String | Search name or phone
final LeadStatus status = ; // LeadStatus | 
final int limit = 56; // int | 
final String cursor = cursor_example; // String | 

try {
    final response = api.leadsGet(q, status, limit, cursor);
    print(response);
} on DioException catch (e) {
    print('Exception when calling CRMApi->leadsGet: $e\n');
}
```

### Parameters

Name | Type | Description  | Notes
------------- | ------------- | ------------- | -------------
 **q** | **String**| Search name or phone | [optional] 
 **status** | [**LeadStatus**](.md)|  | [optional] 
 **limit** | **int**|  | [optional] [default to 20]
 **cursor** | **String**|  | [optional] 

### Return type

[**LeadsGet200Response**](LeadsGet200Response.md)

### Authorization

[bearerAuth](../README.md#bearerAuth)

### HTTP request headers

 - **Content-Type**: Not defined
 - **Accept**: application/json

[[Back to top]](#) [[Back to API list]](../README.md#documentation-for-api-endpoints) [[Back to Model list]](../README.md#documentation-for-models) [[Back to README]](../README.md)

# **leadsIdGet**
> LeadDetail leadsIdGet(id)

Lead detail

### Example
```dart
import 'package:myconnect_api/api.dart';

final api = MyconnectApi().getCRMApi();
final String id = id_example; // String | 

try {
    final response = api.leadsIdGet(id);
    print(response);
} on DioException catch (e) {
    print('Exception when calling CRMApi->leadsIdGet: $e\n');
}
```

### Parameters

Name | Type | Description  | Notes
------------- | ------------- | ------------- | -------------
 **id** | **String**|  | 

### Return type

[**LeadDetail**](LeadDetail.md)

### Authorization

[bearerAuth](../README.md#bearerAuth)

### HTTP request headers

 - **Content-Type**: Not defined
 - **Accept**: application/json

[[Back to top]](#) [[Back to API list]](../README.md#documentation-for-api-endpoints) [[Back to Model list]](../README.md#documentation-for-models) [[Back to README]](../README.md)

# **meTodayGet**
> Today meTodayGet()

Dashboard aggregate

### Example
```dart
import 'package:myconnect_api/api.dart';

final api = MyconnectApi().getCRMApi();

try {
    final response = api.meTodayGet();
    print(response);
} on DioException catch (e) {
    print('Exception when calling CRMApi->meTodayGet: $e\n');
}
```

### Parameters
This endpoint does not need any parameter.

### Return type

[**Today**](Today.md)

### Authorization

[bearerAuth](../README.md#bearerAuth)

### HTTP request headers

 - **Content-Type**: Not defined
 - **Accept**: application/json

[[Back to top]](#) [[Back to API list]](../README.md#documentation-for-api-endpoints) [[Back to Model list]](../README.md#documentation-for-models) [[Back to README]](../README.md)

