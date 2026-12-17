import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:saudiaaaa/core/demo/demo_accounts.dart';
import 'package:saudiaaaa/core/demo/demo_backend.dart';
import 'package:saudiaaaa/core/demo/demo_database.dart';
import 'package:saudiaaaa/core/utils/json_parse.dart';
import 'package:saudiaaaa/features/auth/data/models/auth_user_model.dart';

/// The local database: what is entered survives a restart, a damaged or
/// older save falls back to the sample company, and reset starts over.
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

  String tokenFor(DemoBackend backend, String email) {
    final r = send(
      backend,
      null,
      'POST',
      '/auth/login',
      body: {'email': email, 'password': kDemoAccountPassword},
    );
    return AuthSessionModel.fromJson(asMap(r.body)).accessToken;
  }

  int stockOf(DemoBackend backend, String token, int productId) => asInt(
        asMap(send(backend, token, 'GET', '/inventory/products/$productId')
            .body)['stockLevel'],
      );

  test('a first launch seeds the company and saves it', () async {
    final store = MemoryDemoStore();
    final db = DemoDatabase(backend: DemoBackend(now: today), store: store);
    expect(await db.open(), isFalse);
    expect(store.data, isNotNull);
    expect(asInt(asMap(jsonDecode(store.data!))['version']),
        DemoBackend.snapshotVersion);
  });

  test('everything written comes back after a restart', () async {
    final store = MemoryDemoStore();
    final first = DemoBackend(now: today);
    final db = DemoDatabase(backend: first, store: store);
    await db.open();

    final owner = tokenFor(first, 'owner@demo.plans');
    final r = send(
      first,
      owner,
      'POST',
      '/inventory/stock-movements',
      body: {
        'productId': 1,
        'warehouseId': 1,
        'type': 'IN',
        'quantity': 60,
        'unitCost': 18,
      },
    );
    expect(r.status, 201);
    final claims = asListResponse(
      send(first, owner, 'GET', '/hr/expense-claims').body,
    ).length;
    send(
      first,
      owner,
      'POST',
      '/hr/expense-claims',
      body: {
        'employeeId': 2,
        'date': '2026-10-15T00:00:00.000Z',
        'lines': [
          {
            'category': 'TRAVEL',
            'description': 'Taxi',
            'amount': 40,
            'date': '2026-10-15T00:00:00.000Z',
          },
        ],
      },
    );
    await db.flush();
    expect(store.writes, greaterThanOrEqualTo(3));

    // "Restart": a brand-new backend reading the same store.
    final second = DemoBackend(now: today);
    expect(
      await DemoDatabase(backend: second, store: store).open(),
      isTrue,
    );
    final token = tokenFor(second, 'owner@demo.plans');
    expect(stockOf(second, token, 1), 700);
    expect(
      asListResponse(send(second, token, 'GET', '/hr/expense-claims').body)
          .length,
      claims + 1,
    );

    // Ids carry on from where they were, never reusing one.
    final next = send(
      second,
      token,
      'POST',
      '/inventory/stock-movements',
      body: {'productId': 1, 'warehouseId': 1, 'type': 'IN', 'quantity': 1},
    );
    final ids = asListResponse(
      send(second, token, 'GET', '/inventory/stock-movements').body,
    ).map((m) => m['id']).toList();
    expect(ids.toSet().length, ids.length);
    expect(asMap(next.body)['id'], ids.first);
  });

  test('reads do not write', () async {
    final store = MemoryDemoStore();
    final backend = DemoBackend(now: today);
    final db = DemoDatabase(backend: backend, store: store);
    await db.open();
    final writes = store.writes;
    final owner = tokenFor(backend, 'owner@demo.plans');
    send(backend, owner, 'GET', '/inventory/products');
    send(backend, owner, 'GET', '/hr/expense-claims');
    // A refused write does not write either.
    send(backend, owner, 'POST', '/inventory/stock-movements', body: {});
    await db.flush();
    expect(store.writes, writes);
  });

  test('a damaged or older save falls back to the sample company', () async {
    for (final saved in [
      '{not json',
      jsonEncode({'version': 1, 'products': []}),
    ]) {
      final store = MemoryDemoStore(saved);
      final backend = DemoBackend(now: today);
      expect(
        await DemoDatabase(backend: backend, store: store).open(),
        isFalse,
      );
      final owner = tokenFor(backend, 'owner@demo.plans');
      expect(stockOf(backend, owner, 1), 640);
      // ...and the damaged save was replaced with a good one.
      expect(
        asInt(asMap(jsonDecode(store.data!))['version']),
        DemoBackend.snapshotVersion,
      );
    }
  });

  test('reset puts the sample company back', () async {
    final store = MemoryDemoStore();
    final backend = DemoBackend(now: today);
    final db = DemoDatabase(backend: backend, store: store);
    await db.open();
    final owner = tokenFor(backend, 'owner@demo.plans');
    send(
      backend,
      owner,
      'POST',
      '/inventory/stock-movements',
      body: {'productId': 1, 'warehouseId': 1, 'type': 'IN', 'quantity': 5},
    );
    expect(stockOf(backend, owner, 1), 645);

    await db.reset();
    expect(stockOf(backend, owner, 1), 640);
    final restored = DemoBackend(now: today);
    await DemoDatabase(backend: restored, store: store).open();
    expect(stockOf(restored, tokenFor(restored, 'owner@demo.plans'), 1), 640);
  });

  test('nothing is saved before the database is opened', () async {
    final store = MemoryDemoStore();
    final backend = DemoBackend(now: today);
    DemoDatabase(backend: backend, store: store);
    final owner = tokenFor(backend, 'owner@demo.plans');
    send(
      backend,
      owner,
      'POST',
      '/inventory/stock-movements',
      body: {'productId': 1, 'warehouseId': 1, 'type': 'IN', 'quantity': 5},
    );
    await Future<void>.delayed(Duration.zero);
    expect(store.writes, 0);
  });
}
