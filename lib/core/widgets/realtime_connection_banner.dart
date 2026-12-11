import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../services/realtime_service.dart';

/// Compact banner shown when the live Reverb WebSocket is reconnecting or
/// offline, offering an immediate manual retry action.
class RealtimeConnectionBanner extends ConsumerWidget {
  /// Creates a [RealtimeConnectionBanner].
  const RealtimeConnectionBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(realtimeStatusProvider);
    if (status != RealtimeConnectionStatus.reconnecting &&
        status != RealtimeConnectionStatus.offline) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);
    final isOffline = status == RealtimeConnectionStatus.offline;
    return Material(
      key: const Key('realtime_offline_banner'),
      color: theme.colorScheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: Row(
          children: [
            Icon(
              isOffline ? Icons.cloud_off_outlined : Icons.sync,
              size: 16,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isOffline
                    ? 'Live updates offline — using automatic fallback sync.'
                    : 'Reconnecting live updates...',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            TextButton(
              key: const Key('realtime_retry_button'),
              onPressed: () =>
                  ref.read(realtimeServiceProvider).retryNow(),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}
