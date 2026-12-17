import 'package:saudiaaaa/core/utils/json_parse.dart';
import 'package:saudiaaaa/features/sales/domain/entities/invoice_draft.dart';

/// Serialises an [InvoiceDraft] for `POST /sales/invoices` (create) and
/// `PATCH /sales/invoices/{id}` (edit a draft).
///
/// The backend's DTO whitelist is strict — an unknown property fails the whole
/// request ("property X should not exist", see NewExpensePayload) — so only
/// the fields the invoice resource is known to carry are sent, and optional
/// ones are omitted rather than sent as null or zero:
///
/// * `customerId`, `date`, `dueDate`, `notes`, `lines[]` — present on every
///   invoice the API returns.
/// * line `productId`, `description`, `quantity`, `unitPrice` — present on
///   every returned line.
/// * line `discount` — sent only when non-zero.
/// * line `vatRate` — sent only for zero-rated/exempt lines; the standard rate
///   is left to the server's tax configuration (p.14: the server's financial
///   engine is the single source of truth for tax and rounding).
///
/// No totals are sent: the server computes subtotal, VAT and total.
class InvoicePayload {
  const InvoicePayload._();

  /// Calendar day pinned to UTC midnight (see NewExpensePayload._isoDay for
  /// why a local midnight must not be sent through `toUtc()`).
  static String _isoDay(DateTime d) =>
      DateTime.utc(d.year, d.month, d.day).toIso8601String();

  static Map<String, dynamic> toJson(InvoiceDraft draft) {
    final notes = _joinNotes(draft.reference, draft.notes);
    return <String, dynamic>{
      'customerId': draft.customerId,
      'date': _isoDay(draft.date),
      'dueDate': _isoDay(draft.dueDate),
      'notes': ?notes,
      'lines': [
        for (final line in draft.lines)
          <String, dynamic>{
            'productId': ?line.productId,
            'description': line.description.trim(),
            'quantity': line.quantity,
            'unitPrice': line.unitPrice,
            if (line.discount > 0) 'discount': line.discount,
            if (line.vat != LineVat.standard)
              'vatRate': line.vat.previewRate,
          },
      ],
    };
  }

  /// No dedicated reference field is known on the invoice, so a reference is
  /// carried at the top of the notes, where it is still visible on the
  /// document. Replace with a real field when the DTO exposes one.
  static String? _joinNotes(String? reference, String? notes) {
    final ref = reference?.trim() ?? '';
    final body = notes?.trim() ?? '';
    if (ref.isEmpty && body.isEmpty) return null;
    if (ref.isEmpty) return body;
    if (body.isEmpty) return 'Ref: $ref';
    return 'Ref: $ref\n$body';
  }

  /// The created invoice's id from a create response: `{id}`, `{data:{id}}`
  /// or `{invoice:{id}}`. 0 when the body carried none.
  static int createdId(Map<String, dynamic> json) {
    for (final candidate in [
      json,
      asMap(json['data']),
      asMap(json['invoice']),
    ]) {
      final id = asInt(candidate['id']);
      if (id > 0) return id;
    }
    return 0;
  }
}

/// `GET /sales/customers` row → [CustomerOption].
///
/// Only `id`, `name` and `vatNumber` are verified (they appear on the
/// invoice's embedded customer). Credit fields are read when present.
class CustomerOptionModel {
  const CustomerOptionModel._();

  static CustomerOption fromJson(Map<String, dynamic> json) {
    final name = asString(json['name'], fallback: '#${asInt(json['id'])}');
    final limit = json['creditLimit'];
    final balance = json['balance'] ?? json['outstanding'];
    final terms = json['paymentTermsDays'] ?? json['paymentTerms'];
    return CustomerOption(
      id: asInt(json['id']),
      name: name,
      vatNumber: asStringOrNull(json['vatNumber']),
      creditLimit: limit == null ? null : asDouble(limit),
      balance: balance == null ? null : asDouble(balance),
      paymentTermsDays: terms == null ? null : asInt(terms),
    );
  }
}
