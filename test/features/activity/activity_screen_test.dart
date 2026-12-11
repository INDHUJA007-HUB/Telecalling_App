import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myconnect/app/app.dart';
import 'package:myconnect/data/providers.dart';
import 'package:myconnect/services/session_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('ActivityScreen', () {
    testWidgets('switches today/week/month counts, renders recent calls, and opens lead on tap', (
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

      await tester.tap(find.text('Activity'));
      await tester.pumpAndSettle();

      // Default range is week -> outbound=64, answered=42, completed=19, conversions=6.
      expect(find.text('64'), findsOneWidget);
      expect(find.text('42'), findsOneWidget);
      expect(find.text('19'), findsOneWidget);
      expect(find.text('6'), findsOneWidget);

      // Switch to Today -> outbound=14, answered=9, completed=4, conversions=2.
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('activity_range_selector')),
          matching: find.text('Today'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('14'), findsOneWidget);
      expect(find.text('9'), findsOneWidget);

      // Switch to Month -> outbound=248.
      await tester.tap(find.text('Month'));
      await tester.pumpAndSettle();
      expect(find.text('248'), findsOneWidget);

      // Recent call shows status & disposition chips and opens LeadDetail.
      expect(find.text('Priya Nair'), findsOneWidget);
      expect(find.text('Interested'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byKey(const Key('recent_call_card_call_401')),
        200,
      );
      await tester.tap(find.byKey(const Key('recent_call_card_call_401')));
      await tester.pumpAndSettle();

      expect(find.text('Lead Detail'), findsOneWidget);
    });
  });
}
