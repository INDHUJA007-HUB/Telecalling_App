import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myconnect_api/myconnect_api.dart';

import '../../../core/errors.dart';
import '../../../core/formatters.dart';
import '../../../core/widgets/widgets.dart';
import '../../calls/presentation/manual_call_dialog.dart';
import '../../calls/presentation/start_outbound_call.dart';
import '../application/activity_controller.dart';

/// Activity tab showing range selector (`today`/`week`/`month`), four API
/// count cards, recent call history, and the Manual call button.
class ActivityScreen extends ConsumerWidget {
  /// Creates an [ActivityScreen].
  const ActivityScreen({super.key});

  Future<void> _openManualDial(BuildContext context, WidgetRef ref) async {
    final phone = await showDialog<String>(
      context: context,
      builder: (_) => const ManualCallDialog(),
    );
    if (phone == null || !context.mounted) {
      return;
    }
    await startOutboundCallAndNavigate(
      context: context,
      ref: ref,
      phone: phone,
      displayName: phone,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final range = ref.watch(activityRangeProvider);
    final activityAsync = ref.watch(activityControllerProvider);

    return Stack(
      children: [
        Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: SizedBox(
                width: double.infinity,
                child: SegmentedButton<ActivityRange>(
                  key: const Key('activity_range_selector'),
                  segments: [
                    for (final option in ActivityRange.values)
                      ButtonSegment<ActivityRange>(
                        value: option,
                        label: Text(option.label),
                      ),
                  ],
                  selected: {range},
                  onSelectionChanged: (selection) {
                    if (selection.isNotEmpty) {
                      ref
                          .read(activityRangeProvider.notifier)
                          .setRange(selection.first);
                    }
                  },
                ),
              ),
            ),
            Expanded(
              child: activityAsync.when(
                loading: () => const LoadingView(message: 'Loading activity...'),
                error: (error, _) {
                  if (error is AppError && error.isNotAvailable) {
                    return const NotAvailableView();
                  }
                  final message = error is AppError
                      ? error.message
                      : 'Could not load activity.';
                  return ErrorView(
                    message: message,
                    onRetry: () =>
                        ref.read(activityControllerProvider.notifier).refresh(),
                  );
                },
                data: (activity) => _ActivityBody(activity: activity),
              ),
            ),
          ],
        ),
        Positioned(
          right: 16,
          bottom: 16,
          child: FloatingActionButton.extended(
            key: const Key('manual_call_fab'),
            onPressed: () => _openManualDial(context, ref),
            icon: const Icon(Icons.dialpad),
            label: const Text('Manual call'),
          ),
        ),
      ],
    );
  }
}

class _ActivityBody extends ConsumerWidget {
  const _ActivityBody({required this.activity});

  final Activity activity;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final counts = activity.counts;

    return RefreshIndicator(
      onRefresh: () => ref.read(activityControllerProvider.notifier).refresh(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 92),
        children: [
          Row(
            children: [
              Expanded(
                child: _MetricCard(
                  key: const Key('metric_outbound_calls'),
                  label: 'Outbound calls',
                  value: counts.outboundCalls,
                  icon: Icons.call_made,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MetricCard(
                  key: const Key('metric_answered_calls'),
                  label: 'Answered calls',
                  value: counts.answeredCalls,
                  icon: Icons.call_received,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _MetricCard(
                  key: const Key('metric_completed_followups'),
                  label: 'Completed follow-ups',
                  value: counts.completedFollowUps,
                  icon: Icons.event_available,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MetricCard(
                  key: const Key('metric_conversions'),
                  label: 'Conversions',
                  value: counts.conversions,
                  icon: Icons.verified_outlined,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Recent calls',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              TextButton(
                key: const Key('view_all_call_logs_button'),
                onPressed: () => context.push('/calls/history'),
                child: const Text('All logs'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (activity.recentCalls.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('No recent calls in this range.'),
              ),
            )
          else
            for (final call in activity.recentCalls)
              _RecentCallCard(call: call),
        ],
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final int value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: theme.colorScheme.primary),
            const SizedBox(height: 8),
            Text(
              '$value',
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecentCallCard extends StatelessWidget {
  const _RecentCallCard({required this.call});

  final Call call;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title =
        call.customerName ?? call.counterpartyPhoneMasked ?? 'Call #${call.id}';
    final statusColor = switch (call.status) {
      CallStatus.answered || CallStatus.ended => theme.colorScheme.primary,
      CallStatus.busy || CallStatus.unanswered => theme.colorScheme.secondary,
      CallStatus.failed => theme.colorScheme.error,
      CallStatus.reserved ||
      CallStatus.connecting ||
      CallStatus.unknownDefaultOpenApi =>
        theme.colorScheme.tertiary,
    };

    VoidCallback? onTap;
    if (call.leadId != null && call.leadId!.isNotEmpty) {
      onTap = () => context.push('/leads/${call.leadId}');
    } else if (call.customerId != null && call.customerId!.isNotEmpty) {
      onTap = () => context.push('/customers/${call.customerId}');
    }

    return Card(
      key: Key('recent_call_card_${call.id}'),
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        title: Text(title, style: theme.textTheme.titleMedium),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (call.counterpartyPhoneMasked != null &&
                call.counterpartyPhoneMasked != title)
              Text(call.counterpartyPhoneMasked!),
            if (call.startedAt != null)
              Text(
                formatIstDateTime(call.startedAt!),
                style: theme.textTheme.bodySmall,
              ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                StatusChip(
                  label: formatCallStatus(call.status),
                  color: statusColor,
                ),
                if (call.disposition != null)
                  StatusChip(
                    label: formatDisposition(call.disposition),
                    color: theme.colorScheme.tertiary,
                  ),
              ],
            ),
          ],
        ),
        trailing: onTap != null ? const Icon(Icons.chevron_right) : null,
        onTap: onTap,
      ),
    );
  }
}
