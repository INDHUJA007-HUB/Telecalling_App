import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'core/services/notification_service.dart';
import 'core/services/realtime_service.dart';
import 'features/documents/application/document_service.dart';
import 'features/telephony/application/telephony_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp();
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
    if (kDebugMode) {
      unawaited(
        // ignore: deprecated_member_use
        FirebaseMessaging.instance.getToken().then((token) {
          if (token != null && token.isNotEmpty) {
            debugPrint('[PUSH] FCM token (${summarizeFcmToken(token)})');
          }
        }).catchError((Object error) {
          debugPrint('[PUSH] FCM token lookup failed (debug only): $error');
        }),
      );
      // ignore: deprecated_member_use
      FirebaseMessaging.instance.onTokenRefresh.listen(
        (token) => debugPrint(
          '[PUSH] FCM token refreshed (${summarizeFcmToken(token)})',
        ),
      );
    }
  } catch (error) {
    if (kDebugMode) {
      debugPrint('Firebase init skipped (debug only): $error');
    }
  }

  final container = ProviderContainer();
  container.read(realtimeServiceProvider);
  container.read(telephonyServiceProvider);
  container.read(documentServiceProvider);
  await container.read(notificationServiceProvider).initialize();

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const MyConnectApp(),
    ),
  );
}
