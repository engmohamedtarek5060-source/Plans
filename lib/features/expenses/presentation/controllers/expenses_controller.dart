import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saudiaaaa/core/di/app_dependencies.dart';
import 'package:saudiaaaa/features/expenses/data/repositories/expenses_repository_impl.dart';
import 'package:saudiaaaa/features/expenses/domain/entities/expense.dart';
import 'package:saudiaaaa/features/expenses/domain/entities/expense_status.dart';
import 'package:saudiaaaa/features/expenses/domain/repositories/expenses_repository.dart';
import 'package:saudiaaaa/features/expenses/domain/usecases/get_expenses.dart';

final expensesRepositoryProvider = Provider<ExpensesRepository>(
  (ref) => ExpensesRepositoryImpl(ref.watch(apiServiceProvider)),
);

final getExpensesProvider = Provider<GetExpenses>(
  (ref) => GetExpenses(ref.watch(expensesRepositoryProvider)),
);

/// One claim with its lines, by backend id.
final expenseDetailProvider = FutureProvider.autoDispose.family<Expense, int>(
  (ref, id) => ref.watch(expensesRepositoryProvider).getExpense(id),
);

class ExpensesState {
  const ExpensesState({
    required this.expenses,
    this.searchQuery = '',
    this.status,
  });

  final List<Expense> expenses;
  final String searchQuery;

  /// The status chip; null shows every claim.
  final ExpenseStatus? status;

  /// Total claimed, summed from the loaded claims.
  double get total => expenses.fold<double>(0, (sum, e) => sum + e.amount);

  /// Waiting for a decision.
  double get pendingTotal => expenses
      .where((e) => e.status == ExpenseStatus.pending)
      .fold<double>(0, (sum, e) => sum + e.amount);

  int count(ExpenseStatus? status) => status == null
      ? expenses.length
      : expenses.where((e) => e.status == status).length;

  List<Expense> get filteredExpenses {
    var result = status == null
        ? expenses
        : expenses.where((e) => e.status == status).toList();
    if (searchQuery.isEmpty) return result;
    final q = searchQuery.toLowerCase();
    result = result
        .where(
          (e) =>
              e.title.toLowerCase().contains(q) ||
              e.titleAr.contains(searchQuery) ||
              e.category.toLowerCase().contains(q) ||
              e.categoryAr.contains(searchQuery) ||
              e.id.toLowerCase().contains(q),
        )
        .toList();
    return result;
  }

  ExpensesState copyWith({
    List<Expense>? expenses,
    String? searchQuery,
    ExpenseStatus? status,
    bool clearStatus = false,
  }) {
    return ExpensesState(
      expenses: expenses ?? this.expenses,
      searchQuery: searchQuery ?? this.searchQuery,
      status: clearStatus ? null : (status ?? this.status),
    );
  }
}

final expensesControllerProvider =
    AsyncNotifierProvider<ExpensesController, ExpensesState>(
  ExpensesController.new,
);

class ExpensesController extends AsyncNotifier<ExpensesState> {
  Future<ExpensesState> _load({
    String searchQuery = '',
    ExpenseStatus? status,
  }) async {
    final expenses = await ref.read(getExpensesProvider)();
    return ExpensesState(
      expenses: expenses,
      searchQuery: searchQuery,
      status: status,
    );
  }

  @override
  Future<ExpensesState> build() => _load();

  void setSearch(String query) {
    state = state.whenData((data) => data.copyWith(searchQuery: query));
  }

  void setStatus(ExpenseStatus? status) {
    state = state.whenData(
      (data) => data.copyWith(status: status, clearStatus: status == null),
    );
  }

  Future<void> refresh() async {
    final previous = state.valueOrNull;
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => _load(
        searchQuery: previous?.searchQuery ?? '',
        status: previous?.status,
      ),
    );
  }
}
