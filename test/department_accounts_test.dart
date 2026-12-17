import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:saudiaaaa/core/access/access_policy.dart';
import 'package:saudiaaaa/core/access/erp_catalog.dart';
import 'package:saudiaaaa/core/demo/demo_accounts.dart';
import 'package:saudiaaaa/core/demo/demo_backend.dart';
import 'package:saudiaaaa/core/utils/json_parse.dart';
import 'package:saudiaaaa/features/auth/data/models/auth_user_model.dart';

/// One login per department: each reaches its own area, is refused
/// everything else by the server, and is offered only its own tabs.
void main() {
  final today = DateTime(2026, 10, 15, 12);
  late DemoBackend backend;
  setUp(() => backend = DemoBackend(now: today));

  DemoResponse send(
    String? token,
    String method,
    String path, {
    Object? body,
  }) =>
      backend.handle(
        DemoRequest(method: method, path: path, body: body, bearer: token),
      );

  String tokenFor(String email) {
    final r = send(
      null,
      'POST',
      '/auth/login',
      body: {'email': email, 'password': kDemoAccountPassword},
    );
    expect(r.status, 200, reason: email);
    return AuthSessionModel.fromJson(asMap(r.body)).accessToken;
  }

  /// The policy the app builds for [token]'s user — what decides its tabs.
  AccessPolicy policyFor(String token) => AccessPolicy(
        AuthUserModel.fromJson(asMap(send(token, 'GET', '/auth/me').body)),
      );

  /// The bottom tabs the shell shows: Home and More always.
  List<String> tabsFor(AccessPolicy p) => [
        'home',
        if (p.allows(ErpEntity.salesInvoice, ErpAction.list)) 'sales',
        if (p.allows(ErpEntity.product, ErpAction.list)) 'inventory',
        if (p.allows(ErpEntity.bankAccount, ErpAction.list)) 'treasury',
        'more',
      ];

  void expectStatus(String token, String method, String path, int status,
      {Object? body}) {
    expect(
      send(token, method, path, body: body).status,
      status,
      reason: '$method $path',
    );
  }

  test('every department has its own login', () {
    final emails = kDemoAccounts.map((a) => a.email).toSet();
    expect(
      emails,
      containsAll(<String>[
        'owner@demo.plans',
        'cfo@demo.plans',
        'accountant@demo.plans',
        'sales@demo.plans',
        'warehouse@demo.plans',
        'cashier@demo.plans',
        'hr@demo.plans',
        'manager@demo.plans',
        'employee@demo.plans',
      ]),
    );
    expect(kDemoAccounts.map((a) => a.id).toSet(), hasLength(kDemoAccounts.length));
  });

  test('warehouse: products and stock only', () {
    final token = tokenFor('warehouse@demo.plans');
    final policy = policyFor(token);
    expect(tabsFor(policy), ['home', 'inventory', 'more']);
    expect(policy.seesCompanyFigures, isFalse);
    expect(policy.allows(ErpEntity.stockMovement, ErpAction.create), isTrue);
    expect(policy.allows(ErpEntity.product, ErpAction.create), isTrue);
    expect(policy.allows(ErpEntity.posSale, ErpAction.create), isFalse);

    expectStatus(token, 'GET', '/inventory/products', 200);
    expectStatus(token, 'GET', '/inventory/warehouses', 200);
    expectStatus(token, 'GET', '/inventory/stock-movements', 200);
    expectStatus(
      token,
      'POST',
      '/inventory/stock-movements',
      201,
      body: {
        'productId': 1,
        'warehouseId': 1,
        'type': 'IN',
        'quantity': 20,
        'unitCost': 18,
        'date': '2026-10-15T00:00:00.000Z',
      },
    );
    for (final path in [
      '/reports/dashboard',
      '/sales/invoices',
      '/sales/customers',
      '/banking/accounts',
      '/hr/expense-claims',
      '/hr/employees',
      '/pos/sales',
    ]) {
      expectStatus(token, 'GET', path, 403);
    }
  });

  test('cashier: the till and the stock it sells from', () {
    final token = tokenFor('cashier@demo.plans');
    final policy = policyFor(token);
    expect(tabsFor(policy), ['home', 'inventory', 'more']);
    expect(policy.seesCompanyFigures, isFalse);
    expect(policy.allows(ErpEntity.posSale, ErpAction.create), isTrue);
    expect(policy.allows(ErpEntity.stockMovement, ErpAction.create), isFalse);
    expect(policy.allows(ErpEntity.product, ErpAction.create), isFalse);

    expectStatus(token, 'GET', '/inventory/products', 200);
    expectStatus(token, 'GET', '/pos/sales', 200);
    expectStatus(
      token,
      'POST',
      '/pos/sales',
      201,
      body: {
        'lines': [
          {'productId': 1, 'quantity': 2, 'unitPrice': 24.5},
        ],
        'paymentMethod': 'CARD',
      },
    );
    for (final path in [
      '/reports/dashboard',
      '/sales/invoices',
      '/inventory/stock-movements',
      '/banking/accounts',
      '/hr/expense-claims',
    ]) {
      expectStatus(token, 'GET', path, 403);
    }
  });

  test('sales rep: invoices and customers, reads products, own expenses', () {
    final token = tokenFor('sales@demo.plans');
    final policy = policyFor(token);
    expect(tabsFor(policy), ['home', 'sales', 'inventory', 'more']);
    expect(policy.seesCompanyFigures, isFalse);
    expect(policy.allows(ErpEntity.salesInvoice, ErpAction.create), isTrue);
    expect(policy.allows(ErpEntity.salesInvoice, ErpAction.approve), isFalse);
    expect(policy.allows(ErpEntity.salesInvoice, ErpAction.post), isFalse);
    expect(policy.allows(ErpEntity.product, ErpAction.create), isFalse);
    expect(policy.allows(ErpEntity.stockMovement, ErpAction.list), isFalse);

    expectStatus(token, 'GET', '/sales/invoices', 200);
    expectStatus(token, 'GET', '/sales/customers', 200);
    expectStatus(token, 'GET', '/inventory/products', 200);
    final claims =
        asListResponse(send(token, 'GET', '/hr/expense-claims').body);
    expect(claims.every((c) => c['employeeId'] == 7), isTrue);
    for (final path in [
      '/reports/dashboard',
      '/inventory/stock-movements',
      '/banking/accounts',
      '/pos/sales',
    ]) {
      expectStatus(token, 'GET', path, 403);
    }
  });

  test('accountant: sales, treasury and figures; does not move stock', () {
    final token = tokenFor('accountant@demo.plans');
    final policy = policyFor(token);
    expect(tabsFor(policy), ['home', 'sales', 'inventory', 'treasury', 'more']);
    expect(policy.seesCompanyFigures, isTrue);
    expect(policy.allows(ErpEntity.stockMovement, ErpAction.create), isFalse);

    expectStatus(token, 'GET', '/reports/dashboard', 200);
    expectStatus(token, 'GET', '/sales/invoices', 200);
    expectStatus(token, 'GET', '/banking/accounts', 200);
    expectStatus(token, 'GET', '/hr/expense-claims', 200);
  });

  test('HR: people and expense claims, no sales or treasury', () {
    final token = tokenFor('hr@demo.plans');
    final policy = policyFor(token);
    expect(tabsFor(policy), ['home', 'more']);
    expectStatus(token, 'GET', '/hr/expense-claims', 200);
    expectStatus(token, 'GET', '/hr/employees', 200);
    expectStatus(token, 'GET', '/sales/invoices', 403);
    expectStatus(token, 'GET', '/banking/accounts', 403);
  });

  test('the employee no longer sees company figures', () {
    final token = tokenFor('employee@demo.plans');
    expect(policyFor(token).seesCompanyFigures, isFalse);
    expectStatus(token, 'GET', '/reports/dashboard', 403);
    expectStatus(token, 'GET', '/reports/sales', 403);
  });

  test('the owner keeps every tab', () {
    final policy = policyFor(tokenFor('owner@demo.plans'));
    expect(tabsFor(policy), ['home', 'sales', 'inventory', 'treasury', 'more']);
    expect(policy.seesCompanyFigures, isTrue);
  });

  test('a company saved before the department logins gains them', () {
    final data = asMap(jsonDecode(jsonEncode(backend.snapshot())));
    const added = {
      'sales@demo.plans',
      'warehouse@demo.plans',
      'cashier@demo.plans',
    };
    data['users'] = [
      for (final u in (data['users'] as List).cast<Map<String, dynamic>>())
        if (!added.contains(u['email'])) u,
    ];
    data['employees'] = [
      for (final e in (data['employees'] as List).cast<Map<String, dynamic>>())
        if (asInt(e['id']) <= 6) e,
    ];

    final restored = DemoBackend(now: today);
    expect(restored.restore(data), isTrue);
    for (final email in added) {
      final r = restored.handle(
        DemoRequest(
          method: 'POST',
          path: '/auth/login',
          body: {'email': email, 'password': kDemoAccountPassword},
        ),
      );
      expect(r.status, 200, reason: email);
    }
    final staff = asMapList(restored.snapshot()['employees']);
    expect(staff.map((e) => e['id']), containsAll(<int>[7, 8, 9]));
  });
}
