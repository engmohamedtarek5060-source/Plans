import 'package:equatable/equatable.dart';
import 'package:saudiaaaa/features/pos/domain/pricing/pos_pricing.dart';

/// Why a sale cannot go through yet. The server re-checks all of it.
enum PosProblem {
  emptyCart,

  /// A line asks for more units than the last catalogue read had in stock.
  exceedsStock,

  /// A fixed discount above the subtotal, or a percentage above 100 %.
  discountTooLarge,

  /// Cash handed over is less than the total.
  insufficientCash;

  String message(bool isArabic) => switch (this) {
        PosProblem.emptyCart =>
          isArabic ? 'السلة فارغة.' : 'The cart is empty.',
        PosProblem.exceedsStock => isArabic
            ? 'كمية أحد المنتجات أكبر من المتوفر في المخزون.'
            : 'An item is over the quantity in stock.',
        PosProblem.discountTooLarge => isArabic
            ? 'الخصم أكبر من قيمة السلة.'
            : 'The discount is larger than the cart.',
        PosProblem.insufficientCash => isArabic
            ? 'المبلغ المستلم أقل من الإجمالي.'
            : 'The cash received is less than the total.',
      };
}

/// One product in the cart. Money in halalas.
class PosCartLine extends Equatable {
  const PosCartLine({
    required this.productId,
    required this.sku,
    required this.name,
    required this.nameAr,
    required this.unitPrice,
    required this.quantity,
    required this.stock,
  });

  final String productId;
  final String sku;
  final String name;
  final String nameAr;

  /// Selling price before VAT, as the catalogue last reported it.
  final int unitPrice;

  /// Whole units: the till sells pieces, not fractions.
  final int quantity;

  /// Units on hand at the last catalogue read.
  final int stock;

  int get gross => unitPrice * quantity;
  bool get exceedsStock => quantity > stock;
  bool get atStockLimit => quantity >= stock;

  String label(bool isArabic) =>
      isArabic && nameAr.trim().isNotEmpty ? nameAr : name;

  PosCartLine copyWith({int? quantity, int? unitPrice, int? stock}) =>
      PosCartLine(
        productId: productId,
        sku: sku,
        name: name,
        nameAr: nameAr,
        unitPrice: unitPrice ?? this.unitPrice,
        quantity: quantity ?? this.quantity,
        stock: stock ?? this.stock,
      );

  @override
  List<Object?> get props =>
      [productId, sku, name, nameAr, unitPrice, quantity, stock];
}

enum PosDiscountKind { amount, percent }

/// A discount on the whole sale, entered either way the cashier thinks of it.
class PosDiscount extends Equatable {
  const PosDiscount.none()
      : kind = PosDiscountKind.amount,
        value = 0;

  const PosDiscount.amount(int halalas)
      : kind = PosDiscountKind.amount,
        value = halalas;

  const PosDiscount.percent(int basisPoints)
      : kind = PosDiscountKind.percent,
        value = basisPoints;

  final PosDiscountKind kind;

  /// Halalas for [PosDiscountKind.amount], basis points for
  /// [PosDiscountKind.percent] (1250 = 12.5 %).
  final int value;

  bool get isNone => value <= 0;

  /// The discount in halalas on a cart worth [subtotal], never above it.
  int resolve(int subtotal) {
    if (isNone || subtotal <= 0) return 0;
    final raw = kind == PosDiscountKind.amount
        ? value
        : applyBasisPoints(subtotal, value);
    return raw > subtotal ? subtotal : raw;
  }

  /// True when the discount as entered asks for more than [subtotal].
  bool exceeds(int subtotal) => switch (kind) {
        PosDiscountKind.amount => value > subtotal,
        PosDiscountKind.percent => value > kFullBasisPoints,
      };

  @override
  List<Object?> get props => [kind, value];
}

/// The till's cart: immutable, every change returns a new cart.
class PosCart extends Equatable {
  const PosCart({
    this.lines = const [],
    this.discount = const PosDiscount.none(),
  });

  static const PosCart empty = PosCart();

  final List<PosCartLine> lines;
  final PosDiscount discount;

  bool get isEmpty => lines.isEmpty;

  /// Units in the cart (three of one product count as three).
  int get itemCount => lines.fold<int>(0, (sum, l) => sum + l.quantity);

  int get subtotal => lines.fold<int>(0, (sum, l) => sum + l.gross);

  /// The full pricing of the cart, exactly as the sale will be charged.
  PosTotals get totals => PosPricing.price(
        lines: [
          for (final l in lines)
            (unitPrice: l.unitPrice, quantity: l.quantity),
        ],
        discount: discount.resolve(subtotal),
      );

  PosCartLine? lineFor(String productId) {
    for (final line in lines) {
      if (line.productId == productId) return line;
    }
    return null;
  }

  int quantityOf(String productId) => lineFor(productId)?.quantity ?? 0;

  /// Adds [line] (one unit unless it says otherwise), merging with the same
  /// product. Never goes past the stock: at the limit the cart is unchanged.
  PosCart add(PosCartLine line) {
    final existing = lineFor(line.productId);
    final wanted = (existing?.quantity ?? 0) + line.quantity;
    final quantity = wanted > line.stock ? line.stock : wanted;
    if (quantity <= (existing?.quantity ?? 0)) return this;
    if (existing == null) {
      return _withLines([...lines, line.copyWith(quantity: quantity)]);
    }
    return _replace(
      line.productId,
      existing.copyWith(
        quantity: quantity,
        unitPrice: line.unitPrice,
        stock: line.stock,
      ),
    );
  }

  /// One more unit of a product already in the cart, up to its stock.
  PosCart increment(String productId) {
    final line = lineFor(productId);
    if (line == null || line.atStockLimit) return this;
    return _replace(productId, line.copyWith(quantity: line.quantity + 1));
  }

  /// One unit fewer; the line goes at zero.
  PosCart decrement(String productId) {
    final line = lineFor(productId);
    if (line == null) return this;
    return setQuantity(productId, line.quantity - 1);
  }

  /// Sets a line's quantity as given — not capped, so a stale cart can show
  /// the shortfall ([PosProblem.exceedsStock]) instead of hiding it. Zero or
  /// less removes the line.
  PosCart setQuantity(String productId, int quantity) {
    final line = lineFor(productId);
    if (line == null) return this;
    if (quantity <= 0) return remove(productId);
    if (quantity == line.quantity) return this;
    return _replace(productId, line.copyWith(quantity: quantity));
  }

  PosCart remove(String productId) => lineFor(productId) == null
      ? this
      : _withLines([
          for (final l in lines)
            if (l.productId != productId) l,
        ]);

  PosCart withDiscount(PosDiscount discount) =>
      PosCart(lines: lines, discount: discount);

  /// Re-reads prices and stock from a fresh catalogue. A product that is no
  /// longer offered keeps its line with no stock, so the cashier sees it.
  PosCart syncWith(Map<String, ({int unitPrice, int stock})> catalogue) {
    var changed = false;
    final synced = <PosCartLine>[];
    for (final line in lines) {
      final fresh = catalogue[line.productId];
      final next = line.copyWith(
        unitPrice: fresh?.unitPrice ?? line.unitPrice,
        stock: fresh?.stock ?? 0,
      );
      changed = changed || next != line;
      synced.add(next);
    }
    return changed ? _withLines(synced) : this;
  }

  /// What stops the cart from being sold as it is, if anything.
  PosProblem? get problem {
    if (lines.isEmpty) return PosProblem.emptyCart;
    if (lines.any((l) => l.exceedsStock)) return PosProblem.exceedsStock;
    if (discount.exceeds(subtotal)) return PosProblem.discountTooLarge;
    return null;
  }

  PosCart _withLines(List<PosCartLine> next) =>
      PosCart(lines: List.unmodifiable(next), discount: discount);

  PosCart _replace(String productId, PosCartLine replacement) => _withLines([
        for (final l in lines) l.productId == productId ? replacement : l,
      ]);

  @override
  List<Object?> get props => [lines, discount];
}
