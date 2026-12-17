import 'package:equatable/equatable.dart';
import 'package:saudiaaaa/features/pos/domain/entities/pos_cart.dart';

enum PosPaymentMethod {
  cash('CASH'),
  card('CARD');

  const PosPaymentMethod(this.code);

  /// The value the API sends and expects.
  final String code;

  static PosPaymentMethod fromCode(String? code) {
    final normalized = code?.trim().toUpperCase();
    for (final method in values) {
      if (method.code == normalized) return method;
    }
    return PosPaymentMethod.cash;
  }

  String label(bool isArabic) => switch (this) {
        PosPaymentMethod.cash => isArabic ? 'نقدي' : 'Cash',
        PosPaymentMethod.card => isArabic ? 'بطاقة / مدى' : 'Card / mada',
      };
}

/// How the customer pays. Money in halalas.
class PosPayment extends Equatable {
  /// [tendered]: the cash handed over, which may exceed the total.
  const PosPayment.cash(this.tendered) : method = PosPaymentMethod.cash;

  /// A card is charged the exact total, so nothing is tendered or returned.
  const PosPayment.card()
      : method = PosPaymentMethod.card,
        tendered = 0;

  final PosPaymentMethod method;
  final int tendered;

  int changeFor(int total) {
    if (method != PosPaymentMethod.cash || tendered <= total) return 0;
    return tendered - total;
  }

  PosProblem? problemFor(int total) =>
      method == PosPaymentMethod.cash && tendered < total
          ? PosProblem.insufficientCash
          : null;

  @override
  List<Object?> get props => [method, tendered];
}

/// Everything a checkout sends.
class PosSaleRequest extends Equatable {
  const PosSaleRequest({required this.cart, required this.payment});

  final PosCart cart;
  final PosPayment payment;

  PosProblem? get problem =>
      cart.problem ?? payment.problemFor(cart.totals.total);

  @override
  List<Object?> get props => [cart, payment];
}

/// The notes a customer is likely to hand over for [total] (halalas): the
/// exact amount, then the next round figures above it — at most four.
List<int> suggestedTenders(int total) {
  if (total <= 0) return const [];
  // 5, 10, 50, 100 and 500 riyals.
  const steps = [500, 1000, 5000, 10000, 50000];
  final amounts = <int>{total};
  for (final step in steps) {
    amounts.add(((total + step - 1) ~/ step) * step);
  }
  return (amounts.toList()..sort()).take(4).toList(growable: false);
}
