import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:saudiaaaa/core/network/api_config.dart';
import 'package:saudiaaaa/core/network/session_events.dart';
import 'package:saudiaaaa/core/storage/token_storage.dart';

/// Signs outgoing requests and keeps the session alive.
///
/// On a 401 from an authenticated call it exchanges the refresh token for a
/// new pair (`POST /auth/refresh`) and replays the request once. Only when the
/// server rejects the refresh token itself is the session dropped.
///
/// Guarantees:
/// * **Single flight** — a burst of parallel 401s triggers one refresh; every
///   waiting request replays with the new token.
/// * **No loops** — a replayed request that is rejected again ends the session
///   instead of refreshing a second time.
/// * **No stale wipes** — a late 401 for a request signed with an *old* token
///   never clears a newer session (e.g. one the user just logged in to).
/// * **Offline-safe** — if the refresh call cannot reach the server, the user
///   is not logged out; the original error surfaces and the next call retries.
class AuthInterceptor extends Interceptor {
  AuthInterceptor({
    required TokenStorage tokenStorage,
    required SessionEvents sessionEvents,
    required Dio dio,
    Dio? refreshDio,
  })  : _tokenStorage = tokenStorage,
        _sessionEvents = sessionEvents,
        _dio = dio,
        _refreshDio = refreshDio;

  final TokenStorage _tokenStorage;
  final SessionEvents _sessionEvents;

  /// The client requests are replayed through, so a replay passes the whole
  /// interceptor chain again (signing, logging, retry).
  final Dio _dio;

  /// A bare client for the refresh call. It must not carry this interceptor:
  /// a 401 from `/auth/refresh` would otherwise try to refresh itself.
  Dio? _refreshDio;

  /// The in-flight refresh, shared by every request that hits a 401 meanwhile.
  Future<bool>? _refreshing;

  /// Access tokens this interceptor replaced, mapped to their successor. A
  /// request signed with an old token is replayed only onto the token that a
  /// refresh produced from it — never onto a different account's session.
  final _refreshedFrom = <String, String>{};

  static const _kReplayed = 'auth.replayedAfterRefresh';

  /// Endpoints that establish a session. They are sent without a token, and a
  /// 401 from them means "bad credentials", not "session expired".
  static const _publicPaths = <String>{
    ApiEndpoints.login,
    ApiEndpoints.register,
    ApiEndpoints.refresh,
  };

  /// Signed, but a 401 from them must not trigger a refresh or a forced
  /// logout: logging out with an expired token is still a successful logout.
  static const _noRecoveryPaths = <String>{
    ..._publicPaths,
    ApiEndpoints.logout,
  };

  static bool _matches(Set<String> paths, String path) =>
      paths.any(path.contains);

  Dio get _bareClient => _refreshDio ??= Dio(
        BaseOptions(
          baseUrl: _dio.options.baseUrl,
          connectTimeout: _dio.options.connectTimeout,
          receiveTimeout: _dio.options.receiveTimeout,
          sendTimeout: _dio.options.sendTimeout,
          contentType: Headers.jsonContentType,
          responseType: ResponseType.json,
          validateStatus: (status) => status != null,
        ),
      );

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (!_matches(_publicPaths, options.path)) {
      // Don't send a token we already know is being replaced.
      final pending = _refreshing;
      if (pending != null) {
        try {
          await pending;
        } catch (_) {
          // The refresh reports its own outcome; send with whatever we have.
        }
        // The refresh ended the session: don't send a request that can only
        // come back 401 (and signal a second logout).
        if ((_tokenStorage.accessToken ?? '').isEmpty) {
          handler.reject(
            DioException(
              requestOptions: options,
              type: DioExceptionType.cancel,
              error: 'Session ended while waiting for token refresh',
            ),
          );
          return;
        }
      }
      _sign(options, _tokenStorage.accessToken);
    }
    handler.next(options);
  }

  @override
  Future<void> onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) async {
    // ApiService uses `validateStatus: < 500`, so a 401 arrives here as a
    // resolved response rather than an error.
    if (!_needsRecovery(response.statusCode, response.requestOptions)) {
      handler.next(response);
      return;
    }

    final retry = await _recover(response.requestOptions);
    if (retry == null) {
      handler.next(response);
      return;
    }
    try {
      handler.resolve(await _dio.fetch<dynamic>(retry));
    } on DioException catch (e) {
      handler.reject(e);
    }
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    // Only reachable for a 401 if the validateStatus policy ever changes.
    if (!_needsRecovery(err.response?.statusCode, err.requestOptions)) {
      handler.next(err);
      return;
    }

    final retry = await _recover(err.requestOptions);
    if (retry == null) {
      handler.next(err);
      return;
    }
    try {
      handler.resolve(await _dio.fetch<dynamic>(retry));
    } on DioException catch (e) {
      handler.next(e);
    }
  }

  bool _needsRecovery(int? status, RequestOptions options) =>
      status == 401 && !_matches(_noRecoveryPaths, options.path);

  /// Returns [options] re-signed with a fresh token, ready to replay, or null
  /// when the original 401 should reach the caller unchanged.
  Future<RequestOptions?> _recover(RequestOptions options) async {
    final sentToken = _bearerOf(options);

    if (options.extra[_kReplayed] == true) {
      // Rejected even with a fresh token. If another refresh is running, let
      // it finish first: its new token makes the check below a no-op instead
      // of a false logout.
      final pending = _refreshing;
      if (pending != null) {
        try {
          await pending;
        } catch (_) {
          // The refresh reports its own outcome through storage.
        }
      }
      await _expireIfCurrent(sentToken);
      return null;
    }

    final current = _tokenStorage.accessToken;
    final hasOtherToken =
        current != null && current.isNotEmpty && current != sentToken;

    if (hasOtherToken) {
      // Replay only if a refresh turned the token this request carried into
      // the current one. Otherwise the current token belongs to a newer
      // session (possibly another user): hand back the 401, wipe nothing.
      // Follow the chain: old → new → newer, after back-to-back refreshes.
      var token = sentToken;
      final seen = <String>{};
      while (token != null && token != current && seen.add(token)) {
        token = _refreshedFrom[token];
      }
      if (token != current) return null;
    } else if (!await _refreshOnce(sentToken)) {
      return null;
    }

    final retry = options.copyWith(
      extra: {...options.extra, _kReplayed: true},
    );
    _sign(retry, _tokenStorage.accessToken);
    return retry;
  }

  /// Joins the refresh already running, or starts one.
  Future<bool> _refreshOnce(String? sentToken) {
    final running = _refreshing;
    if (running != null) return running;

    final future = _refresh(sentToken);
    _refreshing = future;
    return future.whenComplete(() => _refreshing = null);
  }

  Future<bool> _refresh(String? sentToken) async {
    final refreshToken = _tokenStorage.refreshToken;
    if (refreshToken == null || refreshToken.isEmpty) {
      await _expireIfCurrent(sentToken);
      return false;
    }

    final Response<dynamic> response;
    try {
      response = await _bareClient.post<dynamic>(
        ApiEndpoints.refresh,
        data: {'refreshToken': refreshToken},
      );
    } on DioException catch (e) {
      // Offline or timed out: the session may still be valid. Keep it.
      if (kDebugMode) debugPrint('Token refresh failed to reach server: $e');
      return false;
    }

    final status = response.statusCode ?? 0;
    final raw = response.data;
    // Same envelope tolerance as the login parser: `{...}` or `{data: {...}}`.
    final body = raw is Map && raw['data'] is Map ? raw['data'] as Map : raw;
    if (status >= 200 && status < 300 && body is Map) {
      final access = body['accessToken'] ?? body['token'];
      final rotated = body['refreshToken'];
      if (access is String && access.isNotEmpty) {
        // The user logged out (or someone else logged in) while this refresh
        // was in flight: don't resurrect the old session.
        if (_tokenStorage.refreshToken != refreshToken) return false;
        if (sentToken != null) _refreshedFrom[sentToken] = access;
        await _tokenStorage.saveTokens(
          accessToken: access,
          // The backend rotates refresh tokens; keep the old one only if it
          // did not send a new one.
          refreshToken:
              rotated is String && rotated.isNotEmpty ? rotated : refreshToken,
        );
        return true;
      }
    }

    // 400/401/403: the refresh token is invalid, expired or revoked. A 2xx
    // without a usable token is treated the same way: retrying it would turn
    // every call into a 401 → refresh → 401 loop.
    final rejected = status >= 400 && status < 500 && status != 429;
    // Only a JSON answer counts: an HTML page with 200 (e.g. a captive Wi-Fi
    // portal) is a network problem, not a dead session.
    final unusable = status >= 200 && status < 300 && body is Map;
    if (rejected || unusable) {
      await _expireIfCurrent(sentToken);
    }
    // 429 / 5xx / unexpected body: transient. Keep the session.
    return false;
  }

  /// Ends the session — unless a newer one has replaced the token that failed.
  Future<void> _expireIfCurrent(String? failedToken) async {
    final current = _tokenStorage.accessToken;
    if (current != null && current.isNotEmpty && current != failedToken) {
      return;
    }
    _refreshedFrom.clear();
    await _tokenStorage.clear();
    _sessionEvents.signalUnauthorized();
  }

  static void _sign(RequestOptions options, String? token) {
    if (token != null && token.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $token';
    } else {
      options.headers.remove('Authorization');
    }
  }

  static String? _bearerOf(RequestOptions options) {
    final header = options.headers['Authorization'];
    if (header is! String || !header.startsWith('Bearer ')) return null;
    return header.substring('Bearer '.length);
  }
}
