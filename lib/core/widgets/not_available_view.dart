import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Standard 403/404 view showing "This record is not available" with a Back button.
class NotAvailableView extends StatelessWidget {
  /// Creates a [NotAvailableView].
  const NotAvailableView({
    super.key,
    this.onBack,
  });

  /// Optional custom back action; defaults to popping the current route.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.lock_outline,
              size: 44,
              color: theme.colorScheme.outline,
            ),
            const SizedBox(height: 12),
            Text(
              'This record is not available',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            FilledButton.tonalIcon(
              key: const Key('not_available_back_button'),
              onPressed: onBack ?? () => context.pop(),
              icon: const Icon(Icons.arrow_back),
              label: const Text('Back'),
            ),
          ],
        ),
      ),
    );
  }
}
