import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myconnect/app/app.dart';
import 'package:myconnect/core/formatters.dart';
import 'package:myconnect/data/providers.dart';
import 'package:myconnect/services/session_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('CallStatusScreen and outbound call flows', () {
    testWidgets('LeadDetail Call opens CallStatusScreen, routes to outcome on ended, and second tap opens outcome on 409', (
      WidgetTester tester,
    ) async {
      final sessionStore = MemorySessionStore();
      await sessionStore.saveSession(token: 'mock-token', profileId: 'emp_01');

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionStoreProvider.overrideWithValue(sessionStore),
          ],
          child: const MyConnectApp(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Aarav Sharma'));
      await tester.pumpAndSettle();

      // First tap starts the call -> Connecting on CallStatusScreen.
      await tester.tap(find.byKey(const Key('lead_call_button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('call_status_text')), findsOneWidget);
      expect(find.text('Connecting'), findsOneWidget);
      expect(find.text('Aarav Sharma'), findsOneWidget);
      expect(find.byKey(const Key('call_elapsed_timer')), findsOneWidget);

      // Elapse 2s -> Answered, then 2s -> Ended (routes to /calls/:id/outcome).
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      expect(find.text('Answered'), findsOneWidget);

      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.text('Call Outcome'), findsOneWidget);

      // Go back without saving disposition, then tap Call again -> 409 opens outcome form.
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('lead_call_button')));
      await tester.pumpAndSettle();
      expect(find.text('Call Outcome'), findsOneWidget);
    });

    testWidgets('Activity Manual call validates E.164 with +91 helper and shows Try again/Back on busy', (
      WidgetTester tester,
    ) async {
      expect(normalizeIndiaE164('9876543000'), '+919876543000');
      expect(validatePhoneE164('123'), isNotNull);
      expect(validatePhoneE164('9876543000'), isNull);

      final sessionStore = MemorySessionStore();
      await sessionStore.saveSession(token: 'mock-token', profileId: 'emp_01');

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionStoreProvider.overrideWithValue(sessionStore),
          ],
          child: const MyConnectApp(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Activity'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('manual_call_fab')));
      await tester.pumpAndSettle();

      // Invalid phone fails validation.
      await tester.enterText(
        find.byKey(const Key('manual_dial_phone_field')),
        '123',
      );
      await tester.tap(find.byKey(const Key('manual_dial_submit_button')));
      await tester.pump();
      expect(
        find.text('Enter a valid E.164 number (e.g. +919876543210)'),
        findsOneWidget,
      );

      // Enter 10-digit number ending in 000 (mock simulates Busy).
      await tester.enterText(
        find.byKey(const Key('manual_dial_phone_field')),
        '9876543000',
      );
      await tester.tap(find.byKey(const Key('manual_dial_plus91_button')));
      await tester.pump();
      expect(find.text('+919876543000'), findsOneWidget);

      await tester.tap(find.byKey(const Key('manual_dial_submit_button')));
      await tester.pumpAndSettle();

      expect(find.text('Connecting'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();

      expect(find.text('Busy'), findsOneWidget);
      expect(find.byKey(const Key('call_try_again_button')), findsOneWidget);
      expect(find.byKey(const Key('call_back_button')), findsOneWidget);
      expect(find.text('Call Outcome'), findsNothing);

      await tester.tap(find.byKey(const Key('call_back_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('manual_call_fab')), findsOneWidget);
    });
  });
}
