import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/formatters.dart';
import '../../../core/result.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/providers.dart';
import '../application/document_service.dart';
import '../data/document_models.dart';
import 'document_upload_widget.dart';

/// Screen presenting [DocumentUploadWidget] and [SecureDocumentList] for
/// uploading and opening private S3-backed documents via temporary signed URLs.
class DocumentsScreen extends ConsumerWidget {
  /// Creates a [DocumentsScreen].
  const DocumentsScreen({
    super.key,
    this.scope = const DocumentScopeFilter(),
  });

  /// Optional lead or customer scope filter.
  final DocumentScopeFilter scope;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(documentsFeatureEnabledProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Private documents')),
      body: enabled
          ? Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  DocumentUploadWidget(scope: scope),
                  const SizedBox(height: 12),
                  Expanded(child: SecureDocumentList(scope: scope)),
                ],
              ),
            )
          : Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.folder_off_outlined,
                      size: 48,
                      color: Theme.of(context).colorScheme.outline,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Documents unavailable',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Private document storage endpoints are not enabled on this backend.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

/// Reusable list/viewer for private S3 documents that always requests a short-lived
/// signed URL before downloading or opening a document.
class SecureDocumentList extends ConsumerWidget {
  /// Creates a [SecureDocumentList].
  const SecureDocumentList({
    super.key,
    this.scope = const DocumentScopeFilter(),
  });

  /// Lead/customer scope filter.
  final DocumentScopeFilter scope;

  static String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    final kb = bytes / 1024;
    if (kb < 1024) return '${kb.toStringAsFixed(1)} KB';
    return '${(kb / 1024).toStringAsFixed(1)} MB';
  }

  Future<void> _openDoc(
    BuildContext context,
    WidgetRef ref,
    DocumentItem doc,
  ) async {
    final result = await ref
        .read(documentWorkspaceProvider(scope).notifier)
        .openDocument(doc);
    if (!context.mounted) return;
    if (result is Failure<String>) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result.error.message)),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(documentWorkspaceProvider(scope));
    final controller = ref.read(documentWorkspaceProvider(scope).notifier);

    if (state.isLoading && state.items.isEmpty) {
      return const LoadingView(message: 'Loading private documents...');
    }

    if (state.loadError != null && state.items.isEmpty) {
      return ErrorView(
        message: state.loadError!.message,
        onRetry: controller.loadDocuments,
      );
    }

    if (state.items.isEmpty) {
      return EmptyView(
        title: 'No documents uploaded',
        subtitle: 'Files uploaded here are stored privately on encrypted S3.',
        icon: Icons.folder_off_outlined,
        action: FilledButton.tonal(
          onPressed: controller.loadDocuments,
          child: const Text('Refresh'),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: controller.loadDocuments,
      child: ListView.builder(
        key: const Key('secure_document_list'),
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: state.items.length,
        itemBuilder: (context, index) {
          final doc = state.items[index];
          final isOpening = state.openingDocumentId == doc.id;
          return Card(
            key: Key('document_item_${doc.id}'),
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: CircleAvatar(
                child: Icon(
                  doc.mimeType.startsWith('image/')
                      ? Icons.image_outlined
                      : Icons.description_outlined,
                ),
              ),
              title: Text(doc.name),
              subtitle: Text(
                '${_formatBytes(doc.sizeBytes)} • ${formatIstDateTime(doc.uploadedAt)}',
              ),
              trailing: isOpening
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : IconButton(
                      key: Key('document_open_${doc.id}'),
                      tooltip: 'View with temporary signed URL',
                      onPressed: () => _openDoc(context, ref, doc),
                      icon: const Icon(Icons.open_in_new),
                    ),
              onTap: isOpening ? null : () => _openDoc(context, ref, doc),
            ),
          );
        },
      ),
    );
  }
}
