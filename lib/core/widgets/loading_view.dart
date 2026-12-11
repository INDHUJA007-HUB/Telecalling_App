import 'package:material_ui/material_ui.dart';

/// Centered loading indicator with an optional message.
class LoadingView extends StatelessWidget {
  /// Creates a [LoadingView].
  const LoadingView({
    super.key,
    this.message,
  });

  /// Optional status label shown below the spinner.
  final String? message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            if (message != null) ...[
              const SizedBox(height: 16),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
