import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saudiaaaa/core/access/erp_catalog.dart';
import 'package:saudiaaaa/core/network/api_exception.dart';
import 'package:saudiaaaa/core/utils/idempotency.dart';
import 'package:saudiaaaa/features/sales/presentation/controllers/sales_controller.dart';

/// Runs state-machine actions (submit, approve, reject, post, reverse,
/// cancel, delete) on one invoice. Keyed by the invoice id.
///
/// The state is the in-flight action, so the detail screen can disable every
/// button while one runs — a double tap on "Post" must have one effect only
/// (p.20).
final invoiceActionsProvider = NotifierProvider.autoDispose
    .family<InvoiceActionsController, ErpAction?, int>(
  InvoiceActionsController.new,
);

class InvoiceActionsController
    extends AutoDisposeFamilyNotifier<ErpAction?, int> {
  /// Keys survive a failed attempt, so re-trying the *same* confirmed action
  /// after a timeout re-uses its key and the server applies it once.
  final Map<ErpAction, String> _keys = {};

  @override
  ErpAction? build(int arg) => null;

  bool get isBusy => state != null;

  /// Returns null on success, or the typed failure to show.
  Future<ApiException?> run(ErpAction action, {String? reason}) async {
    if (state != null) return null;
    state = action;
    final repo = ref.read(salesRepositoryProvider);

    try {
      if (action == ErpAction.delete) {
        await repo.deleteInvoice(arg);
      } else {
        final key = _keys.putIfAbsent(action, newIdempotencyKey);
        await repo.runInvoiceAction(
          arg,
          action,
          reason: reason,
          idempotencyKey: key,
        );
      }
      _keys.remove(action);

      if (action != ErpAction.delete) {
        ref.invalidate(invoiceDetailProvider(arg));
      }
      await ref.read(salesControllerProvider.notifier).refresh();
      return null;
    } on ApiException catch (e) {
      return e;
    } finally {
      state = null;
    }
  }
}
