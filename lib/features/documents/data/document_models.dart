import 'dart:typed_data';

/// Platform-agnostic descriptor for a file selected to upload.
class PickedUploadFile {
  /// Creates a [PickedUploadFile].
  const PickedUploadFile({
    required this.name,
    this.path,
    this.bytes,
    required this.sizeBytes,
    this.mimeType = 'application/octet-stream',
  });

  /// Original file name including extension.
  final String name;

  /// Local file system path when available (Android / desktop).
  final String? path;

  /// Raw file bytes when loaded in memory or on web.
  final Uint8List? bytes;

  /// File size in bytes.
  final int sizeBytes;

  /// MIME type sent during upload signing / multipart upload.
  final String mimeType;
}

/// Metadata for a private document stored behind S3-compatible storage.
class DocumentItem {
  /// Creates a [DocumentItem].
  const DocumentItem({
    required this.id,
    required this.name,
    required this.mimeType,
    required this.sizeBytes,
    required this.uploadedAt,
    this.leadId,
    this.customerId,
    this.storageKey,
  });

  /// Parses a [DocumentItem] from a Laravel JSON response map.
  factory DocumentItem.fromJson(Map<String, dynamic> json) {
    final rawDate =
        json['uploaded_at']?.toString() ?? json['created_at']?.toString();
    return DocumentItem(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ??
          json['original_name']?.toString() ??
          'Document',
      mimeType: json['mime_type']?.toString() ?? 'application/octet-stream',
      sizeBytes: (json['size_bytes'] as num?)?.toInt() ??
          (json['size'] as num?)?.toInt() ??
          0,
      uploadedAt: (rawDate != null ? DateTime.tryParse(rawDate) : null) ??
          DateTime.now().toUtc(),
      leadId: json['lead_id']?.toString(),
      customerId: json['customer_id']?.toString(),
      storageKey: json['storage_key']?.toString() ?? json['key']?.toString(),
    );
  }

  /// Unique backend document ID.
  final String id;

  /// Human-readable file name.
  final String name;

  /// Content MIME type.
  final String mimeType;

  /// File size in bytes.
  final int sizeBytes;

  /// UTC upload timestamp.
  final DateTime uploadedAt;

  /// Associated lead ID, if scoped to a lead.
  final String? leadId;

  /// Associated customer ID, if scoped to a customer.
  final String? customerId;

  /// Private S3 object key (never a public URL).
  final String? storageKey;
}

/// Pre-signed S3 upload ticket issued by Laravel.
class PresignedUploadTicket {
  /// Creates a [PresignedUploadTicket].
  const PresignedUploadTicket({
    required this.documentId,
    required this.uploadUrl,
    this.headers = const <String, String>{},
    this.storageKey,
    this.document,
  });

  /// Parses a [PresignedUploadTicket] from JSON.
  factory PresignedUploadTicket.fromJson(Map<String, dynamic> json) {
    final rawHeaders = json['headers'];
    final headers = <String, String>{};
    if (rawHeaders is Map) {
      for (final entry in rawHeaders.entries) {
        headers[entry.key.toString()] = entry.value.toString();
      }
    }
    final rawDoc = json['document'];
    return PresignedUploadTicket(
      documentId: (json['document_id'] ?? json['id'] ?? '').toString(),
      uploadUrl: (json['upload_url'] ?? json['url'] ?? '').toString(),
      headers: headers,
      storageKey: (json['storage_key'] ?? json['key'])?.toString(),
      document: rawDoc is Map<String, dynamic>
          ? DocumentItem.fromJson(rawDoc)
          : null,
    );
  }

  /// Newly created backend document record ID.
  final String documentId;

  /// Short-lived pre-signed S3 PUT URL.
  final String uploadUrl;

  /// Required HTTP headers to include with the PUT upload (e.g. `Content-Type`).
  final Map<String, String> headers;

  /// Private object key assigned by Laravel.
  final String? storageKey;

  /// Optional full document payload returned eagerly.
  final DocumentItem? document;
}

/// Temporary signed read/download URL issued by `GET /documents/{id}/signed-url`.
class SignedDocumentUrl {
  /// Creates a [SignedDocumentUrl].
  const SignedDocumentUrl({
    required this.url,
    required this.expiresAt,
  });

  /// Parses a [SignedDocumentUrl] from JSON.
  factory SignedDocumentUrl.fromJson(Map<String, dynamic> json) {
    final rawExpires = json['expires_at']?.toString();
    return SignedDocumentUrl(
      url: (json['url'] ?? json['signed_url'] ?? '').toString(),
      expiresAt: (rawExpires != null ? DateTime.tryParse(rawExpires) : null) ??
          DateTime.now().toUtc().add(const Duration(minutes: 5)),
    );
  }

  /// Temporary pre-signed GET URL.
  final String url;

  /// UTC expiration timestamp.
  final DateTime expiresAt;
}
