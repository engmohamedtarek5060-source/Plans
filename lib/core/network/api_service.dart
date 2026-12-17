import 'package:dio/dio.dart';
import 'package:saudiaaaa/core/demo/demo_backend_interceptor.dart';
import 'package:saudiaaaa/core/demo/demo_mode.dart';
import 'package:saudiaaaa/core/network/api_config.dart';
import 'package:saudiaaaa/core/network/api_exception.dart';
import 'package:saudiaaaa/core/network/interceptors/auth_interceptor.dart';
import 'package:saudiaaaa/core/network/interceptors/logging_interceptor.dart';
import 'package:saudiaaaa/core/network/interceptors/retry_interceptor.dart';
import 'package:saudiaaaa/core/network/session_events.dart';
import 'package:saudiaaaa/core/storage/token_storage.dart';
import 'package:saudiaaaa/core/utils/json_parse.dart';

/// The app's single HTTP entry point.
///
/// Wraps Dio so that no caller ever sees a [DioException]: every failure leaves
/// here as a typed [ApiException]. Repositories depend on this, not on Dio.
class ApiService {
  ApiService({
    required TokenStorage tokenStorage,
    required SessionEvents sessionEvents,
    Dio? dio,
    Dio? refreshDio,
  }) : _dio = dio ?? Dio() {
    _dio.options = BaseOptions(
      baseUrl: ApiConfig.baseUrl,
      connectTimeout: ApiConfig.connectTimeout,
      receiveTimeout: ApiConfig.receiveTimeout,
      sendTimeout: ApiConfig.sendTimeout,
      contentType: Headers.jsonContentType,
      responseType: ResponseType.json,
      // Let every status through to our own mapping so error bodies survive.
      validateStatus: (status) => status != null && status < 500,
    );

    _dio.interceptors.addAll([
      AuthInterceptor(
        tokenStorage: tokenStorage,
        sessionEvents: sessionEvents,
        dio: _dio,
        refreshDio: refreshDio ??
            (kDemoMode ? DemoBackendInterceptor.refreshClient() : null),
      ),
      const LoggingInterceptor(),
      // Last, so a retried request re-enters the chain above it and is signed
      // with the current token rather than replaying a stale header.
      RetryInterceptor(dio: _dio),
      // Local mode (the default; `--dart-define=DEMO_MODE=false` for the real
      // server): answer from the in-app sample company instead of the
      // network. Last, so requests arrive signed.
      if (kDemoMode) DemoBackendInterceptor(),
    ]);
  }

  final Dio _dio;

  /// Exposed for tests that need to stub the transport.
  Dio get dio => _dio;

  Future<Response<dynamic>> _send(
    Future<Response<dynamic>> Function() call,
  ) async {
    try {
      final response = await call();
      // validateStatus lets 4xx reach here; convert them to typed failures.
      final status = response.statusCode ?? 0;
      if (status >= 400) {
        throw DioException.badResponse(
          statusCode: status,
          requestOptions: response.requestOptions,
          response: response,
        );
      }
      return response;
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException.malformed(e.toString());
    }
  }

  /// GET returning a JSON object.
  Future<Map<String, dynamic>> getObject(
    String path, {
    Map<String, dynamic>? query,
  }) async {
    final res = await _send(() => _dio.get<dynamic>(path, queryParameters: query));
    final data = res.data;
    if (data is Map) return Map<String, dynamic>.from(data);
    throw ApiException.malformed('Expected a JSON object at $path');
  }

  /// GET returning a JSON array (bare, or wrapped in `data`/`items`).
  Future<List<Map<String, dynamic>>> getList(
    String path, {
    Map<String, dynamic>? query,
  }) async {
    final res = await _send(() => _dio.get<dynamic>(path, queryParameters: query));
    return asListResponse(res.data);
  }

  /// POST returning a JSON object.
  ///
  /// [idempotencyKey] is sent as `Idempotency-Key` so a create or a financial
  /// action that is re-sent (double tap, retry after a lost reply) has one
  /// effect only (p.19 step 5, p.20 "pressing twice → one effect").
  Future<Map<String, dynamic>> postObject(
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    String? idempotencyKey,
  }) async {
    final res = await _send(
      () => _dio.post<dynamic>(
        path,
        data: body,
        queryParameters: query,
        options: _options(idempotencyKey),
      ),
    );
    return _objectOrEmpty(res.data, path);
  }

  /// PATCH returning a JSON object (an empty body yields `{}`).
  Future<Map<String, dynamic>> patchObject(
    String path, {
    Object? body,
    String? idempotencyKey,
  }) async {
    final res = await _send(
      () => _dio.patch<dynamic>(
        path,
        data: body,
        options: _options(idempotencyKey),
      ),
    );
    return _objectOrEmpty(res.data, path);
  }

  /// DELETE where the response body is irrelevant.
  Future<void> delete(String path) =>
      _send(() => _dio.delete<dynamic>(path));

  /// POST where the response body is irrelevant (e.g. logout).
  Future<void> post(String path, {Object? body}) =>
      _send(() => _dio.post<dynamic>(path, data: body));

  static Options? _options(String? idempotencyKey) => idempotencyKey == null
      ? null
      : Options(headers: {'Idempotency-Key': idempotencyKey});

  /// Writes often answer `201 {…}`, but some answer `204` or a bare id. Only a
  /// non-object, non-empty body is treated as malformed.
  static Map<String, dynamic> _objectOrEmpty(Object? data, String path) {
    if (data is Map) return Map<String, dynamic>.from(data);
    if (data == null || (data is String && data.trim().isEmpty)) {
      return const <String, dynamic>{};
    }
    if (data is num) return <String, dynamic>{'id': data};
    throw ApiException.malformed('Expected a JSON object at $path');
  }
}
