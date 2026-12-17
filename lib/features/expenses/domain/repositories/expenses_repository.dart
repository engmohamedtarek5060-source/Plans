import 'package:saudiaaaa/features/expenses/domain/entities/employee_option.dart';
import 'package:saudiaaaa/features/expenses/domain/entities/expense.dart';
import 'package:saudiaaaa/features/expenses/domain/entities/new_expense.dart';

/// A decision on a claim.
enum ExpenseDecision {
  approve('approve'),
  reject('reject'),
  reimburse('reimburse');

  const ExpenseDecision(this.verb);

  /// The path segment (`/hr/expense-claims/{id}/{verb}`).
  final String verb;
}

abstract class ExpensesRepository {
  Future<List<Expense>> getExpenses();

  /// One claim with its lines.
  Future<Expense> getExpense(int id);

  /// Employees a claim can be filed against, for the Add Expense picker.
  Future<List<EmployeeOption>> getEmployees();

  /// Files a new expense claim.
  ///
  /// Returns nothing on purpose: callers re-read the list rather than trust
  /// a create body whose shape has not been verified on the live backend.
  /// [idempotencyKey] makes a re-sent claim count once.
  Future<void> createExpense(NewExpense expense, {String? idempotencyKey});

  /// Approves, rejects (with [reason]) or pays out a claim.
  Future<void> decide(
    int id,
    ExpenseDecision decision, {
    String? reason,
    required String idempotencyKey,
  });
}
