import 'package:saudiaaaa/features/inventory/domain/entities/warehouse.dart';

enum StockStatus { inStock, lowStock, outOfStock }

class Product {
  const Product({
    required this.id,
    required this.name,
    required this.nameAr,
    required this.sku,
    required this.quantity,
    required this.minQuantity,
    required this.unitPrice,
    required this.category,
    required this.categoryAr,
    this.costPrice = 0,
    this.unitOfMeasure = '',
    this.isActive = true,
    this.tracksStock = true,
    this.byWarehouse = const [],
  });

  final String id;
  final String name;
  final String nameAr;
  final String sku;
  final int quantity;
  final int minQuantity;

  /// Selling price.
  final double unitPrice;
  final String category;
  final String categoryAr;

  /// Average cost of what is on hand.
  final double costPrice;

  /// Backend unit code (`EA`, `KG`, `M2`…); see `UnitOfMeasure`.
  final String unitOfMeasure;
  final bool isActive;

  /// False for services: sold, never stocked, never in a stock movement.
  final bool tracksStock;

  /// Where the stock sits. Filled on the product detail only (and only when
  /// the server sends it).
  final List<WarehouseStock> byWarehouse;

  /// The backend id as a number, or null when it isn't one.
  int? get numericId => int.tryParse(id);

  String label(bool isArabic) =>
      isArabic && nameAr.trim().isNotEmpty ? nameAr : name;

  StockStatus get status {
    if (quantity <= 0) return StockStatus.outOfStock;
    if (quantity <= minQuantity) return StockStatus.lowStock;
    return StockStatus.inStock;
  }

  double get totalValue => quantity * unitPrice;

  /// What the stock on hand cost — the inventory's book value.
  double get costValue => quantity * costPrice;

  /// On-hand quantity in [warehouseId], or null when the per-warehouse split
  /// is not known.
  int? quantityIn(int warehouseId) {
    if (byWarehouse.isEmpty) return null;
    for (final row in byWarehouse) {
      if (row.warehouseId == warehouseId) return row.quantity;
    }
    return 0;
  }
}
