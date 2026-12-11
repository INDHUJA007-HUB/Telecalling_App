import 'package:flutter/foundation.dart';
import 'package:myconnect_api/myconnect_api.dart';

/// Logs any OpenAPI unknown-enum fallback in debug mode without logging
/// tokens, credentials, or full phone numbers.
void _warnUnknownEnum(String model, String field, [String? id]) {
  if (!kDebugMode) {
    return;
  }
  final idSuffix = id != null && id.isNotEmpty ? ' (id=$id)' : '';
  debugPrint(
    '[API] Unknown enum mapped to safe default on $model.$field$idSuffix',
  );
}

/// Checks parsed [Profile] enum fields and returns it safely.
Profile sanitizeProfile(Profile profile) {
  if (profile.role == ProfileRoleEnum.unknownDefaultOpenApi) {
    _warnUnknownEnum('Profile', 'role', profile.id);
  }
  if (profile.availability == Availability.unknownDefaultOpenApi) {
    _warnUnknownEnum('Profile', 'availability', profile.id);
  }
  return profile;
}

/// Checks parsed [Lead] enum fields and returns it safely.
Lead sanitizeLead(Lead lead) {
  if (lead.status == LeadStatus.unknownDefaultOpenApi) {
    _warnUnknownEnum('Lead', 'status', lead.id);
  }
  return lead;
}

/// Checks parsed [LeadDetail] enum fields and returns it safely.
LeadDetail sanitizeLeadDetail(LeadDetail detail) {
  if (detail.status == LeadStatus.unknownDefaultOpenApi) {
    _warnUnknownEnum('LeadDetail', 'status', detail.id);
  }
  return detail;
}

/// Checks parsed [Interaction] enum fields and returns it safely.
Interaction sanitizeInteraction(Interaction interaction) {
  if (interaction.type == InteractionTypeEnum.unknownDefaultOpenApi) {
    _warnUnknownEnum('Interaction', 'type', interaction.id);
  }
  if (interaction.callStatus == CallStatus.unknownDefaultOpenApi) {
    _warnUnknownEnum('Interaction', 'call_status', interaction.id);
  }
  if (interaction.disposition == Disposition.unknownDefaultOpenApi) {
    _warnUnknownEnum('Interaction', 'disposition', interaction.id);
  }
  return interaction;
}

/// Checks parsed [FollowUp] enum fields and returns it safely.
FollowUp sanitizeFollowUp(FollowUp followUp) {
  if (followUp.status == FollowUpStatus.unknownDefaultOpenApi) {
    _warnUnknownEnum('FollowUp', 'status', followUp.id);
  }
  if (followUp.reason == FollowUpReasonEnum.unknownDefaultOpenApi) {
    _warnUnknownEnum('FollowUp', 'reason', followUp.id);
  }
  return followUp;
}

/// Checks parsed [Call] enum fields and returns it safely.
Call sanitizeCall(Call call) {
  if (call.direction == CallDirection.unknownDefaultOpenApi) {
    _warnUnknownEnum('Call', 'direction', call.id);
  }
  if (call.status == CallStatus.unknownDefaultOpenApi) {
    _warnUnknownEnum('Call', 'status', call.id);
  }
  if (call.disposition == Disposition.unknownDefaultOpenApi) {
    _warnUnknownEnum('Call', 'disposition', call.id);
  }
  return call;
}

/// Checks all nested models inside [Today] and returns it safely.
Today sanitizeToday(Today today) {
  if (today.pendingOutcome != null) {
    sanitizeCall(today.pendingOutcome!);
  }
  for (final lead in today.assignedLeads) {
    sanitizeLead(lead);
  }
  for (final followUp in today.callbacksDueToday) {
    sanitizeFollowUp(followUp);
  }
  for (final followUp in today.overdueFollowUps) {
    sanitizeFollowUp(followUp);
  }
  return today;
}

/// Checks all recent calls inside [Activity] and returns it safely.
Activity sanitizeActivity(Activity activity) {
  for (final call in activity.recentCalls) {
    sanitizeCall(call);
  }
  return activity;
}
