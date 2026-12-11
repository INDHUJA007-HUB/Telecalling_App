import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/widgets.dart';
import '../../calls/application/call_controller.dart';
import '../../calls/presentation/start_outbound_call.dart';

/// Reusable outbound call button showing a loading/connecting spinner while
/// [CallController] initiates the request or connects the current target.
class TelephonyCallButton extends ConsumerWidget {
  /// Creates a [TelephonyCallButton].
  const TelephonyCallButton({
    super.key,
    this.leadId,
    this.followUpId,
    this.phone,
    this.displayName,
    this.label = 'Call',
    this.compact = false,
  });

  /// Lead ID to call, if calling a lead.
  final String? leadId;

  /// Follow-up ID associated with the call, if any.
  final String? followUpId;

  /// E.164 phone number for manual calls.
  final String? phone;

  /// Display name shown on active call UI.
  final String? displayName;

  /// Button label.
  final String label;

  /// Renders a compact tonal icon-or-pill variant when true.
  final bool compact;

  bool _matchesTarget(CallTarget? target) {
    if (target == null) return false;
    if (leadId != null && target.leadId == leadId) return true;
    if (followUpId != null && target.followUpId == followUpId) return true;
    if (phone != null && target.phone == phone) return true;
    return false;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final callState = ref.watch(callControllerProvider);
    final isRequestingThisTarget =
        callState.phase == CallPhase.requesting &&
        _matchesTarget(callState.target);
    final isConnectingThisTarget =
        callState.isActive && _matchesTarget(callState.target);
    final busy = isRequestingThisTarget || isConnectingThisTarget;

    void onPressed() {
      if (isRequestingThisTarget) return;
      startOutboundCallAndNavigate(
        context: context,
        ref: ref,
        leadId: leadId,
        followUpId: followUpId,
        phone: phone,
        displayName: displayName,
      );
    }

    final icon = busy
        ? const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : const Icon(Icons.call, size: 18);

    final text = isRequestingThisTarget
        ? 'Starting...'
        : (isConnectingThisTarget ? 'Connecting...' : label);

    if (compact) {
      return FilledButton.tonalIcon(
        onPressed: isRequestingThisTarget ? null : onPressed,
        icon: icon,
        label: Text(text),
      );
    }

    return FilledButton.icon(
      onPressed: isRequestingThisTarget ? null : onPressed,
      icon: icon,
      label: Text(text),
    );
  }
}

/// Reusable banner surfacing either an active call or a mandatory pending
/// disposition so the telecaller can jump straight to `/calls/active` or
/// `/calls/:id/outcome`.
class ActiveCallStatusBanner extends ConsumerWidget {
  /// Creates an [ActiveCallStatusBanner].
  const ActiveCallStatusBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final callState = ref.watch(callControllerProvider);
    final theme = Theme.of(context);

    final pendingId = callState.pendingOutcomeCallId ??
        (callState.needsOutcome ? callState.call?.id : null);

    if (pendingId != null) {
      return Material(
        color: theme.colorScheme.errorContainer,
        child: InkWell(
          key: const Key('pending_outcome_banner'),
          onTap: () => context.push('/calls/$pendingId/outcome'),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                Icon(
                  Icons.assignment_late_outlined,
                  color: theme.colorScheme.onErrorContainer,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Call outcome required before placing another call.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onErrorContainer,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'Log now',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: theme.colorScheme.onErrorContainer,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (!callState.isActive && callState.phase != CallPhase.requesting) {
      return const SizedBox.shrink();
    }

    final statusLabel = switch (callState.phase) {
      CallPhase.requesting => 'Starting call...',
      CallPhase.connecting => 'Connecting call...',
      CallPhase.answered => 'Call in progress',
      _ => 'Active call',
    };

    return Material(
      color: theme.colorScheme.primaryContainer,
      child: InkWell(
        key: const Key('active_call_banner'),
        onTap: () => context.push('/calls/active'),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              Icon(
                Icons.phone_in_talk,
                color: theme.colorScheme.onPrimaryContainer,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      callState.displayTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onPrimaryContainer,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      statusLabel,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onPrimaryContainer,
                      ),
                    ),
                  ],
                ),
              ),
              if (callState.call != null)
                StatusChip.callStatus(context, callState.call!.status),
            ],
          ),
        ),
      ),
    );
  }
}
