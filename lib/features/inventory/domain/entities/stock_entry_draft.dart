import 'package:saudiaaaa/features/inventory/domain/entities/product.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/stock_movement.dart';

/// One product on a stock entry being written.
class StockEntryLine {
  const StockEntryLine({
    required this.uid,
    required this.productId,
    required this.productName,
    required this.productNameAr,
    required this.sku,
    required this.quantity,
    required this.unitCost,
    this.unitOfMeasure = '',
  });

  factory StockEntryLine.forProduct(
    Product product, {
    required int quantity,
    required double unitCost,
  }) =>
      StockEntryLine(
        uid: 0,
        productId: product.numericId ?? 0,
        productName: product.name,
        productNameAr: product.nameAr,
        sku: product.sku,
        unitOfMeasure: product.unitOfMeasure,
        quantity: quantity,
        unitCost: unitCost,
      );

  /// Identity within the entry, assigned by [StockEntryDraft]. It also keys
  /// the line's `Idempotency-Key`, so a retried line is applied once.
  final int uid;
  final int productId;
  final String productName;
  final String productNameAr;
  final String sku;
  final String unitOfMeasure;

  /// Whole units: the register counts pieces, bags, tonnes, never fractions.
  final int quantity;

  /// Cost per unit of a receipt. On an issue the server books the average
  /// cost; this is only the preview.
  final double unitCost;

  double get value => quantity * unitCost;

  bool get isValid => productId > 0 && quantity > 0 && unitCost >= 0;

  String label(bool isArabic) =>
      isArabic && productNameAr.trim().isNotEmpty ? productNameAr : productName;

  StockEntryLine copyWith({int? uid, int? quantity, double? unitCost}) =>
      StockEntryLine(
        uid: uid ?? this.uid,
        productId: productId,
        productName: productName,
        productNameAr: productNameAr,
        sku: sku,
        unitOfMeasure: unitOfMeasure,
        quantity: quantity ?? this.quantity,
        unitCost: unitCost ?? this.unitCost,
      );
}

/// Why an entry cannot be saved yet.
enum StockEntryProblem {
  noWarehouse,
  noLines,
  invalidLine,
  exceedsStock;

  String message(bool isArabic) => switch (this) {
        StockEntryProblem.noWarehouse =>
          isArabic ? 'اختر المستودع.' : 'Choose a warehouse.',
        StockEntryProblem.noLines => isArabic
            ? 'أضف صنفًا واحدًا على الأقل.'
            : 'Add at least one item.',
        StockEntryProblem.invalidLine => isArabic
            ? 'راجع البنود: الكمية يجب أن تكون عددًا صحيحًا أكبر من صفر.'
            : 'Check the items: each quantity must be a whole number above '
                'zero.',
        StockEntryProblem.exceedsStock => isArabic
            ? 'كمية الصرف أكبر من الرصيد المتوفر في المستودع.'
            : 'You are issuing more than the warehouse holds.',
      };
}

/// A stock entry being written: one direction, one warehouse, many products.
///
/// The website records one product per movement; the app lets the user build
/// a whole delivery (or issue) at once and sends one movement per line.
class StockEntryDraft {
  const StockEntryDraft({
    required this.type,
    required this.date,
    this.warehouseId,
    this.reference = '',
    this.notes = '',
    this.lines = const [],
    this.nextUid = 1,
  });

  factory StockEntryDraft.start({
    StockMovementType type = StockMovementType.stockIn,
    int? warehouseId,
    DateTime? date,
  }) {
    final now = date ?? DateTime.now();
    return StockEntryDraft(
      type: type,
      warehouseId: warehouseId,
      date: DateTime(now.year, now.month, now.day),
    );
  }

  final StockMovementType type;
  final DateTime date;
  final int? warehouseId;

  /// Supplier invoice, purchase order, project or transfer number.
  final String reference;
  final String notes;
  final List<StockEntryLine> lines;
  final int nextUid;

  int get totalQuantity => lines.fold<int>(0, (sum, l) => sum + l.quantity);

  /// The unit every line counts in, or null when the lines mix units (or
  /// there are none) — a total across units would mean nothing.
  String? get sharedUnit {
    if (lines.isEmpty) return null;
    final first = lines.first.unitOfMeasure;
    return lines.every((l) => l.unitOfMeasure == first) ? first : null;
  }

  double get totalValue => lines.fold<double>(0, (sum, l) => sum + l.value);

  /// Adds [line]. A product already on the entry is merged into its line:
  /// the quantities add up and the newer unit cost wins.
  StockEntryDraft addLine(StockEntryLine line) {
    final index = lines.indexWhere((l) => l.productId == line.productId);
    if (index >= 0) {
      final existing = lines[index];
      return _withLines([
        for (var i = 0; i < lines.length; i++)
          if (i == index)
            existing.copyWith(
              quantity: existing.quantity + line.quantity,
              unitCost: line.unitCost,
            )
          else
            lines[i],
      ]);
    }
    return StockEntryDraft(
      type: type,
      date: date,
      warehouseId: warehouseId,
      reference: reference,
      notes: notes,
      lines: [...lines, line.copyWith(uid: nextUid)],
      nextUid: nextUid + 1,
    );
  }

  /// Replaces the line [uid] with [line], keeping its identity. If [line]
  /// now names a product another line already has, the two are merged.
  StockEntryDraft replaceLine(int uid, StockEntryLine line) {
    final clash = lines.indexWhere(
      (l) => l.uid != uid && l.productId == line.productId,
    );
    if (clash >= 0) return removeLine(uid).addLine(line);
    return _withLines([
      for (final l in lines) l.uid == uid ? line.copyWith(uid: uid) : l,
    ]);
  }

  StockEntryDraft removeLine(int uid) =>
      _withLines(lines.where((l) => l.uid != uid).toList());

  /// Keeps only the lines whose uid is in [uids] (after a partial save).
  StockEntryDraft keepOnly(Set<int> uids) =>
      _withLines(lines.where((l) => uids.contains(l.uid)).toList());

  StockEntryDraft copyWith({
    StockMovementType? type,
    DateTime? date,
    int? warehouseId,
    String? reference,
    String? notes,
  }) =>
      StockEntryDraft(
        type: type ?? this.type,
        date: date ?? this.date,
        warehouseId: warehouseId ?? this.warehouseId,
        reference: reference ?? this.reference,
        notes: notes ?? this.notes,
        lines: lines,
        nextUid: nextUid,
      );

  StockEntryDraft _withLines(List<StockEntryLine> next) => StockEntryDraft(
        type: type,
        date: date,
        warehouseId: warehouseId,
        reference: reference,
        notes: notes,
        lines: next,
        nextUid: nextUid,
      );

  /// What stops the entry from being saved, or null when it is ready.
  ///
  /// [available] is the on-hand quantity per product id in the chosen
  /// warehouse, for the products whose quantity is known. An issue larger
  /// than that is caught here; the server checks again regardless.
  StockEntryProblem? problem({Map<int, int> available = const {}}) {
    if (warehouseId == null) return StockEntryProblem.noWarehouse;
    if (lines.isEmpty) return StockEntryProblem.noLines;
    if (lines.any((l) => !l.isValid)) return StockEntryProblem.invalidLine;
    if (type == StockMovementType.stockOut) {
      for (final line in lines) {
        final onHand = available[line.productId];
        if (onHand != null && line.quantity > onHand) {
          return StockEntryProblem.exceedsStock;
        }
      }
    }
    return null;
  }
}
