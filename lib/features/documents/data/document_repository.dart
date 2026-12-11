import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_endpoints.dart';
import '../../../core/config/app_config.dart';
import '../../../core/errors.dart';
import '../../../core/result.dart';
import '../../../data/api/dio_client.dart';
import '../../../data/providers.dart';
import '../../auth/application/auth_controller.dart';
import 'document_models.dart';

/// Callback reporting upload/download byte progress (`0.0` to `1.0`).
typedef TransferProgressCallback = void Function(double progress);

/// Repository handling private S3-compatible document listing, pre-signed or
/// multipart uploads, and short-lived signed download URLs through Laravel.
abstract interface class DocumentRepository {
  /// Lists private documents accessible to the signed-in employee.
  Future<Result<List<DocumentItem>>> listDocuments({
    String? leadId,
    String? customerId,
  });

  /// Requests a pre-signed S3 upload URL from Laravel.
  Future<Result<PresignedUploadTicket>> presignUpload({
    required PickedUploadFile file,
    String? leadId,
    String? customerId,
  });

  /// Uploads raw file bytes directly to the S3 pre-signed URL without attaching
  /// Laravel Bearer auth headers.
  Future<Result<void>> uploadToPresignedUrl({
    required String uploadUrl,
    required PickedUploadFile file,
    Map<String, String> headers = const <String, String>{},
    TransferProgressCallback? onProgress,
  });

  /// Confirms completion of a pre-signed direct-to-S3 upload with Laravel.
  Future<Result<DocumentItem>> completeUpload(String documentId);

  /// Fallback multipart upload directly to Laravel (`POST /documents`).
  Future<Result<DocumentItem>> uploadMultipart({
    required PickedUploadFile file,
    String? leadId,
    String? customerId,
    TransferProgressCallback? onProgress,
  });

  /// Requests a short-lived signed URL for viewing/downloading a private file.
  Future<Result<SignedDocumentUrl>> getSignedViewUrl(String documentId);

  /// Downloads bytes from a temporary signed URL to [destinationPath].
  Future<Result<String>> downloadFromSignedUrl({
    required String signedUrl,
    required String destinationPath,
    TransferProgressCallback? onProgress,
  });
}

/// Authenticated Laravel API [Dio] client rooted at [AppConfig.apiBaseUrl].
final documentApiDioProvider = Provider<Dio>((ref) {
  return createDio(
    sessionStore: ref.watch(sessionStoreProvider),
    baseUrl: AppConfig.apiBaseUrl,
    onUnauthenticated: () =>
        ref.read(authControllerProvider.notifier).handleSessionExpired(),
  );
});

/// Plain [Dio] client with no Authorization header for external S3 signed URLs.
final s3TransferDioProvider = Provider<Dio>((ref) {
  return Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 20),
      receiveTimeout: const Duration(seconds: 60),
      sendTimeout: const Duration(seconds: 60),
    ),
  );
});

/// Provider returning [MockDocumentRepository] in mock mode or
/// [LiveDocumentRepository] in live mode.
final documentRepositoryProvider = Provider<DocumentRepository>((ref) {
  if (AppConfig.isMock) {
    return MockDocumentRepository();
  }
  return LiveDocumentRepository(
    apiDio: ref.watch(documentApiDioProvider),
    transferDio: ref.watch(s3TransferDioProvider),
  );
});

/// Live Laravel + S3 pre-signed implementation of [DocumentRepository].
class LiveDocumentRepository implements DocumentRepository {
  /// Creates a [LiveDocumentRepository].
  const LiveDocumentRepository({
    required this.apiDio,
    required this.transferDio,
  });

  /// Authenticated Laravel API Dio client.
  final Dio apiDio;

  /// Plain Dio client for direct S3 pre-signed URLs.
  final Dio transferDio;

  @override
  Future<Result<List<DocumentItem>>> listDocuments({
    String? leadId,
    String? customerId,
  }) =>
      runApiCall(() async {
        final response = await apiDio.get<dynamic>(
          ApiEndpoints.documentsList,
          queryParameters: {
            if (leadId != null && leadId.isNotEmpty) 'lead_id': leadId,
            if (customerId != null && customerId.isNotEmpty)
              'customer_id': customerId,
          },
        );
        final payload = response.data;
        final rawList = payload is Map<String, dynamic>
            ? (payload['data'] as List<dynamic>? ?? const [])
            : (payload is List<dynamic> ? payload : const []);
        return [
          for (final item in rawList)
            if (item is Map<String, dynamic>) DocumentItem.fromJson(item),
        ];
      });

  @override
  Future<Result<PresignedUploadTicket>> presignUpload({
    required PickedUploadFile file,
    String? leadId,
    String? customerId,
  }) =>
      runApiCall(() async {
        final response = await apiDio.post<dynamic>(
          ApiEndpoints.documentsPresignUpload,
          data: {
            'file_name': file.name,
            'mime_type': file.mimeType,
            'size_bytes': file.sizeBytes,
            if (leadId != null && leadId.isNotEmpty) 'lead_id': leadId,
            if (customerId != null && customerId.isNotEmpty)
              'customer_id': customerId,
          },
        );
        final map = _unwrapDataMap(response.data);
        return PresignedUploadTicket.fromJson(map);
      });

  @override
  Future<Result<void>> uploadToPresignedUrl({
    required String uploadUrl,
    required PickedUploadFile file,
    Map<String, String> headers = const <String, String>{},
    TransferProgressCallback? onProgress,
  }) =>
      runApiCall(() async {
        final data = await _resolveFileBytes(file);
        await transferDio.put<void>(
          uploadUrl,
          data: Stream.fromIterable([data]),
          options: Options(
            headers: {
              'Content-Type': file.mimeType,
              'Content-Length': data.length,
              ...headers,
            },
          ),
          onSendProgress: (sent, total) {
            final expected = total > 0 ? total : data.length;
            if (expected > 0) {
              onProgress?.call((sent / expected).clamp(0.0, 1.0));
            }
          },
        );
      });

  @override
  Future<Result<DocumentItem>> completeUpload(String documentId) =>
      runApiCall(() async {
        final response = await apiDio.post<dynamic>(
          ApiEndpoints.documentCompleteUpload(documentId),
        );
        return DocumentItem.fromJson(_unwrapDataMap(response.data));
      });

  @override
  Future<Result<DocumentItem>> uploadMultipart({
    required PickedUploadFile file,
    String? leadId,
    String? customerId,
    TransferProgressCallback? onProgress,
  }) =>
      runApiCall(() async {
        final multipartFile = file.bytes != null
            ? MultipartFile.fromBytes(file.bytes!, filename: file.name)
            : await MultipartFile.fromFile(file.path!, filename: file.name);
        final formData = FormData.fromMap({
          'file': multipartFile,
          if (leadId != null && leadId.isNotEmpty) 'lead_id': leadId,
          if (customerId != null && customerId.isNotEmpty)
            'customer_id': customerId,
        });
        final response = await apiDio.post<dynamic>(
          ApiEndpoints.documentsUploadMultipart,
          data: formData,
          options: Options(contentType: 'multipart/form-data'),
          onSendProgress: (sent, total) {
            final expected = total > 0 ? total : file.sizeBytes;
            if (expected > 0) {
              onProgress?.call((sent / expected).clamp(0.0, 1.0));
            }
          },
        );
        return DocumentItem.fromJson(_unwrapDataMap(response.data));
      });

  @override
  Future<Result<SignedDocumentUrl>> getSignedViewUrl(String documentId) =>
      runApiCall(() async {
        final response = await apiDio.get<dynamic>(
          ApiEndpoints.documentSignedUrl(documentId),
        );
        return SignedDocumentUrl.fromJson(_unwrapDataMap(response.data));
      });

  @override
  Future<Result<String>> downloadFromSignedUrl({
    required String signedUrl,
    required String destinationPath,
    TransferProgressCallback? onProgress,
  }) =>
      runApiCall(() async {
        await transferDio.download(
          signedUrl,
          destinationPath,
          onReceiveProgress: (received, total) {
            if (total > 0) {
              onProgress?.call((received / total).clamp(0.0, 1.0));
            }
          },
        );
        return destinationPath;
      });

  static Map<String, dynamic> _unwrapDataMap(dynamic raw) {
    if (raw is Map<String, dynamic>) {
      final inner = raw['data'];
      if (inner is Map<String, dynamic>) {
        return inner;
      }
      return raw;
    }
    throw const AppError(
      code: AppErrorCode.unknown,
      message: 'Unexpected server response for document operation.',
    );
  }

  static Future<List<int>> _resolveFileBytes(PickedUploadFile file) async {
    if (file.bytes != null) {
      return file.bytes!;
    }
    if (file.path != null && file.path!.isNotEmpty) {
      return File(file.path!).readAsBytes();
    }
    throw const AppError(
      code: AppErrorCode.validationFailed,
      message: 'Selected file data is unavailable.',
    );
  }
}

/// Synthetic in-memory [DocumentRepository] used in `API_MODE=mock`.
class MockDocumentRepository implements DocumentRepository {
  /// Creates a [MockDocumentRepository] with realistic sample records.
  MockDocumentRepository()
      : _items = [
          DocumentItem(
            id: 'doc_101',
            name: 'Enterprise_Proposal_Q4.pdf',
            mimeType: 'application/pdf',
            sizeBytes: 428120,
            uploadedAt: DateTime.now().toUtc().subtract(const Duration(hours: 3)),
            leadId: 'lead_101',
            storageKey: 'private/branch_1/docs/doc_101.pdf',
          ),
          DocumentItem(
            id: 'doc_102',
            name: 'Customer_KYC_Verification.png',
            mimeType: 'image/png',
            sizeBytes: 185400,
            uploadedAt: DateTime.now().toUtc().subtract(const Duration(days: 1)),
            customerId: 'cust_201',
            storageKey: 'private/branch_1/docs/doc_102.png',
          ),
        ];

  final List<DocumentItem> _items;
  final Map<String, DocumentItem> _pendingUploads = {};
  int _nextId = 103;

  @override
  Future<Result<List<DocumentItem>>> listDocuments({
    String? leadId,
    String? customerId,
  }) async {
    final filtered = _items.where((doc) {
      if (leadId != null && leadId.isNotEmpty && doc.leadId != leadId) {
        return false;
      }
      if (customerId != null &&
          customerId.isNotEmpty &&
          doc.customerId != customerId) {
        return false;
      }
      return true;
    }).toList();
    return Success(filtered);
  }

  @override
  Future<Result<PresignedUploadTicket>> presignUpload({
    required PickedUploadFile file,
    String? leadId,
    String? customerId,
  }) async {
    final id = 'doc_${_nextId++}';
    final created = DocumentItem(
      id: id,
      name: file.name,
      mimeType: file.mimeType,
      sizeBytes: file.sizeBytes,
      uploadedAt: DateTime.now().toUtc(),
      leadId: leadId,
      customerId: customerId,
      storageKey: 'private/branch_1/docs/$id-${file.name}',
    );
    _pendingUploads[id] = created;
    return Success(
      PresignedUploadTicket(
        documentId: id,
        uploadUrl: 'https://s3.ap-south-1.amazonaws.com/mock-private/$id',
        headers: {'Content-Type': file.mimeType},
        storageKey: created.storageKey,
        document: created,
      ),
    );
  }

  @override
  Future<Result<void>> uploadToPresignedUrl({
    required String uploadUrl,
    required PickedUploadFile file,
    Map<String, String> headers = const <String, String>{},
    TransferProgressCallback? onProgress,
  }) async {
    onProgress?.call(0.35);
    onProgress?.call(0.75);
    onProgress?.call(1.0);
    return const Success(null);
  }

  @override
  Future<Result<DocumentItem>> completeUpload(String documentId) async {
    final doc =
        _pendingUploads.remove(documentId) ??
        DocumentItem(
          id: documentId,
          name: 'Uploaded_$documentId.pdf',
          mimeType: 'application/pdf',
          sizeBytes: 1024,
          uploadedAt: DateTime.now().toUtc(),
          storageKey: 'private/branch_1/docs/$documentId.pdf',
        );
    _items.insert(0, doc);
    return Success(doc);
  }

  @override
  Future<Result<DocumentItem>> uploadMultipart({
    required PickedUploadFile file,
    String? leadId,
    String? customerId,
    TransferProgressCallback? onProgress,
  }) async {
    onProgress?.call(0.5);
    onProgress?.call(1.0);
    final id = 'doc_${_nextId++}';
    final doc = DocumentItem(
      id: id,
      name: file.name,
      mimeType: file.mimeType,
      sizeBytes: file.sizeBytes,
      uploadedAt: DateTime.now().toUtc(),
      leadId: leadId,
      customerId: customerId,
      storageKey: 'private/branch_1/docs/$id-${file.name}',
    );
    _items.insert(0, doc);
    return Success(doc);
  }

  @override
  Future<Result<SignedDocumentUrl>> getSignedViewUrl(String documentId) async {
    return Success(
      SignedDocumentUrl(
        url:
            'https://s3.ap-south-1.amazonaws.com/mock-private/$documentId?X-Amz-Expires=300',
        expiresAt: DateTime.now().toUtc().add(const Duration(minutes: 5)),
      ),
    );
  }

  @override
  Future<Result<String>> downloadFromSignedUrl({
    required String signedUrl,
    required String destinationPath,
    TransferProgressCallback? onProgress,
  }) async {
    onProgress?.call(1.0);
    final target = File(destinationPath);
    await target.writeAsBytes(const [37, 80, 68, 70, 45, 49, 46, 52]); // %PDF-1.4
    return Success(destinationPath);
  }
}
