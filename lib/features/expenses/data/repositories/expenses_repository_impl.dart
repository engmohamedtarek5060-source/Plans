import 'package:saudiaaaa/core/network/api_config.dart';
import 'package:saudiaaaa/core/network/api_exception.dart';
import 'package:saudiaaaa/core/network/api_service.dart';
import 'package:saudiaaaa/features/expenses/data/models/employee_option_model.dart';
import 'package:saudiaaaa/features/expenses/data/models/expense_model.dart';
import 'package:saudiaaaa/features/expenses/data/models/new_expense_payload.dart';
import 'package:saudiaaaa/features/expenses/domain/entities/employee_option.dart';
import 'package:saudiaaaa/features/expenses/domain/entities/expense.dart';
import 'package:saudiaaaa/features/expenses/domain/entities/new_expense.dart';
import 'package:saudiaaaa/features/expenses/domain/repositories/expenses_repository.dart';

class ExpensesRepositoryImpl implements ExpensesRepository {
  const ExpensesRepositoryImpl(this._api);

  final ApiService _api;

  @override
  Future<List<Expense>> getExpenses() async {
    final rows = await _api.getList(ApiEndpoints.expenseClaims);
    return rows.map(ExpenseModel.fromJson).toList()
      ..sort((a, b) {
        final byDate = b.date.compareTo(a.date);
        return byDate != 0
            ? byDate
            : (b.recordId ?? 0).compareTo(a.recordId ?? 0);
      });
  }

  @override
  Future<Expense> getExpense(int id) async {
    try {
      return ExpenseModel.fromJson(
        await _api.getObject(ApiEndpoints.expenseClaim(id)),
      );
    } on ApiException catch (e) {
      // A deployment without the single-claim route still lists claims with
      // their lines: read it from there.
      if (e.kind != ApiErrorKind.notFound &&
          e.kind != ApiErrorKind.badResponse) {
        rethrow;
      }
      final all = await getExpenses();
      for (final expense in all) {
        if (expense.recordId == id) return expense;
      }
      rethrow;
    }
  }

  @override
  Future<List<EmployeeOption>> getEmployees() async {
    final rows = await _api.getList(ApiEndpoints.employees);
    return rows
            .map(EmployeeOptionModel.fromJson)
            // id 0 means the row carried no usable id; it could never be posted.
            .where((employee) => employee.id > 0)
            .toList()
        ..sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );
  }

  @override
  Future<void> createExpense(
    NewExpense expense, {
    String? idempotencyKey,
  }) async {
    await _api.postObject(
      ApiEndpoints.expenseClaims,
      body: NewExpensePayload.toJson(expense),
      idempotencyKey: idempotencyKey,
    );
  }

  @override
  Future<void> decide(
    int id,
    ExpenseDecision decision, {
    String? reason,
    required String idempotencyKey,
  }) async {
    final trimmed = reason?.trim();
    await _api.postObject(
      ApiEndpoints.expenseClaimAction(id, decision.verb),
      body: <String, dynamic>{
        if (trimmed != null && trimmed.isNotEmpty) 'reason': trimmed,
      },
      idempotencyKey: idempotencyKey,
    );
  }
}
