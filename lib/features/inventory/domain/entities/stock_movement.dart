/// The direction of a stock movement — the website's `type` (`IN` / `OUT`).
enum StockMovementType {
  /// A receipt: purchase, return, opening balance, transfer in.
  stockIn('IN', 'Stock in', 'إضافة مخزون'),

  /// An issue: to a project or site, damage, transfer out, sale.
  stockOut('OUT', 'Stock out', 'صرف مخزون');

  const StockMovementType(this.code, this.labelEn, this.labelAr);

  /// The value the backend stores. Never localise this.
  final String code;
  final String labelEn;
  final String labelAr;

  String label(bool isArabic) => isArabic ? labelAr : labelEn;

  bool get isIn => this == StockMovementType.stockIn;

  /// Reads the backend's type. Accepts the spellings the website's register
  /// maps onto IN/OUT; null for anything else.
  static StockMovementType? tryFromCode(String? raw) {
    final code = raw?.trim().toUpperCase();
    if (code == null || code.isEmpty) return null;
    const ins = {
      'IN',
      'STOCK_IN',
      'RECEIPT',
      'PURCHASE',
      'TRANSFER_IN',
      'ADJUSTMENT_IN',
      'OPENING',
      'RETURN_IN',
    };
    const outs = {
      'OUT',
      'STOCK_OUT',
      'ISSUE',
      'SALE',
      'TRANSFER_OUT',
      'ADJUSTMENT_OUT',
      'RETURN_OUT',
    };
    if (ins.contains(code)) return StockMovementType.stockIn;
    if (outs.contains(code)) return StockMovementType.stockOut;
    return null;
  }
}

/// One row of the stock register (`GET /inventory/stock-movements`).
class StockMovement {
  const StockMovement({
    required this.id,
    required this.number,
    required this.date,
    required this.type,
    required this.rawType,
    required this.productId,
    required this.productName,
    required this.productNameAr,
    required this.sku,
    required this.warehouseId,
    required this.warehouseName,
    required this.warehouseNameAr,
    required this.quantity,
    required this.unitCost,
    this.unitOfMeasure = '',
    this.reference,
    this.notes,
    this.createdByName,
  });

  final int id;

  /// `SM-2026-00042`, or `#42` when the server sends no number.
  final String number;
  final DateTime date;

  /// Null for a type this build does not know ([rawType] keeps it).
  final StockMovementType? type;
  final String rawType;

  final int productId;
  final String productName;
  final String productNameAr;
  final String sku;
  final String unitOfMeasure;

  final int warehouseId;
  final String warehouseName;
  final String warehouseNameAr;

  /// Always positive; [type] says which way it went.
  final double quantity;
  final double unitCost;
  final String? reference;
  final String? notes;
  final String? createdByName;

  bool get isIn => type?.isIn ?? quantity >= 0;

  double get value => quantity.abs() * unitCost;

  String productLabel(bool isArabic) =>
      isArabic && productNameAr.trim().isNotEmpty ? productNameAr : productName;

  String warehouseLabel(bool isArabic) =>
      isArabic && warehouseNameAr.trim().isNotEmpty
          ? warehouseNameAr
          : warehouseName;
}
