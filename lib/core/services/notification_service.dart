import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/router.dart';
import '../../data/providers.dart';
import '../../features/calls/application/pending_outcome_controller.dart';
import '../../features/followups/application/followups_controller.dart';
import '../../features/inbound/application/inbound_controller.dart';
import '../../features/leads/application/leads_controller.dart';
import '../../features/today/application/today_controller.dart';
import '../config/api_endpoints.dart';
import '../config/app_config.dart';

/// High-importance Android notification channel ID for call alerts & tasks.
const String kCallsNotificationChannelId = 'myconnect_calls';

/// High-importance Android notification channel name.
const String kCallsNotificationChannelName = 'Calls & Follow-ups';

const String _notificationPromptShownKey = 'notifications_prompt_shown_v1';

/// Parsed data-only FCM notification payload (`type` + `id` only, plus optional
/// explicit deep-link `route`).
class PushPayload {
  /// Creates a [PushPayload].
  const PushPayload({
    required this.type,
    required this.id,
    this.route,
  });

  /// Event type (`lead_assigned`, `follow_up_due`, `missed_call`,
  /// `pending_outcome`, `inbound_call`).
  final String type;

  /// Target record ID.
  final String id;

  /// Optional explicit in-app route supplied by a custom notification payload.
  final String? route;

  /// Encodes `{type, id, route?}` as JSON for local notification payloads.
  String toJsonString() => jsonEncode({
        'type': type,
        'id': id,
        if (route != null && route!.isNotEmpty) 'route': route,
      });
}

/// Parses a data-only FCM map containing `type` and `id` (never PII).
PushPayload? parsePushPayload(Map<String, dynamic> data) {
  final type = data['type']?.toString().trim();
  final id = data['id']?.toString().trim();
  final explicitRoute = data['route']?.toString().trim();
  if (type == null || type.isEmpty || id == null || id.isEmpty) {
    if (explicitRoute != null && explicitRoute.startsWith('/')) {
      return PushPayload(
        type: 'custom',
        id: explicitRoute,
        route: explicitRoute,
      );
    }
    return null;
  }
  return PushPayload(
    type: type,
    id: id,
    route: explicitRoute != null && explicitRoute.startsWith('/')
        ? explicitRoute
        : null,
  );
}

/// Returns the notification title chosen strictly from [type].
///
/// Payloads never include customer names or phone numbers.
String notificationTitleForType(String type) => switch (type) {
      'lead_assigned' => 'New lead assigned',
      'follow_up_due' => 'Follow-up due',
      'missed_call' => 'Missed call callback',
      'pending_outcome' => 'Save call outcome',
      'inbound_call' => 'Incoming call',
      _ => 'MY CONNECT update',
    };

/// Returns the in-app route for a [PushPayload], or `null` if unknown.
String? routeForPushPayload(PushPayload payload) {
  if (payload.route != null && payload.route!.startsWith('/')) {
    return payload.route;
  }
  return switch (payload.type) {
    'lead_assigned' => '/leads/${payload.id}',
    'follow_up_due' || 'missed_call' => '/follow-ups/${payload.id}',
    'pending_outcome' => '/calls/${payload.id}/outcome',
    'inbound_call' => '/inbound/${payload.id}',
    _ => null,
  };
}

/// Backwards-compatible alias for [NotificationService].
typedef PushService = NotificationService;

/// Top-level background handler for FCM messages (`@pragma('vm:entry-point')`).
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
  } catch (_) {
    return;
  }

  final payload = parsePushPayload(message.data);
  final fallbackTitle = message.notification?.title?.trim();
  final fallbackBody = message.notification?.body?.trim();
  if (payload == null && (fallbackTitle == null || fallbackTitle.isEmpty)) {
    return;
  }

  final plugin = FlutterLocalNotificationsPlugin();
  await plugin.initialize(settings: _defaultInitializationSettings());
  await _ensureCallsChannel(plugin);
  await _showLocalNotification(
    plugin,
    payload: payload,
    title: payload != null
        ? notificationTitleForType(payload.type)
        : (fallbackTitle ?? 'MY CONNECT update'),
    body: fallbackBody?.isNotEmpty == true
        ? fallbackBody!
        : 'Tap to open in MY CONNECT',
  );
}

InitializationSettings _defaultInitializationSettings() {
  const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
  const darwinSettings = DarwinInitializationSettings(
    requestAlertPermission: false,
    requestBadgePermission: false,
    requestSoundPermission: false,
  );
  return const InitializationSettings(
    android: androidSettings,
    iOS: darwinSettings,
  );
}

Future<void> _ensureCallsChannel(FlutterLocalNotificationsPlugin plugin) async {
  const channel = AndroidNotificationChannel(
    kCallsNotificationChannelId,
    kCallsNotificationChannelName,
    description: 'High-priority alerts for incoming calls and due follow-ups.',
    importance: Importance.max,
    playSound: true,
    enableVibration: true,
  );
  final androidPlugin = plugin.resolvePlatformSpecificImplementation<
      AndroidFlutterLocalNotificationsPlugin>();
  await androidPlugin?.createNotificationChannel(channel);
}

Future<void> _showLocalNotification(
  FlutterLocalNotificationsPlugin plugin, {
  PushPayload? payload,
  required String title,
  required String body,
}) async {
  const androidDetails = AndroidNotificationDetails(
    kCallsNotificationChannelId,
    kCallsNotificationChannelName,
    channelDescription:
        'High-priority alerts for incoming calls and due follow-ups.',
    importance: Importance.max,
    priority: Priority.high,
  );
  const darwinDetails = DarwinNotificationDetails(
    presentAlert: true,
    presentBadge: true,
    presentSound: true,
  );
  final notificationId = payload == null
      ? title.hashCode ^ body.hashCode
      : payload.id.hashCode ^ payload.type.hashCode;

  await plugin.show(
    id: notificationId,
    title: title,
    body: body,
    notificationDetails: const NotificationDetails(
      android: androidDetails,
      iOS: darwinDetails,
    ),
    payload: payload?.toJsonString(),
  );
}

/// Manages Firebase Cloud Messaging permissions (Android 13+ & iOS),
/// device token registration (`ApiEndpoints.fcmTokenRegister` -> `POST /me/devices`),
/// foreground/background message handling, and tap deep-linking.
class NotificationService {
  /// Creates a [NotificationService].
  NotificationService(this._ref);

  final Ref _ref;
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  String? _currentToken;
  StreamSubscription<String>? _tokenRefreshSub;
  StreamSubscription<RemoteMessage>? _foregroundSub;
  StreamSubscription<RemoteMessage>? _openedAppSub;

  bool get _firebaseReady => !kIsWeb && Firebase.apps.isNotEmpty;

  String get _platformName =>
      defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';

  /// Last registered FCM token in memory during the current session.
  String? get currentToken => _currentToken;

  /// Initializes local notifications, notification channel, and FCM listeners once.
  Future<void> initialize() async {
    if (_initialized || AppConfig.isMock || !_firebaseReady) {
      return;
    }
    _initialized = true;

    await _localNotifications.initialize(
      settings: _defaultInitializationSettings(),
      onDidReceiveNotificationResponse: (response) {
        final raw = response.payload;
        if (raw == null || raw.isEmpty) {
          return;
        }
        try {
          final decoded = jsonDecode(raw);
          if (decoded is Map<String, dynamic>) {
            final payload = parsePushPayload(decoded);
            if (payload != null) {
              handlePayloadTap(payload);
            }
          }
        } catch (_) {
          // Ignore malformed local notification payloads.
        }
      },
    );
    await _ensureCallsChannel(_localNotifications);

    if (defaultTargetPlatform == TargetPlatform.iOS) {
      await FirebaseMessaging.instance
          .setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );
    }

    _foregroundSub = FirebaseMessaging.onMessage.listen((message) async {
      await handleForegroundData(
        message.data,
        notificationTitle: message.notification?.title,
        notificationBody: message.notification?.body,
      );
    });

    _openedAppSub = FirebaseMessaging.onMessageOpenedApp.listen((message) {
      handleNotificationTapData(message.data);
    });

    // ignore: deprecated_member_use
    _tokenRefreshSub = FirebaseMessaging.instance.onTokenRefresh.listen((token) {
      unawaited(registerToken(token));
    });

    final initialMessage = await FirebaseMessaging.instance.getInitialMessage();
    if (initialMessage != null) {
      Future.microtask(() => handleNotificationTapData(initialMessage.data));
    }
  }

  /// Registers [token] with Laravel (`ApiEndpoints.fcmTokenRegister`).
  Future<void> registerToken(String token) async {
    final trimmed = token.trim();
    if (trimmed.isEmpty) {
      return;
    }
    _currentToken = trimmed;
    await _ref.read(deviceRepositoryProvider).registerDevice(
          fcmToken: trimmed,
          platform: _platformName,
        );
  }

  /// Retrieves the FCM token and syncs it with the backend after sign-in.
  Future<void> syncTokenAfterSignIn() async {
    if (AppConfig.isMock || !_firebaseReady) {
      return;
    }
    await initialize();
    try {
      // ignore: deprecated_member_use
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) {
        await registerToken(token);
      }
    } catch (_) {
      // Never block sign-in if FCM registration is temporarily unavailable.
    }
  }

  /// Removes the registered FCM token via `ApiEndpoints.fcmTokenRemove` on logout.
  Future<void> unregisterOnLogout() async {
    if (AppConfig.isMock || !_firebaseReady) {
      return;
    }
    try {
      final token = _currentToken;
      if (token != null && token.isNotEmpty) {
        await _ref
            .read(deviceRepositoryProvider)
            .removeDevice(fcmToken: token);
      }
      _currentToken = null;
    } catch (_) {
      // Best-effort cleanup during logout.
    }
  }

  /// Requests Android 13+ and iOS notification permissions and syncs the token.
  Future<bool> requestPermission() async {
    await markPermissionPromptShown();
    if (!_firebaseReady) {
      return true;
    }
    final settings = await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    final androidPlugin = _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.requestNotificationsPermission();

    final iosPlugin = _localNotifications
        .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>();
    await iosPlugin?.requestPermissions(
      alert: true,
      badge: true,
      sound: true,
    );

    await syncTokenAfterSignIn();
    return settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional;
  }

  /// Whether the post-sign-in notification permission screen should be shown.
  Future<bool> shouldShowPermissionPrompt() async {
    if (AppConfig.isMock || !_firebaseReady) {
      return false;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_notificationPromptShownKey) ?? false) {
        return false;
      }
      final settings =
          await FirebaseMessaging.instance.getNotificationSettings();
      return settings.authorizationStatus != AuthorizationStatus.authorized;
    } catch (_) {
      return false;
    }
  }

  /// Persists that the permission explanation prompt has been shown.
  Future<void> markPermissionPromptShown() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_notificationPromptShownKey, true);
    } catch (_) {
      // Ignore in non-plugin test environments.
    }
  }

  /// Processes a foreground message's data/notification payload.
  Future<void> handleForegroundData(
    Map<String, dynamic> data, {
    String? notificationTitle,
    String? notificationBody,
    bool showLocalBanner = true,
  }) async {
    final payload = parsePushPayload(data);
    final title = payload != null
        ? (notificationTitle?.trim().isNotEmpty == true
            ? notificationTitle!.trim()
            : notificationTitleForType(payload.type))
        : notificationTitle?.trim();

    if (showLocalBanner && title != null && title.isNotEmpty) {
      await _showLocalNotification(
        _localNotifications,
        payload: payload,
        title: title,
        body: notificationBody?.trim().isNotEmpty == true
            ? notificationBody!.trim()
            : 'Tap to open in MY CONNECT',
      );
    }
    if (payload != null) {
      _invalidateForPayload(payload);
    }
  }

  /// Routes from a raw notification data map when tapped.
  void handleNotificationTapData(Map<String, dynamic> data) {
    final payload = parsePushPayload(data);
    if (payload != null) {
      handlePayloadTap(payload);
    }
  }

  /// Navigates to the screen for [payload] and invalidates REST providers so
  /// fresh data is always fetched from the server.
  void handlePayloadTap(PushPayload payload) {
    _invalidateForPayload(payload);
    final route = routeForPushPayload(payload);
    if (route != null) {
      _ref.read(routerProvider).push(route);
    }
  }

  void _invalidateForPayload(PushPayload payload) {
    _ref.invalidate(todayControllerProvider);
    switch (payload.type) {
      case 'lead_assigned':
        _ref.invalidate(leadsControllerProvider);
        _ref.invalidate(leadDetailProvider(payload.id));
      case 'follow_up_due':
      case 'missed_call':
        _ref.invalidate(followUpsControllerProvider);
        _ref.invalidate(followUpDetailProvider(payload.id));
      case 'pending_outcome':
        _ref.read(pendingOutcomeControllerProvider.notifier).checkPending();
      case 'inbound_call':
        _ref.invalidate(inboundAlertControllerProvider(payload.id));
    }
  }

  /// Configured endpoint path used when sending device tokens to Laravel.
  String get registerEndpointPath => ApiEndpoints.fcmTokenRegister;

  /// Cancels active stream subscriptions.
  void dispose() {
    _tokenRefreshSub?.cancel();
    _foregroundSub?.cancel();
    _openedAppSub?.cancel();
  }
}

/// Global [NotificationService] provider.
final notificationServiceProvider = Provider<NotificationService>((ref) {
  final service = NotificationService(ref);
  ref.onDispose(service.dispose);
  return service;
});

/// Backwards-compatible provider alias matching pre-Phase 3 callers.
final pushServiceProvider = notificationServiceProvider;
