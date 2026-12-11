import '../env.dart';

/// Environment and connectivity configuration for MY CONNECT.
///
/// Reads values from `--dart-define` via [Env] while keeping
/// `https://my-connect-api.onrender.com/api` as the default remote Render base URL
/// when `API_BASE` is omitted.
abstract final class AppConfig {
  /// Default hosted Laravel API base URL when `--dart-define=API_BASE` is not set.
  static const String defaultRenderBaseUrl =
      'https://my-connect-api.onrender.com/api';

  /// Active REST API base URL (`API_BASE` override if provided, else Render URL).
  static String get apiBaseUrl =>
      Env.apiBase.isNotEmpty ? Env.apiBase : defaultRenderBaseUrl;

  /// Active API mode (`mock` or `live`).
  static String get apiMode => Env.apiMode;

  /// Whether the app is configured to use mock repositories.
  static bool get isMock => Env.isMock;

  /// Laravel Reverb WebSocket host (`--dart-define=REVERB_HOST=...`).
  static String get reverbHost => Env.reverbHost;

  /// Laravel Reverb WebSocket port (`--dart-define=REVERB_PORT=443`).
  static int get reverbPort => Env.reverbPort;

  /// Laravel Reverb public app key (`--dart-define=REVERB_APP_KEY=...`).
  static String get reverbAppKey => Env.reverbAppKey;

  /// Whether Reverb uses TLS (`--dart-define=REVERB_TLS=true`).
  static bool get reverbUseTls => Env.reverbUseTls;
}
