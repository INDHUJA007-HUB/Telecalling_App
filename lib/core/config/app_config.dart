/// Single source of truth for compile-time configuration read via
/// `--dart-define` or `--dart-define-from-file=env/dev.json`.
abstract final class AppConfig {
  /// Execution mode: `'mock'` (default) or `'live'`.
  static const String apiMode = String.fromEnvironment(
    'API_MODE',
    defaultValue: 'mock',
  );

  /// Backend API base URL ending in `/api/v1` (required in `'live'` mode).
  static const String apiBase = String.fromEnvironment(
    'API_BASE',
    defaultValue: '',
  );

  /// Laravel Reverb WebSocket host (`REVERB_HOST`).
  static const String reverbHost = String.fromEnvironment(
    'REVERB_HOST',
    defaultValue: '',
  );

  /// Laravel Reverb WebSocket port (`REVERB_PORT`, default `443`).
  static const int reverbPort = int.fromEnvironment(
    'REVERB_PORT',
    defaultValue: 443,
  );

  /// Laravel Reverb public application key (`REVERB_APP_KEY`).
  static const String reverbAppKey = String.fromEnvironment(
    'REVERB_APP_KEY',
    defaultValue: '',
  );

  /// Whether Reverb uses TLS (`REVERB_TLS`, default `true`).
  static const bool reverbTls = bool.fromEnvironment(
    'REVERB_TLS',
    defaultValue: true,
  );

  /// Feature flag enabling private S3 documents UI in live mode (`ENABLE_DOCUMENTS`, default `false`).
  static const bool enableDocuments = bool.fromEnvironment(
    'ENABLE_DOCUMENTS',
    defaultValue: false,
  );

  /// Alias matching existing Reverb WebSocket client callers.
  static bool get reverbUseTls => reverbTls;

  /// Whether the app is running with local synthetic mock repositories.
  static bool get isMock => apiMode.trim().toLowerCase() == 'mock';

  /// Whether the app is running against the live Laravel backend.
  static bool get isLive => !isMock;

  /// Whether Private Documents is enabled (always enabled in mock mode; gated
  /// by `ENABLE_DOCUMENTS` in live mode because backend routes are not shipped).
  static bool get isDocumentsEnabled => isMock || enableDocuments;

  /// Normalized API base URL with trailing slashes stripped.
  ///
  /// Throws [StateError] if called in live mode while [liveConfigError] is
  /// non-null, preventing silent fallback to placeholder or mock hosts.
  static String get apiBaseUrl {
    final normalized = _stripTrailingSlashes(apiBase);
    if (isLive) {
      final error = liveConfigError;
      if (error != null) {
        throw StateError(error);
      }
    }
    return normalized;
  }

  /// Host portion of [apiBase] for safe debug display (empty if unset/invalid).
  static String get apiBaseHost {
    final uri = Uri.tryParse(_stripTrailingSlashes(apiBase));
    return uri?.host ?? '';
  }

  /// Validates live-mode configuration, returning a user-facing error message
  /// when `API_MODE=live` lacks a valid `/api/v1` `API_BASE`, or `null` if OK.
  static String? get liveConfigError => validateLiveConfig();

  /// Pure validation helper (parameterized for unit tests).
  static String? validateLiveConfig({
    String? modeOverride,
    String? apiBaseOverride,
  }) {
    final mode = (modeOverride ?? apiMode).trim().toLowerCase();
    if (mode == 'mock') {
      return null;
    }
    if (mode != 'live') {
      return 'Unsupported API_MODE "$mode". Expected "mock" or "live".';
    }

    final normalized = _stripTrailingSlashes(apiBaseOverride ?? apiBase);
    if (normalized.isEmpty) {
      return 'API_BASE is required when API_MODE=live.\n'
          'Run with --dart-define-from-file=env/dev.json (see env/dev.example.json).';
    }

    final uri = Uri.tryParse(normalized);
    if (uri == null ||
        !uri.hasScheme ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty) {
      return 'Invalid API_BASE "$normalized". Expected http(s)://<host>/api/v1.';
    }

    final lowerHost = uri.host.toLowerCase();
    final lowerAll = normalized.toLowerCase();
    const placeholders = [
      'staging.example.com',
      'example.com',
      'your-domain',
      'placeholder',
      '<',
      '>',
    ];
    for (final marker in placeholders) {
      if (lowerHost.contains(marker) || lowerAll.contains(marker)) {
        return 'API_BASE still uses a placeholder ($marker). Set your real backend URL ending in /api/v1.';
      }
    }

    if (!uri.path.endsWith('/api/v1')) {
      return 'API_BASE "$normalized" must end with /api/v1 (matching Laravel routes/api.php).';
    }

    return null;
  }

  static String _stripTrailingSlashes(String value) =>
      value.trim().replaceAll(RegExp(r'/+$'), '');
}
