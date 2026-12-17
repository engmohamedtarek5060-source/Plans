import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saudiaaaa/core/access/access_policy.dart';
import 'package:saudiaaaa/core/access/access_providers.dart';
import 'package:saudiaaaa/core/access/erp_catalog.dart';
import 'package:saudiaaaa/core/actions/erp_action_registry.dart';
import 'package:saudiaaaa/core/theme/app_colors.dart';
import 'package:saudiaaaa/features/expenses/presentation/screens/add_expense_screen.dart';
import 'package:saudiaaaa/features/expenses/presentation/screens/expense_detail_screen.dart';
import 'package:saudiaaaa/features/expenses/presentation/screens/expenses_screen.dart';
import 'package:saudiaaaa/features/inventory/presentation/screens/product_composer_screen.dart';
import 'package:saudiaaaa/features/inventory/presentation/screens/product_detail_screen.dart';
import 'package:saudiaaaa/features/inventory/presentation/screens/stock_entry_composer_screen.dart';
import 'package:saudiaaaa/features/inventory/presentation/screens/stock_movements_screen.dart';
import 'package:saudiaaaa/features/pos/presentation/screens/pos_screen.dart';
import 'package:saudiaaaa/features/sales/presentation/screens/invoice_composer_screen.dart';
import 'package:saudiaaaa/features/sales/presentation/screens/invoice_detail_screen.dart';
import 'package:saudiaaaa/features/shell/presentation/providers/shell_provider.dart';

void _selectTab(WidgetRef ref, int index) =>
    ref.read(shellIndexProvider.notifier).setIndex(index);

/// The concrete approved registry. Add a line here when a Composer ships.
///
/// Main-shell tabs: 0 dashboard, 1 sales, 2 inventory, 3 treasury, 4 more.
final appErpActionRegistry = ErpActionRegistry({
  // Sales invoices — "Sales invoices" opens the LIST; "New invoice" opens the
  // Composer (p.12 P0 fix).
  ErpActionRegistry.keyFor(ErpEntity.salesInvoice, ErpAction.list):
      const ShellTabTarget(1, _selectTab),
  ErpActionRegistry.keyFor(ErpEntity.salesInvoice, ErpAction.create):
      ScreenTarget((_, _) => const InvoiceComposerScreen()),
  ErpActionRegistry.keyFor(ErpEntity.salesInvoice, ErpAction.view):
      ScreenTarget(
    (_, id) => InvoiceDetailScreen(
      invoiceId: id ?? 0,
      invoiceNumber: id == null ? '' : '#$id',
    ),
  ),
  ErpActionRegistry.keyFor(ErpEntity.salesInvoice, ErpAction.edit):
      ScreenTarget((_, id) => InvoiceComposerScreen(invoiceId: id)),

  // Expense claims.
  ErpActionRegistry.keyFor(ErpEntity.expenseClaim, ErpAction.list):
      ScreenTarget((_, _) => const ExpensesScreen()),
  ErpActionRegistry.keyFor(ErpEntity.expenseClaim, ErpAction.create):
      ScreenTarget((_, _) => const AddExpenseScreen()),
  ErpActionRegistry.keyFor(ErpEntity.expenseClaim, ErpAction.view):
      ScreenTarget((_, id) => ExpenseDetailScreen(claimId: id ?? 0)),

  // Inventory: "add stock" opens the stock entry composer (receipt side; the
  // issue side is a toggle inside it), "new product" the product composer.
  ErpActionRegistry.keyFor(ErpEntity.stockMovement, ErpAction.create):
      ScreenTarget((_, _) => const StockEntryComposerScreen()),
  ErpActionRegistry.keyFor(ErpEntity.stockMovement, ErpAction.list):
      ScreenTarget((_, _) => const StockMovementsScreen()),
  ErpActionRegistry.keyFor(ErpEntity.product, ErpAction.create):
      ScreenTarget((_, _) => const ProductComposerScreen()),
  ErpActionRegistry.keyFor(ErpEntity.product, ErpAction.view):
      ScreenTarget((_, id) => ProductDetailScreen(productId: id ?? 0)),

  // Point of sale: "sell" opens the till.
  ErpActionRegistry.keyFor(ErpEntity.posSale, ErpAction.create):
      ScreenTarget((_, _) => const PosScreen()),

  // Lists that live in the shell.
  ErpActionRegistry.keyFor(ErpEntity.product, ErpAction.list):
      const ShellTabTarget(2, _selectTab),
  ErpActionRegistry.keyFor(ErpEntity.bankAccount, ErpAction.list):
      const ShellTabTarget(3, _selectTab),
});

/// Opens [action] on [entity]: Button → Policy → Composer (p.19).
///
/// 1. Asks the [AccessPolicy]; a denial is explained, not silently ignored.
/// 2. Resolves the registered Composer; an unregistered action says so and
///    never falls back to a list.
/// 3. Pushes the screen (or switches the shell tab).
Future<void> openErpAction(
  BuildContext context,
  WidgetRef ref,
  ErpEntity entity,
  ErpAction action, {
  int? id,
  bool isArabic = true,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final colors = context.appColors;

  final decision = ref.read(accessPolicyProvider).can(
        AccessRequest(entity, action),
      );
  if (!decision.isPermitted) {
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          decision.reason(isArabic) ??
              (isArabic ? 'غير مسموح.' : 'Not allowed.'),
        ),
        backgroundColor: colors.error,
        behavior: SnackBarBehavior.floating,
      ),
    );
    return;
  }

  final target = ref.read(erpActionRegistryProvider).resolve(entity, action) ??
      appErpActionRegistry.resolve(entity, action);

  switch (target) {
    case null:
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            isArabic
                ? '«${action.label(true)}» غير متاح في هذا الإصدار بعد.'
                : '"${action.label(false)}" is not available in this version '
                    'yet.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    case ShellTabTarget(:final tabIndex, :final select):
      // A pushed screen above the shell must close first to reveal the tab.
      Navigator.of(context).popUntil((route) => route.isFirst);
      select(ref, tabIndex);
    case ScreenTarget(:final builder):
      unawaited(
        Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (ctx) => builder(ctx, id)),
        ),
      );
  }
}

/// True when the current user may [action] on [entity] and a screen for it
/// exists — the test for whether to *show* a button at all.
bool canOfferErpAction(WidgetRef ref, ErpEntity entity, ErpAction action) {
  final permitted =
      ref.watch(accessPolicyProvider).allows(entity, action);
  final registered =
      ref.watch(erpActionRegistryProvider).supports(entity, action) ||
          appErpActionRegistry.supports(entity, action);
  return permitted && registered;
}
