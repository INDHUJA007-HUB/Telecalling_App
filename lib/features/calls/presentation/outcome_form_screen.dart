import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myconnect_api/myconnect_api.dart';

import '../../../core/formatters.dart';
import '../../../core/widgets/widgets.dart';
import '../application/outcome_controller.dart';

/// Call outcome form (`/calls/:id/outcome`) with local draft persistence.
class OutcomeFormScreen extends ConsumerStatefulWidget {
  /// Creates an [OutcomeFormScreen].
  const OutcomeFormScreen({
    super.key,
    required this.callId,
  });

  /// Call ID whose disposition is being saved.
  final String callId;

  @override
  ConsumerState<OutcomeFormScreen> createState() => _OutcomeFormScreenState();
}

class _OutcomeFormScreenState extends ConsumerState<OutcomeFormScreen> {
  final _notesController = TextEditingController();
  bool _draftAppliedToController = false;

  static const _dispositions = [
    Disposition.interested,
    Disposition.notInterested,
    Disposition.converted,
    Disposition.wrongNumber,
    Disposition.callbackRequested,
  ];

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickCallbackDateTime(DateTime? current) async {
    final nowLocal = DateTime.now();
    final initialLocal = current?.toLocal() ??
        nowLocal.add(const Duration(hours: 2));

    final date = await showDatePicker(
      context: context,
      initialDate: initialLocal.isBefore(nowLocal) ? nowLocal : initialLocal,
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

    final combined = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    await ref
        .read(outcomeControllerProvider(widget.callId).notifier)
        .setCallbackAt(combined.toUtc());
  }

  Future<void> _save() async {
    final ok = await ref
        .read(outcomeControllerProvider(widget.callId).notifier)
        .save();
    if (!mounted || !ok) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Outcome saved')),
    );
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/today');
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(outcomeControllerProvider(widget.callId));
    final theme = Theme.of(context);

    if (!state.isLoading && !_draftAppliedToController) {
      _draftAppliedToController = true;
      _notesController.text = state.notes;
    }

    if (state.isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Call Outcome')),
        body: const LoadingView(message: 'Loading call outcome...'),
      );
    }

    final call = state.call;
    final headerLabel = call?.customerName ??
        call?.counterpartyPhoneMasked ??
        'Call #${widget.callId}';
    final callbackError = state.error?.fieldErrors['callback_at']?.firstOrNull;
    final showGenericError = state.error != null &&
        !state.savedOfflinePendingRetry &&
        callbackError == null;

    return Scaffold(
      appBar: AppBar(title: const Text('Call Outcome')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: ListTile(
                leading: const Icon(Icons.call_end_outlined),
                title: Text(headerLabel),
                subtitle: call?.counterpartyPhoneMasked != null &&
                        call!.counterpartyPhoneMasked != headerLabel
                    ? Text(call.counterpartyPhoneMasked!)
                    : null,
              ),
            ),
            const SizedBox(height: 16),
            if (state.savedOfflinePendingRetry) ...[
              Card(
                key: const Key('outcome_offline_banner'),
                color: theme.colorScheme.tertiaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Saved on this phone, will retry',
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: theme.colorScheme.onTertiaryContainer,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Your outcome is preserved locally until connection returns.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onTertiaryContainer,
                        ),
                      ),
                      const SizedBox(height: 8),
                      FilledButton.tonalIcon(
                        key: const Key('outcome_retry_button'),
                        onPressed: state.isSaving ? null : _save,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
            if (showGenericError) ...[
              Card(
                color: theme.colorScheme.errorContainer,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    state.error!.message,
                    style: TextStyle(color: theme.colorScheme.onErrorContainer),
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
            Text(
              'Outcome',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Card(
              child: RadioGroup<Disposition>(
                groupValue: state.disposition,
                onChanged: (value) {
                  if (value != null && !state.isSaving) {
                    ref
                        .read(outcomeControllerProvider(widget.callId).notifier)
                        .setDisposition(value);
                  }
                },
                child: Column(
                  children: [
                    for (final disposition in _dispositions)
                      RadioListTile<Disposition>(
                        key: Key('disposition_radio_${disposition.value}'),
                        value: disposition,
                        title: Text(formatDisposition(disposition)),
                      ),
                  ],
                ),
              ),
            ),
            if (state.disposition == Disposition.callbackRequested) ...[
              const SizedBox(height: 16),
              Card(
                child: ListTile(
                  key: const Key('outcome_callback_picker'),
                  leading: const Icon(Icons.schedule),
                  title: const Text('Callback date & time (required)'),
                  subtitle: Text(
                    state.callbackAt != null
                        ? formatIstDateTime(state.callbackAt!)
                        : 'Tap to choose a future date & time',
                    style: callbackError != null
                        ? TextStyle(color: theme.colorScheme.error)
                        : null,
                  ),
                  trailing: const Icon(Icons.edit_calendar_outlined),
                  onTap: state.isSaving
                      ? null
                      : () => _pickCallbackDateTime(state.callbackAt),
                ),
              ),
              if (callbackError != null) ...[
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    callbackError,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                ),
              ],
            ],
            const SizedBox(height: 16),
            TextField(
              key: const Key('outcome_notes_field'),
              controller: _notesController,
              enabled: !state.isSaving,
              maxLength: 2000,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Notes (optional)',
                border: OutlineInputBorder(),
                alignLabelWithHint: true,
              ),
              onChanged: (value) => ref
                  .read(outcomeControllerProvider(widget.callId).notifier)
                  .setNotes(value),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              key: const Key('outcome_save_button'),
              onPressed: state.isSaving ? null : _save,
              icon: state.isSaving
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check),
              label: const Text('Save Outcome'),
            ),
          ],
        ),
      ),
    );
  }
}
