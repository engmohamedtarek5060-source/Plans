import 'package:flutter_test/flutter_test.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/product.dart';
import 'package:saudiaaaa/features/pos/data/models/pos_sale_payload.dart';
import 'package:saudiaaaa/features/pos/domain/entities/pos_cart.dart';
import 'package:saudiaaaa/features/pos/domain/entities/pos_receipt.dart';
import 'package:saudiaaaa/features/pos/domain/entities/pos_sale.dart';
import 'package:saudiaaaa/features/pos/domain/pricing/pos_pricing.dart';
import 'package:saudiaaaa/features/pos/domain/repositories/pos_repository.dart';
import 'package:saudiaaaa/features/pos/domain/usecases/checkout_sale.dart';
import 'package:saudiaaaa/features/pos/presentation/controllers/pos_controller.dart';
import 'package:saudiaaaa/features/pos/presentation/controllers/pos_providers.dart';

PosCartLine _line(
  String id, {
  int price = 1000,
  int quantity = 1,
  int stock = 100,
}) =>
    PosCartLine(
      productId: id,
      sku: 'SKU-$id',
      name: 'Product $id',
      nameAr: 'منتج $id',
      unitPrice: price,
      quantity: quantity,
      stock: stock,
    );

Product _product(
  String id, {
  required String sku,
  required String name,
  required String nameAr,
  String category = 'مواد بناء',
  double price = 10,
  int stock = 50,
}) =>
    Product(
      id: id,
      name: name,
      nameAr: nameAr,
      sku: sku,
      quantity: stock,
      minQuantity: 5,
      unitPrice: price,
      category: category,
      categoryAr: category,
    );

class _NeverCalledRepository implements PosRepository {
  int calls = 0;

  @override
  Future<PosReceipt> checkout(
    PosSaleRequest request, {
    required String idempotencyKey,
  }) {
    calls++;
    throw StateError('must not be called');
  }

  @override
  Future<List<PosReceipt>> salesSince(DateTime from) async => const [];
}

void main() {
  group('money', () {
    test('halalas round-trip without float drift', () {
      expect(toHalalas(24.5), 2450);
      expect(toHalalas(0.1 + 0.2), 30);
      expect(fromHalalas(8798), 87.98);
    });

    test('basis points round half away from zero', () {
      expect(applyBasisPoints(7350, 1500), 1103); // 1102.5
      expect(applyBasisPoints(983, 1500), 147); // 147.45
      expect(applyBasisPoints(2950, 1500), 443); // 442.5
      expect(applyBasisPoints(-7350, 1500), -1103);
      expect(applyBasisPoints(6000, 1250), 750);
    });
  });

  group('PosPricing', () {
    test('VAT is 15 % per line, rounded per line', () {
      final totals = PosPricing.price(
        lines: const [(unitPrice: 2450, quantity: 3)],
      );
      expect(totals.subtotal, 7350);
      expect(totals.vat, 1103);
      expect(totals.total, 8453);
    });

    test('a sale discount is spread so the shares add up exactly', () {
      final totals = PosPricing.price(
        lines: const [
          (unitPrice: 1000, quantity: 1),
          (unitPrice: 2000, quantity: 1),
          (unitPrice: 3000, quantity: 1),
        ],
        discount: 100,
      );
      // 16.67 / 33.33 / 50: the lost halala goes to the first line.
      expect(totals.lines.map((l) => l.discount), [17, 33, 50]);
      expect(totals.discount, 100);
      expect(totals.lines.map((l) => l.vat), [147, 295, 443]);
      expect(totals.net, 5900);
      expect(totals.total, 6785);
    });

    test('every total is the sum of its lines', () {
      final totals = PosPricing.price(
        lines: const [
          (unitPrice: 2450, quantity: 2),
          (unitPrice: 325, quantity: 10),
          (unitPrice: 6500, quantity: 7),
        ],
        discount: 777,
      );
      expect(
        totals.total,
        totals.lines.fold<int>(0, (sum, l) => sum + l.total),
      );
      expect(totals.discount, 777);
    });

    test('a discount above the subtotal is capped, never negative', () {
      final totals = PosPricing.price(
        lines: const [(unitPrice: 500, quantity: 2)],
        discount: 5000,
      );
      expect(totals.discount, 1000);
      expect(totals.total, 0);
      expect(
        PosPricing.price(
          lines: const [(unitPrice: 500, quantity: 2)],
          discount: -10,
        ).discount,
        0,
      );
    });

    test('large amounts stay exact', () {
      final totals = PosPricing.price(
        lines: const [
          (unitPrice: 999999999, quantity: 3),
          (unitPrice: 123456789, quantity: 7),
        ],
        discount: 987654321,
      );
      expect(totals.discount, 987654321);
    });

    test('an empty sale is all zeros', () {
      expect(PosPricing.price(lines: const []).total, 0);
      expect(PosTotals.empty.total, 0);
    });
  });

  group('PosCart', () {
    test('adding merges the same product and stops at the stock', () {
      var cart = PosCart.empty;
      cart = cart.add(_line('1', stock: 2));
      cart = cart.add(_line('1', stock: 2));
      expect(cart.quantityOf('1'), 2);
      final full = cart.add(_line('1', stock: 2));
      expect(identical(full, cart), isTrue);
      expect(cart.increment('1'), same(cart));
      expect(cart.lines, hasLength(1));
      expect(cart.itemCount, 2);
    });

    test('an out-of-stock product cannot be added', () {
      expect(PosCart.empty.add(_line('1', stock: 0)).isEmpty, isTrue);
    });

    test('decrementing the last unit removes the line', () {
      final cart = PosCart.empty.add(_line('1')).decrement('1');
      expect(cart.isEmpty, isTrue);
    });

    test('totals follow the discount, as an amount or a percentage', () {
      final cart = PosCart.empty
          .add(_line('1', price: 1000))
          .add(_line('2', price: 2000))
          .add(_line('3', price: 3000));
      expect(cart.subtotal, 6000);
      expect(
        cart.withDiscount(const PosDiscount.amount(100)).totals.total,
        6785,
      );
      expect(
        cart.withDiscount(const PosDiscount.percent(1250)).totals.discount,
        750,
      );
    });

    test('reports what blocks the sale', () {
      expect(PosCart.empty.problem, PosProblem.emptyCart);

      final cart = PosCart.empty.add(_line('1', price: 5000, stock: 3));
      expect(cart.problem, isNull);
      expect(cart.setQuantity('1', 4).problem, PosProblem.exceedsStock);
      expect(
        cart.withDiscount(const PosDiscount.amount(5001)).problem,
        PosProblem.discountTooLarge,
      );
      expect(
        cart.withDiscount(const PosDiscount.percent(10001)).problem,
        PosProblem.discountTooLarge,
      );
      expect(cart.withDiscount(const PosDiscount.amount(5000)).problem, isNull);
    });

    test('a fresh catalogue re-prices the cart and re-reads stock', () {
      final cart = PosCart.empty
          .add(_line('1', price: 1000, quantity: 2, stock: 10))
          .add(_line('2', price: 500, stock: 10));
      final synced = cart.syncWith({
        '1': (unitPrice: 1200, stock: 1),
        // Product 2 is no longer offered.
      });
      expect(synced.lineFor('1')!.unitPrice, 1200);
      expect(synced.lineFor('1')!.exceedsStock, isTrue);
      expect(synced.lineFor('2')!.stock, 0);
      expect(synced.problem, PosProblem.exceedsStock);

      final unchanged = cart.syncWith({
        '1': (unitPrice: 1000, stock: 10),
        '2': (unitPrice: 500, stock: 10),
      });
      expect(identical(unchanged, cart), isTrue);
    });
  });

  group('payment', () {
    test('cash returns change; short cash is refused', () {
      expect(const PosPayment.cash(10000).changeFor(8453), 1547);
      expect(const PosPayment.cash(8453).changeFor(8453), 0);
      expect(
        const PosPayment.cash(8000).problemFor(8453),
        PosProblem.insufficientCash,
      );
      expect(const PosPayment.cash(8453).problemFor(8453), isNull);
    });

    test('a card is charged the exact total', () {
      expect(const PosPayment.card().changeFor(8453), 0);
      expect(const PosPayment.card().problemFor(8453), isNull);
    });

    test('suggested notes: exact, then round figures above it', () {
      expect(suggestedTenders(8453), [8453, 8500, 9000, 10000]);
      expect(suggestedTenders(10000), [10000, 50000]);
      expect(suggestedTenders(0), isEmpty);
    });

    test('the payload carries what the server needs and nothing else', () {
      final cart = PosCart.empty
          .add(_line('1', price: 2450, quantity: 2))
          .withDiscount(const PosDiscount.percent(1000));
      final cash = PosSalePayload.toJson(
        PosSaleRequest(cart: cart, payment: const PosPayment.cash(10000)),
      );
      expect(cash, {
        'lines': [
          {'productId': 1, 'quantity': 2, 'unitPrice': 24.5},
        ],
        'discount': 4.9,
        'paymentMethod': 'CASH',
        'amountTendered': 100.0,
      });

      final card = PosSalePayload.toJson(
        PosSaleRequest(
          cart: cart.withDiscount(const PosDiscount.none()),
          payment: const PosPayment.card(),
        ),
      );
      expect(card.containsKey('discount'), isFalse);
      expect(card.containsKey('amountTendered'), isFalse);
      expect(card['paymentMethod'], 'CARD');
    });

    test('a sale the till rules refuse never reaches the server', () async {
      final repository = _NeverCalledRepository();
      final checkout = CheckoutSale(repository);
      await expectLater(
        checkout(
          const PosSaleRequest(
            cart: PosCart.empty,
            payment: PosPayment.card(),
          ),
          idempotencyKey: 'k',
        ),
        throwsA(
          isA<PosRuleViolation>()
              .having((e) => e.problem, 'problem', PosProblem.emptyCart),
        ),
      );
      final cart = PosCart.empty.add(_line('1', price: 5000));
      await expectLater(
        checkout(
          PosSaleRequest(cart: cart, payment: const PosPayment.cash(100)),
          idempotencyKey: 'k',
        ),
        throwsA(isA<PosRuleViolation>()),
      );
      expect(repository.calls, 0);
    });
  });

  group('catalogue search', () {
    final products = [
      _product(
        '1',
        sku: 'CEM-50',
        name: 'Portland cement 50kg',
        nameAr: 'أسمنت بورتلاندي 50 كجم',
      ),
      _product(
        '2',
        sku: 'BLK-20',
        name: 'Concrete block 20cm',
        nameAr: 'بلوك خرساني 20 سم',
      ),
      _product(
        '3',
        sku: 'PNT-18',
        name: 'Exterior paint 18L',
        nameAr: 'دهان خارجي 18 لتر',
        category: 'تشطيبات',
      ),
    ];

    test('Arabic spellings typed interchangeably still match', () {
      expect(foldForSearch('أسمنت'), foldForSearch('اسمنت'));
      final hits = filterCatalogue(products, isArabic: true, query: 'اسمنت');
      expect(hits.map((p) => p.id), ['1']);
    });

    test('by SKU or English name, any case', () {
      expect(
        filterCatalogue(products, isArabic: false, query: 'blk').single.id,
        '2',
      );
      expect(
        filterCatalogue(products, isArabic: false, query: 'PAINT').single.id,
        '3',
      );
    });

    test('by category', () {
      expect(catalogueCategories(products, true), ['تشطيبات', 'مواد بناء']);
      expect(
        filterCatalogue(products, isArabic: true, category: 'تشطيبات')
            .map((p) => p.id),
        ['3'],
      );
    });

    test('a scanned code picks one product, or none when unsure', () {
      expect(productForCode(products, 'cem-50')?.id, '1');
      expect(productForCode(products, ' PNT-18 ')?.id, '3');
      // "0" is in two SKUs: ambiguous, so nothing is added.
      expect(productForCode(products, '0'), isNull);
      expect(productForCode(products, 'nope'), isNull);
    });

    test('the till sells whole, in-stock units at the catalogue price', () {
      final line = posLineFor(products.first)!;
      expect(line.unitPrice, 1000);
      expect(line.quantity, 1);
      expect(line.stock, 50);
      final soldOut =
          _product('9', sku: 'X-1', name: 'X', nameAr: 'X', stock: 0);
      expect(posLineFor(soldOut), isNull);
    });
  });
}
