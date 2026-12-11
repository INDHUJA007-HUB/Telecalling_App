import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:myconnect/app/app.dart';
import 'package:myconnect/app/router.dart';
import 'package:myconnect/core/result.dart';
import 'package:myconnect/data/providers.dart';
import 'package:myconnect/data/repositories/call_repository.dart';
import 'package:myconnect/services/session_store.dart';
import 'package:myconnect_api/myconnect_api.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockCallRepository extends Mock implements CallRepository {}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('InboundAlertScreen', () {
    testWidgets('renders matched customer, last interaction, and Open customer button', (
      WidgetTester tester,
    ) async {
      final sessionStore = MemorySessionStore();
      await sessionStore.saveSession(token: 'mock-token', profileId: 'emp_01');
      final callRepo = _MockCallRepository();

      when(() => callRepo.getCalls(pendingOnly: true, limit: 1)).thenAnswer(
        (_) async => const Success(CursorPage<Call>(items: [], nextCursor: null)),
      );
      when(() => callRepo.getCall('call_in_1')).thenAnswer(
        (_) async => Success(
          Call(
            id: 'call_in_1',
            direction: CallDirection.inbound,
            status: CallStatus.answered,
            customerId: 'cust_101',
            customerName: 'Aarav Sharma',
            counterpartyPhoneMasked: '+91 98••• ••210',
            dispositionRequired: false,
          ),
        ),
      );

      late ProviderContainer container;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionStoreProvider.overrideWithValue(sessionStore),
            callRepositoryProvider.overrideWithValue(callRepo),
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

      container.read(routerProvider).push('/inbound/call_in_1');
      await tester.pumpAndSettle();

      expect(find.text('Aarav Sharma'), findsOneWidget);
      expect(find.text('+91 98••• ••210'), findsOneWidget);
      expect(find.text('Last interaction'), findsOneWidget);
      expect(
        find.byKey(const Key('inbound_open_customer_button')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('inbound_open_customer_button')));
      await tester.pumpAndSettle();
      expect(find.text('Customer Profile'), findsOneWidget);
    });

    testWidgets('renders Unknown caller when no customer is returned and routes to outcome when ended', (
      WidgetTester tester,
    ) async {
      final sessionStore = MemorySessionStore();
      await sessionStore.saveSession(token: 'mock-token', profileId: 'emp_01');
      final callRepo = _MockCallRepository();
      var pollCount = 0;

      when(() => callRepo.getCalls(pendingOnly: true, limit: 1)).thenAnswer(
        (_) async => const Success(CursorPage<Call>(items: [], nextCursor: null)),
      );
      when(() => callRepo.getCall('call_in_unknown')).thenAnswer((_) async {
        pollCount++;
        if (pollCount == 1) {
          return Success(
            Call(
              id: 'call_in_unknown',
              direction: CallDirection.inbound,
              status: CallStatus.answered,
              counterpartyPhoneMasked: '+91 96••• ••119',
              dispositionRequired: false,
            ),
          );
        }
        return Success(
          Call(
            id: 'call_in_unknown',
            direction: CallDirection.inbound,
            status: CallStatus.ended,
            counterpartyPhoneMasked: '+91 96••• ••119',
            dispositionRequired: true,
          ),
        );
      });

      late ProviderContainer container;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionStoreProvider.overrideWithValue(sessionStore),
            callRepositoryProvider.overrideWithValue(callRepo),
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

      container.read(routerProvider).push('/inbound/call_in_unknown');
      await tester.pumpAndSettle();

      expect(find.text('Unknown caller'), findsOneWidget);
      expect(find.text('+91 96••• ••119'), findsOneWidget);
      expect(
        find.byKey(const Key('inbound_open_customer_button')),
        findsNothing,
      );

      // Advance 2s for poll -> ended with disposition_required=true -> outcome form.
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.text('Call Outcome'), findsOneWidget);
    });
  });
}
