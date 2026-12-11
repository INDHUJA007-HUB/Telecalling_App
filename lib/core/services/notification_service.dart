import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/router.dart';
import '../../data/providers.dart';
import '../../features/auth/application/auth_controller.dart';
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
const String _oemHintShownKey = 'oem_push_hint_shown_v1';
const String _firstPushSyncAtKey = 'first_live_push_sync_at_v1';
const String _lastPushReceivedAtKey = 'last_push_received_at_v1';

const MethodChannel _androidSettingsChannel = MethodChannel(
  'com.myconnect.myconnect/settings',
);

/// Returns a safe non-secret summary containing only token length and first 6
/// characters (`len=<N> prefix=<first6>`). Never logs the full FCM token.
String summarizeFcmToken(String token) {
  final trimmed = token.trim();
  if (trimmed.isEmpty) {
    return 'len=0 prefix=';
  }
  final prefix = trimmed.length <= 6 ? trimmed : trimmed.substring(0, 6);
  return 'len=${trimmed.length} prefix=$prefix';
}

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
  if (kDebugMode) {
    debugPrint(
      '[PUSH] background message type=${payload?.type ?? 'notification'} id=${payload?.id ?? 'none'}',
    );
  }
  await _recordPushReceived();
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

Future<void> _recordPushReceived([DateTime? now]) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(
      _lastPushReceivedAtKey,
      (now ?? DateTime.now()).millisecondsSinceEpoch,
    );
  } catch (_) {
    // Ignore in background/non-plugin test environments.
  }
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

/// Signature for showing a local notification (overridable in unit tests).
typedef LocalNotificationShower = Future<void> Function(
  FlutterLocalNotificationsPlugin plugin, {
  PushPayload? payload,
  required String title,
  required String body,
});

/// Manages Firebase Cloud Messaging permissions (Android 13+ & iOS),
/// device token registration (`ApiEndpoints.fcmTokenRegister` -> `POST /me/devices`),
/// foreground/background message handling, and tap deep-linking.
class NotificationService {
  /// Creates a [NotificationService].
  NotificationService(
    this._ref, {
    FlutterLocalNotificationsPlugin? localNotificationsPlugin,
    this.tokenProvider,
    this.tokenRefreshStream,
    this.foregroundMessageStream,
    this.openedAppMessageStream,
    this.initialMessageDataProvider,
    this.permissionRequester,
    this.notificationsEnabledChecker,
    this.openSettingsLauncher,
    this.localNotificationShower,
    this.firebaseReadyOverride,
    this.isLiveModeOverride,
    DateTime Function()? clock,
  })  : _localNotifications =
            localNotificationsPlugin ?? FlutterLocalNotificationsPlugin(),
        _clock = clock ?? DateTime.now;

  final Ref _ref;
  final FlutterLocalNotificationsPlugin _localNotifications;

  /// Optional test override returning the device FCM token.
  final Future<String?> Function()? tokenProvider;

  /// Optional test override emitting refreshed FCM tokens.
  final Stream<String>? tokenRefreshStream;

  /// Optional test override emitting foreground FCM messages.
  final Stream<RemoteMessage>? foregroundMessageStream;

  /// Optional test override emitting background tap FCM messages.
  final Stream<RemoteMessage>? openedAppMessageStream;

  /// Optional test override returning `getInitialMessage()` data payload.
  final Future<Map<String, dynamic>?> Function()? initialMessageDataProvider;

  /// Optional test override for requesting OS notification permission.
  final Future<bool> Function()? permissionRequester;

  /// Optional test override checking whether OS notifications are enabled.
  final Future<bool> Function()? notificationsEnabledChecker;

  /// Optional test override launching Android notification settings.
  final Future<bool> Function()? openSettingsLauncher;

  /// Optional test override capturing foreground local notifications.
  final LocalNotificationShower? localNotificationShower;

  /// Optional test override bypassing `Firebase.apps.isNotEmpty`.
  final bool? firebaseReadyOverride;

  /// Optional test override bypassing `AppConfig.isLive`.
  final bool? isLiveModeOverride;

  final DateTime Function() _clock;

  bool _initialized = false;
  String? _currentToken;
  PushPayload? _pendingTapPayload;
  StreamSubscription<String>? _tokenRefreshSub;
  StreamSubscription<RemoteMessage>? _foregroundSub;
  StreamSubscription<RemoteMessage>? _openedAppSub;

  bool get _isLive => isLiveModeOverride ?? AppConfig.isLive;

  bool get _firebaseReady =>
      firebaseReadyOverride ?? (!kIsWeb && Firebase.apps.isNotEmpty);

  String get _platformName =>
      defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';

  /// Last registered FCM token in memory during the current session.
  String? get currentToken => _currentToken;

  /// Deferred tap payload captured while startup authentication is pending.
  @visibleForTesting
  PushPayload? get pendingTapPayload => _pendingTapPayload;

  /// Initializes local notifications, notification channel, and FCM listeners once.
  Future<void> initialize() async {
    if (_initialized || !_isLive || !_firebaseReady) {
      if (kDebugMode && !_initialized) {
        debugPrint(
          '[PUSH] initialize skipped (live=$_isLive, firebaseReady=$_firebaseReady)',
        );
      }
      return;
    }
    _initialized = true;
    if (kDebugMode) {
      debugPrint('[PUSH] initialized FCM listeners and $kCallsNotificationChannelId channel');
    }

    if (localNotificationShower == null) {
      await _localNotifications.initialize(
        settings: _defaultInitializationSettings(),
        onDidReceiveNotificationResponse: (response) {
          _handleLocalPayloadJson(response.payload);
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
    }

    _foregroundSub =
        (foregroundMessageStream ?? FirebaseMessaging.onMessage).listen(
      (message) async {
        await handleForegroundData(
          message.data,
          notificationTitle: message.notification?.title,
          notificationBody: message.notification?.body,
        );
      },
    );

    _openedAppSub =
        (openedAppMessageStream ?? FirebaseMessaging.onMessageOpenedApp).listen(
      (message) {
        handleNotificationTapData(message.data);
      },
    );

    final refreshStream = tokenRefreshStream ??
        // ignore: deprecated_member_use
        FirebaseMessaging.instance.onTokenRefresh;
    _tokenRefreshSub = refreshStream.listen((token) {
      unawaited(registerToken(token));
    });

    await _checkTerminatedLaunch();
  }

  Future<void> _checkTerminatedLaunch() async {
    Map<String, dynamic>? initialData;
    if (initialMessageDataProvider != null) {
      initialData = await initialMessageDataProvider!();
    } else {
      final initialMessage =
          await FirebaseMessaging.instance.getInitialMessage();
      initialData = initialMessage?.data;
    }
    if (initialData != null && initialData.isNotEmpty) {
      handleNotificationTapData(initialData);
      return;
    }

    if (localNotificationShower == null) {
      try {
        final launchDetails =
            await _localNotifications.getNotificationAppLaunchDetails();
        if (launchDetails?.didNotificationLaunchApp == true) {
          _handleLocalPayloadJson(
            launchDetails?.notificationResponse?.payload,
          );
        }
      } catch (_) {
        // Ignore in non-plugin test environments.
      }
    }
  }

  void _handleLocalPayloadJson(String? raw) {
    if (raw == null || raw.isEmpty) {
      return;
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        final payload = parsePushPayload(Map<String, dynamic>.from(decoded));
        if (payload != null) {
          handlePayloadTap(payload);
        }
      }
    } catch (_) {
      // Ignore malformed local notification payloads.
    }
  }

  /// Registers [token] with Laravel (`ApiEndpoints.fcmTokenRegister`).
  Future<void> registerToken(String token) async {
    final trimmed = token.trim();
    if (trimmed.isEmpty) {
      return;
    }
    _currentToken = trimmed;

    final authToken = await _ref.read(sessionStoreProvider).readToken();
    if (authToken == null || authToken.isEmpty) {
      return;
    }

    if (kDebugMode) {
      debugPrint(
        '[PUSH] registerToken -> POST ${ApiEndpoints.fcmTokenRegister} (platform=$_platformName, ${summarizeFcmToken(trimmed)})',
      );
    }
    final result = await _ref.read(deviceRepositoryProvider).registerDevice(
          fcmToken: trimmed,
          platform: _platformName,
        );
    if (result.isSuccess) {
      await _recordFirstPushSyncIfMissing();
    }
  }

  Future<void> _recordFirstPushSyncIfMissing() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!prefs.containsKey(_firstPushSyncAtKey)) {
        await prefs.setInt(
          _firstPushSyncAtKey,
          _clock().millisecondsSinceEpoch,
        );
      }
    } catch (_) {
      // Ignore in non-plugin test environments.
    }
  }

  Future<String?> _readTokenBestEffort() async {
    if (tokenProvider != null) {
      return tokenProvider!();
    }
    if (!kIsWeb && Firebase.apps.isNotEmpty) {
      // ignore: deprecated_member_use
      return FirebaseMessaging.instance.getToken();
    }
    return null;
  }

  /// Retrieves the FCM token and syncs it with the backend after sign-in.
  Future<void> syncTokenAfterSignIn() async {
    if (!_isLive || !_firebaseReady) {
      return;
    }
    await initialize();
    try {
      final token = await _readTokenBestEffort();
      if (token != null && token.isNotEmpty) {
        await registerToken(token);
      }
    } catch (_) {
      // Never block sign-in if FCM registration is temporarily unavailable.
    }
  }

  /// Removes the registered FCM token via `ApiEndpoints.fcmTokenRemove` BEFORE
  /// clearing the session. Always best-effort so logout / 401 never hangs.
  Future<void> unregisterOnLogout() async {
    if (!_isLive || !_firebaseReady) {
      return;
    }
    try {
      final token = _currentToken ?? await _readTokenBestEffort();
      if (token != null && token.isNotEmpty) {
        if (kDebugMode) {
          debugPrint(
            '[PUSH] unregisterOnLogout -> DELETE ${ApiEndpoints.fcmTokenRemove} (${summarizeFcmToken(token)})',
          );
        }
        await _ref
            .read(deviceRepositoryProvider)
            .removeDevice(fcmToken: token);
      }
    } catch (_) {
      // Best-effort cleanup during logout and 401 expiry.
    } finally {
      _currentToken = null;
    }
  }

  /// Whether OS-level notifications are currently enabled for MY CONNECT.
  Future<bool> areNotificationsEnabled() async {
    if (notificationsEnabledChecker != null) {
      return notificationsEnabledChecker!();
    }
    if (kIsWeb) {
      return true;
    }
    try {
      final androidPlugin = _localNotifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      final androidEnabled = await androidPlugin?.areNotificationsEnabled();
      if (androidEnabled != null) {
        return androidEnabled;
      }
      if (Firebase.apps.isNotEmpty) {
        final settings =
            await FirebaseMessaging.instance.getNotificationSettings();
        return settings.authorizationStatus == AuthorizationStatus.authorized ||
            settings.authorizationStatus == AuthorizationStatus.provisional;
      }
    } catch (_) {
      // Treat unavailable platform APIs gracefully.
    }
    return true;
  }

  /// Opens the Android system notification settings page for MY CONNECT.
  Future<bool> openNotificationSettings() async {
    if (openSettingsLauncher != null) {
      return openSettingsLauncher!();
    }
    try {
      final opened = await _androidSettingsChannel.invokeMethod<bool>(
        'openNotificationSettings',
      );
      return opened ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Requests Android 13+ and iOS notification permissions and syncs the token.
  Future<bool> requestPermission() async {
    await markPermissionPromptShown();
    if (!_firebaseReady) {
      return true;
    }
    bool granted;
    if (permissionRequester != null) {
      granted = await permissionRequester!();
    } else {
      final settings = await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      final androidPlugin = _localNotifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      final androidGranted = await androidPlugin?.requestNotificationsPermission();

      final iosPlugin = _localNotifications
          .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin>();
      await iosPlugin?.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );

      granted = (androidGranted ?? true) &&
          (settings.authorizationStatus == AuthorizationStatus.authorized ||
              settings.authorizationStatus == AuthorizationStatus.provisional);
    }

    await syncTokenAfterSignIn();
    return granted;
  }

  /// Whether the post-sign-in notification permission screen should be shown.
  Future<bool> shouldShowPermissionPrompt() async {
    if (!_isLive || !_firebaseReady) {
      return false;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_notificationPromptShownKey) ?? false) {
        return false;
      }
      return !await areNotificationsEnabled();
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

  /// Whether the OEM battery/autostart push hint screen should be shown once
  /// when pushes appear delayed/missing in live mode.
  Future<bool> shouldShowPushTroubleshootingHint({
    Duration gracePeriod = const Duration(minutes: 2),
  }) async {
    if (!_isLive || !_firebaseReady) {
      return false;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_oemHintShownKey) ?? false) {
        return false;
      }
      if (prefs.containsKey(_lastPushReceivedAtKey)) {
        return false;
      }
      if (!(prefs.getBool(_notificationPromptShownKey) ?? false)) {
        return false;
      }
      final enabled = await areNotificationsEnabled();
      if (!enabled) {
        return true;
      }
      final firstSyncMs = prefs.getInt(_firstPushSyncAtKey);
      if (firstSyncMs == null) {
        return false;
      }
      final firstSync = DateTime.fromMillisecondsSinceEpoch(firstSyncMs);
      return _clock().difference(firstSync) >= gracePeriod;
    } catch (_) {
      return false;
    }
  }

  /// Marks the one-time OEM push troubleshooting hint screen as seen.
  Future<void> markPushTroubleshootingHintShown() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_oemHintShownKey, true);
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
    await _recordPushReceived(_clock());
    final payload = parsePushPayload(data);
    if (kDebugMode) {
      debugPrint(
        '[PUSH] foreground message type=${payload?.type ?? 'notification'} id=${payload?.id ?? 'none'}',
      );
    }
    final title = payload != null
        ? (notificationTitle?.trim().isNotEmpty == true
            ? notificationTitle!.trim()
            : notificationTitleForType(payload.type))
        : notificationTitle?.trim();

    if (showLocalBanner && title != null && title.isNotEmpty) {
      final shower = localNotificationShower ?? _showLocalNotification;
      await shower(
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
    unawaited(_recordPushReceived(_clock()));
    final payload = parsePushPayload(data);
    if (payload != null) {
      handlePayloadTap(payload);
    }
  }

  /// Navigates to the screen for [payload] (or defers until signed in) and
  /// invalidates REST providers so fresh data is always fetched from the server.
  void handlePayloadTap(PushPayload payload) {
    final route = routeForPushPayload(payload);
    if (route == null) {
      return;
    }
    if (_ref.read(authControllerProvider).status != AuthStatus.signedIn) {
      _pendingTapPayload = payload;
      if (kDebugMode) {
        debugPrint(
          '[PUSH] deferred tap until signed in: type=${payload.type} id=${payload.id}',
        );
      }
      return;
    }
    _invalidateForPayload(payload);
    if (kDebugMode) {
      debugPrint(
        '[PUSH] tap type=${payload.type} id=${payload.id} -> route=$route',
      );
    }
    _ref.read(routerProvider).push(route);
  }

  /// Executes any notification tap captured while the app launched terminated.
  void flushPendingTapNavigation() {
    final pending = _pendingTapPayload;
    if (pending == null ||
        _ref.read(authControllerProvider).status != AuthStatus.signedIn) {
      return;
    }
    _pendingTapPayload = null;
    Future.microtask(() {
      if (_ref.read(authControllerProvider).status == AuthStatus.signedIn) {
        handlePayloadTap(pending);
      }
    });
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
