import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myconnect_api/myconnect_api.dart';

import '../../../core/errors.dart';
import '../../../core/formatters.dart';
import '../../../core/widgets/widgets.dart';
import '../../calls/application/pending_outcome_controller.dart';
import '../application/today_controller.dart';

/// Today dashboard showing pending outcome, assigned leads, callbacks due today,
/// and overdue follow-ups in priority order.
class TodayScreen extends ConsumerStatefulWidget {
  /// Creates a [TodayScreen].
  const TodayScreen({super.key});

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends ConsumerState<TodayScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(todayControllerProvider.notifier).refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final todayAsync = ref.watch(todayControllerProvider);

    return todayAsync.when(
      loading: () => const LoadingView(message: 'Loading Today...'),
      error: (error, _) {
        final message = error is AppError
            ? error.message
            : 'Could not load Today dashboard.';
        return ErrorView(
          message: message,
          onRetry: () => ref.read(todayControllerProvider.notifier).refresh(),
        );
      },
      data: (today) {
        final pendingCall = today.pendingOutcome ??
            ref.watch(pendingOutcomeControllerProvider).pendingCall;
        return RefreshIndicator(
          onRefresh: () async {
            await ref.read(todayControllerProvider.notifier).refresh();
            await ref
                .read(pendingOutcomeControllerProvider.notifier)
                .checkPending();
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              if (pendingCall != null) ...[
                _PendingOutcomeBanner(
                  call: pendingCall,
                  onTap: () => context.push('/calls/${pendingCall.id}/outcome'),
                ),
                const SizedBox(height: 20),
              ],
            _SectionBlock(
              title: 'Assigned leads',
              count: today.assignedLeads.length,
              emptyMessage: 'No assigned leads right now.',
              children: [
                for (final lead in today.assignedLeads)
                  _LeadCard(
                    lead: lead,
                    onTap: () => context.push('/leads/${lead.id}'),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            _SectionBlock(
              title: 'Callbacks due today',
              count: today.callbacksDueToday.length,
              emptyMessage: 'No callbacks due today.',
              children: [
                for (final followUp in today.callbacksDueToday)
                  _FollowUpCard(
                    followUp: followUp,
                    isOverdue: false,
                    onTap: () => context.push('/follow-ups/${followUp.id}'),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            _SectionBlock(
              title: 'Overdue follow-ups',
              count: today.overdueFollowUps.length,
              emptyMessage: 'No overdue follow-ups.',
              children: [
                for (final followUp in today.overdueFollowUps)
                  _FollowUpCard(
                    followUp: followUp,
                    isOverdue: true,
                    onTap: () => context.push('/follow-ups/${followUp.id}'),
                  ),
              ],
            ),
          ],
        ),
      );
      },
    );
  }
}

class _PendingOutcomeBanner extends StatelessWidget {
  const _PendingOutcomeBanner({
    required this.call,
    required this.onTap,
  });

  final Call call;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = call.customerName ??
        call.counterpartyPhoneMasked ??
        'Recent call #${call.id}';

    return Card(
      key: const Key('pending_outcome_banner'),
      color: Colors.deepOrange.shade700,
      elevation: 3,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              const Icon(
                Icons.warning_amber_rounded,
                color: Colors.white,
                size: 32,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pending outcome',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$label • Tap to save outcome before placing another call',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: Colors.white.withValues(alpha: 0.95),
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right,
                color: Colors.white,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionBlock extends StatelessWidget {
  const _SectionBlock({
    required this.title,
    required this.count,
    required this.emptyMessage,
    required this.children,
  });

  final String title;
  final int count;
  final String emptyMessage;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(width: 8),
            Badge(label: Text('$count')),
          ],
        ),
        const SizedBox(height: 8),
        if (children.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(
                    Icons.check_circle_outline,
                    size: 20,
                    color: theme.colorScheme.outline,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      emptyMessage,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          ...children,
      ],
    );
  }
}

class _LeadCard extends StatelessWidget {
  const _LeadCard({
    required this.lead,
    required this.onTap,
  });

  final Lead lead;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final nextTime = lead.nextActionAt != null
        ? formatIstDateTime(lead.nextActionAt!)
        : null;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        onTap: onTap,
        title: Text(lead.customerName),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(lead.phoneMasked),
            if (lead.nextAction != null || nextTime != null) ...[
              const SizedBox(height: 2),
              Text(
                [lead.nextAction, nextTime]
                    .whereType<String>()
                    .where((s) => s.isNotEmpty)
                    .join(' • '),
                style: theme.textTheme.bodySmall,
              ),
            ],
          ],
        ),
        trailing: StatusChip(
          label: formatLeadStatus(lead.status),
          color: theme.colorScheme.primary,
        ),
      ),
    );
  }
}

class _FollowUpCard extends StatelessWidget {
  const _FollowUpCard({
    required this.followUp,
    required this.isOverdue,
    required this.onTap,
  });

  final FollowUp followUp;
  final bool isOverdue;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title = followUp.customerName ??
        followUp.callbackPhoneMasked ??
        'Callback #${followUp.id}';
    final dueText = formatIstDateTime(followUp.dueAt);
    final reasonText = formatFollowUpReason(followUp.reason);

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        onTap: onTap,
        title: Text(title),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$reasonText • $dueText'),
            if (followUp.notes != null && followUp.notes!.isNotEmpty)
              Text(
                followUp.notes!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall,
              ),
          ],
        ),
        trailing: isOverdue
            ? StatusChip(
                label: 'Overdue',
                color: theme.colorScheme.error,
              )
            : const Icon(Icons.chevron_right),
      ),
    );
  }
}
