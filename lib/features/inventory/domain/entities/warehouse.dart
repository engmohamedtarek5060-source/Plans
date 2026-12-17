/// A store that holds stock (`GET /inventory/warehouses`).
class Warehouse {
  const Warehouse({
    required this.id,
    required this.name,
    required this.nameAr,
    this.code = '',
    this.location,
    this.isDefault = false,
    this.isActive = true,
    this.itemCount,
    this.stockValue,
  });

  final int id;
  final String name;
  final String nameAr;
  final String code;
  final String? location;
  final bool isDefault;
  final bool isActive;

  /// Products with stock here, when the server reports it.
  final int? itemCount;

  /// Book value of the stock here, when the server reports it.
  final double? stockValue;

  String label(bool isArabic) =>
      isArabic && nameAr.trim().isNotEmpty ? nameAr : name;
}

/// One product's quantity in one warehouse.
class WarehouseStock {
  const WarehouseStock({
    required this.warehouseId,
    required this.name,
    required this.nameAr,
    required this.quantity,
  });

  final int warehouseId;
  final String name;
  final String nameAr;
  final int quantity;

  String label(bool isArabic) =>
      isArabic && nameAr.trim().isNotEmpty ? nameAr : name;
}
