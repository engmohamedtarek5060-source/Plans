import 'package:flutter_test/flutter_test.dart';
import 'package:saudiaaaa/core/demo/demo_accounts.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/product.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/stock_entry_draft.dart';
import 'package:saudiaaaa/features/inventory/domain/repositories/inventory_repository.dart';

/// Fixes found while walking through the app on a phone-sized screen.
void main() {
  group('isDemoSignInAddress', () {
    test('accepts every sample account and alias, typed loosely', () {
      for (final account in kDemoAccounts) {
        expect(isDemoSignInAddress(account.email), isTrue);
      }
      expect(isDemoSignInAddress('  Owner@Demo.Plans '), isTrue);
      expect(isDemoSignInAddress('cfo@plansksa.cloud'), isTrue);
    });

    test('refuses anything else', () {
      expect(isDemoSignInAddress(null), isFalse);
      expect(isDemoSignInAddress(''), isFalse);
      expect(isDemoSignInAddress('someone@demo.plans'), isFalse);
      expect(isDemoSignInAddress('owner@gmail.com'), isFalse);
    });
  });

  group('StockEntryDraft.sharedUnit', () {
    StockEntryLine line(int productId, String unit) => StockEntryLine(
          uid: 0,
          productId: productId,
          productName: 'P$productId',
          productNameAr: 'ص$productId',
          sku: 'SKU-$productId',
          unitOfMeasure: unit,
          quantity: 1,
          unitCost: 1,
        );

    test('names the unit when every line counts in it', () {
      final draft = StockEntryDraft.start(warehouseId: 1)
          .addLine(line(1, 'BAG'))
          .addLine(line(2, 'BAG'));
      expect(draft.sharedUnit, 'BAG');
    });

    test('is null for mixed units or no lines', () {
      expect(StockEntryDraft.start(warehouseId: 1).sharedUnit, isNull);
      final mixed = StockEntryDraft.start(warehouseId: 1)
          .addLine(line(1, 'BAG'))
          .addLine(line(2, 'TON'));
      expect(mixed.sharedUnit, isNull);
    });
  });

  group('InventorySummary.totalValue', () {
    Product product(
      String id, {
      required int quantity,
      required double price,
      double cost = 0,
      bool tracksStock = true,
    }) =>
        Product(
          id: id,
          name: 'P$id',
          nameAr: '',
          sku: 'SKU-$id',
          quantity: quantity,
          minQuantity: 0,
          unitPrice: price,
          costPrice: cost,
          category: '',
          categoryAr: '',
          tracksStock: tracksStock,
        );

    test('values stock at cost, at price only when cost is unknown, and '
        'leaves services out', () {
      final summary = InventorySummary.from([
        product('1', quantity: 10, price: 20, cost: 12),
        product('2', quantity: 5, price: 8),
        product('3', quantity: 0, price: 500, tracksStock: false),
      ]);
      expect(summary.totalValue, 10 * 12 + 5 * 8);
      expect(summary.totalProducts, 3);
    });
  });
}
