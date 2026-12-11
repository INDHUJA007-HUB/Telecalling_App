import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myconnect/app/app.dart';
import 'package:myconnect/data/providers.dart';
import 'package:myconnect/services/session_store.dart';

void main() {
  testWidgets('Displays MY CONNECT sign-in screen when signed out', (
    WidgetTester tester,
  ) async {
    final sessionStore = MemorySessionStore();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionStoreProvider.overrideWithValue(sessionStore),
        ],
        child: const MyConnectApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('MY CONNECT'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
  });
}
