import 'package:saudiaaaa/features/auth/domain/entities/account_role.dart';
import 'package:saudiaaaa/features/auth/domain/entities/auth_user.dart';

/// The seven ERP personas of the Plans ERP access design (pp.3–9).
///
/// The backend's `role` enum (see [AccountRole]) has more values and no
/// explicit Owner or Viewer, so each account role is mapped onto the persona
/// whose rules fit it. The owner is recognised from [AuthAccess.isOwner] /
/// `tenantRole`, never from `ADMIN` alone (p.4: "don't settle for
/// tenant-admin").
enum ErpRole {
  /// `TENANT_OWNER` — highest operational access inside the company. Sensitive
  /// financial actions still go through delegation and segregation of duties.
  owner,

  /// `TENANT_ADMIN` — settings, users, technical integration. Not a financial
  /// approver by default (p.5).
  admin,

  /// `OPS_MANAGER` — sales, purchasing, inventory and teams; approvals bound to
  /// branch and value limit (p.6).
  manager,

  /// `ACCOUNTANT` — creates and reconciles; approve/post/reverse/pay need
  /// higher controls (p.7).
  accountant,

  /// `HR_OFFICER` — employee records and payroll preparation; not payroll
  /// release (p.8).
  hr,

  /// Read-only inside the allowed scope (p.9).
  viewer,

  /// Self-service, OWN/ASSIGNED only (p.9).
  employee;

  String label(bool isArabic) => switch (this) {
        ErpRole.owner => isArabic ? 'صاحب الشركة' : 'Owner',
        ErpRole.admin => isArabic ? 'مدير النظام' : 'Admin',
        ErpRole.manager => isArabic ? 'مدير التشغيل' : 'Manager',
        ErpRole.accountant => isArabic ? 'محاسب' : 'Accountant',
        ErpRole.hr => isArabic ? 'الموارد البشرية' : 'HR',
        ErpRole.viewer => isArabic ? 'مشاهد' : 'Viewer',
        ErpRole.employee => isArabic ? 'موظف' : 'Employee',
      };

  /// The persona for a signed-in user, or null when the account role is not
  /// one this build understands (the app then denies everything).
  static ErpRole? forUser(AuthUser? user) {
    if (user == null) return null;
    if (user.access.isOwner) return ErpRole.owner;

    final tenantRole = user.access.tenantRole;
    if (tenantRole == 'VIEWER' || tenantRole == 'READ_ONLY') {
      return ErpRole.viewer;
    }

    return forAccountRole(user.accountRole);
  }

  static ErpRole? forAccountRole(AccountRole role) => switch (role) {
        AccountRole.admin => ErpRole.admin,
        AccountRole.manager => ErpRole.manager,
        AccountRole.projectManager => ErpRole.manager,
        AccountRole.accountant => ErpRole.accountant,
        AccountRole.financeManager => ErpRole.accountant,
        AccountRole.hr => ErpRole.hr,
        // Sales staff create sales documents but approve nothing; they are
        // modelled as employees plus a sales grant in AccessPolicy.
        AccountRole.sales => ErpRole.employee,
        AccountRole.support => ErpRole.viewer,
        AccountRole.documentController => ErpRole.viewer,
        AccountRole.user => ErpRole.employee,
        AccountRole.siteEngineer => ErpRole.employee,
        AccountRole.quantitySurveyor => ErpRole.employee,
        AccountRole.safetyOfficer => ErpRole.employee,
        AccountRole.foreman => ErpRole.employee,
        AccountRole.unknown => null,
      };
}
