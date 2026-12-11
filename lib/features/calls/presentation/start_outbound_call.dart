import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors.dart';
import '../application/call_controller.dart';

/// Shared outbound call launcher used by Lead Detail, Follow-ups, and Manual Dial.
Future<void> startOutboundCallAndNavigate({
  required BuildContext context,
  required WidgetRef ref,
  String? leadId,
  String? followUpId,
  String? phone,
  String? displayName,
}) async {
  final nextState = await ref.read(callControllerProvider.notifier).startCall(
        leadId: leadId,
        followUpId: followUpId,
        phone: phone,
        displayName: displayName,
      );

  if (!context.mounted) {
    return;
  }

  final pendingId = nextState.pendingOutcomeCallId;
  if (pendingId != null && pendingId.isNotEmpty) {
    context.push('/calls/$pendingId/outcome');
    return;
  }

  if (nextState.error?.code == AppErrorCode.employeeBusy) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(nextState.error!.message)),
    );
    return;
  }

  if (nextState.needsOutcome && nextState.call != null) {
    context.push('/calls/${nextState.call!.id}/outcome');
    return;
  }

  context.push('/calls/active');
}
