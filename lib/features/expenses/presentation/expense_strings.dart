import 'package:flutter/material.dart';
import 'package:saudiaaaa/core/theme/app_colors.dart';
import 'package:saudiaaaa/features/expenses/domain/entities/expense_category.dart';
import 'package:saudiaaaa/features/expenses/domain/entities/expense_status.dart';

/// Bilingual strings of the expense screens.
abstract final class ExpenseStrings {
  // Composer
  static String composerTitle(bool ar) =>
      ar ? 'مطالبة مصروف جديدة' : 'New expense claim';
  static String composerSubtitle(bool ar) => ar
      ? 'أضف كل بنود المصروف (سفر، إقامة، وجبات…) في مطالبة واحدة؛ الإجمالي '
          'يُحسب تلقائيًا.'
      : 'Add every line of the expense (travel, hotel, meals…) to one claim; '
          'the total adds up by itself.';
  static String stepClaim(bool ar) => ar ? 'بيانات المطالبة' : 'Claim';
  static String stepLines(bool ar) => ar ? 'بنود المصروف' : 'Expense lines';
  static String stepSummary(bool ar) => ar ? 'الملخص' : 'Summary';
  static String purpose(bool ar) =>
      ar ? 'الغرض من المصروف (مثال: زيارة موقع جدة)' : 'Purpose (e.g. site visit)';
  static String claimDate(bool ar) => ar ? 'تاريخ المطالبة' : 'Claim date';
  static String noLines(bool ar) => ar
      ? 'لا توجد بنود بعد. أضف أول بند للمصروف.'
      : 'No lines yet. Add the first line.';
  static String addLine(bool ar) => ar ? 'إضافة بند' : 'Add line';
  static String editLine(bool ar) => ar ? 'تعديل البند' : 'Edit line';
  static String removeLine(bool ar) => ar ? 'حذف البند' : 'Remove line';
  static String duplicateLine(bool ar) => ar ? 'تكرار البند' : 'Duplicate line';
  static String lineDate(bool ar) => ar ? 'تاريخ البند' : 'Line date';
  static String lineDescription(bool ar) =>
      ar ? 'وصف البند (مثال: تذكرة طيران)' : 'Description (e.g. flight)';
  static String saveAndAddAnother(bool ar) =>
      ar ? 'حفظ وإضافة آخر' : 'Save & add another';
  static String done(bool ar) => ar ? 'تم' : 'Done';
  static String linesCount(bool ar, int n) => ar
      ? switch (n) {
          1 => 'بند واحد',
          2 => 'بندان',
          >= 3 && <= 10 => '$n بنود',
          _ => '$n بندًا',
        }
      : '$n ${n == 1 ? 'line' : 'lines'}';
  static String total(bool ar) => ar ? 'إجمالي المطالبة' : 'Claim total';
  static String approvalNote(bool ar) => ar
      ? 'تُقدَّم المطالبة للاعتماد مباشرة، ثم تُصرف بعد اعتمادها.'
      : 'The claim goes straight to approval, then is paid out once approved.';
  static String submit(bool ar) => ar ? 'تقديم المطالبة' : 'Submit claim';
  static String submitted(bool ar) => ar
      ? 'تم تقديم مطالبة المصروف للاعتماد.'
      : 'Expense claim submitted for approval.';
  static String notAllowed(bool ar) => ar ? 'غير مسموح' : 'Not allowed';
  static String notAllowedBody(bool ar) => ar
      ? 'لا تملك صلاحية تسجيل مطالبات المصروفات.'
      : 'You are not allowed to file expense claims.';
  static String discardTitle(bool ar) =>
      ar ? 'تجاهل المطالبة؟' : 'Discard this claim?';
  static String discardBody(bool ar) => ar
      ? 'البنود التي أضفتها لن تُحفظ.'
      : 'The lines you added will not be saved.';
  static String discard(bool ar) => ar ? 'تجاهل' : 'Discard';
  static String keepEditing(bool ar) => ar ? 'متابعة التعديل' : 'Keep editing';

  // List
  static String listSubtitle(bool ar) => ar
      ? 'مطالبات المصروفات وحالة اعتمادها وصرفها'
      : 'Expense claims and where they stand';
  static String pendingAmount(bool ar) =>
      ar ? 'بانتظار الاعتماد' : 'Awaiting approval';
  static String all(bool ar) => ar ? 'الكل' : 'All';

  // Detail
  static String detailTitle(bool ar) => ar ? 'مطالبة مصروف' : 'Expense claim';
  static String employee(bool ar) => ar ? 'الموظف' : 'Employee';
  static String filedBy(bool ar) => ar ? 'أدخلها' : 'Filed by';
  static String decidedBy(bool ar) => ar ? 'القرار بواسطة' : 'Decided by';
  static String rejectionReason(bool ar) => ar ? 'سبب الرفض' : 'Reason';
  static String byCategory(bool ar) =>
      ar ? 'حسب نوع المصروف' : 'By category';
  static String approve(bool ar) => ar ? 'اعتماد' : 'Approve';
  static String reject(bool ar) => ar ? 'رفض' : 'Reject';
  static String reimburse(bool ar) => ar ? 'صرف المبلغ' : 'Pay out';
  static String confirmApprove(bool ar, String amount) => ar
      ? 'اعتماد هذه المطالبة بمبلغ $amount؟'
      : 'Approve this claim for $amount?';
  static String confirmReimburse(bool ar, String amount) => ar
      ? 'صرف $amount للموظف من الحساب الرئيسي؟ يُسجَّل كحركة في الخزينة.'
      : 'Pay $amount to the employee from the main account? It is recorded '
          'in treasury.';
  static String rejectTitle(bool ar) => ar ? 'رفض المطالبة' : 'Reject claim';
  static String reasonLabel(bool ar) => ar ? 'سبب الرفض' : 'Reason';
  static String reasonRequired(bool ar) =>
      ar ? 'سبب الرفض مطلوب' : 'A reason is required';
  static String confirm(bool ar) => ar ? 'تأكيد' : 'Confirm';
  static String cancel(bool ar) => ar ? 'إلغاء' : 'Cancel';
  static String approved(bool ar) =>
      ar ? 'تم اعتماد المطالبة.' : 'Claim approved.';
  static String rejected(bool ar) => ar ? 'تم رفض المطالبة.' : 'Claim rejected.';
  static String reimbursed(bool ar) =>
      ar ? 'تم صرف المطالبة.' : 'Claim paid out.';
  static String ownClaimNote(bool ar) => ar
      ? 'لا يمكنك اتخاذ قرار في مطالبة قدّمتها أو تخصك.'
      : 'You cannot decide on a claim you filed or that is yours.';
}

/// Icon and colour per category.
extension ExpenseCategoryLook on ExpenseCategory {
  IconData get icon => switch (this) {
        ExpenseCategory.travel => Icons.flight_takeoff_rounded,
        ExpenseCategory.meals => Icons.restaurant_rounded,
        ExpenseCategory.accommodation => Icons.hotel_rounded,
        ExpenseCategory.supplies => Icons.inventory_2_outlined,
        ExpenseCategory.communication => Icons.phone_in_talk_outlined,
        ExpenseCategory.training => Icons.school_outlined,
        ExpenseCategory.entertainment => Icons.local_cafe_outlined,
        ExpenseCategory.other => Icons.more_horiz_rounded,
      };

  Color get color => switch (this) {
        ExpenseCategory.travel => const Color(0xFF0EA5E9),
        ExpenseCategory.meals => const Color(0xFFF59E0B),
        ExpenseCategory.accommodation => const Color(0xFF8B5CF6),
        ExpenseCategory.supplies => const Color(0xFF10B981),
        ExpenseCategory.communication => const Color(0xFF6366F1),
        ExpenseCategory.training => const Color(0xFFEC4899),
        ExpenseCategory.entertainment => const Color(0xFFF97316),
        ExpenseCategory.other => const Color(0xFF64748B),
      };
}

/// Badge colour per status.
Color expenseStatusColor(ExpenseStatus status, AppColorExtension colors) =>
    switch (status) {
      ExpenseStatus.pending => colors.warning,
      ExpenseStatus.approved => AppColors.brandPrimary,
      ExpenseStatus.rejected => colors.error,
      ExpenseStatus.reimbursed => colors.success,
      ExpenseStatus.unknown => colors.textTertiary,
    };
