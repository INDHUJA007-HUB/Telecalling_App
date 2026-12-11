import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myconnect/core/errors.dart';
import 'package:myconnect/data/api/dio_client.dart';
import 'package:myconnect/services/session_store.dart';

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this._handler);

  final ResponseBody Function(RequestOptions options) _handler;
  RequestOptions? lastOptions;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    lastOptions = options;
    return _handler(options);
  }
}

void main() {
  group('Dio client interceptors', () {
    test('attaches bearer token from SessionStore', () async {
      final sessionStore = MemorySessionStore();
      await sessionStore.saveSession(token: 'test-token-123', profileId: 'emp_1');
      final adapter = _StubAdapter(
        (_) => ResponseBody.fromString(
          jsonEncode({'ok': true}),
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        ),
      );

      final dio = createDio(
        sessionStore: sessionStore,
        baseUrl: 'https://staging.example.com/api/v1',
        httpClientAdapter: adapter,
      );

      await dio.get<Map<String, dynamic>>('/me');
      expect(
        adapter.lastOptions?.headers['Authorization'],
        'Bearer test-token-123',
      );
    });

    test('maps contract 409 DISPOSITION_REQUIRED envelope to AppError', () async {
      final sessionStore = MemorySessionStore();
      final adapter = _StubAdapter(
        (_) => ResponseBody.fromString(
          jsonEncode({
            'error': {
              'code': 'DISPOSITION_REQUIRED',
              'message': 'Save the pending outcome first.',
              'details': {'pending_call_id': 'call_77'},
            },
          }),
          409,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        ),
      );

      final dio = createDio(
        sessionStore: sessionStore,
        baseUrl: 'https://staging.example.com/api/v1',
        httpClientAdapter: adapter,
      );

      final result = await runApiCall(() => dio.post<void>('/calls'));
      expect(result.isSuccess, isFalse);
      final error = result.errorOrNull!;
      expect(error.code, AppErrorCode.dispositionRequired);
      expect(error.statusCode, 409);
      expect(error.pendingCallId, 'call_77');
    });
  });
}
