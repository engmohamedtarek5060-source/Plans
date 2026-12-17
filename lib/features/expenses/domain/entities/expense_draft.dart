import 'package:saudiaaaa/features/expenses/domain/entities/expense_category.dart';
import 'package:saudiaaaa/features/expenses/domain/entities/new_expense.dart';

/// One line (بند) of a claim being written.
class ExpenseDraftLine {
  const ExpenseDraftLine({
    required this.uid,
    required this.category,
    required this.description,
    required this.amount,
    required this.date,
  });

  /// Identity within the draft, assigned by [ExpenseDraft].
  final int uid;
  final ExpenseCategory category;
  final String description;
  final double amount;
  final DateTime date;

  bool get isValid =>
      description.trim().length >= NewExpense.minDescriptionLength &&
      amount >= NewExpense.minLineAmount;

  ExpenseDraftLine copyWith({
    int? uid,
    ExpenseCategory? category,
    String? description,
    double? amount,
    DateTime? date,
  }) =>
      ExpenseDraftLine(
        uid: uid ?? this.uid,
        category: category ?? this.category,
        description: description ?? this.description,
        amount: amount ?? this.amount,
        date: date ?? this.date,
      );
}

/// Why a claim cannot be filed yet.
enum ExpenseDraftProblem {
  noEmployee,
  noLines,
  invalidLine,
  futureDate;

  String message(bool isArabic) => switch (this) {
        ExpenseDraftProblem.noEmployee =>
          isArabic ? 'اختر الموظف.' : 'Choose the employee.',
        ExpenseDraftProblem.noLines => isArabic
            ? 'أضف بندًا واحدًا على الأقل.'
            : 'Add at least one line.',
        ExpenseDraftProblem.invalidLine => isArabic
            ? 'راجع البنود: كل بند يحتاج وصفًا (حرفان على الأقل) ومبلغًا أكبر من '
                'صفر.'
            : 'Check the lines: each needs a description (2+ characters) and '
                'an amount above zero.',
        ExpenseDraftProblem.futureDate => isArabic
            ? 'لا يمكن تسجيل مصروف بتاريخ مستقبلي.'
            : 'An expense cannot be dated in the future.',
      };
}

/// A multi-line expense claim being written, as immutable data.
///
/// The live `POST /hr/expense-claims` takes any number of lines, each with
/// its own category, description, date and amount; the claim's total is
/// their sum.
class ExpenseDraft {
  const ExpenseDraft({
    required this.date,
    this.employeeId,
    this.purpose = '',
    this.lines = const [],
    this.nextUid = 1,
  });

  factory ExpenseDraft.start({int? employeeId, DateTime? today}) {
    final now = today ?? DateTime.now();
    return ExpenseDraft(
      employeeId: employeeId,
      date: DateTime(now.year, now.month, now.day),
    );
  }

  final int? employeeId;
  final DateTime date;

  /// What the claim is for — sent as the claim's `description`.
  final String purpose;
  final List<ExpenseDraftLine> lines;
  final int nextUid;

  double get total => lines.fold<double>(0, (sum, l) => sum + l.amount);

  /// Line totals per category, largest first.
  List<(ExpenseCategory, double)> get totalsByCategory {
    final totals = <ExpenseCategory, double>{};
    for (final line in lines) {
      totals[line.category] = (totals[line.category] ?? 0) + line.amount;
    }
    final rows = [for (final e in totals.entries) (e.key, e.value)]
      ..sort((a, b) => b.$2.compareTo(a.$2));
    return rows;
  }

  ExpenseDraft addLine(ExpenseDraftLine line) => ExpenseDraft(
        employeeId: employeeId,
        date: date,
        purpose: purpose,
        lines: [...lines, line.copyWith(uid: nextUid)],
        nextUid: nextUid + 1,
      );

  ExpenseDraft replaceLine(int uid, ExpenseDraftLine line) => _withLines([
        for (final l in lines) l.uid == uid ? line.copyWith(uid: uid) : l,
      ]);

  ExpenseDraft removeLine(int uid) =>
      _withLines(lines.where((l) => l.uid != uid).toList());

  /// Adds a copy of line [uid] right after it.
  ExpenseDraft duplicateLine(int uid) {
    final index = lines.indexWhere((l) => l.uid == uid);
    if (index < 0) return this;
    final copy = lines[index].copyWith(uid: nextUid);
    return ExpenseDraft(
      employeeId: employeeId,
      date: date,
      purpose: purpose,
      lines: [...lines.take(index + 1), copy, ...lines.skip(index + 1)],
      nextUid: nextUid + 1,
    );
  }

  ExpenseDraft copyWith({int? employeeId, DateTime? date, String? purpose}) =>
      ExpenseDraft(
        employeeId: employeeId ?? this.employeeId,
        date: date ?? this.date,
        purpose: purpose ?? this.purpose,
        lines: lines,
        nextUid: nextUid,
      );

  ExpenseDraft _withLines(List<ExpenseDraftLine> next) => ExpenseDraft(
        employeeId: employeeId,
        date: date,
        purpose: purpose,
        lines: next,
        nextUid: nextUid,
      );

  /// What stops the claim from being filed, or null when it is ready.
  ExpenseDraftProblem? problem({DateTime? today}) {
    if (employeeId == null) return ExpenseDraftProblem.noEmployee;
    if (lines.isEmpty) return ExpenseDraftProblem.noLines;
    if (lines.any((l) => !l.isValid)) return ExpenseDraftProblem.invalidLine;
    final now = today ?? DateTime.now();
    final endOfToday = DateTime(now.year, now.month, now.day + 1);
    if (!date.isBefore(endOfToday) ||
        lines.any((l) => !l.date.isBefore(endOfToday))) {
      return ExpenseDraftProblem.futureDate;
    }
    return null;
  }

  /// The domain payload, once [problem] is null.
  NewExpense toNewExpense() {
    final purpose = this.purpose.trim();
    return NewExpense(
      employeeId: employeeId ?? 0,
      date: date,
      // The claim needs words of its own; the first line stands in.
      description: purpose.isNotEmpty
          ? purpose
          : (lines.isEmpty ? null : lines.first.description.trim()),
      lines: [
        for (final line in lines)
          NewExpenseLine(
            category: line.category,
            description: line.description.trim(),
            amount: line.amount,
            date: line.date,
          ),
      ],
    );
  }
}
