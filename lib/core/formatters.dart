import 'package:intl/intl.dart';
import 'package:myconnect_api/myconnect_api.dart';

/// Converts a UTC timestamp to IST (UTC+05:30) for display.
DateTime toIst(DateTime timestamp) {
  return timestamp.toUtc().add(const Duration(hours: 5, minutes: 30));
}

/// Formats a UTC timestamp as an IST date and time string (e.g. `10 Dec, 3:45 PM IST`).
String formatIstDateTime(DateTime timestamp) {
  final ist = toIst(timestamp);
  return '${DateFormat('d MMM, h:mm a').format(ist)} IST';
}

/// Formats a UTC timestamp as an IST time string (e.g. `3:45 PM IST`).
String formatIstTime(DateTime timestamp) {
  final ist = toIst(timestamp);
  return '${DateFormat('h:mm a').format(ist)} IST';
}

/// Human-readable label for a [LeadStatus].
String formatLeadStatus(LeadStatus status) => switch (status) {
      LeadStatus.new_ => 'New',
      LeadStatus.contacted => 'Contacted',
      LeadStatus.interested => 'Interested',
      LeadStatus.callbackPending => 'Callback pending',
      LeadStatus.converted => 'Converted',
      LeadStatus.notInterested => 'Not interested',
      LeadStatus.wrongNumber => 'Wrong number',
      LeadStatus.unknownDefaultOpenApi => 'Unknown',
    };

/// Human-readable label for a [FollowUpReasonEnum].
String formatFollowUpReason(FollowUpReasonEnum? reason) => switch (reason) {
      FollowUpReasonEnum.callbackRequested => 'Callback requested',
      FollowUpReasonEnum.missedCall => 'Missed call',
      FollowUpReasonEnum.scheduled => 'Scheduled',
      FollowUpReasonEnum.manual => 'Manual',
      FollowUpReasonEnum.unknownDefaultOpenApi || null => 'Follow-up',
    };

/// Human-readable label for a [FollowUpStatus].
String formatFollowUpStatus(FollowUpStatus status) => switch (status) {
      FollowUpStatus.scheduled => 'Scheduled',
      FollowUpStatus.overdue => 'Overdue',
      FollowUpStatus.completed => 'Completed',
      FollowUpStatus.rescheduled => 'Rescheduled',
      FollowUpStatus.unknownDefaultOpenApi => 'Unknown',
    };

/// Human-readable label for a technical [CallStatus].
String formatCallStatus(CallStatus status) => switch (status) {
      CallStatus.reserved => 'Connecting',
      CallStatus.connecting => 'Connecting',
      CallStatus.answered => 'Answered',
      CallStatus.busy => 'Busy',
      CallStatus.unanswered => 'Unanswered',
      CallStatus.failed => 'Failed',
      CallStatus.ended => 'Ended',
      CallStatus.unknownDefaultOpenApi => 'Unknown',
    };

/// Human-readable label for a [Disposition].
String formatDisposition(Disposition? disposition) => switch (disposition) {
      Disposition.interested => 'Interested',
      Disposition.notInterested => 'Not interested',
      Disposition.converted => 'Converted',
      Disposition.wrongNumber => 'Wrong number',
      Disposition.callbackRequested => 'Callback requested',
      Disposition.unknownDefaultOpenApi || null => 'No outcome',
    };

/// Human-readable label for an [InteractionTypeEnum].
String formatInteractionType(InteractionTypeEnum type) => switch (type) {
      InteractionTypeEnum.call => 'Call',
      InteractionTypeEnum.note => 'Note',
      InteractionTypeEnum.followUp => 'Follow-up',
      InteractionTypeEnum.statusChange => 'Status change',
      InteractionTypeEnum.unknownDefaultOpenApi => 'Activity',
    };

/// Normalizes a 10-digit Indian mobile number (or `91...`) to E.164 `+91...`.
String normalizeIndiaE164(String raw) {
  final compact = raw.trim().replaceAll(RegExp(r'[\s\-()]'), '');
  if (RegExp(r'^\d{10}$').hasMatch(compact)) {
    return '+91$compact';
  }
  if (RegExp(r'^91\d{10}$').hasMatch(compact)) {
    return '+$compact';
  }
  return compact;
}

/// Validates E.164 phone format (`+` followed by 8–15 digits).
bool isValidE164(String value) =>
    RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(value);

/// Form validator for E.164 phone numbers (accepting 10-digit Indian helper).
String? validatePhoneE164(String? raw) {
  if (raw == null || raw.trim().isEmpty) {
    return 'Enter a phone number';
  }
  final normalized = normalizeIndiaE164(raw);
  if (!isValidE164(normalized)) {
    return 'Enter a valid E.164 number (e.g. +919876543210)';
  }
  return null;
}

/// Formats elapsed call duration as `MM:SS`.
String formatElapsedDuration(Duration duration) {
  final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
  final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
  final hours = duration.inHours;
  if (hours > 0) {
    return '$hours:$minutes:$seconds';
  }
  return '$minutes:$seconds';
}
