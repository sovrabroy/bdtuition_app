import 'dart:developer' as dev;
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// Retries only *transient* network failures, and only for *safe* (idempotent)
/// requests. POST / PUT / PATCH / DELETE are NEVER retried automatically, so a
/// login, a payment, a tuition application or an OTP verify can never be
/// silently submitted twice. Backoff is short and the attempt count is capped.
class RetryInterceptor extends Interceptor {
  RetryInterceptor(this._dio, {this.maxRetries = 2});

  final Dio _dio;
  final int maxRetries;

  static const _safeMethods = {'GET', 'HEAD'};
  static const _attemptKey = 'retry_attempt';

  bool _isTransient(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.connectionError:
        return true;
      case DioExceptionType.badResponse:
        // Only transient gateway/availability codes — never 4xx.
        final code = e.response?.statusCode ?? 0;
        return code == 502 || code == 503 || code == 504;
      default:
        return false;
    }
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final options = err.requestOptions;
    final method = options.method.toUpperCase();
    final attempt = (options.extra[_attemptKey] as int?) ?? 0;

    final canRetry = _safeMethods.contains(method) &&
        _isTransient(err) &&
        attempt < maxRetries;

    if (!canRetry) {
      handler.next(err);
      return;
    }

    final nextAttempt = attempt + 1;
    // Simple linear backoff: 400ms, then 800ms.
    await Future<void>.delayed(Duration(milliseconds: 400 * nextAttempt));

    try {
      final response = await _dio.fetch<dynamic>(
        options.copyWith(
          extra: {...options.extra, _attemptKey: nextAttempt},
        ),
      );
      handler.resolve(response);
    } on DioException catch (e) {
      handler.next(e);
    }
  }
}

/// Compact request / response logger for DEBUG builds only. It never runs in
/// release, and it deliberately logs only the method, URI and status — never
/// headers (Authorization) or bodies (which can carry passwords / tokens).
class AppLogInterceptor extends Interceptor {
  static const _name = 'api';

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (kDebugMode) {
      dev.log('→ ${options.method} ${options.uri}', name: _name);
    }
    handler.next(options);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    if (kDebugMode) {
      dev.log(
        '← ${response.statusCode} ${response.requestOptions.uri}',
        name: _name,
      );
    }
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (kDebugMode) {
      final code = err.response?.statusCode?.toString() ?? '-';
      dev.log(
        '✗ $code ${err.requestOptions.uri} :: ${err.type.name}',
        name: _name,
        level: 1000,
      );
    }
    handler.next(err);
  }
}
