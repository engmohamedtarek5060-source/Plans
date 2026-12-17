import 'package:saudiaaaa/core/utils/json_parse.dart';
import 'package:saudiaaaa/features/pos/domain/entities/pos_receipt.dart';
import 'package:saudiaaaa/features/pos/domain/entities/pos_sale.dart';
import 'package:saudiaaaa/features/pos/domain/pricing/pos_pricing.dart';

/// `POST /pos/sales` (201) and each row of `GET /pos/sales` → [PosReceipt].
///
/// ```
/// {id, receiptNumber, invoiceId?, invoiceNumber?, date: ISO,
///  paymentMethod: "CASH"|"CARD", subtotal, discount, vatAmount, total,
///  amountTendered, change, cashier: {id, name},
///  lines: [{description, quantity, unitPrice, discount, vatAmount, total,
///           product?: {id, name, nameAr}}]}
/// ```
///
/// Money arrives as decimal strings (Prisma `Decimal`) or numbers; both are
/// read through the tolerant helpers and held in halalas. Optionally wrapped
/// as `{data: {...}}`.
class PosReceiptModel {
  const PosReceiptModel._();

  static PosReceipt fromJson(Map<String, dynamic> json) {
    final data = asMap(json['data']);
    final payload = data.isNotEmpty ? data : json;

    final total = _money(payload['total']);
    final tendered = payload['amountTendered'] == null
        ? total
        : _money(payload['amountTendered']);
    final change = payload['change'] == null
        ? (tendered > total ? tendered - total : 0)
        : _money(payload['change']);

    return PosReceipt(
      id: asInt(payload['id']),
      number: asString(
        payload['receiptNumber'],
        fallback: '#${asInt(payload['id'])}',
      ),
      invoiceId:
          payload['invoiceId'] == null ? null : asInt(payload['invoiceId']),
      invoiceNumber: asStringOrNull(payload['invoiceNumber']),
      date: asDate(payload['date']),
      method: PosPaymentMethod.fromCode(asStringOrNull(payload['paymentMethod'])),
      cashierName: asString(asMap(payload['cashier'])['name']),
      lines: [
        for (final line in asMapList(payload['lines'])) _line(line),
      ],
      subtotal: _money(payload['subtotal']),
      discount: _money(payload['discount']),
      vat: _money(payload['vatAmount']),
      total: total,
      tendered: tendered,
      change: change,
    );
  }

  static PosReceiptLine _line(Map<String, dynamic> json) {
    final product = asMap(json['product']);
    final description = asString(json['description']);
    return PosReceiptLine(
      name: asString(product['name'], fallback: description),
      nameAr: asString(product['nameAr'], fallback: description),
      quantity: asInt(json['quantity']),
      unitPrice: _money(json['unitPrice']),
      discount: _money(json['discount']),
      vat: _money(json['vatAmount']),
      total: _money(json['total']),
    );
  }

  static int _money(Object? value) => toHalalas(asDouble(value));
}
