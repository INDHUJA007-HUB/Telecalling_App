import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myconnect_api/myconnect_api.dart';

import '../../../core/formatters.dart';
import '../../../core/widgets/widgets.dart';
import '../application/leads_controller.dart';

/// My Leads tab with 400 ms debounced search, status filter chips, and
/// infinite cursor-paginated scrolling.
class LeadsScreen extends ConsumerStatefulWidget {
  /// Creates a [LeadsScreen].
  const LeadsScreen({super.key});

  @override
  ConsumerState<LeadsScreen> createState() => _LeadsScreenState();
}

class _LeadsScreenState extends ConsumerState<LeadsScreen> {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  Timer? _debounce;

  static const _filterStatuses = [
    LeadStatus.new_,
    LeadStatus.contacted,
    LeadStatus.interested,
    LeadStatus.callbackPending,
    LeadStatus.converted,
    LeadStatus.notInterested,
    LeadStatus.wrongNumber,
  ];

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) {
      return;
    }
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 200) {
      ref.read(leadsControllerProvider.notifier).loadMore();
    }
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (mounted) {
        ref.read(leadsControllerProvider.notifier).setQuery(value);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(leadsControllerProvider);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            key: const Key('leads_search_field'),
            controller: _searchController,
            onChanged: _onSearchChanged,
            decoration: InputDecoration(
              hintText: 'Search name or phone...',
              prefixIcon: const Icon(Icons.search),
              border: const OutlineInputBorder(),
              isDense: true,
              suffixIcon: ValueListenableBuilder<TextEditingValue>(
                valueListenable: _searchController,
                builder: (context, value, _) {
                  if (value.text.isEmpty) {
                    return const SizedBox.shrink();
                  }
                  return IconButton(
                    tooltip: 'Clear search',
                    onPressed: () {
                      _debounce?.cancel();
                      _searchController.clear();
                      ref.read(leadsControllerProvider.notifier).setQuery('');
                    },
                    icon: const Icon(Icons.clear),
                  );
                },
              ),
            ),
          ),
        ),
        SizedBox(
          height: 44,
          child: ListView(
            key: const Key('leads_status_filter_list'),
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: const Text('All'),
                  selected: state.statusFilter == null,
                  onSelected: (_) => ref
                      .read(leadsControllerProvider.notifier)
                      .setStatusFilter(null),
                ),
              ),
              for (final status in _filterStatuses)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(formatLeadStatus(status)),
                    selected: state.statusFilter == status,
                    onSelected: (_) => ref
                        .read(leadsControllerProvider.notifier)
                        .setStatusFilter(
                          state.statusFilter == status ? null : status,
                        ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Expanded(
          child: _buildListBody(context, state),
        ),
      ],
    );
  }

  Widget _buildListBody(BuildContext context, LeadsState state) {
    if (state.isLoadingInitial && state.items.isEmpty) {
      return const LoadingView(message: 'Loading leads...');
    }
    if (state.error != null && state.items.isEmpty) {
      return ErrorView(
        message: state.error!.message,
        onRetry: () => ref.read(leadsControllerProvider.notifier).loadFirstPage(),
      );
    }
    if (state.items.isEmpty) {
      return EmptyView(
        icon: Icons.people_outline,
        title: 'No matching leads',
        subtitle: state.query.isNotEmpty || state.statusFilter != null
            ? 'Try clearing your search or status filter.'
            : 'Assigned leads will appear here.',
        action: FilledButton.tonalIcon(
          onPressed: () =>
              ref.read(leadsControllerProvider.notifier).loadFirstPage(),
          icon: const Icon(Icons.refresh),
          label: const Text('Refresh'),
        ),
      );
    }

    final showFooter = state.isLoadingMore || state.loadMoreError != null;
    return RefreshIndicator(
      onRefresh: () => ref.read(leadsControllerProvider.notifier).loadFirstPage(),
      child: ListView.builder(
        key: const Key('leads_list_view'),
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        itemCount: state.items.length + (showFooter ? 1 : 0),
        itemBuilder: (context, index) {
          if (index >= state.items.length) {
            if (state.loadMoreError != null) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Center(
                  child: TextButton.icon(
                    onPressed: () =>
                        ref.read(leadsControllerProvider.notifier).loadMore(),
                    icon: const Icon(Icons.refresh),
                    label: Text(state.loadMoreError!.message),
                  ),
                ),
              );
            }
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(child: CircularProgressIndicator()),
            );
          }

          final lead = state.items[index];
          return _LeadListRow(
            lead: lead,
            onTap: () => context.push('/leads/${lead.id}'),
          );
        },
      ),
    );
  }
}

class _LeadListRow extends StatelessWidget {
  const _LeadListRow({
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
