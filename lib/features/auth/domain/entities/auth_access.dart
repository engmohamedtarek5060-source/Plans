import 'package:equatable/equatable.dart';

/// The detailed access facts the backend attaches to a signed-in user.
///
/// The ERP design ("Plans ERP Executive Reference", p.4 and p.19) requires the
/// app to read the user's *detailed* role from `/auth/login` or `/auth/me`
/// rather than settling for a coarse `ADMIN`/`USER`. Every field here is
/// optional: a backend that does not send it yet leaves the safe default, and
/// the app falls back to the role-based policy in `AccessPolicy`.
///
/// None of this is a security boundary on its own. The server re-checks every
/// request; these facts only decide which buttons the app shows.
class AuthAccess extends Equatable {
  const AuthAccess({
    this.isOwner = false,
    this.tenantRole,
    this.permissions = const [],
    this.branchIds = const [],
    this.defaultBranchId,
    this.approvalLimit,
    this.employeeId,
    this.allowSelfApproval = false,
  });

  /// No detailed facts were sent.
  static const AuthAccess none = AuthAccess();

  /// The company owner (`TENANT_OWNER`): the highest operational access inside
  /// the tenant — never a super-admin over other tenants.
  final bool isOwner;

  /// Raw tenant-level role if the backend sends one separately from `role`
  /// (e.g. `TENANT_OWNER`, `TENANT_ADMIN`, `VIEWER`).
  final String? tenantRole;

  /// Fine-grained grants such as `sales-invoices:create`. When non-empty they
  /// replace the role matrix as the answer to "is this action granted at
  /// all"; the hard rules (segregation of duties, document state, branch)
  /// still apply on top.
  final List<String> permissions;

  /// Branches this user may act in. Empty means "not restricted by the app";
  /// the server still filters.
  final List<int> branchIds;

  final int? defaultBranchId;

  /// Highest document value this user may approve, post or pay. Null means no
  /// limit was sent.
  final double? approvalLimit;

  /// The HR employee record linked to this login, for OWN-scope checks
  /// (my payslip, my leave). Null when the user is not an employee.
  final int? employeeId;

  /// A server-side, audited exception to "no self-approval". Off by default.
  final bool allowSelfApproval;

  bool get hasServerPermissions => permissions.isNotEmpty;

  @override
  List<Object?> get props => [
        isOwner,
        tenantRole,
        permissions,
        branchIds,
        defaultBranchId,
        approvalLimit,
        employeeId,
        allowSelfApproval,
      ];
}
