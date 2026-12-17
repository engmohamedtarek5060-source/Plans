/// Money arithmetic for the point of sale, in halalas (1 SAR = 100 halalas).
///
/// Integers, not doubles: a receipt must add up to the halala, and floating
/// point cannot promise that (`0.1 + 0.2 != 0.3`). An amount becomes halalas
/// once, where it enters ([toHalalas]), and a decimal once, where it is shown
/// or sent ([fromHalalas]).
///
/// The till's preview and the local backend both price with [PosPricing], so
/// the total the cashier sees is the total that gets charged.
library;

import 'package:equatable/equatable.dart';

/// Standard Saudi VAT, in basis points (1 bp = 0.01 %).
const int kStandardVatBasisPoints = 1500;

/// 100 % in basis points.
const int kFullBasisPoints = 10000;

int toHalalas(num amount) => (amount * 100).round();

double fromHalalas(int halalas) => halalas / 100;

/// [value] × [basisPoints] / 10 000, rounded half away from zero — the
/// rounding a VAT or a percentage discount on a receipt is expected to use.
int applyBasisPoints(int value, int basisPoints) {
  const half = kFullBasisPoints ~/ 2;
  final scaled = value * basisPoints;
  return (scaled.isNegative ? scaled - half : scaled + half) ~/
      kFullBasisPoints;
}

/// What goes into pricing one line.
typedef PriceInput = ({int unitPrice, int quantity});

/// One priced line, all in halalas.
class PricedLine extends Equatable {
  const PricedLine({
    required this.gross,
    required this.discount,
    required this.vat,
  });

  /// Unit price × quantity.
  final int gross;

  /// This line's share of the sale discount.
  final int discount;

  /// VAT on [net], rounded per line as a tax invoice shows it.
  final int vat;

  int get net => gross - discount;
  int get total => net + vat;

  @override
  List<Object?> get props => [gross, discount, vat];
}

/// The figures of a whole sale. Every total is the exact sum of its lines.
class PosTotals extends Equatable {
  const PosTotals(this.lines);

  static const PosTotals empty = PosTotals([]);

  final List<PricedLine> lines;

  int get subtotal => _sum((l) => l.gross);
  int get discount => _sum((l) => l.discount);
  int get net => subtotal - discount;
  int get vat => _sum((l) => l.vat);
  int get total => net + vat;

  int _sum(int Function(PricedLine line) pick) =>
      lines.fold<int>(0, (sum, line) => sum + pick(line));

  @override
  List<Object?> get props => [lines];
}

abstract final class PosPricing {
  /// Prices [lines] with a sale-level [discount] (halalas).
  ///
  /// The discount is spread over the lines in proportion to their value
  /// before VAT is worked out, because VAT is due on what is actually charged.
  /// The halalas lost to rounding go to the lines that lost the most, so the
  /// shares always add up to the discount exactly. A discount above the
  /// subtotal is capped at it (callers validate first; this never produces a
  /// negative line).
  static PosTotals price({
    required List<PriceInput> lines,
    int discount = 0,
    int vatBasisPoints = kStandardVatBasisPoints,
  }) {
    final grosses = [for (final l in lines) l.unitPrice * l.quantity];
    final subtotal = grosses.fold<int>(0, (sum, g) => sum + g);
    final capped =
        discount < 0 ? 0 : (discount > subtotal ? subtotal : discount);
    final shares = _allocate(capped, grosses, subtotal);
    return PosTotals([
      for (var i = 0; i < grosses.length; i++)
        PricedLine(
          gross: grosses[i],
          discount: shares[i],
          vat: applyBasisPoints(grosses[i] - shares[i], vatBasisPoints),
        ),
    ]);
  }

  /// Largest-remainder apportionment of [amount] over [weights].
  ///
  /// BigInt for the products: amount × weight can pass 2^53, where ints stop
  /// being exact on the web.
  static List<int> _allocate(int amount, List<int> weights, int totalWeight) {
    final shares = List<int>.filled(weights.length, 0);
    if (amount <= 0 || totalWeight <= 0) return shares;

    final big = BigInt.from(amount);
    final total = BigInt.from(totalWeight);
    final remainders = <(int index, BigInt rest)>[];
    var allocated = 0;
    for (var i = 0; i < weights.length; i++) {
      final scaled = big * BigInt.from(weights[i]);
      shares[i] = (scaled ~/ total).toInt();
      allocated += shares[i];
      remainders.add((i, scaled.remainder(total)));
    }

    remainders.sort((a, b) {
      final byRest = b.$2.compareTo(a.$2);
      return byRest != 0 ? byRest : a.$1.compareTo(b.$1);
    });
    for (var k = 0; k < amount - allocated; k++) {
      shares[remainders[k].$1] += 1;
    }
    return shares;
  }
}
