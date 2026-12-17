import 'package:saudiaaaa/features/pos/domain/entities/pos_sale.dart';
import 'package:saudiaaaa/features/pos/domain/pricing/pos_pricing.dart';

/// `POST /pos/sales` body.
///
/// ```
/// {
///   lines: [{productId: 3, quantity: 2, unitPrice: 3.25}],
///   discount?: 5.00,          // the sale discount, already resolved to SAR
///   paymentMethod: "CASH" | "CARD",
///   amountTendered?: 50.00    // cash only
/// }
/// ```
///
/// `unitPrice` is the price the cashier saw, not a price to charge: the
/// server prices from its own catalogue and answers 409 `PRICE_CHANGED` when
/// the two differ, so nobody is charged a price that was never on screen.
/// No totals are sent; the server computes them. Optional fields are left out
/// rather than sent as null, as everywhere in this app.
class PosSalePayload {
  const PosSalePayload._();

  static Map<String, dynamic> toJson(PosSaleRequest request) {
    final cart = request.cart;
    final discount = cart.totals.discount;
    final payment = request.payment;
    return <String, dynamic>{
      'lines': [
        for (final line in cart.lines)
          <String, dynamic>{
            'productId': int.tryParse(line.productId) ?? line.productId,
            'quantity': line.quantity,
            'unitPrice': fromHalalas(line.unitPrice),
          },
      ],
      if (discount > 0) 'discount': fromHalalas(discount),
      'paymentMethod': payment.method.code,
      if (payment.method == PosPaymentMethod.cash)
        'amountTendered': fromHalalas(payment.tendered),
    };
  }
}
