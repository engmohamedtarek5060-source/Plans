import 'package:saudiaaaa/core/access/document_state.dart';
import 'package:saudiaaaa/features/sales/domain/entities/invoice.dart';

/// A line item on an invoice.
class InvoiceLine {
  const InvoiceLine({
    required this.description,
    required this.quantity,
    required this.unitPrice,
    required this.vatAmount,
    required this.total,
    this.productId,
    this.discount = 0,
  });

  final int? productId;
  final double discount;
  final String description;
  final double quantity;
  final double unitPrice;
  final double vatAmount;
  final double total;
}

/// The full invoice, as shown on the detail screen — richer than the list
/// [Invoice], with line items, customer contact, and the totals breakdown.
class InvoiceDetail {
  const InvoiceDetail({
    required this.number,
    required this.customerName,
    required this.customerEmail,
    required this.customerPhone,
    required this.date,
    required this.dueDate,
    required this.status,
    required this.subtotal,
    required this.vatAmount,
    required this.discount,
    required this.total,
    required this.paidAmount,
    required this.notes,
    required this.lines,
    this.rawId = 0,
    this.customerId,
    this.documentState = DocumentState.unknown,
    this.createdByUserId,
    this.submittedByUserId,
    this.branchId,
    this.reversalOfId,
  });

  /// Numeric backend id, for actions (`/sales/invoices/{rawId}/...`).
  final int rawId;
  final int? customerId;

  /// The backend status mapped onto the reference state machine (p.19). This
  /// — not the paid/pending/overdue bucket — decides which actions exist.
  final DocumentState documentState;

  /// Who created and who submitted it, for "no self-approval".
  final String? createdByUserId;
  final String? submittedByUserId;
  final int? branchId;

  /// When this invoice is itself a reversal, the original it reverses.
  final int? reversalOfId;

  final String number;
  final String customerName;
  final String? customerEmail;
  final String? customerPhone;
  final DateTime date;
  final DateTime? dueDate;
  final InvoiceStatus status;
  final double subtotal;
  final double vatAmount;
  final double discount;
  final double total;
  final double paidAmount;
  final String? notes;
  final List<InvoiceLine> lines;

  /// Amount still owed.
  double get balanceDue => (total - paidAmount).clamp(0.0, double.infinity);
}
