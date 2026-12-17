import 'package:equatable/equatable.dart';

/// VAT treatment of a line. Standard is the company default; the server's tax
/// engine is the source of truth for the actual rate (p.14).
enum LineVat {
  standard(0.15),
  zero(0),
  exempt(0);

  const LineVat(this.previewRate);

  /// Used only for the on-screen preview. The saved invoice shows the
  /// server's figures.
  final double previewRate;

  String label(bool isArabic) => switch (this) {
        LineVat.standard => isArabic ? 'قياسية 15%' : 'Standard 15%',
        LineVat.zero => isArabic ? 'صفرية 0%' : 'Zero-rated 0%',
        LineVat.exempt => isArabic ? 'معفاة' : 'Exempt',
      };
}

/// One line of the Invoice Composer ("Items" step, p.12).
class InvoiceDraftLine extends Equatable {
  const InvoiceDraftLine({
    required this.description,
    required this.quantity,
    required this.unitPrice,
    this.productId,
    this.discount = 0,
    this.vat = LineVat.standard,
  });

  final int? productId;
  final String description;
  final double quantity;
  final double unitPrice;

  /// Absolute discount on the line, in the invoice currency.
  final double discount;
  final LineVat vat;

  double get gross => quantity * unitPrice;
  double get net => (gross - discount).clamp(0, double.infinity).toDouble();
  double get vatPreview => _round2(net * vat.previewRate);
  double get totalPreview => _round2(net + vatPreview);

  bool get isValid =>
      description.trim().isNotEmpty &&
      quantity > 0 &&
      unitPrice >= 0 &&
      discount >= 0 &&
      discount <= gross;

  InvoiceDraftLine copyWith({
    int? productId,
    bool clearProduct = false,
    String? description,
    double? quantity,
    double? unitPrice,
    double? discount,
    LineVat? vat,
  }) =>
      InvoiceDraftLine(
        productId: clearProduct ? null : (productId ?? this.productId),
        description: description ?? this.description,
        quantity: quantity ?? this.quantity,
        unitPrice: unitPrice ?? this.unitPrice,
        discount: discount ?? this.discount,
        vat: vat ?? this.vat,
      );

  @override
  List<Object?> get props =>
      [productId, description, quantity, unitPrice, discount, vat];
}

/// Everything the Invoice Composer collects before "Save draft".
///
/// Steps (p.12): identity (customer, date, due date, terms) → items → links
/// (reference, notes) → review (totals) → save as **draft**. Submitting,
/// approving and posting are separate, later acts.
class InvoiceDraft extends Equatable {
  const InvoiceDraft({
    required this.date,
    required this.dueDate,
    this.customerId,
    this.paymentTermsDays = 30,
    this.reference,
    this.notes,
    this.lines = const [],
  });

  factory InvoiceDraft.empty() {
    final today = DateTime.now();
    final day = DateTime(today.year, today.month, today.day);
    return InvoiceDraft(date: day, dueDate: day.add(const Duration(days: 30)));
  }

  final int? customerId;
  final DateTime date;
  final DateTime dueDate;
  final int paymentTermsDays;

  /// A project, PO or contract reference ("Links" step).
  final String? reference;
  final String? notes;
  final List<InvoiceDraftLine> lines;

  double get subtotalPreview =>
      _round2(lines.fold<double>(0, (sum, l) => sum + l.gross));
  double get discountPreview =>
      _round2(lines.fold<double>(0, (sum, l) => sum + l.discount));
  double get vatPreview =>
      _round2(lines.fold<double>(0, (sum, l) => sum + l.vatPreview));
  double get totalPreview =>
      _round2(lines.fold<double>(0, (sum, l) => sum + l.totalPreview));

  /// What blocks saving, if anything. The server re-validates everything.
  InvoiceDraftProblem? get problem {
    if (customerId == null) return InvoiceDraftProblem.noCustomer;
    if (lines.isEmpty) return InvoiceDraftProblem.noLines;
    if (lines.any((l) => !l.isValid)) return InvoiceDraftProblem.invalidLine;
    if (dueDate.isBefore(date)) return InvoiceDraftProblem.dueBeforeDate;
    return null;
  }

  InvoiceDraft copyWith({
    int? customerId,
    DateTime? date,
    DateTime? dueDate,
    int? paymentTermsDays,
    String? reference,
    String? notes,
    List<InvoiceDraftLine>? lines,
  }) =>
      InvoiceDraft(
        customerId: customerId ?? this.customerId,
        date: date ?? this.date,
        dueDate: dueDate ?? this.dueDate,
        paymentTermsDays: paymentTermsDays ?? this.paymentTermsDays,
        reference: reference ?? this.reference,
        notes: notes ?? this.notes,
        lines: lines ?? this.lines,
      );

  @override
  List<Object?> get props =>
      [customerId, date, dueDate, paymentTermsDays, reference, notes, lines];
}

enum InvoiceDraftProblem {
  noCustomer,
  noLines,
  invalidLine,
  dueBeforeDate;

  String message(bool isArabic) => switch (this) {
        InvoiceDraftProblem.noCustomer =>
          isArabic ? 'اختر العميل أولًا.' : 'Choose a customer first.',
        InvoiceDraftProblem.noLines =>
          isArabic ? 'أضف بندًا واحدًا على الأقل.' : 'Add at least one item.',
        InvoiceDraftProblem.invalidLine => isArabic
            ? 'أحد البنود غير مكتمل: الوصف والكمية والسعر مطلوبة، والخصم لا يتجاوز قيمة البند.'
            : 'An item is incomplete: description, quantity and price are '
                'required, and the discount cannot exceed the line value.',
        InvoiceDraftProblem.dueBeforeDate => isArabic
            ? 'تاريخ الاستحقاق قبل تاريخ الفاتورة.'
            : 'The due date is before the invoice date.',
      };
}

/// A customer the composer can bill ("Identity" step).
class CustomerOption extends Equatable {
  const CustomerOption({
    required this.id,
    required this.name,
    this.vatNumber,
    this.creditLimit,
    this.balance,
    this.paymentTermsDays,
  });

  final int id;
  final String name;
  final String? vatNumber;
  final double? creditLimit;
  final double? balance;
  final int? paymentTermsDays;

  /// True when the open balance already exceeds the credit limit — shown as a
  /// warning; the server decides whether to block.
  bool get isOverCreditLimit {
    final limit = creditLimit;
    final open = balance;
    return limit != null && limit > 0 && open != null && open >= limit;
  }

  @override
  List<Object?> get props =>
      [id, name, vatNumber, creditLimit, balance, paymentTermsDays];
}

double _round2(double v) => (v * 100).roundToDouble() / 100;
