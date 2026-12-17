/// The signed-in account's permission level, as the backend reports it.
///
/// Mirrors the `role` enum of `CreateUserDto` in the backend's OpenAPI spec
/// (`/api/docs-json`). Roles are matched exactly on the server — there is no
/// hierarchy, so ADMIN does not inherit ACCOUNTANT's permissions.
///
/// Distinct from `UserRole`, the legacy local pre-login choice. This one is
/// authoritative after sign-in: an account's real permissions cannot be decided
/// by what someone tapped on a selection screen.
enum AccountRole {
  admin('ADMIN'),
  manager('MANAGER'),
  accountant('ACCOUNTANT'),
  financeManager('FINANCE_MANAGER'),
  hr('HR'),
  sales('SALES'),
  support('SUPPORT'),

  /// A regular company employee (not a customer — customers sign in through
  /// the separate portal endpoints).
  user('USER'),
  projectManager('PROJECT_MANAGER'),
  siteEngineer('SITE_ENGINEER'),
  quantitySurveyor('QUANTITY_SURVEYOR'),
  documentController('DOCUMENT_CONTROLLER'),
  safetyOfficer('SAFETY_OFFICER'),
  foreman('FOREMAN'),

  /// A value this build does not recognise (or none at all). Never guessed
  /// into a real role: the app shows a "not supported" screen instead, so a
  /// role added server-side can't silently land someone in the wrong place.
  unknown('');

  const AccountRole(this.apiValue);

  /// The value the backend sends and accepts. Empty for [unknown].
  final String apiValue;

  /// Every role the backend can assign, i.e. all values except [unknown].
  static List<AccountRole> get known =>
      values.where((r) => r != AccountRole.unknown).toList(growable: false);

  /// Parses the `role` field of an authenticated user.
  ///
  /// Case-insensitive and whitespace-tolerant. Anything unrecognised maps to
  /// [unknown].
  static AccountRole fromApi(String? value) {
    final normalized = value?.trim().toUpperCase() ?? '';
    if (normalized.isEmpty) return AccountRole.unknown;
    final alias = _aliases[normalized];
    if (alias != null) return alias;
    for (final role in known) {
      if (role.apiValue == normalized) return role;
    }
    return AccountRole.unknown;
  }

  /// Role names the web app uses that map onto an existing role. The owner
  /// flag itself is read separately (`AuthAccess.isOwner`).
  static const Map<String, AccountRole> _aliases = {
    'CFO': AccountRole.financeManager,
    'CHIEF_FINANCIAL_OFFICER': AccountRole.financeManager,
    'OWNER': AccountRole.admin,
    'TENANT_OWNER': AccountRole.admin,
    'TENANT_ADMIN': AccountRole.admin,
  };

  /// Whether this build knows how to serve this role.
  bool get isSupported => this != AccountRole.unknown;

  /// Roles whose daily work happens on a construction site.
  bool get isFieldRole => const {
        AccountRole.projectManager,
        AccountRole.siteEngineer,
        AccountRole.quantitySurveyor,
        AccountRole.documentController,
        AccountRole.safetyOfficer,
        AccountRole.foreman,
      }.contains(this);

  /// Short display name.
  String label(bool isArabic) => switch (this) {
        AccountRole.admin => isArabic ? 'مدير النظام' : 'Administrator',
        AccountRole.manager => isArabic ? 'مدير' : 'Manager',
        AccountRole.accountant => isArabic ? 'محاسب' : 'Accountant',
        AccountRole.financeManager =>
          isArabic ? 'المدير المالي' : 'Finance manager',
        AccountRole.hr => isArabic ? 'الموارد البشرية' : 'HR',
        AccountRole.sales => isArabic ? 'المبيعات' : 'Sales',
        AccountRole.support => isArabic ? 'الدعم' : 'Support',
        AccountRole.user => isArabic ? 'موظف' : 'Employee',
        AccountRole.projectManager =>
          isArabic ? 'مدير المشروع' : 'Project manager',
        AccountRole.siteEngineer => isArabic ? 'مهندس موقع' : 'Site engineer',
        AccountRole.quantitySurveyor =>
          isArabic ? 'مهندس كميات' : 'Quantity surveyor',
        AccountRole.documentController =>
          isArabic ? 'مراقب المستندات' : 'Document controller',
        AccountRole.safetyOfficer =>
          isArabic ? 'مسؤول السلامة' : 'Safety officer',
        AccountRole.foreman => isArabic ? 'مراقب عمال' : 'Foreman',
        AccountRole.unknown => isArabic ? 'غير معروف' : 'Unknown',
      };
}
