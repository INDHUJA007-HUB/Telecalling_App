import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myconnect/app/app.dart';
import 'package:myconnect/app/router.dart';
import 'package:myconnect/data/providers.dart';
import 'package:myconnect/features/leads/application/leads_controller.dart';
import 'package:myconnect/services/session_store.dart';

void main() {
  group('My Leads pagination, search, filter, and 403 handling', () {
    test('LeadsController paginates 20 items first and loads remaining on loadMore', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      container.read(leadsControllerProvider);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      final page1 = container.read(leadsControllerProvider);
      expect(page1.items.length, 20);
      expect(page1.hasMore, isTrue);

      await container.read(leadsControllerProvider.notifier).loadMore();
      final page2 = container.read(leadsControllerProvider);
      expect(page2.items.length, 25);
      expect(page2.hasMore, isFalse);
    });

    testWidgets('debounces search 400ms, filters by status, and paginates on scroll', (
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

      await tester.tap(find.text('My Leads'));
      await tester.pumpAndSettle();

      // Scroll to the 25th lead to trigger infinite scroll cursor pagination.
      final listScrollable = find.descendant(
        of: find.byKey(const Key('leads_list_view')),
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(
        find.text('Pranav Kulkarni'),
        400,
        scrollable: listScrollable,
      );
      await tester.pumpAndSettle();
      expect(find.text('Pranav Kulkarni'), findsOneWidget);

      // Search with 400ms debounce.
      await tester.enterText(
        find.byKey(const Key('leads_search_field')),
        'Priya',
      );
      await tester.pump(const Duration(milliseconds: 200));
      // Before 400ms debounce fires, query hasn't updated yet.
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();

      expect(find.text('Priya Nair'), findsOneWidget);
      expect(find.text('Aarav Sharma'), findsNothing);

      // Clear search and filter by Converted status chip.
      await tester.tap(find.byIcon(Icons.clear));
      await tester.pumpAndSettle();
      final filterScrollable = find.descendant(
        of: find.byKey(const Key('leads_status_filter_list')),
        matching: find.byType(Scrollable),
      );
      final convertedChip = find.widgetWithText(ChoiceChip, 'Converted');
      await tester.scrollUntilVisible(
        convertedChip,
        150,
        scrollable: filterScrollable,
      );
      await tester.tap(convertedChip);
      await tester.pumpAndSettle();

      expect(find.text('Divya Menon'), findsOneWidget);
      expect(find.text('Aarav Sharma'), findsNothing);
    });

    testWidgets('opens LeadDetail and shows NotAvailableView on 403 with Back button', (
      WidgetTester tester,
    ) async {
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

      await tester.tap(find.text('My Leads'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Aarav Sharma'));
      await tester.pumpAndSettle();

      expect(find.text('Lead Detail'), findsOneWidget);
      expect(find.text('+919876501210'), findsOneWidget);
      expect(find.byKey(const Key('lead_call_button')), findsOneWidget);

      // Push forbidden lead route and verify 403 NotAvailableView + Back.
      container.read(routerProvider).push('/leads/forbidden_lead');
      await tester.pumpAndSettle();

      expect(find.text('This record is not available'), findsOneWidget);
      await tester.tap(find.byKey(const Key('not_available_back_button')));
      await tester.pumpAndSettle();
      expect(find.text('Lead Detail'), findsOneWidget);
    });
  });
}
