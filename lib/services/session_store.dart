import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Storage abstraction for the Sanctum bearer token and minimal profile ID.
abstract interface class SessionStore {
  /// Reads the stored bearer token, or `null` if signed out.
  Future<String?> readToken();

  /// Reads the stored employee profile ID, or `null` if signed out.
  Future<String?> readProfileId();

  /// Persists the active session token and profile ID.
  Future<void> saveSession({
    required String token,
    required String profileId,
  });

  /// Clears all persisted session credentials.
  Future<void> clear();
}

/// [SessionStore] backed by `flutter_secure_storage`.
class SecureSessionStore implements SessionStore {
  /// Creates a [SecureSessionStore].
  SecureSessionStore({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  static const _tokenKey = 'myconnect_auth_token';
  static const _profileIdKey = 'myconnect_profile_id';

  final FlutterSecureStorage _storage;

  @override
  Future<String?> readToken() => _storage.read(key: _tokenKey);

  @override
  Future<String?> readProfileId() => _storage.read(key: _profileIdKey);

  @override
  Future<void> saveSession({
    required String token,
    required String profileId,
  }) async {
    await _storage.write(key: _tokenKey, value: token);
    await _storage.write(key: _profileIdKey, value: profileId);
  }

  @override
  Future<void> clear() async {
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _profileIdKey);
  }
}

/// In-memory [SessionStore] useful for unit tests and mock sessions.
class MemorySessionStore implements SessionStore {
  String? _token;
  String? _profileId;

  @override
  Future<String?> readToken() async => _token;

  @override
  Future<String?> readProfileId() async => _profileId;

  @override
  Future<void> saveSession({
    required String token,
    required String profileId,
  }) async {
    _token = token;
    _profileId = profileId;
  }

  @override
  Future<void> clear() async {
    _token = null;
    _profileId = null;
  }
}
