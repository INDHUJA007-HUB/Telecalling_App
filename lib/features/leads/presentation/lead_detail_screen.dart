import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myconnect_api/myconnect_api.dart';

import '../../../core/errors.dart';
import '../../../core/formatters.dart';
import '../../../core/widgets/widgets.dart';
import '../../calls/presentation/start_outbound_call.dart';
import '../application/leads_controller.dart';

/// Lead detail screen showing status, next action, source, notes, permitted
/// customer contact info, customer timeline link, and a prominent Call button.
class LeadDetailScreen extends ConsumerWidget {
  /// Creates a [LeadDetailScreen].
  const LeadDetailScreen({
    super.key,
    required this.leadId,
  });

  /// Identifier of the lead to display.
  final String leadId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final leadAsync = ref.watch(leadDetailProvider(leadId));

    return Scaffold(
      appBar: AppBar(title: const Text('Lead Detail')),
      body: leadAsync.when(
        loading: () => const LoadingView(message: 'Loading lead...'),
        error: (error, _) {
          if (error is AppError && error.isNotAvailable) {
            return const NotAvailableView();
          }
          final message =
              error is AppError ? error.message : 'Could not load lead.';
          return ErrorView(
            message: message,
            onRetry: () => ref.invalidate(leadDetailProvider(leadId)),
          );
        },
        data: (lead) => _LeadDetailBody(lead: lead),
      ),
    );
  }
}

class _LeadDetailBody extends ConsumerWidget {
  const _LeadDetailBody({required this.lead});

  final LeadDetail lead;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final customer = lead.customer;
    final customerId = lead.customerId ?? customer?.id;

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
                        lead.customerName,
                        style: theme.textTheme.headlineSmall,
                      ),
                    ),
                    StatusChip(
                      label: formatLeadStatus(lead.status),
                      color: theme.colorScheme.primary,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  lead.phoneMasked,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    key: const Key('lead_call_button'),
                    onPressed: () => startOutboundCallAndNavigate(
                      context: context,
                      ref: ref,
                      leadId: lead.id,
                      displayName: lead.customerName,
                    ),
                    icon: const Icon(Icons.call),
                    label: const Text('Call Customer'),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.event_note_outlined),
                title: const Text('Next action'),
                subtitle: Text(
                  [
                    lead.nextAction ?? 'Not scheduled',
                    if (lead.nextActionAt != null)
                      formatIstDateTime(lead.nextActionAt!),
                  ].join(' • '),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.label_outline),
                title: const Text('Source'),
                subtitle: Text(lead.source_ ?? 'Unknown'),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.notes_outlined),
                title: const Text('Notes'),
                subtitle: Text(lead.notes ?? 'No notes yet'),
              ),
            ],
          ),
        ),
        if (customer != null) ...[
          const SizedBox(height: 12),
          Card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                  child: Text(
                    'Customer contact',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                if (customer.phone != null && customer.phone!.isNotEmpty)
                  ListTile(
                    leading: const Icon(Icons.phone_outlined),
                    title: const Text('Phone'),
                    subtitle: Text(customer.phone!),
                  ),
                if (customer.email != null && customer.email!.isNotEmpty)
                  ListTile(
                    leading: const Icon(Icons.email_outlined),
                    title: const Text('Email'),
                    subtitle: Text(customer.email!),
                  ),
                if (customer.city != null && customer.city!.isNotEmpty)
                  ListTile(
                    leading: const Icon(Icons.location_city_outlined),
                    title: const Text('City'),
                    subtitle: Text(customer.city!),
                  ),
                if (customer.tags != null && customer.tags!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        for (final tag in customer.tags!)
                          Chip(label: Text(tag)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
        if (customerId != null && customerId.isNotEmpty) ...[
          const SizedBox(height: 16),
          OutlinedButton.icon(
            key: const Key('open_customer_timeline_button'),
            onPressed: () => context.push('/customers/$customerId'),
            icon: const Icon(Icons.timeline),
            label: const Text('View customer profile & timeline'),
          ),
        ],
      ],
    );
  }
}
