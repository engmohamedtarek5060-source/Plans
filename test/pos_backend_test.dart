import 'package:flutter_test/flutter_test.dart';
import 'package:saudiaaaa/core/demo/demo_accounts.dart';
import 'package:saudiaaaa/core/demo/demo_backend.dart';
import 'package:saudiaaaa/core/utils/json_parse.dart';
import 'package:saudiaaaa/features/auth/data/models/auth_user_model.dart';
import 'package:saudiaaaa/features/pos/data/models/pos_receipt_model.dart';
import 'package:saudiaaaa/features/pos/data/models/pos_sale_payload.dart';
import 'package:saudiaaaa/features/pos/domain/entities/pos_cart.dart';
import 'package:saudiaaaa/features/pos/domain/entities/pos_sale.dart';
import 'package:saudiaaaa/features/sales/data/models/invoice_model.dart';

/// The local backend end to end: Gmail sign-in, and the till's
/// `POST /pos/sales` / `GET /pos/sales`, read back through the app's models.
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

  DemoResponse login(String email, String password) => send(
        null,
        'POST',
        '/auth/login',
        body: {'email': email, 'password': password},
      );

  String tokenFor(String email, [String password = kDemoAccountPassword]) {
    final r = login(email, password);
    expect(r.status, 200, reason: email);
    return AuthSessionModel.fromJson(asMap(r.body)).accessToken;
  }

  group('Gmail sign-in', () {
    test('any Gmail address with 8+ characters signs in as the owner', () {
      final r = login('  Ahmed.Ali@Gmail.com ', '12345678');
      expect(r.status, 200);
      final session = AuthSessionModel.fromJson(asMap(r.body));
      expect(session.accessToken, isNotEmpty);
      expect(session.user.email, 'ahmed.ali@gmail.com');
      expect(session.user.fullName, 'Ahmed Ali');
      expect(session.user.access.isOwner, isTrue);
      expect(session.user.accountRole.isSupported, isTrue);
    });

    test('the same address is the same account every time', () {
      final first = AuthSessionModel.fromJson(
        asMap(login('sara@gmail.com', 'password1').body),
      );
      final second = AuthSessionModel.fromJson(
        asMap(login('SARA@gmail.com', 'another-pass').body),
      );
      final other = AuthSessionModel.fromJson(
        asMap(login('omar@gmail.com', 'password1').body),
      );
      expect(first.user.id, second.user.id);
      expect(first.user.id, isNot(other.user.id));
    });

    test('a short password, or another domain, is refused', () {
      expect(login('ahmed@gmail.com', '1234567').status, 401);
      expect(login('ahmed@yahoo.com', '12345678').status, 401);
      expect(login('ahmed@gmail.co', '12345678').status, 401);
      expect(login('not an email', '12345678').status, 401);
    });

    test('the sample accounts keep their own password', () {
      expect(login('owner@demo.plans', 'whatever123').status, 401);
      expect(login('owner@demo.plans', kDemoAccountPassword).status, 200);
    });

    test('the session survives an app restart', () {
      final r = login('restart@gmail.com', '12345678');
      final session = AuthSessionModel.fromJson(asMap(r.body));

      // A fresh backend: nothing in memory from the sign-in above.
      backend = DemoBackend(now: today);
      final me = send(session.accessToken, 'GET', '/auth/me');
      expect(me.status, 200);
      expect(AuthUserModel.fromJson(asMap(me.body)).email, 'restart@gmail.com');

      final refreshed = send(
        null,
        'POST',
        '/auth/refresh',
        body: {'refreshToken': session.refreshToken},
      );
      expect(refreshed.status, 200);
    });

    test('a forged guest token is refused', () {
      expect(send('demo-access.g.!!!', 'GET', '/auth/me').status, 401);
      // Valid base64 of an address the rule does not accept.
      expect(
        send('demo-access.g.YUB5YWhvby5jb20', 'GET', '/auth/me').status,
        401,
      );
    });
  });

  group('POST /pos/sales', () {
    late String owner;

    setUp(() => owner = tokenFor('cashier@gmail.com', '12345678'));

    Map<String, dynamic> product(String token, int id) =>
        asListResponse(send(token, 'GET', '/inventory/products').body)
            .firstWhere((p) => p['id'] == id);

    /// 2 × cement (24.50) + 10 × block (3.25), 5.00 off, 100.00 cash.
    Map<String, dynamic> saleBody({
      String method = 'CASH',
      double tendered = 100,
    }) =>
        {
          'lines': [
            {'productId': 1, 'quantity': 2, 'unitPrice': 24.5},
            {'productId': 3, 'quantity': 10, 'unitPrice': 3.25},
          ],
          'discount': 5,
          'paymentMethod': method,
          if (method == 'CASH') 'amountTendered': tendered,
        };

    test('rings up the sale with the figures the till previewed', () {
      final r = send(owner, 'POST', '/pos/sales', body: saleBody(), key: 'a');
      expect(r.status, 201);
      final receipt = PosReceiptModel.fromJson(asMap(r.body));

      expect(receipt.number, 'POS-2026-00001');
      expect(receipt.method, PosPaymentMethod.cash);
      expect(receipt.subtotal, 8150);
      expect(receipt.discount, 500);
      expect(receipt.vat, 1148);
      expect(receipt.total, 8798);
      expect(receipt.tendered, 10000);
      expect(receipt.change, 1202);
      expect(receipt.itemCount, 12);
      expect(receipt.lines.first.nameAr, 'أسمنت بورتلاندي 50 كجم');
      expect(receipt.lines.first.name, 'Portland cement 50kg');

      // The till's own preview of the same cart, through the same pricing.
      final cart = PosCart.empty
          .add(
            const PosCartLine(
              productId: '1',
              sku: 'CEM-50',
              name: 'c',
              nameAr: 'c',
              unitPrice: 2450,
              quantity: 2,
              stock: 640,
            ),
          )
          .add(
            const PosCartLine(
              productId: '3',
              sku: 'BLK-20',
              name: 'b',
              nameAr: 'b',
              unitPrice: 325,
              quantity: 10,
              stock: 750,
            ),
          )
          .withDiscount(const PosDiscount.amount(500));
      expect(cart.totals.total, receipt.total);
      expect(cart.totals.vat, receipt.vat);

      // And the body the app would send is accepted as it is.
      final again = send(
        owner,
        'POST',
        '/pos/sales',
        body: PosSalePayload.toJson(
          PosSaleRequest(cart: cart, payment: const PosPayment.cash(10000)),
        ),
        key: 'b',
      );
      expect(again.status, 201);
      expect(PosReceiptModel.fromJson(asMap(again.body)).total, 8798);
    });

    test('takes the units out of stock', () {
      send(owner, 'POST', '/pos/sales', body: saleBody(), key: 'a');
      expect(asInt(product(owner, 1)['stockLevel']), 638);
      expect(asInt(product(owner, 3)['stockLevel']), 740);
    });

    test('books a paid invoice for a walk-in customer', () {
      final r = send(owner, 'POST', '/pos/sales', body: saleBody(), key: 'a');
      final invoiceId = asInt(asMap(r.body)['invoiceId']);
      final row = asListResponse(send(owner, 'GET', '/sales/invoices').body)
          .firstWhere((i) => i['id'] == invoiceId);
      final invoice = InvoiceModel.fromJson(row);
      expect(invoice.amount, closeTo(87.98, 0.001));
      expect(invoice.customer, 'عميل نقدي');
      expect(row['status'], 'PAID');
      expect(
        asDouble(row['subtotal']) + asDouble(row['vatAmount']),
        closeTo(asDouble(row['total']), 0.001),
      );
    });

    test('puts the money in the main account', () {
      send(owner, 'POST', '/pos/sales', body: saleBody(), key: 'a');
      final lines = asListResponse(
        send(owner, 'GET', '/banking/accounts/1/transactions').body,
      );
      expect(lines.first['description'], contains('POS-2026-00001'));
      // Minor units, like the real endpoint.
      expect(lines.first['amount'], '8798');
      expect(lines.first['type'], 'CREDIT');
    });

    test('a re-sent checkout charges once', () {
      final first =
          send(owner, 'POST', '/pos/sales', body: saleBody(), key: 'same');
      final second =
          send(owner, 'POST', '/pos/sales', body: saleBody(), key: 'same');
      expect(asMap(second.body)['id'], asMap(first.body)['id']);
      expect(asInt(product(owner, 1)['stockLevel']), 638);
    });

    test('a card is charged the exact total', () {
      final r = send(
        owner,
        'POST',
        '/pos/sales',
        body: saleBody(method: 'CARD'),
        key: 'card',
      );
      final receipt = PosReceiptModel.fromJson(asMap(r.body));
      expect(receipt.method, PosPaymentMethod.card);
      expect(receipt.tendered, receipt.total);
      expect(receipt.change, 0);
    });

    test('refuses a sale that cannot happen, and changes nothing', () {
      DemoResponse sell(Map<String, dynamic> body) =>
          send(owner, 'POST', '/pos/sales', body: body);

      // More paint than there is (12 in stock).
      final overStock = sell({
        'lines': [
          {'productId': 5, 'quantity': 13},
        ],
        'paymentMethod': 'CARD',
      });
      expect(overStock.status, 409);
      expect(asMap(overStock.body)['code'], 'INSUFFICIENT_STOCK');

      // Out of stock entirely.
      expect(
        sell({
          'lines': [
            {'productId': 7, 'quantity': 1},
          ],
          'paymentMethod': 'CARD',
        }).status,
        409,
      );

      // A price the catalogue no longer has.
      final stale = sell({
        'lines': [
          {'productId': 1, 'quantity': 1, 'unitPrice': 20},
        ],
        'paymentMethod': 'CARD',
      });
      expect(stale.status, 409);
      expect(asMap(stale.body)['code'], 'PRICE_CHANGED');

      // Not enough cash.
      final short = sell(saleBody(tendered: 50));
      expect(short.status, 400);
      expect(asMap(short.body)['code'], 'INSUFFICIENT_PAYMENT');

      // Half a bag, an unknown product, an unknown way to pay, a discount
      // above the sale, an empty cart.
      for (final body in [
        {
          'lines': [
            {'productId': 1, 'quantity': 1.5},
          ],
          'paymentMethod': 'CARD',
        },
        {
          'lines': [
            {'productId': 999, 'quantity': 1},
          ],
          'paymentMethod': 'CARD',
        },
        {
          'lines': [
            {'productId': 1, 'quantity': 1},
          ],
          'paymentMethod': 'CHEQUE',
        },
        {
          'lines': [
            {'productId': 1, 'quantity': 1},
          ],
          'discount': 30,
          'paymentMethod': 'CARD',
        },
        {'lines': <Object>[], 'paymentMethod': 'CARD'},
      ]) {
        expect(sell(body).status, 400, reason: '$body');
      }

      // Nothing above moved stock.
      expect(asInt(product(owner, 1)['stockLevel']), 640);
      expect(asInt(product(owner, 5)['stockLevel']), 12);
    });

    test('roles that may not sell are refused', () {
      for (final email in const [
        'accountant@demo.plans',
        'viewer@demo.plans',
        'hr@demo.plans',
        'employee@demo.plans',
      ]) {
        final r = send(
          tokenFor(email),
          'POST',
          '/pos/sales',
          body: saleBody(),
        );
        expect(r.status, 403, reason: email);
      }
      // Operations manager and system admin run the till.
      for (final email in const ['manager@demo.plans', 'admin@demo.plans']) {
        final r = send(
          tokenFor(email),
          'POST',
          '/pos/sales',
          body: saleBody(),
          key: email,
        );
        expect(r.status, 201, reason: email);
      }
    });
  });

  group('GET /pos/sales', () {
    test("lists today's receipts, newest first", () {
      final owner = tokenFor('cashier@gmail.com', '12345678');
      for (final key in ['1', '2']) {
        send(
          owner,
          'POST',
          '/pos/sales',
          key: key,
          body: {
            'lines': [
              {'productId': 1, 'quantity': 1},
            ],
            'paymentMethod': 'CARD',
          },
        );
      }

      final startOfDay = DateTime(today.year, today.month, today.day);
      final r = send(
        owner,
        'GET',
        '/pos/sales',
        query: {'from': startOfDay.toUtc().toIso8601String()},
      );
      expect(r.status, 200);
      final receipts =
          asListResponse(r.body).map(PosReceiptModel.fromJson).toList();
      expect(receipts.map((x) => x.number), [
        'POS-2026-00002',
        'POS-2026-00001',
      ]);

      final tomorrow = startOfDay.add(const Duration(days: 1));
      expect(
        asListResponse(
          send(
            owner,
            'GET',
            '/pos/sales',
            query: {'from': tomorrow.toUtc().toIso8601String()},
          ).body,
        ),
        isEmpty,
      );
    });

    test('the accountant may read the till, HR may not', () {
      expect(
        send(tokenFor('accountant@demo.plans'), 'GET', '/pos/sales').status,
        200,
      );
      expect(send(tokenFor('hr@demo.plans'), 'GET', '/pos/sales').status, 403);
    });
  });
}
