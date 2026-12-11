import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myconnect/app/app.dart';
import 'package:myconnect/core/config/app_config.dart';
import 'package:myconnect/data/providers.dart';
import 'package:myconnect/services/session_store.dart';

void main() {
  group('AppConfig', () {
    test('mock mode passes validation without API_BASE', () {
      expect(
        AppConfig.validateLiveConfig(modeOverride: 'mock', apiBaseOverride: ''),
        isNull,
      );
    });

    test('live mode fails fast on empty, placeholder, or non-/api/v1 URLs', () {
      expect(
        AppConfig.validateLiveConfig(modeOverride: 'live', apiBaseOverride: ''),
        contains('API_BASE is required'),
      );
      expect(
        AppConfig.validateLiveConfig(
          modeOverride: 'live',
          apiBaseOverride: 'https://staging.example.com/api/v1',
        ),
        contains('placeholder'),
      );
      expect(
        AppConfig.validateLiveConfig(
          modeOverride: 'live',
          apiBaseOverride: 'https://my-connect-api.onrender.com/api',
        ),
        contains('/api/v1'),
      );
      expect(
        AppConfig.validateLiveConfig(
          modeOverride: 'live',
          apiBaseOverride: 'http://10.0.2.2:8088/api/v1/',
        ),
        isNull,
      );
      expect(
        AppConfig.validateLiveConfig(
          modeOverride: 'live',
          apiBaseOverride: 'https://my-connect-api.onrender.com/api/v1',
        ),
        isNull,
      );
    });

    testWidgets(
      'MyConnectApp shows fail-fast error screen when liveConfigError is set',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              liveConfigErrorProvider.overrideWithValue(
                'API_BASE is required when API_MODE=live.',
              ),
            ],
            child: const MyConnectApp(),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('live_config_error_screen')),
          findsOneWidget,
        );
        expect(find.text('Live Configuration Error'), findsOneWidget);
        expect(
          find.text('API_BASE is required when API_MODE=live.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'MyConnectApp shows debug banner with API_MODE, host, and reverb host',
      (tester) async {
        final sessionStore = MemorySessionStore();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [sessionStoreProvider.overrideWithValue(sessionStore)],
            child: const MyConnectApp(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('debug_api_banner')), findsOneWidget);
        expect(
          find.text('MOCK • local mock • reverb: off'),
          findsOneWidget,
        );
      },
    );
  });
}
