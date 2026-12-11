import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myconnect_api/myconnect_api.dart';

import '../../../core/formatters.dart';
import '../../../core/widgets/widgets.dart';
import '../application/followups_controller.dart';

/// Follow-ups tab grouped into Overdue, Today, and Upcoming with status
/// filtering and infinite cursor pagination.
class FollowUpsScreen extends ConsumerStatefulWidget {
  /// Creates a [FollowUpsScreen].
  const FollowUpsScreen({super.key});

  @override
  ConsumerState<FollowUpsScreen> createState() => _FollowUpsScreenState();
}

class _FollowUpsScreenState extends ConsumerState<FollowUpsScreen> {
  final _scrollController = ScrollController();

  static const _filterStatuses = [
    FollowUpStatus.overdue,
    FollowUpStatus.scheduled,
    FollowUpStatus.rescheduled,
    FollowUpStatus.completed,
  ];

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
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 200) {
      ref.read(followUpsControllerProvider.notifier).loadMore();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(followUpsControllerProvider);

    return Column(
      children: [
        const SizedBox(height: 8),
        SizedBox(
          height: 44,
          child: ListView(
            key: const Key('followups_status_filter_list'),
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  key: const Key('followup_filter_all'),
                  label: const Text('All'),
                  selected: state.statusFilter == null,
                  onSelected: (_) => ref
                      .read(followUpsControllerProvider.notifier)
                      .setStatusFilter(null),
                ),
              ),
              for (final status in _filterStatuses)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    key: Key('followup_filter_${status.value}'),
                    label: Text(formatFollowUpStatus(status)),
                    selected: state.statusFilter == status,
                    onSelected: (_) => ref
                        .read(followUpsControllerProvider.notifier)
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

  Widget _buildListBody(BuildContext context, FollowUpsState state) {
    if (state.isLoadingInitial && state.items.isEmpty) {
      return const LoadingView(message: 'Loading follow-ups...');
    }
    if (state.error != null && state.items.isEmpty) {
      if (state.error!.isNotAvailable) {
        return const NotAvailableView();
      }
      return ErrorView(
        message: state.error!.message,
        onRetry: () =>
            ref.read(followUpsControllerProvider.notifier).loadFirstPage(),
      );
    }

    final grouped = groupFollowUps(state.items);
    if (grouped.isEmpty) {
      return EmptyView(
        icon: Icons.event_repeat_outlined,
        title: 'No follow-ups',
        subtitle: state.statusFilter != null
            ? 'No follow-ups match the selected status filter.'
            : 'Scheduled callbacks and missed-call tasks will appear here.',
        action: FilledButton.tonalIcon(
          onPressed: () =>
              ref.read(followUpsControllerProvider.notifier).loadFirstPage(),
          icon: const Icon(Icons.refresh),
          label: const Text('Refresh'),
        ),
      );
    }

    final theme = Theme.of(context);
    final entries = <_FollowUpListEntry>[];

    void addSection({
      required String title,
      required Key headerKey,
      required List<FollowUp> items,
      required Color accentColor,
    }) {
      if (items.isEmpty) {
        return;
      }
      entries.add(
        _SectionHeaderEntry(
          key: headerKey,
          title: title,
          count: items.length,
          accentColor: accentColor,
        ),
      );
      for (final item in items) {
        entries.add(_FollowUpItemEntry(item));
      }
    }

    addSection(
      title: 'Overdue',
      headerKey: const Key('followups_section_overdue'),
      items: grouped.overdue,
      accentColor: theme.colorScheme.error,
    );
    addSection(
      title: 'Today',
      headerKey: const Key('followups_section_today'),
      items: grouped.today,
      accentColor: theme.colorScheme.primary,
    );
    addSection(
      title: 'Upcoming',
      headerKey: const Key('followups_section_upcoming'),
      items: grouped.upcoming,
      accentColor: theme.colorScheme.secondary,
    );

    final showFooter = state.isLoadingMore || state.loadMoreError != null;
    return RefreshIndicator(
      onRefresh: () =>
          ref.read(followUpsControllerProvider.notifier).loadFirstPage(),
      child: ListView.builder(
        key: const Key('followups_list_view'),
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        itemCount: entries.length + (showFooter ? 1 : 0),
        itemBuilder: (context, index) {
          if (index >= entries.length) {
            if (state.loadMoreError != null) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Center(
                  child: TextButton.icon(
                    onPressed: () =>
                        ref.read(followUpsControllerProvider.notifier).loadMore(),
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

          return switch (entries[index]) {
            _SectionHeaderEntry(:final key, :final title, :final count, :final accentColor) =>
              Padding(
                key: key,
                padding: const EdgeInsets.fromLTRB(2, 12, 2, 8),
                child: Row(
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '$count',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: accentColor,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            _FollowUpItemEntry(:final item) => _FollowUpCard(
                item: item,
                onTap: () => context.push('/follow-ups/${item.id}'),
              ),
          };
        },
      ),
    );
  }
}

sealed class _FollowUpListEntry {}

class _SectionHeaderEntry extends _FollowUpListEntry {
  _SectionHeaderEntry({
    required this.key,
    required this.title,
    required this.count,
    required this.accentColor,
  });

  final Key key;
  final String title;
  final int count;
  final Color accentColor;
}

class _FollowUpItemEntry extends _FollowUpListEntry {
  _FollowUpItemEntry(this.item);

  final FollowUp item;
}

class _FollowUpCard extends StatelessWidget {
  const _FollowUpCard({
    required this.item,
    required this.onTap,
  });

  final FollowUp item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title = item.customerName ?? item.callbackPhoneMasked ?? 'Follow-up';
    final statusColor = switch (item.status) {
      FollowUpStatus.overdue => theme.colorScheme.error,
      FollowUpStatus.completed => theme.colorScheme.tertiary,
      FollowUpStatus.rescheduled => theme.colorScheme.secondary,
      FollowUpStatus.scheduled ||
      FollowUpStatus.unknownDefaultOpenApi =>
        theme.colorScheme.primary,
    };

    return Card(
      key: Key('followup_card_${item.id}'),
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        title: Text(title, style: theme.textTheme.titleMedium),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 2),
            Text(
              '${formatFollowUpReason(item.reason)} • ${formatIstDateTime(item.dueAt)}',
            ),
            if (item.notes != null && item.notes!.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                item.notes!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall,
              ),
            ],
          ],
        ),
        trailing: StatusChip(
          label: formatFollowUpStatus(item.status),
          color: statusColor,
        ),
        onTap: onTap,
      ),
    );
  }
}
