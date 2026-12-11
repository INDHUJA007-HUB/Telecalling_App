import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myconnect_api/myconnect_api.dart';

import '../../../core/errors.dart';
import '../../../core/formatters.dart';
import '../../../core/widgets/widgets.dart';
import '../application/customer_controller.dart';

/// Customer profile with permitted contact details and paginated timeline.
class CustomerProfileScreen extends ConsumerStatefulWidget {
  /// Creates a [CustomerProfileScreen].
  const CustomerProfileScreen({
    super.key,
    required this.customerId,
  });

  /// Customer identifier.
  final String customerId;

  @override
  ConsumerState<CustomerProfileScreen> createState() =>
      _CustomerProfileScreenState();
}

class _CustomerProfileScreenState extends ConsumerState<CustomerProfileScreen> {
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) {
      return;
    }
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 200) {
      ref.read(customerTimelineProvider(widget.customerId).notifier).loadMore();
    }
  }

  @override
  Widget build(BuildContext context) {
    final customerAsync = ref.watch(customerProvider(widget.customerId));

    return Scaffold(
      appBar: AppBar(title: const Text('Customer Profile')),
      body: customerAsync.when(
        loading: () => const LoadingView(message: 'Loading customer...'),
        error: (error, _) {
          if (error is AppError && error.isNotAvailable) {
            return const NotAvailableView();
          }
          final message =
              error is AppError ? error.message : 'Could not load customer.';
          return ErrorView(
            message: message,
            onRetry: () => ref.invalidate(customerProvider(widget.customerId)),
          );
        },
        data: (customer) => _CustomerBody(
          customer: customer,
          scrollController: _scrollController,
        ),
      ),
    );
  }
}

class _CustomerBody extends ConsumerWidget {
  const _CustomerBody({
    required this.customer,
    required this.scrollController,
  });

  final Customer customer;
  final ScrollController scrollController;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final timeline = ref.watch(customerTimelineProvider(customer.id));
    final theme = Theme.of(context);

    if (timeline.error != null &&
        timeline.error!.isNotAvailable &&
        timeline.items.isEmpty) {
      return const NotAvailableView();
    }

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(customerProvider(customer.id));
        await ref
            .read(customerTimelineProvider(customer.id).notifier)
            .loadFirstPage();
      },
      child: ListView(
        controller: scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          _CustomerHeaderCard(customer: customer),
          const SizedBox(height: 20),
          Text(
            'Timeline',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          if (timeline.isLoadingInitial && timeline.items.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: LoadingView(message: 'Loading timeline...'),
            )
          else if (timeline.error != null && timeline.items.isEmpty)
            ErrorView(
              message: timeline.error!.message,
              onRetry: () => ref
                  .read(customerTimelineProvider(customer.id).notifier)
                  .loadFirstPage(),
            )
          else if (timeline.items.isEmpty)
            const EmptyView(
              icon: Icons.history,
              title: 'No interactions yet',
              subtitle: 'Calls, notes, and follow-ups appear here.',
            )
          else ...[
            for (final interaction in timeline.items)
              _InteractionTile(interaction: interaction),
            if (timeline.isLoadingMore)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (timeline.loadMoreError != null)
              Center(
                child: TextButton.icon(
                  onPressed: () => ref
                      .read(customerTimelineProvider(customer.id).notifier)
                      .loadMore(),
                  icon: const Icon(Icons.refresh),
                  label: Text(timeline.loadMoreError!.message),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _CustomerHeaderCard extends StatelessWidget {
  const _CustomerHeaderCard({required this.customer});

  final Customer customer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(customer.name, style: theme.textTheme.headlineSmall),
            if (customer.phone != null && customer.phone!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.phone_outlined, size: 18),
                  const SizedBox(width: 8),
                  Text(customer.phone!, style: theme.textTheme.bodyLarge),
                ],
              ),
            ],
            if (customer.email != null && customer.email!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  const Icon(Icons.email_outlined, size: 18),
                  const SizedBox(width: 8),
                  Text(customer.email!),
                ],
              ),
            ],
            if (customer.city != null && customer.city!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  const Icon(Icons.location_city_outlined, size: 18),
                  const SizedBox(width: 8),
                  Text(customer.city!),
                ],
              ),
            ],
            if (customer.tags != null && customer.tags!.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final tag in customer.tags!) Chip(label: Text(tag)),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _InteractionTile extends StatelessWidget {
  const _InteractionTile({required this.interaction});

  final Interaction interaction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final icon = switch (interaction.type) {
      InteractionTypeEnum.call => Icons.call_outlined,
      InteractionTypeEnum.note => Icons.sticky_note_2_outlined,
      InteractionTypeEnum.followUp => Icons.event_repeat_outlined,
      InteractionTypeEnum.statusChange => Icons.sync_alt_outlined,
      InteractionTypeEnum.unknownDefaultOpenApi => Icons.history,
    };

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text(
                  formatInteractionType(interaction.type),
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                Text(
                  formatIstDateTime(interaction.occurredAt),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            if (interaction.type == InteractionTypeEnum.call &&
                (interaction.callStatus != null ||
                    interaction.disposition != null)) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  if (interaction.callStatus != null)
                    StatusChip.callStatus(context, interaction.callStatus!),
                  if (interaction.disposition != null)
                    StatusChip(
                      label: formatDisposition(interaction.disposition),
                      color: theme.colorScheme.secondary,
                    ),
                ],
              ),
            ],
            if (interaction.summary != null &&
                interaction.summary!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(interaction.summary!),
            ],
            if (interaction.employeeName != null &&
                interaction.employeeName!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'By ${interaction.employeeName}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
