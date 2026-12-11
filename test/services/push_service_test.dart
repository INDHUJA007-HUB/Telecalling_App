import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myconnect/app/app.dart';
import 'package:myconnect/app/router.dart';
import 'package:myconnect/data/providers.dart';
import 'package:myconnect/services/push_service.dart';
import 'package:myconnect/services/session_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('PushService payload & routing', () {
    test('parses data-only payload and maps all 5 push types to routes and titles', () {
      expect(parsePushPayload({'type': 'lead_assigned'}), isNull);
      expect(parsePushPayload({'id': '123'}), isNull);

      final cases = <String, String>{
        'lead_assigned': '/leads/rec_1',
        'follow_up_due': '/follow-ups/rec_1',
        'missed_call': '/follow-ups/rec_1',
        'pending_outcome': '/calls/rec_1/outcome',
        'inbound_call': '/inbound/rec_1',
      };

      for (final entry in cases.entries) {
        final payload = parsePushPayload({'type': entry.key, 'id': 'rec_1'});
        expect(payload, isNotNull);
        expect(routeForPushPayload(payload!), entry.value);
        expect(notificationTitleForType(entry.key), isNot('MY CONNECT update'));
      }

      expect(
        routeForPushPayload(const PushPayload(type: 'unknown_type', id: '1')),
        isNull,
      );
    });

    testWidgets('NotificationPermissionScreen explains alerts and marks prompt shown', (
      WidgetTester tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final sessionStore = MemorySessionStore();
      await sessionStore.saveSession(token: 'mock-token', profileId: 'emp_01');

      late ProviderContainer container;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionStoreProvider.overrideWithValue(sessionStore),
          ],
          child: Consumer(
            builder: (context, ref, _) {
              container = ProviderScope.containerOf(context);
              return const MyConnectApp();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      container.read(routerProvider).push('/notifications/permission');
      await tester.pumpAndSettle();

      expect(
        find.text('Never miss an inbound call or callback'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('notifications_not_now_button')));
      await tester.pumpAndSettle();

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('notifications_prompt_shown_v1'), isTrue);
    });
  });
}
