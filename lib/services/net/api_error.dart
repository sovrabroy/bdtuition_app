import 'dart:io';
import 'package:dio/dio.dart';

/// A normalized, user-safe error.
///
/// [message] is ALWAYS safe to show directly in a SnackBar or dialog — it never
/// contains a raw exception dump, stack frame or server internals. [statusCode]
/// and [fieldErrors] are optional extras for callers that want to react (e.g.
/// highlight a specific form field on a 422 validation error).
class ApiException implements Exception {
  final String message;
  final int? statusCode;
  final Map<String, String>? fieldErrors;
  final DioExceptionType? type;

  const ApiException(
    this.message, {
    this.statusCode,
    this.fieldErrors,
    this.type,
  });

  /// True when the failure was a lack of connectivity (offline / timeout),
  /// so the UI can offer a "Retry" affordance instead of a generic error.
  bool get isNetwork =>
      type == DioExceptionType.connectionError ||
      type == DioExceptionType.connectionTimeout ||
      type == DioExceptionType.sendTimeout ||
      type == DioExceptionType.receiveTimeout;

  /// True when the session is no longer valid (token expired / not allowed).
  bool get isUnauthorized => statusCode == 401 || statusCode == 419;

  @override
  String toString() => message;
}

/// Turns ANY thrown error (Dio, socket, or arbitrary) into a clean
/// [ApiException] with a human-readable message. Centralised here so every
/// screen shows consistent, premium error copy instead of ad-hoc strings.
class ApiErrorHandler {
  const ApiErrorHandler._();

  /// Just the user-facing message — the common case for a SnackBar.
  static String friendly(Object? error) => parse(error).message;

  /// Full normalized error, including status code + field errors.
  static ApiException parse(Object? error) {
    if (error is ApiException) return error;

    if (error is DioException) {
      switch (error.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.sendTimeout:
        case DioExceptionType.receiveTimeout:
          return ApiException(
            'The connection timed out. Please check your internet and try again.',
            type: error.type,
          );
        case DioExceptionType.connectionError:
          return ApiException(
            'No internet connection. Please check your network and try again.',
            type: DioExceptionType.connectionError,
          );
        case DioExceptionType.badCertificate:
          return const ApiException(
            'Could not establish a secure connection. Please try again.',
          );
        case DioExceptionType.cancel:
          return const ApiException('The request was cancelled.');
        case DioExceptionType.badResponse:
          return _fromResponse(error);
        case DioExceptionType.transformTimeout:
          case DioExceptionType.unknown:
          if (error.error is SocketException) {
            return const ApiException(
              'No internet connection. Please check your network and try again.',
              type: DioExceptionType.connectionError,
            );
          }
          return ApiException(_clean(error.message));
      }
    }

    if (error is SocketException) {
      return const ApiException(
        'No internet connection. Please check your network and try again.',
        type: DioExceptionType.connectionError,
      );
    }

    return ApiException(_clean(error?.toString()));
  }

  /// Extracts the best message from an HTTP error response body. Handles the
  /// Laravel shapes this backend uses: `{message: "..."}` and validation
  /// `{message: "...", errors: {field: [msg, ...]}}`.
  static ApiException _fromResponse(DioException error) {
    final res = error.response;
    final status = res?.statusCode;
    final data = res?.data;

    String? serverMessage;
    Map<String, String>? fields;

    if (data is Map) {
      final m = data['message'];
      if (m is String && m.trim().isNotEmpty) {
        serverMessage = m.trim();
      }

      final errs = data['errors'];
      if (errs is Map && errs.isNotEmpty) {
        final f = <String, String>{};
        errs.forEach((k, v) {
          final msg = (v is List && v.isNotEmpty) ? v.first.toString() : v.toString();
          f[k.toString()] = msg;
        });
        fields = f;
        // Prefer a specific validation message over a generic top-level one.
        if (serverMessage == null && f.values.isNotEmpty) {
          serverMessage = f.values.first;
        }
      }
    } else if (data is String && data.trim().isNotEmpty && data.trim().length < 160) {
      serverMessage = data.trim();
    }

    return ApiException(
      serverMessage ?? _statusMessage(status),
      statusCode: status,
      fieldErrors: fields,
      type: DioExceptionType.badResponse,
    );
  }

  static String _statusMessage(int? status) {
    switch (status) {
      case 400:
        return 'The request could not be processed. Please try again.';
      case 401:
        return 'Your session has expired. Please log in again.';
      case 403:
        return 'You do not have permission to do that.';
      case 404:
        return 'We could not find what you were looking for.';
      case 419:
        return 'Your session has expired. Please log in again.';
      case 422:
        return 'Please check the details you entered and try again.';
      case 429:
        return 'Too many attempts. Please wait a moment and try again.';
    }
    if (status != null && status >= 500) {
      return 'The server had a problem. Please try again shortly.';
    }
    return 'Something went wrong. Please try again.';
  }

  /// Never let a raw exception string reach the user. Anything that looks like
  /// a dump (contains "Exception", stack markers, or is very long) is replaced
  /// with a friendly generic.
  static String _clean(String? raw) {
    final trimmed = raw?.trim() ?? '';
    if (trimmed.isEmpty) return 'Something went wrong. Please try again.';
    final lower = trimmed.toLowerCase();
    if (lower.contains('exception') ||
        lower.contains('errno') ||
        trimmed.contains('#0') ||
        trimmed.length > 140) {
      return 'Something went wrong. Please try again.';
    }
    return trimmed;
  }
}
