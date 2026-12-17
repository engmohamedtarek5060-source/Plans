import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saudiaaaa/core/di/app_dependencies.dart';
import 'package:saudiaaaa/features/dashboard/presentation/controllers/dashboard_controller.dart';
import 'package:saudiaaaa/features/expenses/presentation/controllers/add_expense_controller.dart';
import 'package:saudiaaaa/features/expenses/presentation/controllers/expenses_controller.dart';
import 'package:saudiaaaa/features/inventory/presentation/controllers/inventory_controller.dart';
import 'package:saudiaaaa/features/notifications/presentation/controllers/notifications_controller.dart';
import 'package:saudiaaaa/features/pos/presentation/controllers/pos_controller.dart';
import 'package:saudiaaaa/features/pos/presentation/controllers/pos_providers.dart';
import 'package:saudiaaaa/features/sales/presentation/controllers/sales_controller.dart';
import 'package:saudiaaaa/features/shell/presentation/providers/shell_provider.dart';
import 'package:saudiaaaa/features/treasury/presentation/controllers/treasury_controller.dart';

/// Drops every piece of state that belongs to the signed-in account.
///
/// Feature controllers live in the root `ProviderScope` and outlive a session.
/// Without this, the next person to sign in on the same device would briefly
/// see the previous account's invoices, balances and expenses.
///
/// Add every new account-scoped provider here.
void resetSessionState(WidgetRef ref) {
  ref
    ..invalidate(dashboardControllerProvider)
    ..invalidate(salesControllerProvider)
    ..invalidate(invoiceDetailProvider)
    ..invalidate(inventoryControllerProvider)
    ..invalidate(treasuryControllerProvider)
    ..invalidate(expensesControllerProvider)
    ..invalidate(employeeOptionsProvider)
    ..invalidate(addExpenseControllerProvider)
    ..invalidate(unreadNotificationsProvider)
    ..invalidate(notificationsListProvider)
    ..invalidate(posControllerProvider)
    ..invalidate(posCatalogProvider)
    ..invalidate(posTodaySalesProvider)
    ..invalidate(shellIndexProvider)
    ..invalidate(currencyProvider);
}
