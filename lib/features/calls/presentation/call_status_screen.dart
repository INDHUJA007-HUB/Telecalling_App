import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/formatters.dart';
import '../application/call_controller.dart';

/// Displays live outbound call status, customer name, elapsed timer, and
/// recovery/retry controls.
class CallStatusScreen extends ConsumerStatefulWidget {
  /// Creates a [CallStatusScreen].
  const CallStatusScreen({super.key});

  @override
  ConsumerState<CallStatusScreen> createState() => _CallStatusScreenState();
}

class _CallStatusScreenState extends ConsumerState<CallStatusScreen>
    with WidgetsBindingObserver {
  Timer? _elapsedTicker;
  DateTime _localStart = DateTime.now().toUtc();
  Duration _elapsed = Duration.zero;
  bool _navigatedToOutcome = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _syncElapsedTicker(ref.read(callControllerProvider));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _elapsedTicker?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final notifier = ref.read(callControllerProvider.notifier);
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      notifier.pausePolling();
    } else if (state == AppLifecycleState.resumed) {
      notifier.resumePolling();
    }
  }

  void _syncElapsedTicker(CallState callState) {
    if (callState.isActive) {
      final anchor = callState.call?.answeredAt ??
          callState.call?.startedAt ??
          _localStart;
      _localStart = anchor;
      _updateElapsed();
      _elapsedTicker ??= Timer.periodic(
        const Duration(seconds: 1),
        (_) => _updateElapsed(),
      );
    } else {
      _elapsedTicker?.cancel();
      _elapsedTicker = null;
      final durationSec = callState.call?.durationSeconds;
      if (durationSec != null && mounted) {
        setState(() => _elapsed = Duration(seconds: durationSec));
      }
    }
  }

  void _updateElapsed() {
    if (!mounted) {
      return;
    }
    final diff = DateTime.now().toUtc().difference(_localStart);
    setState(() => _elapsed = diff.isNegative ? Duration.zero : diff);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<CallState>(callControllerProvider, (previous, next) {
      _syncElapsedTicker(next);
      if (next.needsOutcome && next.call != null && !_navigatedToOutcome) {
        _navigatedToOutcome = true;
        context.pushReplacement('/calls/${next.call!.id}/outcome');
      }
    });

    final callState = ref.watch(callControllerProvider);
    final theme = Theme.of(context);
    final palette =
        theme.extension<CallStatusColors>() ?? CallStatusColors.light;

    final statusColor = _colorForPhase(callState.phase, palette);
    final statusLabel = _labelForPhase(callState.phase);
    final isTerminalRetryable = callState.phase == CallPhase.busy ||
        callState.phase == CallPhase.unanswered ||
        callState.phase == CallPhase.failed;

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          ref.read(callControllerProvider.notifier).reset();
        }
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Call Status')),
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      _iconForPhase(callState.phase),
                      size: 64,
                      color: statusColor,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      statusLabel,
                      key: const Key('call_status_text'),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.displaySmall?.copyWith(
                        color: statusColor,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      callState.displayTitle,
                      key: const Key('call_customer_name'),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall,
                    ),
                    if (callState.call?.counterpartyPhoneMasked != null &&
                        callState.call!.counterpartyPhoneMasked !=
                            callState.displayTitle) ...[
                      const SizedBox(height: 4),
                      Text(
                        callState.call!.counterpartyPhoneMasked!,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    Text(
                      formatElapsedDuration(_elapsed),
                      key: const Key('call_elapsed_timer'),
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (callState.isActive ||
                        callState.phase == CallPhase.requesting) ...[
                      Text(
                        'Audio uses your phone\'s native call screen.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      if (callState.error != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          callState.error!.message,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: theme.colorScheme.error),
                        ),
                        const SizedBox(height: 6),
                        TextButton.icon(
                          key: const Key('call_poll_retry_button'),
                          onPressed: () =>
                              ref.read(callControllerProvider.notifier).pollOnce(),
                          icon: const Icon(Icons.refresh, size: 18),
                          label: const Text('Retry sync'),
                        ),
                      ],
                    ],
                    if (isTerminalRetryable) ...[
                      if (callState.error != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          callState.error!.message,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.error,
                          ),
                        ),
                      ],
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              key: const Key('call_back_button'),
                              onPressed: () {
                                ref
                                    .read(callControllerProvider.notifier)
                                    .reset();
                                context.pop();
                              },
                              child: const Text('Back'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: FilledButton(
                              key: const Key('call_try_again_button'),
                              onPressed: () {
                                final notifier =
                                    ref.read(callControllerProvider.notifier);
                                if (callState.canRetrySameRequest) {
                                  notifier.retrySameRequest();
                                } else {
                                  notifier.tryAgain();
                                }
                              },
                              child: Text(
                                callState.canRetrySameRequest
                                    ? 'Retry'
                                    : 'Try again',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  static Color _colorForPhase(CallPhase phase, CallStatusColors palette) =>
      switch (phase) {
        CallPhase.idle ||
        CallPhase.requesting ||
        CallPhase.connecting =>
          palette.connecting,
        CallPhase.answered => palette.answered,
        CallPhase.busy => palette.busy,
        CallPhase.unanswered => palette.unanswered,
        CallPhase.failed => palette.failed,
        CallPhase.ended => palette.ended,
      };

  static String _labelForPhase(CallPhase phase) => switch (phase) {
        CallPhase.idle => 'Ready',
        CallPhase.requesting => 'Starting...',
        CallPhase.connecting => 'Connecting',
        CallPhase.answered => 'Answered',
        CallPhase.busy => 'Busy',
        CallPhase.unanswered => 'Unanswered',
        CallPhase.failed => 'Failed',
        CallPhase.ended => 'Ended',
      };

  static IconData _iconForPhase(CallPhase phase) => switch (phase) {
        CallPhase.idle || CallPhase.requesting => Icons.phone_forwarded,
        CallPhase.connecting => Icons.ring_volume,
        CallPhase.answered => Icons.phone_in_talk,
        CallPhase.busy => Icons.phone_locked,
        CallPhase.unanswered => Icons.phone_missed,
        CallPhase.failed => Icons.error_outline,
        CallPhase.ended => Icons.call_end,
      };
}
