import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:open_filex/open_filex.dart';

import '../../../core/errors.dart';
import '../../../core/result.dart';
import '../data/document_models.dart';
import '../data/document_repository.dart';

/// Injectable file picker callback for picking a single document.
typedef DocumentFilePicker = Future<PickedUploadFile?> Function();

/// Injectable local file opener callback wrapping [OpenFilex.open].
typedef DocumentFileOpener = Future<OpenResult> Function(
  String filePath, {
  String? mimeType,
});

/// Provider returning the active [DocumentFilePicker] (overridable in tests).
final documentFilePickerProvider = Provider<DocumentFilePicker>((ref) {
  return () async {
    final picked = await FilePicker.pickFile(
      dialogTitle: 'Select private document',
    );
    if (picked == null) {
      return null;
    }
    final localPath = picked.path;
    final bytes = localPath == null || localPath.isEmpty
        ? await picked.readAsBytes()
        : null;
    final resolvedSize =
        picked.lengthSync() ?? await picked.length() ?? bytes?.length ?? 0;
    return PickedUploadFile(
      name: picked.name,
      path: localPath,
      bytes: bytes,
      sizeBytes: resolvedSize,
      mimeType: _inferMimeType(picked.name),
    );
  };
});

/// Provider returning the active [DocumentFileOpener] (overridable in tests).
final documentFileOpenerProvider = Provider<DocumentFileOpener>((ref) {
  return (String filePath, {String? mimeType}) {
    return OpenFilex.open(filePath, type: mimeType);
  };
});

String _inferMimeType(String fileName) {
  final lower = fileName.toLowerCase();
  if (lower.endsWith('.pdf')) return 'application/pdf';
  if (lower.endsWith('.png')) return 'image/png';
  if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
  if (lower.endsWith('.txt')) return 'text/plain';
  if (lower.endsWith('.csv')) return 'text/csv';
  if (lower.endsWith('.docx')) {
    return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
  }
  return 'application/octet-stream';
}

/// Service orchestrating private S3-compatible document workflows via Laravel:
/// pre-signed upload (with multipart fallback) + temporary signed download URLs.
class DocumentService {
  /// Creates a [DocumentService].
  DocumentService(this._ref, {DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final Ref _ref;
  final DateTime Function() _clock;

  /// Lists accessible private documents, optionally scoped to a lead/customer.
  Future<Result<List<DocumentItem>>> listDocuments({
    String? leadId,
    String? customerId,
  }) {
    return _ref.read(documentRepositoryProvider).listDocuments(
          leadId: leadId,
          customerId: customerId,
        );
  }

  /// Picks a single file using `file_picker`.
  Future<PickedUploadFile?> pickFile() {
    return _ref.read(documentFilePickerProvider)();
  }

  /// Uploads [file] to private S3 via a Laravel pre-signed upload URL, falling
  /// back to Laravel multipart upload if presigning is not enabled server-side.
  Future<Result<DocumentItem>> uploadFile(
    PickedUploadFile file, {
    String? leadId,
    String? customerId,
    TransferProgressCallback? onProgress,
  }) async {
    final repo = _ref.read(documentRepositoryProvider);
    final ticketResult = await repo.presignUpload(
      file: file,
      leadId: leadId,
      customerId: customerId,
    );

    switch (ticketResult) {
      case Failure<PresignedUploadTicket>(:final error):
        final status = error.statusCode;
        if (status == 404 || status == 405 || status == 501) {
          return repo.uploadMultipart(
            file: file,
            leadId: leadId,
            customerId: customerId,
            onProgress: onProgress,
          );
        }
        return Failure<DocumentItem>(error);
      case Success<PresignedUploadTicket>(value: final ticket):
        if (ticket.uploadUrl.trim().isEmpty) {
          return const Failure<DocumentItem>(
            AppError(
              code: AppErrorCode.unknown,
              message: 'Server returned an invalid pre-signed upload URL.',
            ),
          );
        }

        final putResult = await repo.uploadToPresignedUrl(
          uploadUrl: ticket.uploadUrl,
          file: file,
          headers: ticket.headers,
          onProgress: onProgress,
        );

        if (putResult is Failure<void>) {
          return Failure<DocumentItem>(putResult.error);
        }

        final completeResult = await repo.completeUpload(ticket.documentId);
        return switch (completeResult) {
          Success<DocumentItem>(:final value) => Success<DocumentItem>(value),
          Failure<DocumentItem>(:final error) =>
            ticket.document != null && error.statusCode == 404
                ? Success<DocumentItem>(ticket.document!)
                : Failure<DocumentItem>(error),
        };
    }
  }

  /// Always requests a fresh temporary signed URL before viewing/downloading
  /// and never caches or logs it.
  Future<Result<SignedDocumentUrl>> fetchSignedUrl(String documentId) async {
    final result = await _ref
        .read(documentRepositoryProvider)
        .getSignedViewUrl(documentId);
    if (result is Success<SignedDocumentUrl>) {
      final parsed = Uri.tryParse(result.value.url);
      if (parsed == null ||
          (parsed.scheme != 'https' && parsed.scheme != 'http') ||
          parsed.host.isEmpty) {
        return const Failure<SignedDocumentUrl>(
          AppError(
            code: AppErrorCode.unknown,
            message: 'Server returned an invalid signed document URL.',
          ),
        );
      }
      if (!result.value.expiresAt.toUtc().isAfter(_clock().toUtc())) {
        return const Failure<SignedDocumentUrl>(
          AppError(
            code: AppErrorCode.unknown,
            message: 'Signed document URL has already expired. Try again.',
          ),
        );
      }
    }
    return result;
  }

  /// Requests a temporary signed URL, downloads to temp storage, and opens
  /// the file with `open_filex`.
  Future<Result<String>> openDocument(
    DocumentItem document, {
    TransferProgressCallback? onProgress,
  }) async {
    final signedResult = await fetchSignedUrl(document.id);
    if (signedResult is Failure<SignedDocumentUrl>) {
      return Failure<String>(signedResult.error);
    }

    final signedUrl = (signedResult as Success<SignedDocumentUrl>).value.url;
    final sanitizedName =
        document.name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final tempDir = Directory('${Directory.systemTemp.path}/myconnect_docs');
    if (!tempDir.existsSync()) {
      tempDir.createSync(recursive: true);
    }
    final destinationPath = '${tempDir.path}/${document.id}_$sanitizedName';

    final downloadResult = await _ref
        .read(documentRepositoryProvider)
        .downloadFromSignedUrl(
          signedUrl: signedUrl,
          destinationPath: destinationPath,
          onProgress: onProgress,
        );
    if (downloadResult is Failure<String>) {
      return downloadResult;
    }

    final localPath = (downloadResult as Success<String>).value;
    final openResult = await _ref.read(documentFileOpenerProvider)(
      localPath,
      mimeType: document.mimeType,
    );
    if (openResult.type != ResultType.done &&
        openResult.type != ResultType.noAppToOpen) {
      return Failure<String>(
        AppError(
          code: AppErrorCode.unknown,
          message: openResult.message.isNotEmpty
              ? openResult.message
              : 'Could not open ${document.name}.',
        ),
      );
    }
    return Success<String>(localPath);
  }
}

/// Global [DocumentService] provider.
final documentServiceProvider = Provider<DocumentService>((ref) {
  return DocumentService(ref);
});

/// UI state for uploading and viewing private S3 documents.
class DocumentWorkspaceState {
  /// Creates a [DocumentWorkspaceState].
  const DocumentWorkspaceState({
    this.items = const [],
    this.isLoading = false,
    this.loadError,
    this.isUploading = false,
    this.uploadProgress = 0,
    this.uploadingFileName,
    this.uploadError,
    this.pendingRetryFile,
    this.openingDocumentId,
    this.openError,
    this.lastUploadedDocument,
  });

  /// Loaded private documents.
  final List<DocumentItem> items;

  /// Whether list loading is active.
  final bool isLoading;

  /// List loading error, if any.
  final AppError? loadError;

  /// Whether an upload is currently in flight.
  final bool isUploading;

  /// Upload progress from `0.0` to `1.0`.
  final double uploadProgress;

  /// Name of the active or failed upload file.
  final String? uploadingFileName;

  /// Upload failure error, if any.
  final AppError? uploadError;

  /// File retained after failure so one tap retries the upload.
  final PickedUploadFile? pendingRetryFile;

  /// Document ID currently fetching signed URL / downloading / opening.
  final String? openingDocumentId;

  /// Document open failure, if any.
  final AppError? openError;

  /// Most recently uploaded [DocumentItem].
  final DocumentItem? lastUploadedDocument;

  /// Returns a copy with updated fields.
  DocumentWorkspaceState copyWith({
    List<DocumentItem>? items,
    bool? isLoading,
    AppError? loadError,
    bool clearLoadError = false,
    bool? isUploading,
    double? uploadProgress,
    String? uploadingFileName,
    bool clearUploadingFileName = false,
    AppError? uploadError,
    bool clearUploadError = false,
    PickedUploadFile? pendingRetryFile,
    bool clearPendingRetryFile = false,
    String? openingDocumentId,
    bool clearOpeningDocumentId = false,
    AppError? openError,
    bool clearOpenError = false,
    DocumentItem? lastUploadedDocument,
  }) {
    return DocumentWorkspaceState(
      items: items ?? this.items,
      isLoading: isLoading ?? this.isLoading,
      loadError: clearLoadError ? null : (loadError ?? this.loadError),
      isUploading: isUploading ?? this.isUploading,
      uploadProgress: uploadProgress ?? this.uploadProgress,
      uploadingFileName: clearUploadingFileName
          ? null
          : (uploadingFileName ?? this.uploadingFileName),
      uploadError: clearUploadError ? null : (uploadError ?? this.uploadError),
      pendingRetryFile: clearPendingRetryFile
          ? null
          : (pendingRetryFile ?? this.pendingRetryFile),
      openingDocumentId: clearOpeningDocumentId
          ? null
          : (openingDocumentId ?? this.openingDocumentId),
      openError: clearOpenError ? null : (openError ?? this.openError),
      lastUploadedDocument: lastUploadedDocument ?? this.lastUploadedDocument,
    );
  }
}

/// Optional filter scope passed to [DocumentWorkspaceController].
class DocumentScopeFilter {
  /// Creates a [DocumentScopeFilter].
  const DocumentScopeFilter({this.leadId, this.customerId});

  /// Optional lead ID scope.
  final String? leadId;

  /// Optional customer ID scope.
  final String? customerId;

  @override
  bool operator ==(Object other) =>
      other is DocumentScopeFilter &&
      other.leadId == leadId &&
      other.customerId == customerId;

  @override
  int get hashCode => Object.hash(leadId, customerId);
}

/// Manages private document loading, upload progress/retry, and signed opening.
class DocumentWorkspaceController extends Notifier<DocumentWorkspaceState> {
  /// Creates a [DocumentWorkspaceController] for [scope].
  DocumentWorkspaceController(this.scope);

  /// Lead/customer scope filter.
  final DocumentScopeFilter scope;

  @override
  DocumentWorkspaceState build() {
    Future.microtask(loadDocuments);
    return const DocumentWorkspaceState(isLoading: true);
  }

  /// Fetches private documents from the backend.
  Future<void> loadDocuments() async {
    state = state.copyWith(isLoading: true, clearLoadError: true);
    final result = await ref.read(documentServiceProvider).listDocuments(
          leadId: scope.leadId,
          customerId: scope.customerId,
        );
    switch (result) {
      case Success<List<DocumentItem>>(:final value):
        state = state.copyWith(
          items: value,
          isLoading: false,
          clearLoadError: true,
        );
      case Failure<List<DocumentItem>>(:final error):
        state = state.copyWith(isLoading: false, loadError: error);
    }
  }

  /// Opens the file picker and uploads the chosen file immediately.
  Future<void> pickAndUpload() async {
    final picked = await ref.read(documentServiceProvider).pickFile();
    if (picked == null) {
      return;
    }
    await uploadFile(picked);
  }

  /// Uploads [file] with incremental progress tracking and retry retention.
  Future<void> uploadFile(PickedUploadFile file) async {
    state = state.copyWith(
      isUploading: true,
      uploadProgress: 0,
      uploadingFileName: file.name,
      clearUploadError: true,
      pendingRetryFile: file,
    );

    final result = await ref.read(documentServiceProvider).uploadFile(
          file,
          leadId: scope.leadId,
          customerId: scope.customerId,
          onProgress: (progress) {
            state = state.copyWith(uploadProgress: progress);
          },
        );

    switch (result) {
      case Success<DocumentItem>(:final value):
        final updated = [
          value,
          ...state.items.where((item) => item.id != value.id),
        ];
        state = state.copyWith(
          items: updated,
          isUploading: false,
          uploadProgress: 1,
          lastUploadedDocument: value,
          clearUploadError: true,
          clearPendingRetryFile: true,
        );
      case Failure<DocumentItem>(:final error):
        state = state.copyWith(
          isUploading: false,
          uploadError: error,
          pendingRetryFile: file,
        );
    }
  }

  /// Retries the most recently failed upload.
  Future<void> retryUpload() async {
    final file = state.pendingRetryFile;
    if (file == null || state.isUploading) {
      return;
    }
    await uploadFile(file);
  }

  /// Requests a temporary signed URL, downloads to temp storage, and opens.
  Future<Result<String>> openDocument(DocumentItem doc) async {
    state = state.copyWith(
      openingDocumentId: doc.id,
      clearOpenError: true,
    );
    final result = await ref.read(documentServiceProvider).openDocument(doc);
    switch (result) {
      case Success<String>():
        state = state.copyWith(clearOpeningDocumentId: true);
      case Failure<String>(:final error):
        state = state.copyWith(
          clearOpeningDocumentId: true,
          openError: error,
        );
    }
    return result;
  }
}

/// Family provider scoping [DocumentWorkspaceController] by lead/customer.
final documentWorkspaceProvider = NotifierProvider.autoDispose.family<
    DocumentWorkspaceController, DocumentWorkspaceState, DocumentScopeFilter>(
  DocumentWorkspaceController.new,
);
