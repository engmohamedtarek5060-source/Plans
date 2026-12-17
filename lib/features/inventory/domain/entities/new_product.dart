/// A product being created (`POST /inventory/products`), plus an optional
/// opening balance that is recorded as a first receipt.
class NewProduct {
  const NewProduct({
    required this.name,
    required this.category,
    required this.costPrice,
    required this.sellingPrice,
    this.nameAr = '',
    this.sku = '',
    this.unitOfMeasure = 'EA',
    this.reorderPoint = 0,
    this.tracksStock = true,
    this.openingQuantity = 0,
    this.openingWarehouseId,
  });

  final String name;
  final String nameAr;

  /// Blank lets the server number it.
  final String sku;
  final String category;
  final String unitOfMeasure;
  final double costPrice;
  final double sellingPrice;
  final int reorderPoint;

  /// False for a service (sold, never stocked).
  final bool tracksStock;

  final int openingQuantity;
  final int? openingWarehouseId;

  static const int minNameLength = 2;

  bool get hasOpeningStock =>
      tracksStock && openingQuantity > 0 && openingWarehouseId != null;

  /// Gross margin on the selling price, 0–1; 0 when there is no price.
  double get margin =>
      sellingPrice <= 0 ? 0 : (sellingPrice - costPrice) / sellingPrice;
}

/// One stock movement to record (`POST /inventory/stock-movements`).
class StockMovementRequest {
  const StockMovementRequest({
    required this.typeCode,
    required this.productId,
    required this.warehouseId,
    required this.quantity,
    required this.date,
    this.unitCost,
    this.reference,
    this.notes,
  });

  /// `IN` or `OUT`.
  final String typeCode;
  final int productId;
  final int warehouseId;
  final int quantity;
  final DateTime date;

  /// Sent on receipts only: an issue leaves at the server's average cost.
  final double? unitCost;
  final String? reference;
  final String? notes;
}
