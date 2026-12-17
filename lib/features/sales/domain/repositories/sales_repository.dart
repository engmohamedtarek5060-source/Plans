import 'package:saudiaaaa/core/access/erp_catalog.dart';
import 'package:saudiaaaa/features/sales/domain/entities/invoice.dart';
import 'package:saudiaaaa/features/sales/domain/entities/invoice_detail.dart';
import 'package:saudiaaaa/features/sales/domain/entities/invoice_draft.dart';

abstract class SalesRepository {
  Future<List<Invoice>> getInvoices();

  /// Full invoice by numeric backend id ([Invoice.rawId]).
  Future<InvoiceDetail> getInvoice(int id);

  /// Customers the Invoice Composer can bill.
  Future<List<CustomerOption>> getCustomers();

  /// Saves a new invoice **as a draft** and returns its id. Never posts.
  ///
  /// [idempotencyKey] makes a re-sent save (double tap, lost reply) create one
  /// invoice only.
  Future<int> createInvoice(InvoiceDraft draft, {required String idempotencyKey});

  /// Replaces the content of a draft (or rejected) invoice.
  Future<void> updateInvoice(int id, InvoiceDraft draft);

  /// Deletes a draft. Posted invoices are never deleted — they are reversed.
  Future<void> deleteInvoice(int id);

  /// Runs a state-machine action (submit / approve / reject / post / reverse
  /// / cancel). [reason] is sent when given (required for reject and reverse).
  Future<void> runInvoiceAction(
    int id,
    ErpAction action, {
    String? reason,
    required String idempotencyKey,
  });
}
