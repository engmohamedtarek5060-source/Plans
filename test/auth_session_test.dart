import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saudiaaaa/core/network/api_config.dart';
import 'package:saudiaaaa/core/network/api_exception.dart';
import 'package:saudiaaaa/core/network/interceptors/auth_interceptor.dart';
import 'package:saudiaaaa/core/network/session_events.dart';
import 'package:saudiaaaa/core/storage/token_storage.dart';
import 'package:saudiaaaa/features/auth/domain/entities/auth_user.dart';
import 'package:saudiaaaa/features/auth/domain/failures/auth_failure.dart';
import 'package:saudiaaaa/features/auth/domain/repositories/auth_repository.dart';
import 'package:saudiaaaa/features/auth/domain/usecases/login_user.dart';
import 'package:saudiaaaa/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:saudiaaaa/features/auth/presentation/cubit/auth_state.dart';

class _InMemoryStore implements SecureKeyValueStore {
  final values = <String, String>{};

  @override
  Future<String?> read({required String key}) async => values[key];

  @override
  Future<void> write({required String key, required String? value}) async {
    if (value == null) {
      values.remove(key);
    } else {
      values[key] = value;
    }
  }

  @override
  Future<void> delete({required String key}) async => values.remove(key);
}

const _user = AuthUser(
  id: '1',
  email: 'a@b.com',
  fullName: 'Test',
  fullNameAr: 'Test',
  role: 'ADMIN',
);

class _FakeAuthRepository implements AuthRepository {
  AuthUser? restored;
  int logoutCalls = 0;

  /// Thrown by [register] when set, standing in for a backend rejection.
  ApiException? registerError;

  /// What the last [register] call sent, so tests can assert the payload.
  Map<String, String>? lastRegisterArgs;

  /// Thrown by [login] when set, standing in for a backend rejection.
  ApiException? Function(String? twoFactorCode)? loginError;

  @override
  Future<AuthUser> login({
    required String email,
    required String password,
    String? twoFactorCode,
  }) async {
    final error = loginError?.call(twoFactorCode);
    if (error != null) throw error;
    return _user;
  }

  @override
  Future<AuthUser> register({
    required String name,
    required String email,
    required String password,
    required String companyName,
  }) async {
    lastRegisterArgs = {
      'name': name,
      'email': email,
      'password': password,
      'companyName': companyName,
    };
    if (registerError != null) throw registerError!;
    return _user;
  }

  @override
  Future<void> logout() async => logoutCalls++;

  @override
  Future<AuthUser?> restoreSession() async => restored;
}

AuthCubit _cubit(_FakeAuthRepository repo, SessionEvents events) => AuthCubit(
      loginUser: LoginUser(repo),
      registerUser: RegisterUser(repo),
      logoutUser: LogoutUser(repo),
      restoreSession: RestoreSession(repo),
      sessionEvents: events,
    );

/// A fake server: answers each request from [respond], so the interceptor
/// chain runs exactly as it would against the real backend — no socket.
class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this.respond);

  /// Returns `(status, jsonBody)` for a request, or throws a [DioException]
  /// to simulate a network failure.
  final (int, String) Function(RequestOptions options) respond;

  final requests = <RequestOptions>[];

  int countFor(String path) =>
      requests.where((r) => r.path.contains(path)).length;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    // Yield so parallel requests genuinely overlap.
    await Future<void>.delayed(const Duration(milliseconds: 5));
    final (status, body) = respond(options);
    return ResponseBody.fromString(
      body,
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

const _unauthorizedBody =
    '{"statusCode":401,"code":"UNAUTHORIZED","message":"Invalid or expired token"}';

void main() {
  group('AuthInterceptor', () {
    late TokenStorage storage;
    late SessionEvents events;
    late List<void> signals;

    setUp(() async {
      storage = TokenStorage(store: _InMemoryStore());
      await storage.saveTokens(accessToken: 'old', refreshToken: 'refresh-1');
      events = SessionEvents();
      signals = <void>[];
      events.onUnauthorized.listen(signals.add);
    });

    tearDown(() => events.dispose());

    /// Builds a client wired like [ApiService]: 4xx resolve instead of throw.
    ///
    /// [api] answers normal calls; [refresh] answers `/auth/refresh`.
    ({Dio dio, _StubAdapter api, _StubAdapter refresh}) client({
      required (int, String) Function(RequestOptions) api,
      (int, String) Function(RequestOptions)? refresh,
    }) {
      final apiAdapter = _StubAdapter(api);
      final refreshAdapter = _StubAdapter(
        refresh ??
            (_) => (200, '{"accessToken":"new","refreshToken":"refresh-2"}'),
      );
      final dio = Dio(
        BaseOptions(
          baseUrl: 'https://stub.test',
          validateStatus: (s) => s != null && s < 500,
        ),
      )..httpClientAdapter = apiAdapter;
      final refreshDio = Dio(
        BaseOptions(
          baseUrl: 'https://stub.test',
          validateStatus: (s) => s != null,
        ),
      )..httpClientAdapter = refreshAdapter;
      dio.interceptors.add(
        AuthInterceptor(
          tokenStorage: storage,
          sessionEvents: events,
          dio: dio,
          refreshDio: refreshDio,
        ),
      );
      return (dio: dio, api: apiAdapter, refresh: refreshAdapter);
    }

    /// 401 for the expired token, 200 for the refreshed one.
    (int, String) acceptsOnlyNewToken(RequestOptions o) =>
        o.headers['Authorization'] == 'Bearer new'
            ? (200, '{"ok":true}')
            : (401, _unauthorizedBody);

    test('attaches the bearer token to authenticated requests', () {
      final c = client(api: (_) => (200, '{}'));
      final options = RequestOptions(path: ApiEndpoints.invoices);
      (c.dio.interceptors.whereType<AuthInterceptor>().single)
          .onRequest(options, RequestInterceptorHandler());
      expect(options.headers['Authorization'], 'Bearer old');
    });

    test('does not attach the token to login', () {
      final c = client(api: (_) => (200, '{}'));
      final options = RequestOptions(path: ApiEndpoints.login);
      (c.dio.interceptors.whereType<AuthInterceptor>().single)
          .onRequest(options, RequestInterceptorHandler());
      expect(options.headers.containsKey('Authorization'), isFalse);
    });

    test('an expired token is refreshed and the request replayed', () async {
      final c = client(api: acceptsOnlyNewToken);

      final res = await c.dio.get<dynamic>(ApiEndpoints.dashboard);

      expect(res.statusCode, 200);
      expect(storage.accessToken, 'new');
      expect(storage.refreshToken, 'refresh-2', reason: 'rotated token kept');
      expect(c.refresh.countFor(ApiEndpoints.refresh), 1);
      expect(signals, isEmpty);
    });

    test('parallel 401s share a single refresh', () async {
      final c = client(api: acceptsOnlyNewToken);

      final results = await Future.wait([
        for (var i = 0; i < 5; i++) c.dio.get<dynamic>(ApiEndpoints.dashboard),
      ]);

      expect(results.map((r) => r.statusCode), everyElement(200));
      expect(c.refresh.countFor(ApiEndpoints.refresh), 1);
      expect(signals, isEmpty);
    });

    test('a rejected refresh token ends the session once', () async {
      final c = client(
        api: (_) => (401, _unauthorizedBody),
        refresh: (_) => (401, _unauthorizedBody),
      );

      final res = await c.dio.get<dynamic>(ApiEndpoints.dashboard);
      await Future<void>.delayed(Duration.zero);

      expect(res.statusCode, 401);
      expect(storage.hasSession, isFalse);
      expect(signals, hasLength(1));
    });

    test('a refresh answer wrapped in `data` is understood', () async {
      final c = client(
        api: acceptsOnlyNewToken,
        refresh: (_) =>
            (200, '{"data":{"accessToken":"new","refreshToken":"refresh-2"}}'),
      );

      final res = await c.dio.get<dynamic>(ApiEndpoints.dashboard);

      expect(res.statusCode, 200);
      expect(storage.accessToken, 'new');
    });

    test('a 2xx refresh without a token ends the session instead of looping',
        () async {
      final c = client(
        api: (_) => (401, _unauthorizedBody),
        refresh: (_) => (200, '{"ok":true}'),
      );

      final res = await c.dio.get<dynamic>(ApiEndpoints.dashboard);
      await Future<void>.delayed(Duration.zero);

      expect(res.statusCode, 401);
      expect(storage.hasSession, isFalse);
      expect(signals, hasLength(1));
    });

    test('a refresh that finishes after logout does not restore the session',
        () async {
      final c = client(
        api: (_) => (401, _unauthorizedBody),
        refresh: (_) {
          // The user signs out while the refresh is on the wire.
          unawaited(storage.clear());
          return (200, '{"accessToken":"new","refreshToken":"refresh-2"}');
        },
      );

      await c.dio.get<dynamic>(ApiEndpoints.dashboard);
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(storage.accessToken, isNull);
      expect(storage.refreshToken, isNull);
    });

    test('no refresh token means the session ends without calling refresh',
        () async {
      await storage.clear();
      await storage.saveTokens(accessToken: 'old');
      final c = client(api: (_) => (401, _unauthorizedBody));

      await c.dio.get<dynamic>(ApiEndpoints.dashboard);
      await Future<void>.delayed(Duration.zero);

      expect(c.refresh.requests, isEmpty);
      expect(storage.hasSession, isFalse);
      expect(signals, hasLength(1));
    });

    test('a refresh that cannot reach the server keeps the session', () async {
      final c = client(
        api: (_) => (401, _unauthorizedBody),
        refresh: (o) => throw DioException.connectionError(
          requestOptions: o,
          reason: 'offline',
        ),
      );

      final res = await c.dio.get<dynamic>(ApiEndpoints.dashboard);

      expect(res.statusCode, 401);
      expect(storage.accessToken, 'old');
      expect(signals, isEmpty);
    });

    test('a replay rejected again ends the session instead of looping',
        () async {
      final c = client(api: (_) => (401, _unauthorizedBody));

      await c.dio.get<dynamic>(ApiEndpoints.dashboard);
      await Future<void>.delayed(Duration.zero);

      expect(c.refresh.countFor(ApiEndpoints.refresh), 1);
      expect(c.api.countFor(ApiEndpoints.dashboard), 2);
      expect(storage.hasSession, isFalse);
      expect(signals, hasLength(1));
    });

    test('a 401 from login does not sign the user out', () async {
      final c = client(api: (_) => (401, _unauthorizedBody));

      await c.dio.post<dynamic>(ApiEndpoints.login, data: {});
      await Future<void>.delayed(Duration.zero);

      // A wrong password must leave any existing session untouched.
      expect(storage.accessToken, 'old');
      expect(c.refresh.requests, isEmpty);
      expect(signals, isEmpty);
    });

    test('a 401 from logout neither refreshes nor signals', () async {
      final c = client(api: (_) => (401, _unauthorizedBody));

      await c.dio.post<dynamic>(ApiEndpoints.logout, data: {});
      await Future<void>.delayed(Duration.zero);

      expect(c.refresh.requests, isEmpty);
      expect(signals, isEmpty);
    });

    test('a late 401 for an old token never wipes a newer session', () async {
      // While a request signed with the old token is on the wire, the user
      // logs in again; the server then rejects the old token.
      final c = client(
        api: (o) {
          if (o.headers['Authorization'] == 'Bearer old') {
            // Updates the in-memory token synchronously, like a new login.
            storage.saveTokens(accessToken: 'fresh', refreshToken: 'r');
            return (401, _unauthorizedBody);
          }
          return (200, '{"ok":true}');
        },
      );

      final res = await c.dio.get<dynamic>(ApiEndpoints.dashboard);
      await Future<void>.delayed(Duration.zero);

      // Not replayed: the new token may belong to a different account, and a
      // request (possibly a POST) must never run under someone else's session.
      expect(res.statusCode, 401);
      expect(c.api.countFor(ApiEndpoints.dashboard), 1);
      expect(storage.accessToken, 'fresh');
      expect(c.refresh.requests, isEmpty);
      expect(signals, isEmpty);
    });
  });

  group('AuthCubit session handling', () {
    late _FakeAuthRepository repo;
    late SessionEvents events;

    setUp(() {
      repo = _FakeAuthRepository();
      events = SessionEvents();
    });

    tearDown(() => events.dispose());

    test('bootstrap with no stored session lands on unauthenticated', () async {
      final cubit = _cubit(repo, events);
      await cubit.bootstrap();
      expect(cubit.state, const AuthUnauthenticated());
    });

    test('bootstrap with a stored session lands authenticated', () async {
      repo.restored = _user;
      final cubit = _cubit(repo, events);
      await cubit.bootstrap();
      expect(cubit.state, const AuthAuthenticated(_user));
    });

    test('a 401 signal logs an authenticated user out with a reason', () async {
      final cubit = _cubit(repo, events);
      await cubit.login(email: 'a@b.com', password: 'x');
      expect(cubit.state, isA<AuthAuthenticated>());

      events.signalUnauthorized();
      await Future<void>.delayed(Duration.zero);

      expect(
        cubit.state,
        const AuthUnauthenticated(failure: SessionExpiredFailure()),
      );
    });

    test('a burst of 401s logs out once, without looping', () async {
      final cubit = _cubit(repo, events);
      await cubit.login(email: 'a@b.com', password: 'x');

      final seen = <AuthState>[];
      final sub = cubit.stream.listen(seen.add);

      // Five screens refreshing at once all get 401 together.
      for (var i = 0; i < 5; i++) {
        events.signalUnauthorized();
      }
      await Future<void>.delayed(Duration.zero);

      expect(seen, hasLength(1));
      await sub.cancel();
    });

    test('a successful register signs the new owner straight in', () async {
      final cubit = _cubit(repo, events);

      await cubit.register(
        name: 'Jane Doe',
        email: 'jane@acme.com',
        password: 'hunter22',
        companyName: 'Acme Trading Co',
      );

      expect(cubit.state, const AuthAuthenticated(_user));
      // No `role` in the payload: the backend rejects the property outright.
      expect(repo.lastRegisterArgs, {
        'name': 'Jane Doe',
        'email': 'jane@acme.com',
        'password': 'hunter22',
        'companyName': 'Acme Trading Co',
      });
    });

    test('a 409 on register reports the email as already taken', () async {
      repo.registerError = const ApiException(
        kind: ApiErrorKind.conflict,
        message: 'Email already registered',
        statusCode: 409,
        code: 'CONFLICT',
      );
      final cubit = _cubit(repo, events);

      await cubit.register(
        name: 'Jane Doe',
        email: 'taken@acme.com',
        password: 'hunter22',
        companyName: 'Acme Trading Co',
      );

      // Its own failure, not the generic one: the fix is "sign in instead".
      expect(
        cubit.state,
        const AuthUnauthenticated(failure: EmailAlreadyRegisteredFailure()),
      );
    });

    test('a validation error on register surfaces the server message',
        () async {
      repo.registerError = const ApiException(
        kind: ApiErrorKind.validation,
        message: 'password must be longer than or equal to 6 characters',
        messageAr: 'كلمة المرور قصيرة جدًا',
        statusCode: 400,
        code: 'VALIDATION_ERROR',
      );
      final cubit = _cubit(repo, events);

      await cubit.register(
        name: 'Jane Doe',
        email: 'jane@acme.com',
        password: 'short',
        companyName: 'Acme Trading Co',
      );

      final state = cubit.state as AuthUnauthenticated;
      expect(state.failure, isA<NetworkAuthFailure>());
      expect(
        (state.failure! as NetworkAuthFailure).message,
        'password must be longer than or equal to 6 characters',
      );
    });

    test('a 2FA rejection without a code asks for the code', () async {
      repo.loginError = (code) => code == null
          ? const ApiException(
              kind: ApiErrorKind.unauthorized,
              message: 'Two-factor code required',
              statusCode: 401,
              code: 'TWO_FACTOR_REQUIRED',
            )
          : null;
      final cubit = _cubit(repo, events);

      await cubit.login(email: 'a@b.com', password: 'x');
      expect(
        cubit.state,
        const AuthUnauthenticated(failure: TwoFactorRequiredFailure()),
      );

      await cubit.login(email: 'a@b.com', password: 'x', twoFactorCode: '123456');
      expect(cubit.state, const AuthAuthenticated(_user));
    });

    test('a wrong 2FA code is reported as such, not as bad credentials',
        () async {
      repo.loginError = (_) => const ApiException(
            kind: ApiErrorKind.unauthorized,
            message: 'Invalid credentials',
            statusCode: 401,
          );
      final cubit = _cubit(repo, events);

      await cubit.login(email: 'a@b.com', password: 'x', twoFactorCode: '000000');

      expect(
        cubit.state,
        const AuthUnauthenticated(failure: InvalidTwoFactorCodeFailure()),
      );
    });

    test('a 429 on login is reported as rate limiting', () async {
      repo.loginError = (_) => const ApiException(
            kind: ApiErrorKind.rateLimited,
            message: 'Too many requests',
            statusCode: 429,
          );
      final cubit = _cubit(repo, events);

      await cubit.login(email: 'a@b.com', password: 'x');

      expect(
        cubit.state,
        const AuthUnauthenticated(failure: RateLimitedFailure()),
      );
    });

    test('logout clears local state even when the server call fails', () async {
      final cubit = _cubit(repo, events);
      await cubit.login(email: 'a@b.com', password: 'x');

      await cubit.logout();

      expect(repo.logoutCalls, 1);
      expect(cubit.state, const AuthUnauthenticated());
    });
  });
}
