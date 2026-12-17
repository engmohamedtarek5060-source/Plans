import 'package:saudiaaaa/features/inventory/domain/entities/new_product.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/product.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/stock_movement.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/warehouse.dart';

abstract class InventoryRepository {
  Future<List<Product>> getProducts();

  /// One product, with its per-warehouse split when the server sends it.
  Future<Product> getProduct(int id);

  Future<List<Warehouse>> getWarehouses();

  /// The stock register, newest first.
  Future<List<StockMovement>> getStockMovements({
    int? productId,
    int? warehouseId,
    StockMovementType? type,
  });

  /// Records one movement. [idempotencyKey] makes a re-sent line count once.
  Future<void> recordStockMovement(
    StockMovementRequest request, {
    required String idempotencyKey,
  });

  /// Creates a product and returns it as the server stored it.
  Future<Product> createProduct(
    NewProduct product, {
    required String idempotencyKey,
  });
}

/// Roll-up shown above the product list.
///
/// Derived from the loaded products rather than fetched: no single backend
/// endpoint carries all three numbers, and /inventory/stock-alerts returns
/// only the low-stock rows.
class InventorySummary {
  const InventorySummary({
    required this.totalProducts,
    required this.lowStockCount,
    required this.totalValue,
  });

  factory InventorySummary.from(List<Product> products) => InventorySummary(
        totalProducts: products.length,
        // Services are never "out of stock".
        lowStockCount: products
            .where((p) => p.tracksStock && p.status != StockStatus.inStock)
            .length,
        // Book value: stock at what it cost. A product without a known cost
        // falls back to its selling price rather than counting as zero.
        totalValue: products.fold<double>(
          0,
          (sum, p) => !p.tracksStock
              ? sum
              : sum + (p.costPrice > 0 ? p.costValue : p.totalValue),
        ),
      );

  final int totalProducts;
  final int lowStockCount;
  final double totalValue;
}
