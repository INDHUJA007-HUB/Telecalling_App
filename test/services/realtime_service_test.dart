import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:myconnect/core/result.dart';
import 'package:myconnect/core/services/realtime_service.dart';
import 'package:myconnect/data/providers.dart';
import 'package:myconnect/data/repositories/call_repository.dart';
import 'package:myconnect_api/myconnect_api.dart';

class _MockCallRepository extends Mock implements CallRepository {}

void main() {
  group('RealtimeService', () {
    test('builds Reverb URI and parses auth URL and event IDs cleanly', () {
      final wsUri = buildReverbWebSocketUri(
        host: '10.0.2.2',
        port: 8080,
        appKey: 'local-reverb-key',
        useTls: false,
      );
      expect(wsUri.scheme, 'ws');
      expect(wsUri.host, '10.0.2.2');
      expect(wsUri.port, 8080);
      expect(wsUri.path, '/app/local-reverb-key');
      expect(wsUri.queryParameters['protocol'], '7');

      final wssUri = buildReverbWebSocketUri(
        host: 'my-connect-api.onrender.com',
        port: 443,
        appKey: 'prod-key',
        useTls: true,
      );
      expect(wssUri.scheme, 'wss');

      expect(
        broadcastingAuthUrl('https://my-connect-api.onrender.com/api'),
        'https://my-connect-api.onrender.com/broadcasting/auth',
      );
      expect(parseRealtimeEventId('{"id":"call_42"}'), 'call_42');
      expect(parseRealtimeEventId('bad-json'), isNull);
      expect(parseRealtimeEventId(null), isNull);
    });

    test('emits events on eventStream and invalidates matching REST providers', () async {
      final repo = _MockCallRepository();
      when(() => repo.getCalls(pendingOnly: true, limit: 1)).thenAnswer(
        (_) async => const Success(CursorPage<Call>(items: [], nextCursor: null)),
      );

      final container = ProviderContainer(
        overrides: [callRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      final service = container.read(realtimeServiceProvider);
      final emitted = <RealtimeEvent>[];
      final sub = service.eventStream.listen(emitted.add);
      addTearDown(sub.cancel);

      await service.connect('emp_01');
      service.handleEvent(
        eventName: 'call.disposition_required',
        channelName: 'private-employee.emp_01',
        data: '{"id":"call_77"}',
      );
      await service.disconnect();
      await Future<void>.delayed(Duration.zero);

      expect(emitted, hasLength(1));
      expect(emitted.first.eventName, 'call.disposition_required');
      expect(emitted.first.channelName, 'private-employee.emp_01');
      expect(emitted.first.payload?['id'], 'call_77');
      verify(() => repo.getCalls(pendingOnly: true, limit: 1)).called(1);
    });
  });
}
