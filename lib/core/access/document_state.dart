import 'package:saudiaaaa/core/access/erp_catalog.dart';

/// The reference document state machine (p.19):
///
/// ```
/// draft      --SUBMIT-->          submitted
/// submitted  --APPROVE/REJECT-->  approved / rejected
/// approved   --POST-->            posted
/// posted     --REVERSE-->         reversed (+ linked reversal document)
/// ```
///
/// Creating a document only ever produces a draft; approval and posting are
/// separate acts (p.2: "no automatic posting"). A posted document is never
/// edited or deleted — it is corrected by a reversal (p.2, p.20).
enum DocumentState {
  draft,
  submitted,
  approved,
  rejected,
  posted,
  reversed,
  cancelled,

  /// A state this build does not know. Every state-bound action is refused so
  /// an unexpected status can never unlock a button.
  unknown;

  /// Maps the backend's status string onto the reference machine.
  ///
  /// Settlement statuses (PAID, PARTIALLY_PAID, OVERDUE, SENT, ISSUED) only
  /// exist on documents that are already posted, so they count as [posted]
  /// for the purpose of what may happen next.
  static DocumentState fromApi(String? raw) {
    switch (raw?.trim().toUpperCase()) {
      case 'DRAFT':
      case 'NEW':
        return DocumentState.draft;
      case 'SUBMITTED':
      case 'PENDING':
      case 'PENDING_APPROVAL':
      case 'IN_REVIEW':
        return DocumentState.submitted;
      case 'APPROVED':
        return DocumentState.approved;
      case 'REJECTED':
        return DocumentState.rejected;
      case 'POSTED':
      case 'ISSUED':
      case 'SENT':
      case 'PAID':
      case 'PARTIALLY_PAID':
      case 'PARTIAL':
      case 'OVERDUE':
      // An expense claim that has been paid out to the employee.
      case 'REIMBURSED':
        return DocumentState.posted;
      case 'REVERSED':
        return DocumentState.reversed;
      case 'CANCELLED':
      case 'CANCELED':
      case 'VOID':
        return DocumentState.cancelled;
      default:
        return DocumentState.unknown;
    }
  }

  /// Actions the machine allows from this state. Read actions are always
  /// allowed and are not listed.
  Set<ErpAction> get allowedActions => switch (this) {
        DocumentState.draft => const {
            ErpAction.edit,
            ErpAction.delete,
            ErpAction.submit,
            ErpAction.cancel,
          },
        DocumentState.submitted => const {
            ErpAction.approve,
            ErpAction.reject,
          },
        DocumentState.approved => const {
            ErpAction.post,
          },
        // Back to the author for correction.
        DocumentState.rejected => const {
            ErpAction.edit,
            ErpAction.submit,
            ErpAction.cancel,
          },
        DocumentState.posted => const {
            ErpAction.reverse,
            ErpAction.receive,
            ErpAction.pay,
            ErpAction.refund,
          },
        DocumentState.reversed => const {},
        DocumentState.cancelled => const {},
        DocumentState.unknown => const {},
      };

  /// The state a successful [action] leads to, per the reference machine.
  DocumentState? next(ErpAction action) {
    if (!allowedActions.contains(action)) return null;
    return switch (action) {
      ErpAction.submit => DocumentState.submitted,
      ErpAction.approve => DocumentState.approved,
      ErpAction.reject => DocumentState.rejected,
      ErpAction.post => DocumentState.posted,
      ErpAction.reverse => DocumentState.reversed,
      ErpAction.cancel => DocumentState.cancelled,
      ErpAction.edit => this,
      _ => this,
    };
  }

  bool get isLocked =>
      this == DocumentState.posted ||
      this == DocumentState.reversed ||
      this == DocumentState.cancelled;

  String label(bool isArabic) => switch (this) {
        DocumentState.draft => isArabic ? 'مسودة' : 'Draft',
        DocumentState.submitted => isArabic ? 'بانتظار الاعتماد' : 'Submitted',
        DocumentState.approved => isArabic ? 'معتمدة' : 'Approved',
        DocumentState.rejected => isArabic ? 'مرفوضة' : 'Rejected',
        DocumentState.posted => isArabic ? 'مرحّلة' : 'Posted',
        DocumentState.reversed => isArabic ? 'معكوسة' : 'Reversed',
        DocumentState.cancelled => isArabic ? 'ملغاة' : 'Cancelled',
        DocumentState.unknown => isArabic ? 'غير معروفة' : 'Unknown',
      };
}
