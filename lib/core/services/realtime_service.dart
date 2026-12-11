import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../features/activity/application/activity_controller.dart';
import '../../features/calls/application/pending_outcome_controller.dart';
import '../../features/followups/application/followups_controller.dart';
import '../../features/inbound/application/inbound_controller.dart';
import '../../features/leads/application/leads_controller.dart';
import '../../features/today/application/today_controller.dart';
import '../config/app_config.dart';

/// Live Reverb WebSocket connection lifecycle state.
enum RealtimeConnectionStatus {
  /// Not actively attempting a WebSocket connection (or in mock mode).
  disconnected,

  /// Opening initial WebSocket handshake & channel authorizations.
  connecting,

  /// Connected and subscribed to Reverb private channels.
  connected,

  /// Socket dropped; automatic exponential backoff retry scheduled.
  reconnecting,

  /// Reconnect attempts hit backoff ceiling or network unavailable.
  offline,
}

/// Parsed realtime event received from Laravel Reverb over the Pusher protocol.
class RealtimeEvent {
  /// Creates a [RealtimeEvent].
  const RealtimeEvent({
    required this.eventName,
    this.channelName,
    this.rawData,
    this.payload,
  });

  /// Event name (e.g. `call.updated`, `lead.assigned`, `follow_up.changed`).
  final String eventName;

  /// Source channel name (e.g. `private-employee.4`).
  final String? channelName;

  /// Raw string or decoded JSON payload from the WebSocket frame.
  final String? rawData;

  /// Decoded JSON map if [rawData] was a JSON object.
  final Map<String, dynamic>? payload;
}

/// Derives the `POST /broadcasting/auth` URL from [apiBase].
String broadcastingAuthUrl(String apiBase) {
  final trimmed = apiBase.trim().replaceAll(RegExp(r'/+$'), '');
  if (trimmed.isEmpty) {
    return '';
  }
  final uri = Uri.tryParse(trimmed);
  if (uri == null || !uri.hasScheme || uri.authority.isEmpty) {
    return '$trimmed/broadcasting/auth';
  }
  return '${uri.scheme}://${uri.authority}/broadcasting/auth';
}

/// Builds the Laravel Reverb Pusher-v7 WebSocket endpoint [Uri].
Uri buildReverbWebSocketUri({
  required String host,
  required int port,
  required String appKey,
  required bool useTls,
}) {
  return Uri(
    scheme: useTls ? 'wss' : 'ws',
    host: host.trim(),
    port: port,
    path: '/app/${Uri.encodeComponent(appKey.trim())}',
    queryParameters: const {
      'protocol': '7',
      'client': 'dart',
      'version': '1.0.0',
      'flash': 'false',
    },
  );
}

/// Extracts `id` from a Reverb/Pusher event JSON payload (`{ "id": "..." }`).
String? parseRealtimeEventId(String? rawData) {
  if (rawData == null || rawData.trim().isEmpty) {
    return null;
  }
  try {
    final decoded = jsonDecode(rawData);
    if (decoded is Map) {
      final id = decoded['id']?.toString().trim();
      if (id != null && id.isNotEmpty) {
        return id;
      }
    }
  } catch (_) {
    // Ignore malformed event payloads; REST re-sync remains authoritative.
  }
  return null;
}

/// Optional factory hook for opening WebSockets (overridable in tests).
typedef WebSocketConnector = Future<WebSocket> Function(Uri uri);

/// Laravel Reverb realtime client implementing the Pusher v7 WebSocket protocol.
///
/// Active in `API_MODE=live` when Reverb host & app key are configured; a safe
/// no-op in `mock` mode. Authorizes private/presence channels through Sanctum
/// `POST /broadcasting/auth` and exposes incoming events via [eventStream].
class RealtimeService {
  /// Creates a [RealtimeService].
  RealtimeService(
    this._ref, {
    WebSocketConnector? webSocketConnector,
    this.authDio,
    this.isConfiguredOverride,
    this.disconnectBannerDelay = const Duration(seconds: 4),
    Random? random,
    this.apiBaseOverride,
  })  : _webSocketConnector =
            webSocketConnector ?? ((uri) => WebSocket.connect(uri.toString())),
        _random = random ?? Random();

  final Ref _ref;
  final WebSocketConnector _webSocketConnector;
  final Random _random;

  /// Optional test override for whether Reverb connection prerequisites exist.
  final bool? isConfiguredOverride;

  /// Optional test override for deriving the `/broadcasting/auth` URL.
  final String? apiBaseOverride;

  /// Delay before surfacing [RealtimeConnectionBanner] on socket drop so brief
  /// network handoffs do not flash the offline banner.
  final Duration disconnectBannerDelay;

  /// Optional [Dio] override used when authorizing private channels.
  final Dio? authDio;
  final StreamController<RealtimeEvent> _eventController =
      StreamController<RealtimeEvent>.broadcast();
  final StreamController<RealtimeConnectionStatus> _statusController =
      StreamController<RealtimeConnectionStatus>.broadcast();

  final Set<String> _channels = <String>{};
  WebSocket? _socket;
  StreamSubscription<dynamic>? _socketSub;
  Timer? _pingTimer;
  Timer? _reconnectTimer;
  Timer? _bannerDelayTimer;

  bool _isConnected = false;
  bool _shouldStayConnected = false;
  bool _hasConnectedOnce = false;
  String? _activeUserId;
  String? _socketId;
  int _reconnectAttempt = 0;
  RealtimeConnectionStatus _connectionStatus =
      RealtimeConnectionStatus.disconnected;

  /// Broadcast stream of parsed Reverb channel events.
  Stream<RealtimeEvent> get eventStream => _eventController.stream;

  /// Broadcast stream of [RealtimeConnectionStatus] transitions.
  Stream<RealtimeConnectionStatus> get statusStream =>
      _statusController.stream;

  /// Current [RealtimeConnectionStatus].
  RealtimeConnectionStatus get connectionStatus => _connectionStatus;

  void _setStatus(RealtimeConnectionStatus next) {
    if (_connectionStatus == next) {
      return;
    }
    _connectionStatus = next;
    if (!_statusController.isClosed) {
      _statusController.add(next);
    }
  }

  /// Overrides connection status in widget tests to verify offline UI states.
  void debugEmitStatus(RealtimeConnectionStatus status) => _setStatus(status);

  /// Whether a Reverb socket session is currently established.
  bool get isConnected => _isConnected;

  bool get _isConfigured =>
      isConfiguredOverride ??
      (!AppConfig.isMock &&
          AppConfig.reverbAppKey.isNotEmpty &&
          AppConfig.reverbHost.isNotEmpty &&
          AppConfig.apiBaseUrl.isNotEmpty);

  /// Connects and subscribes to `private-employee.{userId}` in live mode.
  Future<void> connect(String userId) async {
    if (!_isConfigured || userId.isEmpty) {
      if (kDebugMode) {
        debugPrint(
          '[REALTIME] connect skipped (mock=${AppConfig.isMock}, host=${AppConfig.reverbHost.isNotEmpty}, key=${AppConfig.reverbAppKey.isNotEmpty})',
        );
      }
      return;
    }
    if (_isConnected && _activeUserId == userId) {
      return;
    }

    _activeUserId = userId;
    _channels.add('private-employee.$userId');
    _shouldStayConnected = true;
    _reconnectTimer?.cancel();
    _setStatus(RealtimeConnectionStatus.connecting);
    if (kDebugMode) {
      debugPrint(
        '[REALTIME] connecting private-employee.$userId -> ${AppConfig.reverbUseTls ? 'wss' : 'ws'}://${AppConfig.reverbHost}:${AppConfig.reverbPort}',
      );
    }

    await _openSocket();
  }

  /// Cancels backoff wait and retries the Reverb socket connection immediately.
  Future<void> retryNow() async {
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _reconnectAttempt = 0;
    if (_activeUserId == null || _activeUserId!.isEmpty || !_isConfigured) {
      return;
    }
    _shouldStayConnected = true;
    _setStatus(RealtimeConnectionStatus.connecting);
    await _openSocket();
  }

  /// Subscribes to an additional Reverb channel (e.g., `private-team.1`).
  Future<void> subscribe(String channelName) async {
    final trimmed = channelName.trim();
    if (trimmed.isEmpty) {
      return;
    }
    _channels.add(trimmed);
    if (_isConnected && _socketId != null) {
      await _subscribeChannel(trimmed);
    }
  }

  /// Unsubscribes from [channelName].
  Future<void> unsubscribe(String channelName) async {
    final trimmed = channelName.trim();
    _channels.remove(trimmed);
    if (_isConnected && _socket != null) {
      _sendFrame('pusher:unsubscribe', {'channel': trimmed});
    }
  }

  /// Disconnects from Reverb (called on logout and when backgrounded > 30s).
  Future<void> disconnect({bool clearSessionState = false}) async {
    _shouldStayConnected = false;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _bannerDelayTimer?.cancel();
    _bannerDelayTimer = null;
    _pingTimer?.cancel();
    _pingTimer = null;
    if (clearSessionState) {
      _activeUserId = null;
      _hasConnectedOnce = false;
      _reconnectAttempt = 0;
      _channels.clear();
    }
    await _closeSocket();
    _setStatus(RealtimeConnectionStatus.disconnected);
    if (kDebugMode) {
      debugPrint('[REALTIME] disconnected');
    }
  }

  /// Re-syncs Today and pending outcome state after a socket reconnect.
  void resyncAfterReconnect() {
    _ref.invalidate(todayControllerProvider);
    _ref.read(pendingOutcomeControllerProvider.notifier).checkPending();
  }

  /// Emits [eventName] on [eventStream] and invalidates matching REST providers.
  void handleEvent({
    required String eventName,
    String? channelName,
    String? data,
  }) {
    Map<String, dynamic>? parsedMap;
    if (data != null && data.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(data);
        if (decoded is Map) {
          parsedMap = Map<String, dynamic>.from(decoded);
        }
      } catch (_) {
        // Non-JSON payload kept as rawData.
      }
    }

    if (!_eventController.isClosed) {
      _eventController.add(
        RealtimeEvent(
          eventName: eventName,
          channelName: channelName,
          rawData: data,
          payload: parsedMap,
        ),
      );
    }

    final id = parseRealtimeEventId(data);
    if (kDebugMode) {
      debugPrint(
        '[REALTIME] event=$eventName channel=${channelName ?? 'unknown'} id=${id ?? 'none'}',
      );
    }
    switch (eventName) {
      case 'call.updated':
        _ref.invalidate(todayControllerProvider);
        _ref.invalidate(activityControllerProvider);
      case 'call.disposition_required':
        _ref.invalidate(todayControllerProvider);
        _ref.read(pendingOutcomeControllerProvider.notifier).checkPending();
      case 'follow_up.changed':
        _ref.invalidate(todayControllerProvider);
        _ref.invalidate(followUpsControllerProvider);
        if (id != null) {
          _ref.invalidate(followUpDetailProvider(id));
        }
      case 'lead.assigned':
        _ref.invalidate(todayControllerProvider);
        _ref.invalidate(leadsControllerProvider);
        if (id != null) {
          _ref.invalidate(leadDetailProvider(id));
        }
      case 'inbound.alert':
        _ref.invalidate(todayControllerProvider);
        if (id != null) {
          _ref.invalidate(inboundAlertControllerProvider(id));
        }
    }
  }

  Future<void> _openSocket() async {
    await _closeSocket();
    final uri = buildReverbWebSocketUri(
      host: AppConfig.reverbHost,
      port: AppConfig.reverbPort,
      appKey: AppConfig.reverbAppKey,
      useTls: AppConfig.reverbUseTls,
    );

    try {
      final socket = await _webSocketConnector(uri);
      if (!_shouldStayConnected) {
        await socket.close();
        return;
      }
      _socket = socket;
      _socketSub = socket.listen(
        _onRawMessage,
        onError: (_) => _onSocketDropped(),
        onDone: _onSocketDropped,
      );
    } catch (_) {
      _onSocketDropped();
    }
  }

  Future<void> _onRawMessage(dynamic raw) async {
    try {
      final decoded = jsonDecode(raw.toString());
      if (decoded is! Map) {
        return;
      }
      final eventName = decoded['event']?.toString() ?? '';
      final channelName = decoded['channel']?.toString();
      final data = decoded['data'];
      final dataString = data is String ? data : (data != null ? jsonEncode(data) : null);

      if (eventName == 'pusher:connection_established') {
        final payload = dataString != null ? jsonDecode(dataString) : null;
        final socketId = payload is Map ? payload['socket_id']?.toString() : null;
        final timeoutSec = payload is Map && payload['activity_timeout'] is num
            ? (payload['activity_timeout'] as num).toInt()
            : 30;
        if (socketId != null && socketId.isNotEmpty) {
          final wasReconnect = _hasConnectedOnce;
          _hasConnectedOnce = true;
          _isConnected = true;
          _socketId = socketId;
          _reconnectAttempt = 0;
          _bannerDelayTimer?.cancel();
          _bannerDelayTimer = null;
          _setStatus(RealtimeConnectionStatus.connected);
          if (kDebugMode) {
            debugPrint('[REALTIME] connected socket_id=$socketId');
          }
          _startHeartbeat(timeoutSec);
          for (final ch in List<String>.of(_channels)) {
            await _subscribeChannel(ch);
          }
          if (wasReconnect) {
            resyncAfterReconnect();
          }
        }
        return;
      }

      if (eventName == 'pusher:ping') {
        _sendFrame('pusher:pong', <String, dynamic>{});
        return;
      }

      if (eventName == 'pusher:error') {
        final payload = dataString != null ? jsonDecode(dataString) : null;
        final code = payload is Map && payload['code'] is num
            ? (payload['code'] as num).toInt()
            : null;
        if (kDebugMode) {
          debugPrint('[REALTIME] pusher:error code=$code');
        }
        if (code != null && code >= 4000 && code < 4100) {
          await disconnect();
        }
        return;
      }

      if (eventName.startsWith('pusher:') ||
          eventName.startsWith('pusher_internal:')) {
        return;
      }

      handleEvent(
        eventName: eventName,
        channelName: channelName,
        data: dataString,
      );
    } catch (_) {
      // Ignore malformed WebSocket frames; REST polling stays active.
    }
  }

  Future<void> _subscribeChannel(String channelName) async {
    final socketId = _socketId;
    if (!_isConnected || socketId == null) {
      return;
    }

    final needsAuth = channelName.startsWith('private-') ||
        channelName.startsWith('presence-');
    if (!needsAuth) {
      _sendFrame('pusher:subscribe', {'channel': channelName});
      return;
    }

    final authResult = await _authorizeChannel(
      channelName: channelName,
      socketId: socketId,
    );
    if (authResult.denied) {
      if (kDebugMode) {
        debugPrint(
          '[REALTIME] auth denied for $channelName — stopping reconnects',
        );
      }
      await disconnect();
      return;
    }
    final auth = authResult.payload['auth']?.toString();
    if (auth == null || auth.isEmpty) {
      if (kDebugMode) {
        debugPrint('[REALTIME] auth failed for $channelName');
      }
      return;
    }

    if (kDebugMode) {
      debugPrint('[REALTIME] subscribed $channelName');
    }
    _sendFrame('pusher:subscribe', {
      'channel': channelName,
      'auth': auth,
      if (authResult.payload['channel_data'] != null)
        'channel_data': authResult.payload['channel_data'],
    });
  }

  void _sendFrame(String event, Map<String, dynamic> data) {
    final socket = _socket;
    if (socket == null) {
      return;
    }
    try {
      socket.add(jsonEncode({'event': event, 'data': data}));
    } catch (_) {
      _onSocketDropped();
    }
  }

  void _startHeartbeat(int activityTimeoutSeconds) {
    _pingTimer?.cancel();
    final interval = activityTimeoutSeconds.clamp(10, 60);
    _pingTimer = Timer.periodic(Duration(seconds: interval), (_) {
      if (_isConnected) {
        _sendFrame('pusher:ping', <String, dynamic>{});
      }
    });
  }

  void _onSocketDropped() {
    _isConnected = false;
    _socketId = null;
    _pingTimer?.cancel();
    _pingTimer = null;
    if (_shouldStayConnected) {
      final targetStatus = _reconnectAttempt >= 3
          ? RealtimeConnectionStatus.offline
          : RealtimeConnectionStatus.reconnecting;
      if (disconnectBannerDelay == Duration.zero ||
          _connectionStatus == RealtimeConnectionStatus.reconnecting ||
          _connectionStatus == RealtimeConnectionStatus.offline) {
        _setStatus(targetStatus);
      } else {
        _bannerDelayTimer ??= Timer(disconnectBannerDelay, () {
          _bannerDelayTimer = null;
          if (!_isConnected && _shouldStayConnected) {
            _setStatus(
              _reconnectAttempt >= 3
                  ? RealtimeConnectionStatus.offline
                  : RealtimeConnectionStatus.reconnecting,
            );
          }
        });
      }
      if (kDebugMode) {
        debugPrint('[REALTIME] socket dropped -> reconnect scheduled');
      }
      _scheduleReconnect();
    } else {
      _setStatus(RealtimeConnectionStatus.disconnected);
    }
  }

  void _scheduleReconnect() {
    if (!_shouldStayConnected || (_reconnectTimer?.isActive ?? false)) {
      return;
    }
    final baseSeconds = (2 << _reconnectAttempt).clamp(2, 30);
    final jitterMs = _random.nextInt(1000);
    _reconnectAttempt++;
    final delay =
        Duration(seconds: baseSeconds) + Duration(milliseconds: jitterMs);
    _reconnectTimer = Timer(delay, () {
      if (_shouldStayConnected) {
        _openSocket();
      }
    });
  }

  Future<void> _closeSocket() async {
    _isConnected = false;
    _socketId = null;
    await _socketSub?.cancel();
    _socketSub = null;
    final socket = _socket;
    _socket = null;
    if (socket != null) {
      try {
        await socket.close();
      } catch (_) {
        // Ignore socket close errors.
      }
    }
  }

  Future<({Map<String, dynamic> payload, bool denied})> _authorizeChannel({
    required String channelName,
    required String socketId,
  }) async {
    final token = await _ref.read(sessionStoreProvider).readToken();
    final url = broadcastingAuthUrl(apiBaseOverride ?? AppConfig.apiBaseUrl);
    if (token == null || token.isEmpty || url.isEmpty) {
      return (payload: <String, dynamic>{}, denied: false);
    }
    try {
      final dio = authDio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 10),
              receiveTimeout: const Duration(seconds: 10),
              headers: {
                'Accept': 'application/json',
                'Authorization': 'Bearer $token',
              },
            ),
          );
      final response = await dio.post<Map<String, dynamic>>(
        url,
        data: {
          'socket_id': socketId,
          'channel_name': channelName,
        },
        options: Options(
          headers: {
            'Accept': 'application/json',
            'Authorization': 'Bearer $token',
          },
        ),
      );
      return (
        payload: response.data ?? <String, dynamic>{},
        denied: false,
      );
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      final denied = code == 401 || code == 403;
      return (payload: <String, dynamic>{}, denied: denied);
    } catch (_) {
      return (payload: <String, dynamic>{}, denied: false);
    }
  }

  /// Cleans up timers, stream controller, and active socket connection.
  void dispose() {
    _shouldStayConnected = false;
    _reconnectTimer?.cancel();
    _bannerDelayTimer?.cancel();
    _pingTimer?.cancel();
    _closeSocket();
    _eventController.close();
    _statusController.close();
  }
}

/// Global [RealtimeService] provider (no-op in `mock` mode).
final realtimeServiceProvider = Provider<RealtimeService>((ref) {
  final service = RealtimeService(ref);
  ref.onDispose(service.dispose);
  return service;
});

/// Notifier exposing current [RealtimeConnectionStatus] synchronously + live
/// updates from [RealtimeService.statusStream].
class RealtimeStatusNotifier extends Notifier<RealtimeConnectionStatus> {
  @override
  RealtimeConnectionStatus build() {
    final service = ref.watch(realtimeServiceProvider);
    final sub = service.statusStream.listen((next) => state = next);
    ref.onDispose(sub.cancel);
    return service.connectionStatus;
  }
}

/// Provider exposing the live [RealtimeConnectionStatus].
final realtimeStatusProvider =
    NotifierProvider<RealtimeStatusNotifier, RealtimeConnectionStatus>(
  RealtimeStatusNotifier.new,
);
