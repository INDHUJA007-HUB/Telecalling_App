import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myconnect_api/myconnect_api.dart';

import '../../../core/formatters.dart';
import '../../../core/widgets/widgets.dart';
import '../application/telephony_service.dart';
import 'telephony_widgets.dart';

/// Displays cursor-paginated outbound and inbound call history logs with
/// real-time refresh via [TelephonyService].
class CallHistoryScreen extends ConsumerStatefulWidget {
  /// Creates a [CallHistoryScreen].
  const CallHistoryScreen({super.key});

  @override
  ConsumerState<CallHistoryScreen> createState() => _CallHistoryScreenState();
}

class _CallHistoryScreenState extends ConsumerState<CallHistoryScreen> {
  final ScrollController _scrollController = ScrollController();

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
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 200) {
      ref.read(callHistoryControllerProvider.notifier).loadMore();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(callHistoryControllerProvider);
    final controller = ref.read(callHistoryControllerProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Call history'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: controller.loadFirstPage,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          const ActiveCallStatusBanner(),
          Expanded(
            child: _buildBody(context, state, controller),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    CallHistoryState state,
    CallHistoryController controller,
  ) {
    if (state.isLoadingInitial && state.items.isEmpty) {
      return const LoadingView(message: 'Loading call history...');
    }

    if (state.error != null && state.items.isEmpty) {
      return ErrorView(
        message: state.error!.message,
        onRetry: controller.loadFirstPage,
      );
    }

    if (state.items.isEmpty) {
      return EmptyView(
        title: 'No calls yet',
        subtitle: 'Your outbound and inbound calls will appear here.',
        icon: Icons.call_outlined,
        action: FilledButton.tonal(
          onPressed: controller.loadFirstPage,
          child: const Text('Refresh'),
        ),
      );
    }

    final itemCount =
        state.items.length +
        (state.isLoadingMore || state.loadMoreError != null ? 1 : 0);

    return RefreshIndicator(
      onRefresh: controller.loadFirstPage,
      child: ListView.builder(
        key: const Key('call_history_list'),
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        itemCount: itemCount,
        itemBuilder: (context, index) {
          if (index >= state.items.length) {
            if (state.isLoadingMore) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: FilledButton.tonal(
                  onPressed: controller.loadMore,
                  child: Text(state.loadMoreError?.message ?? 'Retry'),
                ),
              ),
            );
          }

          return _CallHistoryCard(call: state.items[index]);
        },
      ),
    );
  }
}

class _CallHistoryCard extends StatelessWidget {
  const _CallHistoryCard({required this.call});

  final Call call;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title =
        call.customerName ?? call.counterpartyPhoneMasked ?? 'Call #${call.id}';
    final isOutbound = call.direction == CallDirection.outbound;
    final pendingOutcome =
        call.dispositionRequired && call.disposition == null;

    VoidCallback? onTap;
    if (pendingOutcome) {
      onTap = () => context.push('/calls/${call.id}/outcome');
    } else if (call.leadId != null && call.leadId!.isNotEmpty) {
      onTap = () => context.push('/leads/${call.leadId}');
    } else if (call.customerId != null && call.customerId!.isNotEmpty) {
      onTap = () => context.push('/customers/${call.customerId}');
    }

    return Card(
      key: Key('call_history_item_${call.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        leading: CircleAvatar(
          backgroundColor: theme.colorScheme.surfaceContainerHighest,
          child: Icon(
            isOutbound ? Icons.call_made : Icons.call_received,
            color: theme.colorScheme.primary,
          ),
        ),
        title: Text(title, style: theme.textTheme.titleMedium),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (call.counterpartyPhoneMasked != null &&
                call.counterpartyPhoneMasked != title)
              Text(call.counterpartyPhoneMasked!),
            if (call.startedAt != null || call.durationSeconds != null)
              Text(
                [
                  if (call.startedAt != null)
                    formatIstDateTime(call.startedAt!),
                  if (call.durationSeconds != null)
                    formatElapsedDuration(
                      Duration(seconds: call.durationSeconds!),
                    ),
                ].join(' • '),
                style: theme.textTheme.bodySmall,
              ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                StatusChip.callStatus(context, call.status),
                if (pendingOutcome)
                  StatusChip(
                    label: 'Outcome required',
                    color: theme.colorScheme.error,
                    icon: Icons.assignment_late_outlined,
                  )
                else if (call.disposition != null)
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
