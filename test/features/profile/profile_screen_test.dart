import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myconnect/app/app.dart';
import 'package:myconnect/data/providers.dart';
import 'package:myconnect/data/repositories/profile_repository.dart';
import 'package:myconnect/features/profile/application/profile_controller.dart';
import 'package:myconnect/services/session_store.dart';
import 'package:myconnect_api/myconnect_api.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('AppShell and ProfileScreen', () {
    testWidgets('navigates across all 4 bottom tabs and opens Profile', (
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

      expect(find.byType(NavigationBar), findsOneWidget);

      await tester.tap(find.text('My Leads'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('leads_search_field')),
        findsOneWidget,
      );

      await tester.tap(find.text('Follow-ups'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('followups_status_filter_list')),
        findsOneWidget,
      );

      await tester.tap(find.text('Activity'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('manual_call_fab')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('profile_avatar_button')));
      await tester.pumpAndSettle();

      expect(find.text('Ananya Verma'), findsOneWidget);
      expect(find.text('Bengaluru Central'), findsOneWidget);
      expect(find.text('104'), findsOneWidget);
      expect(find.text('+919876543210'), findsOneWidget);
    });

    testWidgets('availability toggle updates profileControllerProvider', (
      WidgetTester tester,
    ) async {
      final sessionStore = MemorySessionStore();
      await sessionStore.saveSession(token: 'mock-token', profileId: 'emp_01');
      final profileRepo = MockProfileRepository();
      late ProviderContainer container;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionStoreProvider.overrideWithValue(sessionStore),
            profileRepositoryProvider.overrideWithValue(profileRepo),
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

      await tester.tap(find.byKey(const Key('profile_avatar_button')));
      await tester.pumpAndSettle();

      expect(
        container.read(profileControllerProvider).value?.availability,
        Availability.available,
      );

      await tester.tap(find.text('Unavailable'));
      await tester.pumpAndSettle();

      expect(
        container.read(profileControllerProvider).value?.availability,
        Availability.unavailable,
      );
    });

    testWidgets('shows On a call as read-only when profile says on_a_call', (
      WidgetTester tester,
    ) async {
      final sessionStore = MemorySessionStore();
      await sessionStore.saveSession(token: 'mock-token', profileId: 'emp_01');
      final profileRepo = MockProfileRepository(
        initialAvailability: Availability.onACall,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionStoreProvider.overrideWithValue(sessionStore),
            profileRepositoryProvider.overrideWithValue(profileRepo),
          ],
          child: const MyConnectApp(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('profile_avatar_button')));
      await tester.pumpAndSettle();

      expect(find.text('On a call'), findsWidgets);
      expect(find.byKey(const Key('on_a_call_readonly_note')), findsOneWidget);
      expect(
        find.byKey(const Key('availability_segmented_button')),
        findsNothing,
      );
    });
  });
}
