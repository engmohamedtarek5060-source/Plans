import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:saudiaaaa/core/demo/demo_accounts.dart';
import 'package:saudiaaaa/core/demo/demo_backend.dart';
import 'package:saudiaaaa/core/demo/demo_database.dart';
import 'package:saudiaaaa/core/utils/json_parse.dart';
import 'package:saudiaaaa/features/auth/data/models/auth_user_model.dart';

/// The users table of the local database: accounts are stored rows with
/// hashed passwords, saved with the company, and the client account signs
/// in and sees everything.
void main() {
  final today = DateTime(2026, 10, 15, 12);

  DemoResponse send(
    DemoBackend backend,
    String? token,
    String method,
    String path, {
    Object? body,
  }) =>
      backend.handle(
        DemoRequest(method: method, path: path, body: body, bearer: token),
      );

  DemoResponse login(DemoBackend backend, String email, String password) =>
      send(
        backend,
        null,
        'POST',
        '/auth/login',
        body: {'email': email, 'password': password},
      );

  String tokenOf(DemoResponse r) =>
      AuthSessionModel.fromJson(asMap(r.body)).accessToken;

  test('the client account signs in with its own password only', () {
    final backend = DemoBackend(now: today);
    expect(
      login(backend, kClientAccount.email, kClientAccountPassword).status,
      200,
    );
    expect(
      login(backend, kClientAccount.email, kDemoAccountPassword).status,
      401,
    );
    expect(login(backend, kClientAccount.email, 'wrong').status, 401);
    // Typed loosely, as people do.
    expect(
      login(backend, '  Client@PlansKSA.cloud ', kClientAccountPassword)
          .status,
      200,
    );
  });

  test('the client account sees every part of the app, with data', () {
    final backend = DemoBackend(now: today);
    final token =
        tokenOf(login(backend, kClientAccount.email, kClientAccountPassword));

    final me = asMap(send(backend, token, 'GET', '/auth/me').body);
    expect(me['email'], kClientAccount.email);
    expect(me['isOwner'], isTrue);

    for (final path in [
      '/reports/dashboard',
      '/sales/invoices',
      '/sales/customers',
      '/inventory/products',
      '/inventory/warehouses',
      '/inventory/stock-movements',
      '/banking/accounts',
      '/hr/employees',
      '/hr/expense-claims',
      '/notifications',
      '/pos/sales',
      '/cfo360/platform/overview',
    ]) {
      expect(send(backend, token, 'GET', path).status, 200, reason: path);
    }
    expect(
      asListResponse(send(backend, token, 'GET', '/sales/invoices').body),
      isNotEmpty,
    );
    expect(
      asListResponse(send(backend, token, 'GET', '/hr/expense-claims').body)
          .length,
      greaterThanOrEqualTo(12),
    );
  });

  test('accounts are stored as rows with salted hashes, never passwords', () {
    final backend = DemoBackend(now: today);
    final saved = jsonEncode(backend.snapshot());
    final users = asMapList(backend.snapshot()['users']);

    expect(users.map((u) => u['email']), contains(kClientAccount.email));
    expect(users.length, kDemoAccounts.length + 1);
    for (final user in users) {
      expect(asString(user['passwordHash']), hasLength(64));
      expect(asString(user['passwordSalt']), isNotEmpty);
    }
    expect(saved, isNot(contains(kClientAccountPassword)));
    expect(saved, isNot(contains(kDemoAccountPassword)));
  });

  test('a deactivated row can no longer sign in, and its tokens stop', () {
    final backend = DemoBackend(now: today);
    final token =
        tokenOf(login(backend, kClientAccount.email, kClientAccountPassword));

    // The saved company, with the client's row switched off.
    final data = asMap(jsonDecode(jsonEncode(backend.snapshot())));
    for (final user in (data['users'] as List).cast<Map<String, dynamic>>()) {
      if (user['email'] == kClientAccount.email) user['isActive'] = false;
    }
    final restored = DemoBackend(now: today);
    expect(restored.restore(data), isTrue);

    expect(
      login(restored, kClientAccount.email, kClientAccountPassword).status,
      401,
    );
    expect(send(restored, token, 'GET', '/auth/me').status, 401);
  });

  test('the users table survives a restart through the database', () async {
    final store = MemoryDemoStore();
    final first = DemoBackend(now: today);
    await DemoDatabase(backend: first, store: store).open();

    final second = DemoBackend(now: today);
    expect(await DemoDatabase(backend: second, store: store).open(), isTrue);
    expect(
      asMapList(second.snapshot()['users']),
      asMapList(first.snapshot()['users']),
      reason: 'same rows, same hashes',
    );
    expect(
      login(second, kClientAccount.email, kClientAccountPassword).status,
      200,
    );
  });

  test('a save from before the users table keeps its company', () async {
    final old = DemoBackend(now: today);
    final owner = tokenOf(login(old, 'owner@demo.plans', kDemoAccountPassword));
    final receipt = send(
      old,
      owner,
      'POST',
      '/inventory/stock-movements',
      body: {
        'productId': 1,
        'warehouseId': 1,
        'type': 'IN',
        'quantity': 5,
        'unitCost': 18,
        'date': '2026-10-15T00:00:00.000Z',
      },
    );
    expect(receipt.status, 201);
    final data = old.snapshot()
      ..['version'] = 2
      ..remove('users');

    final store = MemoryDemoStore(jsonEncode(data));
    final migrated = DemoBackend(now: today);
    expect(await DemoDatabase(backend: migrated, store: store).open(), isTrue);

    final client = tokenOf(
      login(migrated, kClientAccount.email, kClientAccountPassword),
    );
    final product = asMap(
      send(migrated, client, 'GET', '/inventory/products/1').body,
    );
    expect(asInt(product['stockLevel']), 645, reason: '640 seeded + 5');
  });

  test('a reset brings every account back', () {
    final backend = DemoBackend(now: today)..reseed();
    expect(
      login(backend, kClientAccount.email, kClientAccountPassword).status,
      200,
    );
    for (final account in kDemoAccounts) {
      expect(
        login(backend, account.email, kDemoAccountPassword).status,
        200,
        reason: account.email,
      );
    }
  });
}
