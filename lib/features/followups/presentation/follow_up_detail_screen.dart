import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myconnect_api/myconnect_api.dart';

import '../../../core/errors.dart';
import '../../../core/formatters.dart';
import '../../../core/result.dart';
import '../../../core/widgets/widgets.dart';
import '../../calls/presentation/start_outbound_call.dart';
import '../application/followups_controller.dart';

/// Follow-up task detail screen (`/follow-ups/:id`) with Call back, Complete,
/// Reschedule, and links to the related lead/customer.
class FollowUpDetailScreen extends ConsumerWidget {
  /// Creates a [FollowUpDetailScreen].
  const FollowUpDetailScreen({
    super.key,
    required this.followUpId,
  });

  /// Identifier of the follow-up task to display.
  final String followUpId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailAsync = ref.watch(followUpDetailProvider(followUpId));

    return Scaffold(
      appBar: AppBar(title: const Text('Follow-up Detail')),
      body: detailAsync.when(
        loading: () => const LoadingView(message: 'Loading follow-up...'),
        error: (error, _) {
          if (error is AppError && error.isNotAvailable) {
            return const NotAvailableView();
          }
          final message =
              error is AppError ? error.message : 'Could not load follow-up.';
          return ErrorView(
            message: message,
            onRetry: () => ref.invalidate(followUpDetailProvider(followUpId)),
          );
        },
        data: (followUp) => _FollowUpDetailBody(followUp: followUp),
      ),
    );
  }
}

class _FollowUpDetailBody extends ConsumerStatefulWidget {
  const _FollowUpDetailBody({required this.followUp});

  final FollowUp followUp;

  @override
  ConsumerState<_FollowUpDetailBody> createState() =>
      _FollowUpDetailBodyState();
}

class _FollowUpDetailBodyState extends ConsumerState<_FollowUpDetailBody> {
  bool _isSubmitting = false;
  String? _actionError;

  Future<void> _complete() async {
    setState(() {
      _isSubmitting = true;
      _actionError = null;
    });
    final result = await ref
        .read(followUpsControllerProvider.notifier)
        .completeFollowUp(widget.followUp.id);
    if (!mounted) {
      return;
    }
    setState(() => _isSubmitting = false);
    switch (result) {
      case Success<FollowUp>():
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(content: Text('Follow-up completed')),
          );
      case Failure<FollowUp>(:final error):
        setState(() => _actionError = error.primaryValidationMessage);
    }
  }

  Future<void> _reschedule() async {
    final nowLocal = DateTime.now();
    final currentDueLocal = widget.followUp.dueAt.toLocal();
    final initialLocal = currentDueLocal.isAfter(nowLocal)
        ? currentDueLocal
        : nowLocal.add(const Duration(hours: 2));

    final date = await showDatePicker(
      context: context,
      initialDate: initialLocal,
      firstDate: DateTime(nowLocal.year, nowLocal.month, nowLocal.day),
      lastDate: nowLocal.add(const Duration(days: 365)),
    );
    if (date == null || !mounted) {
      return;
    }

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initialLocal),
    );
    if (time == null || !mounted) {
      return;
    }

    final combinedUtc = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    ).toUtc();

    if (!combinedUtc.isAfter(DateTime.now().toUtc())) {
      setState(() {
        _actionError = 'Due date and time must be in the future.';
      });
      return;
    }

    setState(() {
      _isSubmitting = true;
      _actionError = null;
    });
    final result = await ref
        .read(followUpsControllerProvider.notifier)
        .rescheduleFollowUp(widget.followUp.id, dueAt: combinedUtc);
    if (!mounted) {
      return;
    }
    setState(() => _isSubmitting = false);
    switch (result) {
      case Success<FollowUp>():
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(content: Text('Follow-up rescheduled')),
          );
      case Failure<FollowUp>(:final error):
        setState(() => _actionError = error.primaryValidationMessage);
    }
  }

  @override
  Widget build(BuildContext context) {
    final followUp = widget.followUp;
    final theme = Theme.of(context);
    final isCompleted = followUp.status == FollowUpStatus.completed;
    final headerTitle = followUp.customerName ?? 'Unmatched caller';
    final statusColor = switch (followUp.status) {
      FollowUpStatus.overdue => theme.colorScheme.error,
      FollowUpStatus.completed => theme.colorScheme.tertiary,
      FollowUpStatus.rescheduled => theme.colorScheme.secondary,
      FollowUpStatus.scheduled ||
      FollowUpStatus.unknownDefaultOpenApi =>
        theme.colorScheme.primary,
    };

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        headerTitle,
                        style: theme.textTheme.headlineSmall,
                      ),
                    ),
                    StatusChip(
                      label: formatFollowUpStatus(followUp.status),
                      color: statusColor,
                    ),
                  ],
                ),
                if (followUp.callbackPhoneMasked != null &&
                    followUp.callbackPhoneMasked!.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    followUp.callbackPhoneMasked!,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    key: const Key('followup_callback_button'),
                    onPressed: _isSubmitting
                        ? null
                        : () => startOutboundCallAndNavigate(
                              context: context,
                              ref: ref,
                              followUpId: followUp.id,
                              displayName: followUp.customerName ??
                                  followUp.callbackPhoneMasked,
                            ),
                    icon: const Icon(Icons.call),
                    label: const Text('Call back'),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const Key('followup_complete_button'),
                        onPressed:
                            (_isSubmitting || isCompleted) ? null : _complete,
                        icon: const Icon(Icons.check_circle_outline),
                        label: const Text('Complete'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const Key('followup_reschedule_button'),
                        onPressed:
                            (_isSubmitting || isCompleted) ? null : _reschedule,
                        icon: const Icon(Icons.schedule),
                        label: const Text('Reschedule'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (_actionError != null) ...[
          const SizedBox(height: 12),
          Card(
            color: theme.colorScheme.errorContainer,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                _actionError!,
                style: TextStyle(color: theme.colorScheme.onErrorContainer),
              ),
            ),
          ),
        ],
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Task Details',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                _DetailRow(
                  label: 'Reason',
                  value: formatFollowUpReason(followUp.reason),
                ),
                _DetailRow(
                  label: 'Due time',
                  value: formatIstDateTime(followUp.dueAt),
                ),
                if (followUp.callbackPhoneMasked != null &&
                    followUp.callbackPhoneMasked!.isNotEmpty)
                  _DetailRow(
                    label: 'Callback number',
                    value: followUp.callbackPhoneMasked!,
                  ),
                _DetailRow(
                  label: 'Notes',
                  value: (followUp.notes != null &&
                          followUp.notes!.trim().isNotEmpty)
                      ? followUp.notes!
                      : 'No notes recorded.',
                ),
              ],
            ),
          ),
        ),
        if (followUp.leadId != null || followUp.customerId != null) ...[
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                if (followUp.leadId != null)
                  ListTile(
                    key: const Key('followup_open_lead'),
                    leading: const Icon(Icons.assignment_ind_outlined),
                    title: const Text('Open lead'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/leads/${followUp.leadId}'),
                  ),
                if (followUp.leadId != null && followUp.customerId != null)
                  const Divider(height: 1),
                if (followUp.customerId != null)
                  ListTile(
                    key: const Key('followup_open_customer'),
                    leading: const Icon(Icons.person_outline),
                    title: const Text('Open customer timeline'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () =>
                        context.push('/customers/${followUp.customerId}'),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 2),
          Text(value, style: theme.textTheme.bodyMedium),
        ],
      ),
    );
  }
}
