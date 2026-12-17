import 'package:saudiaaaa/core/utils/json_parse.dart';
import 'package:saudiaaaa/features/expenses/domain/entities/expense.dart';
import 'package:saudiaaaa/features/expenses/domain/entities/expense_category.dart';
import 'package:saudiaaaa/features/expenses/domain/entities/expense_status.dart';

/// GET /hr/expense-claims -> bare JSON array.
///
/// Verified shape:
/// ```
/// {id:int, claimNumber:"EC-00001", employeeId:int, claimDate:ISO,
///  totalAmount:"370", status:"PENDING", notes:String,
///  employees:{name, employeeNumber},          // note: relation is plural
///  lines:[{expenseType:"TRAVEL", description, amount:"250", date:ISO}]}
/// ```
/// Decision fields (`createdById`, `decidedByName`, `decidedAt`,
/// `rejectionReason`) are read when present.
class ExpenseModel {
  const ExpenseModel._();

  static String _titleCase(String code) {
    if (code.isEmpty) return code;
    return code[0].toUpperCase() + code.substring(1).toLowerCase();
  }

  static Expense fromJson(Map<String, dynamic> json) {
    final rawLines = asMapList(json['lines']);
    final employee = asMap(json['employees'] ?? json['employee']);

    // A claim has many lines and the list UI shows one row per claim, so the
    // first line's category represents the claim.
    final category = rawLines.isEmpty
        ? 'OTHER'
        : asString(
            rawLines.first['expenseType'] ?? rawLines.first['category'],
            fallback: 'OTHER',
          ).toUpperCase();

    final rawStatus = asString(json['status'], fallback: 'PENDING');
    final status = ExpenseStatus.fromCode(rawStatus);
    final claimDate = asDate(json['claimDate'] ?? json['date']);

    // Prefer the claim note; fall back to the first line, then the claim
    // number, so the row always has a meaningful title.
    final claimNumber = asString(json['claimNumber']);
    final purpose = asStringOrNull(json['notes']) ??
        asStringOrNull(json['description']);
    final title = purpose ??
        (rawLines.isEmpty
            ? null
            : asStringOrNull(rawLines.first['description'])) ??
        claimNumber;

    final employeeName = asStringOrNull(employee['name']);

    // Labels come from the shared enum so the read path and the Add Expense
    // picker can never drift apart. An unrecognised code (a category added
    // server-side) falls through to the title-cased code rather than being
    // relabelled "Other".
    final knownCategory = ExpenseCategory.tryFromCode(category);

    final lines = [
      for (final line in rawLines)
        ExpenseLine(
          id: line['id'] == null ? null : asInt(line['id']),
          categoryCode: asString(
            line['expenseType'] ?? line['category'],
            fallback: 'OTHER',
          ).toUpperCase(),
          description: asString(line['description']),
          amount: asDouble(line['amount']),
          date: asDate(line['date'], fallback: claimDate),
        ),
    ];

    final numericId = json['id'] == null ? null : asInt(json['id']);

    return Expense(
      id: claimNumber.isEmpty ? '${asInt(json['id'])}' : claimNumber,
      title: employeeName == null ? title : '$title — $employeeName',
      titleAr: employeeName == null ? title : '$title — $employeeName',
      category: knownCategory?.labelEn ?? _titleCase(category),
      categoryAr: knownCategory?.labelAr ?? _titleCase(category),
      amount: asDouble(json['totalAmount']),
      date: claimDate,
      // The claim has no payment method; its status is the useful signal here.
      paymentMethod: status == ExpenseStatus.unknown
          ? _titleCase(rawStatus)
          : status.labelEn,
      paymentMethodAr: status == ExpenseStatus.unknown
          ? _titleCase(rawStatus)
          : status.labelAr,
      recordId: numericId,
      claimNumber: claimNumber.isEmpty ? null : claimNumber,
      status: status,
      employeeId: json['employeeId'] == null ? null : asInt(json['employeeId']),
      employeeName: employeeName,
      purpose: purpose,
      lines: lines,
      createdById:
          json['createdById'] == null ? null : asInt(json['createdById']),
      createdByName: asStringOrNull(json['createdByName']),
      decidedByName: asStringOrNull(json['decidedByName']) ??
          asStringOrNull(json['approvedByName']),
      decidedAt: asDateOrNull(json['decidedAt'] ?? json['approvedAt']),
      rejectionReason: asStringOrNull(json['rejectionReason']),
    );
  }
}
