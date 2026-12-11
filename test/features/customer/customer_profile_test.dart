import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myconnect/app/app.dart';
import 'package:myconnect/app/router.dart';
import 'package:myconnect/data/providers.dart';
import 'package:myconnect/data/repositories/customer_repository.dart';
import 'package:myconnect/services/session_store.dart';
import 'package:myconnect_api/myconnect_api.dart';

void main() {
  group('CustomerProfileScreen timeline pagination and 403', () {
    testWidgets('paginates customer interactions on scroll', (
      WidgetTester tester,
    ) async {
      final sessionStore = MemorySessionStore();
      await sessionStore.saveSession(token: 'mock-token', profileId: 'emp_01');
      final now = DateTime.now().toUtc();
      final seeded = List<Interaction>.generate(25, (i) {
        return Interaction(
          id: 'int_${i + 1}',
          type: i == 0 ? InteractionTypeEnum.call : InteractionTypeEnum.note,
          occurredAt: now.subtract(Duration(hours: i + 1)),
          summary: 'Interaction entry #${i + 1}',
          callStatus: i == 0 ? CallStatus.ended : null,
          disposition: i == 0 ? Disposition.interested : null,
          employeeName: 'Ananya Verma',
        );
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionStoreProvider.overrideWithValue(sessionStore),
            customerRepositoryProvider.overrideWithValue(
              MockCustomerRepository(seedInteractions: seeded),
            ),
          ],
          child: const MyConnectApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Open LeadDetail -> Customer Profile & Timeline.
      await tester.tap(find.text('Aarav Sharma'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const Key('open_customer_timeline_button')),
        200,
      );
      await tester.tap(find.byKey(const Key('open_customer_timeline_button')));
      await tester.pumpAndSettle();

      expect(find.text('Customer Profile'), findsOneWidget);
      expect(find.text('Interaction entry #1'), findsOneWidget);
      expect(find.text('Ended'), findsOneWidget);
      expect(find.text('Interested'), findsOneWidget);

      // Scroll down to load page 2 (entries 21..25).
      await tester.scrollUntilVisible(
        find.text('Interaction entry #25'),
        400,
      );
      await tester.pumpAndSettle();
      expect(find.text('Interaction entry #25'), findsOneWidget);
    });

    testWidgets('shows This record is not available with Back button on 403', (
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

      container.read(routerProvider).push('/customers/forbidden_customer');
      await tester.pumpAndSettle();

      expect(find.text('This record is not available'), findsOneWidget);
      await tester.tap(find.byKey(const Key('not_available_back_button')));
      await tester.pumpAndSettle();
      expect(find.text('Today'), findsWidgets);
    });
  });
}
