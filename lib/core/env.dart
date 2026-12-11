/// Compile-time environment configuration passed via `--dart-define`.
abstract final class Env {
  /// API mode (`mock` by default, or `live`).
  static const String apiMode = String.fromEnvironment(
    'API_MODE',
    defaultValue: 'mock',
  );

  /// Base URL for the backend API (empty when not provided).
  static const String apiBase = String.fromEnvironment(
    'API_BASE',
    defaultValue: '',
  );

  /// Reverb / Pusher application key (`REVERB_APP_KEY`).
  static const String reverbAppKey = String.fromEnvironment(
    'REVERB_APP_KEY',
    defaultValue: '',
  );

  /// Reverb host (`REVERB_HOST`).
  static const String reverbHost = String.fromEnvironment(
    'REVERB_HOST',
    defaultValue: '',
  );

  /// Reverb port (`REVERB_PORT`, default `443`).
  static const int reverbPort = int.fromEnvironment(
    'REVERB_PORT',
    defaultValue: 443,
  );

  /// Whether Reverb uses TLS (`REVERB_TLS`, default `true`).
  static const bool reverbUseTls = bool.fromEnvironment(
    'REVERB_TLS',
    defaultValue: true,
  );

  /// Whether the app is configured to use mock data.
  static bool get isMock => apiMode == 'mock';
}
