import 'package:saudiaaaa/core/access/document_state.dart';

/// Where an expense claim is in its life: filed (`PENDING`), decided
/// (`APPROVED` / `REJECTED`), paid out (`REIMBURSED`).
enum ExpenseStatus {
  pending('PENDING', 'Pending approval', 'بانتظار الاعتماد'),
  approved('APPROVED', 'Approved', 'معتمد'),
  rejected('REJECTED', 'Rejected', 'مرفوض'),
  reimbursed('REIMBURSED', 'Reimbursed', 'تم الصرف'),

  /// A status this build does not know; no action is offered on it.
  unknown('', 'Unknown', 'غير معروف');

  const ExpenseStatus(this.code, this.labelEn, this.labelAr);

  final String code;
  final String labelEn;
  final String labelAr;

  String label(bool isArabic) => isArabic ? labelAr : labelEn;

  /// The reference state machine's view of the claim, for the access policy:
  /// pending → submitted, approved → approved, reimbursed → posted.
  DocumentState get documentState => switch (this) {
        ExpenseStatus.pending => DocumentState.submitted,
        ExpenseStatus.approved => DocumentState.approved,
        ExpenseStatus.rejected => DocumentState.rejected,
        ExpenseStatus.reimbursed => DocumentState.posted,
        ExpenseStatus.unknown => DocumentState.unknown,
      };

  static ExpenseStatus fromCode(String? raw) {
    final code = raw?.trim().toUpperCase();
    for (final status in values) {
      if (status != ExpenseStatus.unknown && status.code == code) {
        return status;
      }
    }
    // Spellings other deployments use for the same states.
    return switch (code) {
      'SUBMITTED' || 'PENDING_APPROVAL' => ExpenseStatus.pending,
      'PAID' => ExpenseStatus.reimbursed,
      _ => ExpenseStatus.unknown,
    };
  }
}
