import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:saudiaaaa/core/demo/demo_backend.dart';
import 'package:saudiaaaa/core/network/api_config.dart';

/// Answers every request from [DemoBackend] instead of the network.
///
/// It sits last in the request chain, so the request has already been signed
/// by the auth interceptor, and it resolves with the following response
/// interceptors on, so a 401 still goes through the normal refresh path.
class DemoBackendInterceptor extends Interceptor {
  DemoBackendInterceptor({DemoBackend? backend})
      : _backend = backend ?? DemoBackend.instance;

  final DemoBackend _backend;

  /// A short pause, so loading states show the way they do on a real
  /// connection.
  static const Duration latency = Duration(milliseconds: 350);

  /// A client for the token refresh call that is also answered by the demo
  /// backend (the auth interceptor refreshes through a separate client).
  static Dio refreshClient({DemoBackend? backend}) {
    final dio = Dio(
      BaseOptions(
        baseUrl: ApiConfig.baseUrl,
        contentType: Headers.jsonContentType,
        responseType: ResponseType.json,
        validateStatus: (status) => status != null,
      ),
    );
    dio.interceptors.add(DemoBackendInterceptor(backend: backend));
    return dio;
  }

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    await Future<void>.delayed(latency);

    final auth = options.headers['Authorization'];
    final key = options.headers['Idempotency-Key'];

    DemoResponse reply;
    try {
      reply = _backend.handle(
        DemoRequest(
          method: options.method,
          path: options.path,
          query: options.queryParameters,
          body: options.data,
          bearer: auth is String && auth.startsWith('Bearer ')
              ? auth.substring('Bearer '.length)
              : null,
          idempotencyKey: key is String ? key : null,
        ),
      );
    } catch (e) {
      reply = DemoResponse.error(500, 'DEMO_ERROR', 'Demo backend error: $e');
    }

    handler.resolve(
      Response<dynamic>(
        requestOptions: options,
        statusCode: reply.status,
        // A JSON round trip, so the app gets its own copy with the types
        // real decoding produces — never the backend's live objects.
        data: reply.body == null ? null : jsonDecode(jsonEncode(reply.body)),
      ),
      true,
    );
  }
}
