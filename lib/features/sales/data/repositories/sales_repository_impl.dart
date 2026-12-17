import 'package:saudiaaaa/core/access/erp_catalog.dart';
import 'package:saudiaaaa/core/network/api_config.dart';
import 'package:saudiaaaa/core/network/api_exception.dart';
import 'package:saudiaaaa/core/network/api_service.dart';
import 'package:saudiaaaa/features/sales/data/models/invoice_detail_model.dart';
import 'package:saudiaaaa/features/sales/data/models/invoice_model.dart';
import 'package:saudiaaaa/features/sales/data/models/invoice_payload.dart';
import 'package:saudiaaaa/features/sales/domain/entities/invoice.dart';
import 'package:saudiaaaa/features/sales/domain/entities/invoice_detail.dart';
import 'package:saudiaaaa/features/sales/domain/entities/invoice_draft.dart';
import 'package:saudiaaaa/features/sales/domain/repositories/sales_repository.dart';

class SalesRepositoryImpl implements SalesRepository {
  const SalesRepositoryImpl(this._api);

  final ApiService _api;

  @override
  Future<List<Invoice>> getInvoices() async {
    final rows = await _api.getList(ApiEndpoints.invoices);
    return rows.map(InvoiceModel.fromJson).toList()
      // The backend returns insertion order; the UI wants newest first.
      ..sort((a, b) => b.date.compareTo(a.date));
  }

  @override
  Future<InvoiceDetail> getInvoice(int id) async {
    final json = await _api.getObject(ApiEndpoints.invoice(id));
    return InvoiceDetailModel.fromJson(json);
  }

  @override
  Future<List<CustomerOption>> getCustomers() async {
    final rows = await _api.getList(ApiEndpoints.customers);
    return rows
        .map(CustomerOptionModel.fromJson)
        .where((c) => c.id > 0)
        .toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  @override
  Future<int> createInvoice(
    InvoiceDraft draft, {
    required String idempotencyKey,
  }) async {
    final json = await _api.postObject(
      ApiEndpoints.invoices,
      body: InvoicePayload.toJson(draft),
      idempotencyKey: idempotencyKey,
    );
    final id = InvoicePayload.createdId(json);
    if (id <= 0) {
      // Saved, but the reply carried no id: the list refresh will still show
      // it, the composer just can't open it directly.
      throw ApiException.malformed('Create invoice returned no id');
    }
    return id;
  }

  @override
  Future<void> updateInvoice(int id, InvoiceDraft draft) async {
    await _api.patchObject(
      ApiEndpoints.invoice(id),
      body: InvoicePayload.toJson(draft),
    );
  }

  @override
  Future<void> deleteInvoice(int id) => _api.delete(ApiEndpoints.invoice(id));

  @override
  Future<void> runInvoiceAction(
    int id,
    ErpAction action, {
    String? reason,
    required String idempotencyKey,
  }) async {
    final trimmed = reason?.trim();
    await _api.postObject(
      ApiEndpoints.invoiceAction(id, action.key),
      body: <String, dynamic>{
        if (trimmed != null && trimmed.isNotEmpty) 'reason': trimmed,
      },
      idempotencyKey: idempotencyKey,
    );
  }
}
