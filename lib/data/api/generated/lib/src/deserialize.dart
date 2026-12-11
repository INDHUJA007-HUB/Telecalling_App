import 'package:myconnect_api/src/model/activity.dart';
import 'package:myconnect_api/src/model/activity_counts.dart';
import 'package:myconnect_api/src/model/auth_activate_post200_response.dart';
import 'package:myconnect_api/src/model/auth_activate_post_request.dart';
import 'package:myconnect_api/src/model/auth_login_post_request.dart';
import 'package:myconnect_api/src/model/call.dart';
import 'package:myconnect_api/src/model/call_create.dart';
import 'package:myconnect_api/src/model/calls_get200_response.dart';
import 'package:myconnect_api/src/model/customer.dart';
import 'package:myconnect_api/src/model/customers_id_interactions_get200_response.dart';
import 'package:myconnect_api/src/model/disposition_request.dart';
import 'package:myconnect_api/src/model/error.dart';
import 'package:myconnect_api/src/model/error_error.dart';
import 'package:myconnect_api/src/model/follow_up.dart';
import 'package:myconnect_api/src/model/follow_up_patch.dart';
import 'package:myconnect_api/src/model/follow_ups_get200_response.dart';
import 'package:myconnect_api/src/model/interaction.dart';
import 'package:myconnect_api/src/model/lead.dart';
import 'package:myconnect_api/src/model/lead_detail.dart';
import 'package:myconnect_api/src/model/leads_get200_response.dart';
import 'package:myconnect_api/src/model/me_availability_patch_request.dart';
import 'package:myconnect_api/src/model/me_devices_post_request.dart';
import 'package:myconnect_api/src/model/profile.dart';
import 'package:myconnect_api/src/model/profile_branch.dart';
import 'package:myconnect_api/src/model/profile_team.dart';
import 'package:myconnect_api/src/model/today.dart';

final _regList = RegExp(r'^List<(.*)>$');
final _regSet = RegExp(r'^Set<(.*)>$');
final _regMap = RegExp(r'^Map<String,(.*)>$');

  ReturnType deserialize<ReturnType, BaseType>(dynamic value, String targetType, {bool growable= true}) {
      switch (targetType) {
        case 'String':
          return '$value' as ReturnType;
        case 'int':
          return (value is int ? value : int.parse('$value')) as ReturnType;
        case 'bool':
          if (value is bool) {
            return value as ReturnType;
          }
          final valueString = '$value'.toLowerCase();
          return (valueString == 'true' || valueString == '1') as ReturnType;
        case 'double':
          return (value is double ? value : double.parse('$value')) as ReturnType;
        case 'Activity':
          return Activity.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'ActivityCounts':
          return ActivityCounts.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'AuthActivatePost200Response':
          return AuthActivatePost200Response.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'AuthActivatePostRequest':
          return AuthActivatePostRequest.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'AuthLoginPostRequest':
          return AuthLoginPostRequest.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'Availability':
          
          
        case 'Call':
          return Call.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'CallCreate':
          return CallCreate.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'CallDirection':
          
          
        case 'CallStatus':
          
          
        case 'CallsGet200Response':
          return CallsGet200Response.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'Customer':
          return Customer.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'CustomersIdInteractionsGet200Response':
          return CustomersIdInteractionsGet200Response.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'Disposition':
          
          
        case 'DispositionRequest':
          return DispositionRequest.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'Error':
          return Error.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'ErrorError':
          return ErrorError.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'FollowUp':
          return FollowUp.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'FollowUpPatch':
          return FollowUpPatch.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'FollowUpStatus':
          
          
        case 'FollowUpsGet200Response':
          return FollowUpsGet200Response.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'Interaction':
          return Interaction.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'Lead':
          return Lead.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'LeadDetail':
          return LeadDetail.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'LeadStatus':
          
          
        case 'LeadsGet200Response':
          return LeadsGet200Response.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'MeAvailabilityPatchRequest':
          return MeAvailabilityPatchRequest.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'MeDevicesPostRequest':
          return MeDevicesPostRequest.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'Profile':
          return Profile.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'ProfileBranch':
          return ProfileBranch.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'ProfileTeam':
          return ProfileTeam.fromJson(value as Map<String, dynamic>) as ReturnType;
        case 'Today':
          return Today.fromJson(value as Map<String, dynamic>) as ReturnType;
        default:
          RegExpMatch? match;

          if (value is List && (match = _regList.firstMatch(targetType)) != null) {
            targetType = match![1]!; // ignore: parameter_assignments
            return value
              .map<BaseType>((dynamic v) => deserialize<BaseType, BaseType>(v, targetType, growable: growable))
              .toList(growable: growable) as ReturnType;
          }
          if (value is Set && (match = _regSet.firstMatch(targetType)) != null) {
            targetType = match![1]!; // ignore: parameter_assignments
            return value
              .map<BaseType>((dynamic v) => deserialize<BaseType, BaseType>(v, targetType, growable: growable))
              .toSet() as ReturnType;
          }
          if (value is Map && (match = _regMap.firstMatch(targetType)) != null) {
            targetType = match![1]!.trim(); // ignore: parameter_assignments
            return Map<String, BaseType>.fromIterables(
              value.keys as Iterable<String>,
              value.values.map((dynamic v) => deserialize<BaseType, BaseType>(v, targetType, growable: growable)),
            ) as ReturnType;
          }
          break;
    }
    throw Exception('Cannot deserialize');
  }