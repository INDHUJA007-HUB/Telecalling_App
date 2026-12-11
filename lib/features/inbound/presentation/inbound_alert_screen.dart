import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/formatters.dart';
import '../../../core/widgets/widgets.dart';
import '../application/inbound_controller.dart';

/// Inbound call CRM context screen (`/inbound/:callId`).
class InboundAlertScreen extends ConsumerStatefulWidget {
  /// Creates an [InboundAlertScreen].
  const InboundAlertScreen({
    super.key,
    required this.callId,
  });

  /// Call ID delivered via `inbound_call` push or route.
  final String callId;

  @override
  ConsumerState<InboundAlertScreen> createState() => _InboundAlertScreenState();
}

class _InboundAlertScreenState extends ConsumerState<InboundAlertScreen> {
  bool _navigatedToOutcome = false;

  @override
  Widget build(BuildContext context) {
    ref.listen<InboundAlertState>(
      inboundAlertControllerProvider(widget.callId),
      (previous, next) {
        if (next.needsOutcome && next.call != null && !_navigatedToOutcome) {
          _navigatedToOutcome = true;
          context.pushReplacement('/calls/${next.call!.id}/outcome');
        }
      },
    );

    final state = ref.watch(inboundAlertControllerProvider(widget.callId));
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Inbound Call')),
      body: SafeArea(
        child: _buildBody(context, state, theme),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    InboundAlertState state,
    ThemeData theme,
  ) {
    if (state.isLoading && state.call == null) {
      return const LoadingView(message: 'Loading caller details...');
    }
    if (state.error != null && state.call == null) {
      if (state.error!.isNotAvailable) {
        return const NotAvailableView();
      }
      return ErrorView(
        message: state.error!.message,
        onRetry: () => ref
            .read(inboundAlertControllerProvider(widget.callId).notifier)
            .refresh(),
      );
    }

    final call = state.call!;
    final matched = state.hasMatchedCustomer;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      matched
                          ? Icons.person_pin_circle_outlined
                          : Icons.phone_callback_outlined,
                      size: 36,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        matched
                            ? (call.customerName ?? 'Matched caller')
                            : 'Unknown caller',
                        key: const Key('inbound_caller_title'),
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (call.counterpartyPhoneMasked != null &&
                    call.counterpartyPhoneMasked!.isNotEmpty) ...[
                  Text(
                    call.counterpartyPhoneMasked!,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                StatusChip(
                  label: formatCallStatus(call.status),
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(height: 12),
                Text(
                  'Audio uses your phone\'s native call screen.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (matched && state.lastInteraction != null) ...[
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Last interaction',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    formatInteractionType(state.lastInteraction!.type),
                    style: theme.textTheme.labelLarge,
                  ),
                  if (state.lastInteraction!.summary != null) ...[
                    const SizedBox(height: 4),
                    Text(state.lastInteraction!.summary!),
                  ],
                  const SizedBox(height: 4),
                  Text(
                    formatIstDateTime(state.lastInteraction!.occurredAt),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        if (matched &&
            call.customerId != null &&
            call.customerId!.isNotEmpty) ...[
          const SizedBox(height: 16),
          FilledButton.icon(
            key: const Key('inbound_open_customer_button'),
            onPressed: () => context.push('/customers/${call.customerId}'),
            icon: const Icon(Icons.person_outline),
            label: const Text('Open customer'),
          ),
        ],
      ],
    );
  }
}
