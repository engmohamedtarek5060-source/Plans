import 'package:saudiaaaa/features/expenses/domain/entities/expense_category.dart';
import 'package:saudiaaaa/features/expenses/domain/entities/expense_status.dart';

/// One expense claim as the list and the detail show it.
class Expense {
  const Expense({
    required this.id,
    required this.title,
    required this.titleAr,
    required this.category,
    required this.categoryAr,
    required this.amount,
    required this.date,
    required this.paymentMethod,
    required this.paymentMethodAr,
    this.recordId,
    this.claimNumber,
    this.status = ExpenseStatus.unknown,
    this.employeeId,
    this.employeeName,
    this.purpose,
    this.lines = const [],
    this.createdById,
    this.createdByName,
    this.decidedByName,
    this.decidedAt,
    this.rejectionReason,
  });

  /// The claim number (`EC-00012`), or the numeric id when there is none.
  final String id;
  final String title;
  final String titleAr;

  /// The first line's category — the claim's headline category.
  final String category;
  final String categoryAr;

  /// The claim total.
  final double amount;
  final DateTime date;

  /// Historical slot, holding the status label.
  final String paymentMethod;
  final String paymentMethodAr;

  /// The backend's numeric id, for the detail and the actions.
  final int? recordId;
  final String? claimNumber;
  final ExpenseStatus status;
  final int? employeeId;
  final String? employeeName;

  /// The claim-level note (`notes` on read, `description` on create).
  final String? purpose;
  final List<ExpenseLine> lines;
  final int? createdById;
  final String? createdByName;
  final String? decidedByName;
  final DateTime? decidedAt;
  final String? rejectionReason;

  /// Line totals per category, largest first.
  List<(ExpenseLine, double)> get totalsByCategory {
    final totals = <String, (ExpenseLine, double)>{};
    for (final line in lines) {
      final key = line.categoryCode;
      final current = totals[key];
      totals[key] = (current?.$1 ?? line, (current?.$2 ?? 0) + line.amount);
    }
    return totals.values.toList()..sort((a, b) => b.$2.compareTo(a.$2));
  }
}

/// One line of a claim.
class ExpenseLine {
  const ExpenseLine({
    required this.categoryCode,
    required this.description,
    required this.amount,
    required this.date,
    this.id,
  });

  final int? id;

  /// The backend code (`TRAVEL`…), kept even when this build does not know it.
  final String categoryCode;
  final String description;
  final double amount;
  final DateTime date;

  ExpenseCategory? get category => ExpenseCategory.tryFromCode(categoryCode);

  String categoryLabel(bool isArabic) =>
      category?.label(isArabic) ?? categoryCode;
}
