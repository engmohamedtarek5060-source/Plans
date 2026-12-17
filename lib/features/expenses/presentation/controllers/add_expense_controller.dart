import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saudiaaaa/core/utils/idempotency.dart';
import 'package:saudiaaaa/features/dashboard/presentation/controllers/dashboard_controller.dart';
import 'package:saudiaaaa/features/expenses/domain/entities/employee_option.dart';
import 'package:saudiaaaa/features/expenses/domain/entities/new_expense.dart';
import 'package:saudiaaaa/features/expenses/domain/repositories/expenses_repository.dart';
import 'package:saudiaaaa/features/expenses/domain/usecases/create_expense.dart';
import 'package:saudiaaaa/features/expenses/domain/usecases/get_employees.dart';
import 'package:saudiaaaa/features/expenses/presentation/controllers/expenses_controller.dart';
import 'package:saudiaaaa/features/notifications/presentation/controllers/notifications_controller.dart';
import 'package:saudiaaaa/features/treasury/presentation/controllers/treasury_controller.dart';

final createExpenseProvider = Provider<CreateExpense>(
  (ref) => CreateExpense(ref.watch(expensesRepositoryProvider)),
);

final getEmployeesProvider = Provider<GetEmployees>(
  (ref) => GetEmployees(ref.watch(expensesRepositoryProvider)),
);

/// The employees the Add Expense form can file a claim against.
///
/// autoDispose so reopening the form after adding an employee in the backoffice
/// fetches a fresh list instead of serving a stale cache for the whole session.
final employeeOptionsProvider =
    FutureProvider.autoDispose<List<EmployeeOption>>(
  (ref) => ref.watch(getEmployeesProvider)(),
);

/// Everything a claim write changes: the list, the open detail, the
/// dashboard's expense KPI, treasury (a payout) and the notification bell.
void invalidateExpenseViews(Ref ref) {
  // The list refreshes in place, keeping its status chip and search.
  unawaited(ref.read(expensesControllerProvider.notifier).refresh());
  ref
    ..invalidate(expenseDetailProvider)
    ..invalidate(dashboardControllerProvider)
    ..invalidate(treasuryControllerProvider)
    ..invalidate(unreadNotificationsProvider);
}

/// Drives one submission of the Add Expense form.
///
/// The state is the submission itself: `AsyncData` once a claim has been filed,
/// `AsyncError` carrying the typed [ApiException] when the backend refused it.
final addExpenseControllerProvider =
    AsyncNotifierProvider.autoDispose<AddExpenseController, void>(
  AddExpenseController.new,
);

class AddExpenseController extends AutoDisposeAsyncNotifier<void> {
  /// One key per composer: a claim re-sent after a lost reply is filed once.
  final String _intentKey = newIdempotencyKey();

  @override
  Future<void> build() async {
    // Nothing to load: the form owns its own fields and the employee list is a
    // separate provider. Starts idle.
  }

  /// Files [expense]; returns true when the backend accepted it.
  ///
  /// On success the expenses list is invalidated rather than patched locally —
  /// the server assigns the claim number, total and status, so re-reading is the
  /// only way to show the row as it actually exists.
  Future<bool> submit(NewExpense expense) async {
    // Two taps in the same frame must not file the claim twice.
    if (state.isLoading) return false;
    state = const AsyncLoading();

    final result = await AsyncValue.guard(
      () => ref
          .read(createExpenseProvider)(expense, idempotencyKey: _intentKey),
    );
    state = result;

    if (result.hasError) return false;

    invalidateExpenseViews(ref);
    return true;
  }
}

/// Approve / reject / pay out, one decision at a time.
final expenseActionControllerProvider =
    AsyncNotifierProvider.autoDispose<ExpenseActionController, void>(
  ExpenseActionController.new,
);

class ExpenseActionController extends AutoDisposeAsyncNotifier<void> {
  /// One key per (claim, decision) for this screen's life: a decision
  /// re-sent after a lost reply is applied once.
  final Map<String, String> _keys = {};

  @override
  Future<void> build() async {}

  Future<bool> decide(
    int id,
    ExpenseDecision decision, {
    String? reason,
  }) async {
    if (state.isLoading) return false;
    state = const AsyncLoading();
    final key = _keys.putIfAbsent('$id:${decision.verb}', newIdempotencyKey);
    final result = await AsyncValue.guard(
      () => ref.read(expensesRepositoryProvider).decide(
            id,
            decision,
            reason: reason,
            idempotencyKey: key,
          ),
    );
    state = result;
    if (result.hasError) return false;
    invalidateExpenseViews(ref);
    return true;
  }
}
