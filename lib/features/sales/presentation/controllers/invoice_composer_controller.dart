import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saudiaaaa/core/access/erp_catalog.dart';
import 'package:saudiaaaa/core/network/api_exception.dart';
import 'package:saudiaaaa/core/utils/idempotency.dart';
import 'package:saudiaaaa/features/inventory/domain/entities/product.dart';
import 'package:saudiaaaa/features/inventory/presentation/controllers/inventory_controller.dart';
import 'package:saudiaaaa/features/sales/domain/entities/invoice_detail.dart';
import 'package:saudiaaaa/features/sales/domain/entities/invoice_draft.dart';
import 'package:saudiaaaa/features/sales/presentation/controllers/sales_controller.dart';

/// Customers for the composer's "Identity" step. autoDispose so a customer
/// added in the back office appears the next time the composer opens.
final invoiceCustomersProvider =
    FutureProvider.autoDispose<List<CustomerOption>>(
  (ref) => ref.watch(salesRepositoryProvider).getCustomers(),
);

/// Active products for the "Items" step.
final invoiceProductsProvider = FutureProvider.autoDispose<List<Product>>(
  (ref) => ref.watch(getProductsProvider)(),
);

/// What happened on the last save.
class InvoiceSaveResult {
  const InvoiceSaveResult({required this.invoiceId, required this.submitted});

  final int invoiceId;

  /// True when "Save & submit" also moved the draft to `submitted`.
  final bool submitted;
}

class InvoiceComposerState {
  const InvoiceComposerState({
    required this.draft,
    required this.idempotencyKey,
    this.editingId,
    this.isSaving = false,
    this.error,
    this.savedId,
  });

  final InvoiceDraft draft;

  /// Null for a new invoice; the draft's id when editing.
  final int? editingId;

  /// One key per composer session: pressing Save twice, or re-sending after a
  /// timeout, creates a single invoice.
  final String idempotencyKey;

  final bool isSaving;
  final ApiException? error;

  /// Set once the draft exists server-side. A later "submit" failure must not
  /// create the invoice a second time.
  final int? savedId;

  bool get isEditing => editingId != null;

  InvoiceComposerState copyWith({
    InvoiceDraft? draft,
    bool? isSaving,
    ApiException? error,
    bool clearError = false,
    int? savedId,
  }) =>
      InvoiceComposerState(
        draft: draft ?? this.draft,
        idempotencyKey: idempotencyKey,
        editingId: editingId,
        isSaving: isSaving ?? this.isSaving,
        error: clearError ? null : (error ?? this.error),
        savedId: savedId ?? this.savedId,
      );
}

/// Drives one Invoice Composer session. Keyed by the invoice being edited
/// (null for a new one).
final invoiceComposerProvider = NotifierProvider.autoDispose
    .family<InvoiceComposerController, InvoiceComposerState, int?>(
  InvoiceComposerController.new,
);

class InvoiceComposerController
    extends AutoDisposeFamilyNotifier<InvoiceComposerState, int?> {
  @override
  InvoiceComposerState build(int? arg) => InvoiceComposerState(
        draft: InvoiceDraft.empty(),
        editingId: arg,
        idempotencyKey: newIdempotencyKey(),
      );

  /// Seeds the composer from an existing draft (edit mode). Called once by
  /// the screen after the detail loads.
  void loadFrom(InvoiceDetail detail) {
    state = state.copyWith(
      draft: InvoiceDraft(
        customerId: detail.customerId,
        date: detail.date,
        dueDate: detail.dueDate ?? detail.date,
        notes: detail.notes,
        lines: [
          for (final line in detail.lines)
            InvoiceDraftLine(
              productId: line.productId,
              description: line.description,
              quantity: line.quantity,
              unitPrice: line.unitPrice,
              discount: line.discount,
            ),
        ],
      ),
    );
  }

  void setCustomer(CustomerOption customer) {
    final terms = customer.paymentTermsDays;
    var draft = state.draft.copyWith(customerId: customer.id);
    if (terms != null && terms >= 0) {
      draft = draft.copyWith(
        paymentTermsDays: terms,
        dueDate: draft.date.add(Duration(days: terms)),
      );
    }
    state = state.copyWith(draft: draft, clearError: true);
  }

  void setDate(DateTime date) {
    final draft = state.draft;
    state = state.copyWith(
      draft: draft.copyWith(
        date: date,
        dueDate: date.add(Duration(days: draft.paymentTermsDays)),
      ),
      clearError: true,
    );
  }

  void setDueDate(DateTime dueDate) {
    final draft = state.draft;
    state = state.copyWith(
      draft: draft.copyWith(
        dueDate: dueDate,
        paymentTermsDays: dueDate.difference(draft.date).inDays,
      ),
      clearError: true,
    );
  }

  void setReference(String value) =>
      state = state.copyWith(draft: state.draft.copyWith(reference: value));

  void setNotes(String value) =>
      state = state.copyWith(draft: state.draft.copyWith(notes: value));

  void addLine(InvoiceDraftLine line) => state = state.copyWith(
        draft: state.draft.copyWith(lines: [...state.draft.lines, line]),
        clearError: true,
      );

  void replaceLine(int index, InvoiceDraftLine line) {
    final lines = [...state.draft.lines];
    if (index < 0 || index >= lines.length) return;
    lines[index] = line;
    state = state.copyWith(
      draft: state.draft.copyWith(lines: lines),
      clearError: true,
    );
  }

  void removeLine(int index) {
    final lines = [...state.draft.lines];
    if (index < 0 || index >= lines.length) return;
    lines.removeAt(index);
    state = state.copyWith(draft: state.draft.copyWith(lines: lines));
  }

  /// Saves the draft (create or update) and optionally submits it.
  ///
  /// Returns null on failure, with the typed error in [InvoiceComposerState.error].
  /// Never posts: posting is a separate, approved act (p.2).
  Future<InvoiceSaveResult?> save({bool submit = false}) async {
    if (state.isSaving) return null; // a second tap in the same frame
    if (state.draft.problem != null) return null;

    state = state.copyWith(isSaving: true, clearError: true);
    final repo = ref.read(salesRepositoryProvider);

    try {
      var id = state.savedId ?? state.editingId;
      if (id == null) {
        id = await repo.createInvoice(
          state.draft,
          idempotencyKey: state.idempotencyKey,
        );
      } else if (state.savedId == null) {
        await repo.updateInvoice(id, state.draft);
      }
      state = state.copyWith(savedId: id);

      if (submit) {
        await repo.runInvoiceAction(
          id,
          ErpAction.submit,
          idempotencyKey: '${state.idempotencyKey}-submit',
        );
      }

      // Re-read rather than patch locally: the server assigns the number,
      // totals and status (p.20: "after saving, the list returns updated and
      // the real document appears").
      ref.invalidate(invoiceDetailProvider(id));
      await ref.read(salesControllerProvider.notifier).refresh();

      state = state.copyWith(isSaving: false);
      return InvoiceSaveResult(invoiceId: id, submitted: submit);
    } on ApiException catch (e) {
      state = state.copyWith(isSaving: false, error: e);
      return null;
    }
  }
}
