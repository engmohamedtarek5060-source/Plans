import 'package:equatable/equatable.dart';
import 'package:saudiaaaa/features/pos/domain/entities/pos_sale.dart';

/// One line of a printed receipt, as the server priced it. Money in halalas.
class PosReceiptLine extends Equatable {
  const PosReceiptLine({
    required this.name,
    required this.nameAr,
    required this.quantity,
    required this.unitPrice,
    required this.discount,
    required this.vat,
    required this.total,
  });

  final String name;
  final String nameAr;
  final int quantity;
  final int unitPrice;
  final int discount;
  final int vat;
  final int total;

  String label(bool isArabic) =>
      isArabic && nameAr.trim().isNotEmpty ? nameAr : name;

  @override
  List<Object?> get props =>
      [name, nameAr, quantity, unitPrice, discount, vat, total];
}

/// A completed till sale: the server's figures, never the till's preview.
class PosReceipt extends Equatable {
  const PosReceipt({
    required this.id,
    required this.number,
    required this.date,
    required this.method,
    required this.cashierName,
    required this.lines,
    required this.subtotal,
    required this.discount,
    required this.vat,
    required this.total,
    required this.tendered,
    required this.change,
    this.invoiceId,
    this.invoiceNumber,
  });

  final int id;

  /// e.g. `POS-2026-00012`.
  final String number;

  /// The simplified tax invoice the sale was booked as, when the server
  /// reports it.
  final int? invoiceId;
  final String? invoiceNumber;

  final DateTime date;
  final PosPaymentMethod method;
  final String cashierName;
  final List<PosReceiptLine> lines;

  /// Before discount and VAT.
  final int subtotal;
  final int discount;
  final int vat;
  final int total;
  final int tendered;
  final int change;

  int get itemCount => lines.fold<int>(0, (sum, l) => sum + l.quantity);

  @override
  List<Object?> get props => [
        id,
        number,
        invoiceId,
        invoiceNumber,
        date,
        method,
        cashierName,
        lines,
        subtotal,
        discount,
        vat,
        total,
        tendered,
        change,
      ];
}
