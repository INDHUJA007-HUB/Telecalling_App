/// Centralized API endpoint path constants relative to `AppConfig.apiBaseUrl`.
///
/// Paths match `contract/openapi.yaml` (`/api/v1/*`) by default and can be
/// adjusted here to map to custom backend routes without touching UI or
/// repository call sites.
abstract final class ApiEndpoints {
  // Auth & Profile
  static const String authActivate = '/auth/activate';
  static const String authLogin = '/auth/login';
  static const String authLogout = '/auth/logout';
  static const String me = '/me';
  static const String meAvailability = '/me/availability';
  static const String meToday = '/me/today';
  static const String meActivity = '/me/activity';

  // Push / FCM device token registration
  static const String fcmTokenRegister = '/me/devices';
  static const String fcmTokenRemove = '/me/devices';

  // Telephony (Exotel/Plivo via Laravel backend)
  static const String callsStart = '/calls';
  static const String callsLogs = '/calls';
  static String callDetail(String callId) => '/calls/$callId';
  static String callDisposition(String callId) => '/calls/$callId/disposition';

  // Realtime WebSocket auth
  static const String broadcastingAuth = '/broadcasting/auth';

  // Recordings / Private S3 signed URLs (Admin)
  static String recordingSignedUrl(String callId) =>
      '/admin/calls/$callId/recording';

  // Private File & Document Storage (S3-Compatible via Laravel)
  static const String documentsList = '/documents';
  static const String documentsPresignUpload = '/documents/presign-upload';
  static const String documentsUploadMultipart = '/documents';
  static String documentCompleteUpload(String documentId) =>
      '/documents/$documentId/complete';
  static String documentSignedUrl(String documentId) =>
      '/documents/$documentId/signed-url';
}
