import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:myconnect_api/myconnect_api.dart';

import '../../core/config/app_config.dart';
import '../../core/errors.dart';
import '../../core/result.dart';
import '../../services/session_store.dart';

/// Builds a configured [Dio] instance with bearer auth and contract error mapping.
Dio createDio({
  required SessionStore sessionStore,
  String? baseUrl,
  HttpClientAdapter? httpClientAdapter,
  VoidCallback? onUnauthenticated,
}) {
  final resolvedBaseUrl = (baseUrl != null && baseUrl.isNotEmpty)
      ? baseUrl
      : AppConfig.apiBaseUrl;

  final dio = Dio(
    BaseOptions(
      baseUrl: resolvedBaseUrl,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 45),
      headers: const <String, Object?>{
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
    ),
  );

  if (httpClientAdapter != null) {
    dio.httpClientAdapter = httpClientAdapter;
  }

  dio.interceptors.addAll([
    _BearerTokenInterceptor(sessionStore),
    _ErrorMappingInterceptor(onUnauthenticated: onUnauthenticated),
  ]);

  return dio;
}

/// Builds the generated [MyconnectApi] client backed by [createDio].
MyconnectApi createMyconnectApi({
  required SessionStore sessionStore,
  String? baseUrl,
  HttpClientAdapter? httpClientAdapter,
  VoidCallback? onUnauthenticated,
}) {
  final dio = createDio(
    sessionStore: sessionStore,
    baseUrl: baseUrl,
    httpClientAdapter: httpClientAdapter,
    onUnauthenticated: onUnauthenticated,
  );
  return MyconnectApi(dio: dio, interceptors: const []);
}

/// Runs an API call and maps any thrown error into a [Failure<T>].
Future<Result<T>> runApiCall<T>(Future<T> Function() action) async {
  try {
    return Success<T>(await action());
  } catch (error) {
    return Failure<T>(toAppError(error));
  }
}

/// Extracts a normalized [AppError] from any thrown error.
AppError toAppError(Object error) {
  if (error is AppError) {
    return error;
  }
  if (error is DioException) {
    final inner = error.error;
    if (inner is AppError) {
      return inner;
    }
    return _mapDioException(error);
  }
  return AppError(
    code: AppErrorCode.unknown,
    message: error.toString(),
  );
}

AppError _mapDioException(DioException err) {
  switch (err.type) {
    case DioExceptionType.connectionTimeout:
    case DioExceptionType.sendTimeout:
    case DioExceptionType.receiveTimeout:
    case DioExceptionType.transformTimeout:
      return AppError(
        code: AppErrorCode.timeout,
        message: 'Request timed out. Please try again.',
        statusCode: err.response?.statusCode,
      );
    case DioExceptionType.connectionError:
      return AppError(
        code: AppErrorCode.network,
        message: 'No internet connection.',
        statusCode: err.response?.statusCode,
      );
    case DioExceptionType.badResponse:
      final response = err.response;
      final statusCode = response?.statusCode;
      final data = response?.data;
      if (data is Map) {
        final mapped = AppError.fromEnvelope(
          Map<String, dynamic>.from(data),
          statusCode: statusCode,
        );
        if (statusCode == 429) {
          final retryAfter = response?.headers.value('retry-after');
          if (retryAfter != null && retryAfter.trim().isNotEmpty) {
            return AppError(
              code: AppErrorCode.rateLimited,
              message:
                  'Too many requests. Retry after ${retryAfter.trim()}s.',
              details: mapped.details,
              statusCode: 429,
            );
          }
        }
        return mapped;
      }
      return AppError(
        code: AppErrorCode.fromWire(null, statusCode: statusCode),
        message: response?.statusMessage ?? 'Request failed.',
        statusCode: statusCode,
      );
    case DioExceptionType.badCertificate:
    case DioExceptionType.cancel:
    case DioExceptionType.unknown:
      return AppError(
        code: AppErrorCode.unknown,
        message: err.message ?? 'Unexpected error.',
        statusCode: err.response?.statusCode,
      );
  }
}

class _BearerTokenInterceptor extends Interceptor {
  _BearerTokenInterceptor(this._sessionStore);

  final SessionStore _sessionStore;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final token = await _sessionStore.readToken();
    if (token != null &&
        token.isNotEmpty &&
        !options.headers.containsKey('Authorization')) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }
}

class _ErrorMappingInterceptor extends Interceptor {
  _ErrorMappingInterceptor({this.onUnauthenticated});

  final VoidCallback? onUnauthenticated;

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final mapped = _mapDioException(err);
    final path = err.requestOptions.path;
    final isAuthEndpoint =
        path.endsWith('/auth/login') ||
        path.endsWith('/auth/activate') ||
        path.endsWith('/auth/logout');
    if (mapped.code == AppErrorCode.unauthenticated && !isAuthEndpoint) {
      onUnauthenticated?.call();
    }
    handler.next(err.copyWith(error: mapped));
  }
}
