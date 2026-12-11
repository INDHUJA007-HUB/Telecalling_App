import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../application/document_service.dart';

/// Reusable private S3 document upload card showing pick trigger, linear
/// upload progress (`0%`–`100%`), and inline retry on upload failures.
class DocumentUploadWidget extends ConsumerWidget {
  /// Creates a [DocumentUploadWidget].
  const DocumentUploadWidget({
    super.key,
    this.scope = const DocumentScopeFilter(),
    this.title = 'Upload private document',
  });

  /// Lead/customer scope associated with uploaded files.
  final DocumentScopeFilter scope;

  /// Card headline.
  final String title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(documentWorkspaceProvider(scope));
    final controller = ref.read(documentWorkspaceProvider(scope).notifier);
    final theme = Theme.of(context);
    final percent = (state.uploadProgress * 100).round().clamp(0, 100);

    return Card(
      key: const Key('document_upload_card'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.lock_outline, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                FilledButton.icon(
                  key: const Key('document_pick_upload_button'),
                  onPressed: state.isUploading ? null : controller.pickAndUpload,
                  icon: const Icon(Icons.upload_file, size: 18),
                  label: Text(state.isUploading ? 'Uploading' : 'Choose file'),
                ),
              ],
            ),
            if (state.isUploading) ...[
              const SizedBox(height: 12),
              Text(
                'Uploading ${state.uploadingFileName ?? 'file'} ($percent%)',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 6),
              LinearProgressIndicator(
                key: const Key('document_upload_progress'),
                value: state.uploadProgress > 0 ? state.uploadProgress : null,
              ),
            ],
            if (state.uploadError != null) ...[
              const SizedBox(height: 12),
              Container(
                key: const Key('document_upload_error_banner'),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.error_outline,
                      color: theme.colorScheme.onErrorContainer,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        state.uploadError!.message,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onErrorContainer,
                        ),
                      ),
                    ),
                    if (state.pendingRetryFile != null)
                      TextButton(
                        key: const Key('document_retry_upload_button'),
                        onPressed: controller.retryUpload,
                        child: const Text('Retry'),
                      ),
                  ],
                ),
              ),
            ],
            if (!state.isUploading &&
                state.uploadError == null &&
                state.lastUploadedDocument != null) ...[
              const SizedBox(height: 10),
              Text(
                'Uploaded: ${state.lastUploadedDocument!.name}',
                key: const Key('document_upload_success_text'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
