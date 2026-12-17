import 'package:flutter_test/flutter_test.dart';
import 'package:saudiaaaa/core/demo/demo_accounts.dart';
import 'package:saudiaaaa/core/demo/demo_backend.dart';
import 'package:saudiaaaa/core/utils/json_parse.dart';
import 'package:saudiaaaa/features/auth/data/models/auth_user_model.dart';
import 'package:saudiaaaa/features/inventory/data/models/product_model.dart';
import 'package:saudiaaaa/features/inventory/data/models/stock_movement_model.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/new_product.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/stock_movement.dart';

/// The local backend's inventory, end to end: warehouses, the stock register
/// (`POST/GET /inventory/stock-movements`), new products, and the rules —
/// read back through the app's own models.
void main() {
  final today = DateTime(2026, 10, 15, 12);
  late DemoBackend backend;

  setUp(() => backend = DemoBackend(now: today));

  DemoResponse send(
    String? token,
    String method,
    String path, {
    Object? body,
    Map<String, dynamic> query = const {},
    String? key,
  }) =>
      backend.handle(
        DemoRequest(
          method: method,
          path: path,
          query: query,
          body: body,
          bearer: token,
          idempotencyKey: key,
        ),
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

  Map<String, dynamic> product(String token, int id) =>
      asMap(send(token, 'GET', '/inventory/products/$id').body);

  Map<String, dynamic> movement({
    required String type,
    int productId = 1,
    int warehouseId = 1,
    num quantity = 10,
    double? unitCost,
  }) =>
      {
        'productId': productId,
        'warehouseId': warehouseId,
        'type': type,
        'quantity': quantity,
        'unitCost': ?unitCost,
        'date': '2026-10-15T00:00:00.000Z',
        'reference': 'TEST-1',
      };

  group('seeded register', () {
    test('every stocked product reconciles with its warehouses', () {
      final owner = tokenFor('owner@demo.plans');
      final products =
          asListResponse(send(owner, 'GET', '/inventory/products').body);
      for (final p in products.where((p) => p['trackInventory'] != false)) {
        final detail = ProductModel.fromJson(product(owner, asInt(p['id'])));
        final split = detail.byWarehouse
            .fold<int>(0, (sum, row) => sum + row.quantity);
        expect(split, detail.quantity, reason: detail.sku);
        expect(detail.byWarehouse.every((r) => r.quantity > 0), isTrue);
      }
    });

    test('keeps the stock levels the other tests rely on', () {
      final owner = tokenFor('owner@demo.plans');
      expect(asInt(product(owner, 1)['stockLevel']), 640);
      expect(asInt(product(owner, 3)['stockLevel']), 750);
      expect(asInt(product(owner, 5)['stockLevel']), 12);
      expect(asInt(product(owner, 7)['stockLevel']), 0);
    });

    test('three warehouses, the main store first and by default', () {
      final owner = tokenFor('owner@demo.plans');
      final rows =
          asListResponse(send(owner, 'GET', '/inventory/warehouses').body)
              .map(WarehouseModel.fromJson)
              .toList();
      expect(rows.length, 3);
      expect(rows.first.isDefault, isTrue);
      expect(rows.first.stockValue, greaterThan(0));
    });

    test('the register parses and is newest first', () {
      final owner = tokenFor('owner@demo.plans');
      final rows =
          asListResponse(send(owner, 'GET', '/inventory/stock-movements').body)
              .map(StockMovementModel.fromJson)
              .toList();
      expect(rows.length, greaterThan(20));
      expect(rows.every((m) => m.type != null), isTrue);
      expect(rows.every((m) => m.productName.isNotEmpty), isTrue);
      for (var i = 1; i < rows.length; i++) {
        expect(rows[i - 1].date.isBefore(rows[i].date), isFalse);
      }
    });

    test('filters by product and by type', () {
      final owner = tokenFor('owner@demo.plans');
      final cement = asListResponse(
        send(
          owner,
          'GET',
          '/inventory/stock-movements',
          query: {'productId': 1, 'type': 'OUT'},
        ).body,
      );
      expect(cement, isNotEmpty);
      expect(
        cement.every((m) => m['productId'] == 1 && m['type'] == 'OUT'),
        isTrue,
      );
    });
  });

  group('POST /inventory/stock-movements', () {
    test('a receipt adds stock, moves the average cost and is listed', () {
      final manager = tokenFor('manager@demo.plans');
      final before = product(manager, 1);
      final r = send(
        manager,
        'POST',
        '/inventory/stock-movements',
        body: movement(type: 'IN', quantity: 100, unitCost: 20),
      );
      expect(r.status, 201);
      final row = StockMovementModel.fromJson(asMap(r.body));
      expect(row.type, StockMovementType.stockIn);
      expect(row.quantity, 100);
      expect(row.warehouseId, 1);
      expect(row.createdByName, isNotEmpty);

      final after = product(manager, 1);
      expect(asInt(after['stockLevel']), asInt(before['stockLevel']) + 100);
      final oldCost = asDouble(before['costPrice']);
      final expected = (640 * oldCost + 100 * 20) / 740;
      expect(asDouble(after['costPrice']), closeTo(expected, 0.01));
    });

    test('an issue takes stock out of that warehouse only', () {
      final owner = tokenFor('owner@demo.plans');
      final before = ProductModel.fromJson(product(owner, 1));
      final inJeddah = before.quantityIn(2)!;
      final r = send(
        owner,
        'POST',
        '/inventory/stock-movements',
        body: movement(type: 'OUT', warehouseId: 2, quantity: inJeddah),
      );
      expect(r.status, 201);
      final after = ProductModel.fromJson(product(owner, 1));
      expect(after.quantity, before.quantity - inJeddah);
      expect(after.quantityIn(2), 0);
      expect(after.quantityIn(1), before.quantityIn(1));
    });

    test('issuing more than the warehouse holds is refused', () {
      final owner = tokenFor('owner@demo.plans');
      final inJeddah = ProductModel.fromJson(product(owner, 1)).quantityIn(2)!;
      final r = send(
        owner,
        'POST',
        '/inventory/stock-movements',
        body: movement(type: 'OUT', warehouseId: 2, quantity: inJeddah + 1),
      );
      expect(r.status, 409);
      expect(asMap(r.body)['code'], 'INSUFFICIENT_STOCK');
      expect(asInt(product(owner, 1)['stockLevel']), 640, reason: 'unchanged');
    });

    test('bad input is refused with the field named', () {
      final owner = tokenFor('owner@demo.plans');
      for (final (body, field) in [
        (movement(type: 'SIDEWAYS'), 'type'),
        (movement(type: 'IN', quantity: 0), 'quantity'),
        (movement(type: 'IN', quantity: 2.5), 'quantity'),
        (movement(type: 'IN', productId: 999), 'productId'),
        (movement(type: 'IN', warehouseId: 99), 'warehouseId'),
        (movement(type: 'IN', productId: 9), 'service'),
      ]) {
        final r = send(owner, 'POST', '/inventory/stock-movements', body: body);
        expect(r.status, 400, reason: field);
        expect(asString(asMap(r.body)['message']), contains(field));
      }
    });

    test('a re-sent line with the same key is recorded once', () {
      final owner = tokenFor('owner@demo.plans');
      final body = movement(type: 'IN', quantity: 5);
      final a = send(owner, 'POST', '/inventory/stock-movements',
          body: body, key: 'line-1');
      final b = send(owner, 'POST', '/inventory/stock-movements',
          body: body, key: 'line-1');
      expect(asMap(a.body)['id'], asMap(b.body)['id']);
      expect(asInt(product(owner, 1)['stockLevel']), 645);
    });

    test('only roles that run the stores may move stock', () {
      for (final email in [
        'accountant@demo.plans',
        'viewer@demo.plans',
        'hr@demo.plans',
        'employee@demo.plans',
      ]) {
        final token = tokenFor(email);
        final r = send(
          token,
          'POST',
          '/inventory/stock-movements',
          body: movement(type: 'IN'),
        );
        expect(r.status, 403, reason: email);
      }
      // The accountant and the viewer still read the register.
      expect(
        send(tokenFor('viewer@demo.plans'), 'GET', '/inventory/stock-movements')
            .status,
        200,
      );
    });

    test('an issue below the reorder point raises a notification', () {
      final owner = tokenFor('owner@demo.plans');
      final before = asInt(
        asMap(send(owner, 'GET', '/notifications/unread-count').body)['count'],
      );
      // Paint: 12 in stock, reorder at 30.
      send(
        owner,
        'POST',
        '/inventory/stock-movements',
        body: movement(type: 'OUT', productId: 5, quantity: 2),
      );
      final after = asInt(
        asMap(send(owner, 'GET', '/notifications/unread-count').body)['count'],
      );
      expect(after, before + 1);
    });
  });

  group('POST /inventory/products', () {
    test('creates a product the list and the payload agree on', () {
      final manager = tokenFor('manager@demo.plans');
      const draft = NewProduct(
        name: 'Gypsum board 12mm',
        nameAr: 'لوح جبس 12 مم',
        category: 'تشطيبات',
        unitOfMeasure: 'EA',
        costPrice: 19.5,
        sellingPrice: 28,
        reorderPoint: 50,
      );
      final r = send(
        manager,
        'POST',
        '/inventory/products',
        body: NewProductPayload.toJson(draft),
      );
      expect(r.status, 201);
      final created = ProductModel.fromJson(asMap(r.body));
      expect(created.sku, startsWith('PRD-'));
      expect(created.quantity, 0);
      expect(created.minQuantity, 50);
      expect(created.costPrice, 19.5);

      // Opening stock arrives through the register.
      final opening = send(
        manager,
        'POST',
        '/inventory/stock-movements',
        body: movement(
          type: 'IN',
          productId: created.numericId!,
          quantity: 200,
          unitCost: 19.5,
        ),
      );
      expect(opening.status, 201);
      expect(
        asInt(product(manager, created.numericId!)['stockLevel']),
        200,
      );
    });

    test('a duplicate SKU and a missing name are refused', () {
      final owner = tokenFor('owner@demo.plans');
      expect(
        send(
          owner,
          'POST',
          '/inventory/products',
          body: {'name': 'Cement', 'sku': 'cem-50', 'category': 'x'},
        ).status,
        409,
      );
      expect(
        send(
          owner,
          'POST',
          '/inventory/products',
          body: {'name': 'C', 'category': 'x'},
        ).status,
        400,
      );
    });

    test('the viewer cannot add products', () {
      final viewer = tokenFor('viewer@demo.plans');
      expect(
        send(
          viewer,
          'POST',
          '/inventory/products',
          body: {'name': 'Thing', 'category': 'x'},
        ).status,
        403,
      );
    });
  });

  test('a till sale is booked out of the warehouses in the register', () {
    final owner = tokenFor('owner@demo.plans');
    final before = asListResponse(
      send(owner, 'GET', '/inventory/stock-movements', query: {'productId': 3})
          .body,
    ).length;
    final sale = send(
      owner,
      'POST',
      '/pos/sales',
      body: {
        'lines': [
          {'productId': 3, 'quantity': 10},
        ],
        'paymentMethod': 'CARD',
      },
    );
    expect(sale.status, 201);
    final rows = asListResponse(
      send(owner, 'GET', '/inventory/stock-movements', query: {'productId': 3})
          .body,
    );
    expect(rows.length, before + 1);
    expect(rows.first['type'], 'OUT');
    final detail = ProductModel.fromJson(product(owner, 3));
    expect(
      detail.byWarehouse.fold<int>(0, (s, r) => s + r.quantity),
      detail.quantity,
    );
  });
}
