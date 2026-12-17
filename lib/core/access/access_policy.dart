import 'package:equatable/equatable.dart';
import 'package:saudiaaaa/core/access/document_state.dart';
import 'package:saudiaaaa/core/access/erp_catalog.dart';
import 'package:saudiaaaa/core/access/erp_role.dart';
import 'package:saudiaaaa/core/access/permission_key.dart';
import 'package:saudiaaaa/features/auth/domain/entities/account_role.dart';
import 'package:saudiaaaa/features/auth/domain/entities/auth_user.dart';

/// The permission language of the design (p.2).
enum Grant {
  /// **A** — allowed within scope. The server still checks tenant and branch.
  allowed,

  /// **C** — conditional on approval, delegation, limits or segregation of
  /// duties. The button shows; the UI asks for confirmation (and a reason
  /// when the action needs one) and the server decides.
  conditional,

  /// **S** — own or assigned records only. The OWN/ASSIGNED filter is the
  /// backend's job, never Flutter's (p.2).
  ownOnly,

  /// **—** — forbidden. Hide the button; the API answers 403.
  denied,
}

/// Everything the policy may need to know about the record being acted on.
///
/// Leave a field null when it doesn't apply (no record yet on CREATE, no
/// state on a master record such as a customer).
class AccessRequest extends Equatable {
  const AccessRequest(
    this.entity,
    this.action, {
    this.state,
    this.createdByUserId,
    this.submittedByUserId,
    this.ownerUserId,
    this.ownerEmployeeId,
    this.branchId,
    this.amount,
  });

  final ErpEntity entity;
  final ErpAction action;

  /// Document state, for state-bound actions (When).
  final DocumentState? state;

  /// Who created / last edited the document, and who submitted it (Who) —
  /// for "no self-approval".
  final String? createdByUserId;
  final String? submittedByUserId;

  /// The record's owner, for OWN-scope checks.
  final String? ownerUserId;
  final int? ownerEmployeeId;

  /// The record's branch (Where).
  final int? branchId;

  /// The document value, for approval limits.
  final double? amount;

  @override
  List<Object?> get props => [
        entity,
        action,
        state,
        createdByUserId,
        submittedByUserId,
        ownerUserId,
        ownerEmployeeId,
        branchId,
        amount,
      ];
}

/// The answer to `can(...)`, with the reason when it is not a plain yes.
class AccessDecision extends Equatable {
  const AccessDecision._(this.grant, {this.reasonEn, this.reasonAr});

  const AccessDecision.allowed() : this._(Grant.allowed);

  const AccessDecision.conditional({String? reasonEn, String? reasonAr})
      : this._(Grant.conditional, reasonEn: reasonEn, reasonAr: reasonAr);

  const AccessDecision.ownOnly() : this._(Grant.ownOnly);

  const AccessDecision.denied(String reasonEn, String reasonAr)
      : this._(Grant.denied, reasonEn: reasonEn, reasonAr: reasonAr);

  final Grant grant;
  final String? reasonEn;
  final String? reasonAr;

  /// Whether the action may be offered at all.
  bool get isPermitted => grant != Grant.denied;

  /// Whether the UI must confirm (and, for decisions, ask for a reason).
  bool get needsConfirmation => grant == Grant.conditional;

  String? reason(bool isArabic) => isArabic ? reasonAr : reasonEn;

  @override
  List<Object?> get props => [grant, reasonEn, reasonAr];
}

/// How a role relates to a functional domain (the p.3 matrix).
enum _DomainGrant {
  /// A/C — operate, and decide/post under conditions.
  full,

  /// A — operate; decisions conditional.
  operate,

  /// R/C — read; decisions and posting conditional; no authoring.
  readDecide,

  /// R — read only.
  read,

  /// *R — read inside a restricted scope only.
  restrictedRead,

  /// *C — restricted read plus conditional decisions (e.g. a manager
  /// approving a team member's leave).
  restrictedDecide,

  /// S / *S — own or assigned records only.
  self,

  /// — no access.
  none,
}

/// `can(action, entity, state, tenant, branch, delegation)` — p.19, step 2.
///
/// The client-side mirror of the backend's policy. It decides which buttons
/// exist; it is **not** the security boundary (p.18: "hiding a button is not
/// a protection system; the final check is always the API"). Every request
/// still goes to the server, which answers 403 when it disagrees, and the app
/// shows that answer.
class AccessPolicy {
  const AccessPolicy(this.user);

  /// The signed-in user, or null when signed out.
  final AuthUser? user;

  ErpRole? get role => ErpRole.forUser(user);

  /// Sales staff are employees with an operating grant on sales documents.
  bool get _isSalesStaff => user?.accountRole == AccountRole.sales;

  AccessDecision can(AccessRequest request) {
    final user = this.user;
    final role = this.role;
    if (user == null) {
      return const AccessDecision.denied(
        'You are not signed in.',
        'لم تسجل الدخول.',
      );
    }
    if (role == null) {
      return const AccessDecision.denied(
        'Your account role is not supported by this version.',
        'دور حسابك غير مدعوم في هذا الإصدار.',
      );
    }

    final action = request.action;
    final entity = request.entity;

    // 1. Is the action granted at all?
    final base = user.access.hasServerPermissions
        ? _fromServerPermissions(user.access.permissions, entity, action)
        : _fromMatrix(role, entity, action);
    if (!base.isPermitted) return base;

    // 2. Viewer never authors, decides or posts — whatever else says so.
    if (role == ErpRole.viewer && !action.isRead && action != ErpAction.export) {
      return const AccessDecision.denied(
        'Viewers can only view.',
        'صلاحية المشاهد للعرض فقط.',
      );
    }

    // 3. The technical Admin is not a financial approver (p.5). Only an
    //    explicit server grant (a delegation) can say otherwise.
    if (role == ErpRole.admin &&
        !user.access.hasServerPermissions &&
        (action.isFinancial ||
            (action.isDecision && entity.isFinancialDocument))) {
      return const AccessDecision.denied(
        'The system administrator role does not approve or post financial '
            'transactions.',
        'دور مدير النظام لا يعتمد ولا يرحّل المعاملات المالية.',
      );
    }

    // 4. Document state (When).
    final state = request.state;
    if (state != null && !action.isRead && action != ErpAction.create &&
        action != ErpAction.export) {
      if (!state.allowedActions.contains(action)) {
        if (state.isLocked &&
            (action == ErpAction.delete || action == ErpAction.edit)) {
          return const AccessDecision.denied(
            'A posted document cannot be edited or deleted. Correct it with a '
                'reversal or an adjustment document.',
            'لا يمكن تعديل أو حذف مستند مرحّل؛ التصحيح يكون بقيد عكسي أو '
                'مستند تسوية.',
          );
        }
        return AccessDecision.denied(
          '${action.label(false)} is not available while the document is '
              '${state.label(false).toLowerCase()}.',
          'إجراء «${action.label(true)}» غير متاح والمستند '
              '«${state.label(true)}».',
        );
      }
    }

    // 5. No self-approval (segregation of duties).
    if ((action.isDecision || action == ErpAction.post) &&
        !user.access.allowSelfApproval &&
        (request.createdByUserId == user.id ||
            request.submittedByUserId == user.id)) {
      return const AccessDecision.denied(
        'You cannot approve or post a document you created or submitted.',
        'لا يمكنك اعتماد أو ترحيل مستند أنشأته أو قدّمته بنفسك.',
      );
    }

    // 6. Branch scope (Where). The owner is tenant-wide.
    final branchId = request.branchId;
    final branches = user.access.branchIds;
    if (branchId != null &&
        branches.isNotEmpty &&
        !branches.contains(branchId) &&
        role != ErpRole.owner) {
      return const AccessDecision.denied(
        'This record belongs to a branch outside your scope.',
        'هذا السجل يتبع فرعًا خارج نطاق صلاحيتك.',
      );
    }

    // 7. Approval limit.
    final amount = request.amount;
    final limit = user.access.approvalLimit;
    if ((action.isDecision || action.isFinancial) &&
        amount != null &&
        limit != null &&
        amount > limit) {
      return const AccessDecision.denied(
        'The amount exceeds your approval limit.',
        'المبلغ يتجاوز حد الاعتماد المخوّل لك.',
      );
    }

    // 8. OWN / ASSIGNED scope.
    if (base.grant == Grant.ownOnly) {
      final ownsByUser =
          request.ownerUserId == null || request.ownerUserId == user.id;
      final ownsByEmployee = request.ownerEmployeeId == null ||
          request.ownerEmployeeId == user.access.employeeId;
      if (!ownsByUser || !ownsByEmployee) {
        return const AccessDecision.denied(
          'You can only access your own records.',
          'يمكنك الوصول إلى سجلاتك فقط.',
        );
      }
    }

    return base;
  }

  /// Whether the user may see company-wide figures (the dashboard KPIs, the
  /// sales report): a report grant that is not limited to their own records.
  /// An employee or a sales rep reads reports about themselves only.
  bool get seesCompanyFigures {
    final decision = can(const AccessRequest(ErpEntity.report, ErpAction.view));
    return decision.isPermitted && decision.grant != Grant.ownOnly;
  }

  /// Shorthand for the common "may I offer this button" question.
  bool allows(
    ErpEntity entity,
    ErpAction action, {
    DocumentState? state,
    String? createdByUserId,
    String? submittedByUserId,
    int? branchId,
    double? amount,
  }) =>
      can(
        AccessRequest(
          entity,
          action,
          state: state,
          createdByUserId: createdByUserId,
          submittedByUserId: submittedByUserId,
          branchId: branchId,
          amount: amount,
        ),
      ).isPermitted;

  // ---------------------------------------------------------------------------

  AccessDecision _fromServerPermissions(
    List<String> permissions,
    ErpEntity entity,
    ErpAction action,
  ) {
    final wanted = normalizePermissionKey('${entity.key}:${action.key}');
    final resourceWildcard = normalizePermissionKey('${entity.key}:*');
    final moduleWildcard =
        normalizePermissionKey('${entity.module.code}:*');
    final granted = permissions.contains(wanted) ||
        permissions.contains(resourceWildcard) ||
        permissions.contains(moduleWildcard) ||
        permissions.contains('*:*') ||
        // `manage` conventionally covers every action on the resource.
        permissions.contains(normalizePermissionKey('${entity.key}:manage')) ||
        // A read grant spelled `read` covers LIST and VIEW.
        (action.isRead &&
            permissions.contains(normalizePermissionKey('${entity.key}:read')));

    if (!granted) {
      return AccessDecision.denied(
        'Your account has no "${action.label(false)}" permission on this '
            'record type.',
        'حسابك لا يملك صلاحية «${action.label(true)}» على هذا النوع.',
      );
    }
    return (action.isDecision || action.isFinancial)
        ? const AccessDecision.conditional()
        : const AccessDecision.allowed();
  }

  AccessDecision _fromMatrix(ErpRole role, ErpEntity entity, ErpAction action) {
    final grant = _entityGrant(role, entity);
    return _apply(grant, action, entity);
  }

  /// Entity-level refinements of the domain matrix, from the role pages.
  _DomainGrant _entityGrant(ErpRole role, ErpEntity entity) {
    // Payroll and payslips are sensitive personal data (p.8): HR and the
    // owner only, plus each employee's own payslip.
    if (entity == ErpEntity.payslip) {
      return switch (role) {
        ErpRole.owner || ErpRole.hr => _DomainGrant.full,
        _ => _DomainGrant.self,
      };
    }
    if (entity == ErpEntity.payrollRun) {
      return switch (role) {
        ErpRole.owner => _DomainGrant.full,
        // HR prepares (create/edit/submit) but final approval and release are
        // not HR's automatic right — handled in _apply.
        ErpRole.hr => _DomainGrant.full,
        // The accountant pays a released payroll as a separate act.
        ErpRole.accountant => _DomainGrant.restrictedDecide,
        _ => _DomainGrant.none,
      };
    }

    // The accountant authors sales invoices, credit notes and supplier bills
    // (p.7), although the sales domain is R/C for the role.
    if (role == ErpRole.accountant &&
        const {
          ErpEntity.salesInvoice,
          ErpEntity.creditNote,
          ErpEntity.supplierBill,
        }.contains(entity)) {
      return _DomainGrant.full;
    }

    // Self-service documents every employee files for themselves.
    if (const {
      ErpEntity.expenseClaim,
      ErpEntity.leaveRequest,
      ErpEntity.attendance,
      ErpEntity.timesheet,
    }.contains(entity)) {
      return switch (role) {
        ErpRole.owner => _DomainGrant.full,
        ErpRole.hr => _DomainGrant.full,
        ErpRole.manager => _DomainGrant.restrictedDecide,
        ErpRole.accountant => entity == ErpEntity.expenseClaim
            ? _DomainGrant.readDecide
            : _DomainGrant.none,
        ErpRole.admin => _DomainGrant.restrictedRead,
        ErpRole.viewer => _DomainGrant.none,
        ErpRole.employee => _DomainGrant.self,
      };
    }

    if (_isSalesStaff && entity.domain == ErpDomain.salesCrm) {
      return _DomainGrant.operate;
    }
    // A sales rep quotes from the price list and checks availability, so
    // reads products — but never moves stock.
    if (_isSalesStaff && entity == ErpEntity.product) {
      return _DomainGrant.read;
    }

    return _domainGrant(role, entity.domain);
  }

  /// The p.3 matrix, row by row.
  static _DomainGrant _domainGrant(ErpRole role, ErpDomain domain) {
    const f = _DomainGrant.full;
    const o = _DomainGrant.operate;
    const rc = _DomainGrant.readDecide;
    const r = _DomainGrant.read;
    const rr = _DomainGrant.restrictedRead;
    const rd = _DomainGrant.restrictedDecide;
    const s = _DomainGrant.self;
    const n = _DomainGrant.none;

    // Columns: owner, admin, manager, accountant, hr, viewer, employee.
    final row = switch (domain) {
      ErpDomain.salesCrm => const [f, o, f, rc, n, r, n],
      ErpDomain.finance => const [f, rc, rc, f, n, rr, n],
      ErpDomain.purchasingInventory => const [f, f, f, r, n, r, n],
      ErpDomain.pos => const [f, f, f, rc, n, rr, n],
      ErpDomain.hrPayroll => const [f, rr, rd, rd, f, n, s],
      ErpDomain.projectsMfg => const [f, o, f, r, s, r, s],
      ErpDomain.accessConfig => const [f, f, rr, rr, rr, rr, n],
      ErpDomain.self => const [f, f, s, s, s, s, s],
      ErpDomain.reports => const [f, r, r, r, r, r, s],
    };
    return row[role.index];
  }

  AccessDecision _apply(_DomainGrant grant, ErpAction action, ErpEntity entity) {
    const deniedRole = AccessDecision.denied(
      'Your role does not allow this action.',
      'دورك لا يسمح بهذا الإجراء.',
    );
    const confirm = AccessDecision.conditional(
      reasonEn: 'Subject to approval policy, limits and delegation.',
      reasonAr: 'مشروط بسياسة الاعتماد والحدود والتفويض.',
    );

    // HR prepares payroll but does not approve or release it (p.8).
    if (entity == ErpEntity.payrollRun &&
        role == ErpRole.hr &&
        (action.isDecision || action == ErpAction.release ||
            action == ErpAction.pay)) {
      return const AccessDecision.denied(
        'Payroll approval and release need an independent approver.',
        'اعتماد وصرف الرواتب يحتاج معتمدًا مستقلًا.',
      );
    }

    switch (grant) {
      case _DomainGrant.full:
        if (action.isRead || action.isWrite) {
          return const AccessDecision.allowed();
        }
        return confirm;

      case _DomainGrant.operate:
        if (action.isRead || action.isWrite) {
          return const AccessDecision.allowed();
        }
        // Sales staff operate but never decide or post.
        if (_isSalesStaff) return deniedRole;
        return confirm;

      case _DomainGrant.readDecide:
        if (action.isRead) return const AccessDecision.allowed();
        if (action == ErpAction.export) return confirm;
        if (action.isDecision || action.isFinancial) return confirm;
        return deniedRole;

      case _DomainGrant.read:
        if (action.isRead) return const AccessDecision.allowed();
        if (action == ErpAction.export) return confirm;
        return deniedRole;

      case _DomainGrant.restrictedRead:
        if (action.isRead) return confirm;
        return deniedRole;

      case _DomainGrant.restrictedDecide:
        if (action.isRead) return confirm;
        if (action.isDecision) return confirm;
        if (entity == ErpEntity.payrollRun &&
            (action == ErpAction.pay || action == ErpAction.release)) {
          return confirm;
        }
        return deniedRole;

      case _DomainGrant.self:
        if (action.isRead || action.isWrite) {
          return const AccessDecision.ownOnly();
        }
        return deniedRole;

      case _DomainGrant.none:
        return deniedRole;
    }
  }
}
