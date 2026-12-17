import 'dart:convert';

/// The sign-in accounts of the demo company, one per ERP persona, plus the
/// Gmail accounts built on the fly by [DemoAccount.guest].
///
/// They exist only inside the local backend (see `kDemoMode`); no real server
/// knows them.
class DemoAccount {
  const DemoAccount({
    required this.id,
    required this.email,
    required this.name,
    required this.nameAr,
    required this.role,
    required this.titleEn,
    required this.titleAr,
    required this.whatToTryEn,
    required this.whatToTryAr,
    this.isOwner = false,
    this.tenantRole,
    this.branchIds = const [],
    this.branchId,
    this.approvalLimit,
    this.employeeId,
    this.modules = const [],
    this.permissions = const [],
    this.isGuest = false,
  });

  /// Anyone signing in with an address that passes `LoginPolicy` (by default:
  /// any Gmail address): the owner of the sample company, under their own
  /// address and a name derived from it.
  ///
  /// Rebuilt from the address on every request, never stored, so a session
  /// survives an app restart even though the local backend keeps no sign-up
  /// list.
  factory DemoAccount.guest(String email) {
    final address = email.trim().toLowerCase();
    final name = _displayName(address);
    return DemoAccount(
      id: '${_guestId(address)}',
      email: address,
      name: name,
      nameAr: name,
      role: 'ADMIN',
      isOwner: true,
      tenantRole: 'TENANT_OWNER',
      titleEn: 'Owner (your account)',
      titleAr: 'صاحب الشركة (حسابك)',
      whatToTryEn: 'Full access, including the point of sale.',
      whatToTryAr: 'صلاحيات كاملة، ومنها نقاط البيع.',
      modules: _allModules,
      isGuest: true,
    );
  }

  /// Rebuilds an account from its row in the users table (see [toJson]).
  factory DemoAccount.fromJson(Map<String, dynamic> json) {
    String text(String key) => '${json[key] ?? ''}';
    String? optional(String key) =>
        json[key] == null ? null : '${json[key]}';
    int? whole(String key) => switch (json[key]) {
          final int v => v,
          final num v => v.toInt(),
          final String v => int.tryParse(v),
          _ => null,
        };
    return DemoAccount(
      id: text('id'),
      email: text('email'),
      name: text('name'),
      nameAr: text('nameAr'),
      role: text('role'),
      titleEn: text('titleEn'),
      titleAr: text('titleAr'),
      whatToTryEn: text('whatToTryEn'),
      whatToTryAr: text('whatToTryAr'),
      isOwner: json['isOwner'] == true,
      tenantRole: optional('tenantRole'),
      branchIds: [
        for (final v in (json['branchIds'] as List?) ?? const [])
          if (v is num) v.toInt(),
      ],
      branchId: whole('branchId'),
      approvalLimit: switch (json['approvalLimit']) {
        final num v => v.toDouble(),
        final String v => double.tryParse(v),
        _ => null,
      },
      employeeId: whole('employeeId'),
      modules: [
        for (final v in (json['modules'] as List?) ?? const []) '$v',
      ],
      permissions: [
        for (final v in (json['permissions'] as List?) ?? const []) '$v',
      ],
    );
  }

  /// The account as a users-table row. Never carries a password: the table
  /// keeps only a salted hash next to it.
  Map<String, dynamic> toJson() => {
        'id': id,
        'email': email,
        'name': name,
        'nameAr': nameAr,
        'role': role,
        'titleEn': titleEn,
        'titleAr': titleAr,
        'whatToTryEn': whatToTryEn,
        'whatToTryAr': whatToTryAr,
        'isOwner': isOwner,
        'tenantRole': tenantRole,
        'branchIds': branchIds,
        'branchId': branchId,
        'approvalLimit': approvalLimit,
        'employeeId': employeeId,
        'modules': modules,
        'permissions': permissions,
      };

  final String id;
  final String email;
  final String name;
  final String nameAr;

  /// The backend `role` value.
  final String role;
  final String titleEn;
  final String titleAr;
  final String whatToTryEn;
  final String whatToTryAr;
  final bool isOwner;
  final String? tenantRole;
  final List<int> branchIds;
  final int? branchId;
  final double? approvalLimit;
  final int? employeeId;

  /// Add-on module slugs switched on for this account (e.g. `cfo360`).
  final List<String> modules;

  /// Fine-grained `resource:action` keys (e.g. `stock-movements:create`),
  /// sent as the user's `permissions` exactly like the real API does for a
  /// custom role. When set they replace the role matrix: the account can do
  /// what is listed and nothing else — how a department-only login is built.
  final List<String> permissions;

  /// Built by [DemoAccount.guest] rather than one of [kDemoAccounts].
  final bool isGuest;

  String title(bool isArabic) => isArabic ? titleAr : titleEn;
  String whatToTry(bool isArabic) => isArabic ? whatToTryAr : whatToTryEn;

  /// A stable 6-digit id from the address, clear of the sample ids (1–8).
  ///
  /// A plain polynomial hash kept below 2^53 at every step, so it gives the
  /// same id on the web (where ints are doubles) as on a phone.
  static int _guestId(String address) {
    const modulus = 1000000007;
    var hash = 0;
    for (final byte in utf8.encode(address)) {
      hash = (hash * 31 + byte) % modulus;
    }
    return 100000 + hash % 900000;
  }

  /// `ahmed.ali+shop@gmail.com` → `Ahmed Ali`.
  static String _displayName(String address) {
    final at = address.indexOf('@');
    var local = at > 0 ? address.substring(0, at) : address;
    final tag = local.indexOf('+');
    if (tag > 0) local = local.substring(0, tag);
    final name = local
        .split(RegExp('[._-]+'))
        .where((word) => word.isNotEmpty)
        .map((word) => '${word[0].toUpperCase()}${word.substring(1)}')
        .join(' ');
    return name.isEmpty ? address : name;
  }
}

/// One password for every demo account, to keep testing quick.
const String kDemoAccountPassword = 'Demo@2026';

/// The account handed to the client: the company owner, with every module
/// and every permission, under its own address and password. Stored in the
/// local database's users table like the others (seeded on first launch).
const DemoAccount kClientAccount = DemoAccount(
  id: '9',
  email: 'client@plansksa.cloud',
  name: 'Plans Client',
  nameAr: 'حساب العميل',
  role: 'ADMIN',
  isOwner: true,
  tenantRole: 'TENANT_OWNER',
  titleEn: 'Client account (full access)',
  titleAr: 'حساب العميل (صلاحيات كاملة)',
  whatToTryEn: 'Everything in the app, on the sample company\'s data.',
  whatToTryAr: 'كل حاجة في الأبلكيشن، على داتا الشركة النموذجية.',
  modules: _allModules,
);

/// [kClientAccount]'s password, as first seeded.
const String kClientAccountPassword = 'Plans@2026';

const List<String> _allModules = [
  'cfo360',
  'sales',
  'inventory',
  'pos',
  'hr',
];

const List<DemoAccount> kDemoAccounts = [
  DemoAccount(
    id: '1',
    email: 'owner@demo.plans',
    name: 'Khalid Al-Otaibi',
    nameAr: 'خالد العتيبي',
    role: 'ADMIN',
    isOwner: true,
    tenantRole: 'TENANT_OWNER',
    titleEn: 'Company owner',
    titleAr: 'صاحب الشركة',
    whatToTryEn: 'Everything: invoices, stock in/out, approve and pay '
        'expenses, CFO 360.',
    whatToTryAr: 'كل حاجة: الفواتير، إضافة وصرف المخزون، اعتماد وصرف '
        'المصروفات، و CFO 360.',
    modules: _allModules,
  ),
  DemoAccount(
    id: '2',
    email: 'admin@demo.plans',
    name: 'Sara Al-Harbi',
    nameAr: 'سارة الحربي',
    role: 'ADMIN',
    titleEn: 'System admin',
    titleAr: 'مدير النظام',
    whatToTryEn: 'Sees everything but cannot approve or post money.',
    whatToTryAr: 'يشوف كل حاجة بس مايقدرش يعتمد أو يرحّل فلوس.',
    modules: _allModules,
  ),
  DemoAccount(
    id: '3',
    email: 'cfo@demo.plans',
    name: 'Faisal Al-Qahtani',
    nameAr: 'فيصل القحطاني',
    role: 'FINANCE_MANAGER',
    titleEn: 'CFO',
    titleAr: 'المدير المالي',
    whatToTryEn: 'Approve and post invoices, approve and pay expense '
        'claims; CFO 360.',
    whatToTryAr: 'يعتمد ويرحّل الفواتير، ويعتمد ويصرف مطالبات المصروفات، '
        'و CFO 360.',
    modules: _allModules,
  ),
  DemoAccount(
    id: '4',
    email: 'manager@demo.plans',
    name: 'Omar Al-Shehri',
    nameAr: 'عمر الشهري',
    role: 'MANAGER',
    branchIds: [1],
    branchId: 1,
    approvalLimit: 50000,
    titleEn: 'Operations manager',
    titleAr: 'مدير التشغيل',
    whatToTryEn: 'Adds and issues stock, new products; approves up to '
        '50,000 SAR, Riyadh branch only.',
    whatToTryAr: 'يضيف ويصرف مخزون وأصناف جديدة، ويعتمد لحد 50,000 ريال، '
        'وفرع الرياض بس.',
    modules: ['sales', 'inventory', 'pos', 'hr'],
  ),
  DemoAccount(
    id: '5',
    email: 'accountant@demo.plans',
    name: 'Noura Al-Dosari',
    nameAr: 'نورة الدوسري',
    role: 'ACCOUNTANT',
    titleEn: 'Accountant',
    titleAr: 'محاسب',
    whatToTryEn: 'Create an invoice and submit it; cannot approve their own.',
    whatToTryAr: 'يعمل فاتورة ويقدّمها، ومايقدرش يعتمد فاتورة عملها بنفسه.',
    modules: ['sales', 'inventory'],
  ),
  DemoAccount(
    id: '6',
    email: 'hr@demo.plans',
    name: 'Reem Al-Zahrani',
    nameAr: 'ريم الزهراني',
    role: 'HR',
    titleEn: 'HR officer',
    titleAr: 'الموارد البشرية',
    whatToTryEn: 'Multi-line expense claims for staff, approve and pay '
        'them; no sales.',
    whatToTryAr: 'مطالبات مصروفات ببنود للموظفين، واعتمادها وصرفها، '
        'ومالوش دعوة بالمبيعات.',
    modules: ['hr'],
  ),
  DemoAccount(
    id: '7',
    email: 'viewer@demo.plans',
    name: 'Majed Al-Mutairi',
    nameAr: 'ماجد المطيري',
    role: 'SUPPORT',
    tenantRole: 'VIEWER',
    titleEn: 'Viewer',
    titleAr: 'مشاهد فقط',
    whatToTryEn: 'Reads everything, every action button is hidden.',
    whatToTryAr: 'يقرا بس، وكل أزرار التعديل مخفية.',
    modules: ['sales', 'inventory'],
  ),
  DemoAccount(
    id: '8',
    email: 'employee@demo.plans',
    name: 'Ahmed Al-Ghamdi',
    nameAr: 'أحمد الغامدي',
    role: 'USER',
    employeeId: 3,
    titleEn: 'Employee',
    titleAr: 'موظف',
    whatToTryEn: 'Files their own multi-line expense claims only.',
    whatToTryAr: 'يقدّم مطالبات مصروفاته هو بس، ببنود متعددة.',
    modules: ['hr'],
  ),
  // One login per department: each sees its own area and nothing else.
  DemoAccount(
    id: '10',
    email: 'sales@demo.plans',
    name: 'Khalid Al-Omari',
    nameAr: 'خالد العمري',
    role: 'SALES',
    employeeId: 7,
    titleEn: 'Sales representative',
    titleAr: 'مندوب مبيعات',
    whatToTryEn: 'Customers and invoices: drafts and submits, approves '
        'nothing; reads the price list; files own expenses.',
    whatToTryAr: 'العملاء والفواتير: يعمل ويقدّم ومايعتمدش؛ يشوف الأصناف '
        'والأسعار بس؛ ويقدّم مصروفاته هو.',
    modules: ['sales', 'hr'],
  ),
  DemoAccount(
    id: '11',
    email: 'warehouse@demo.plans',
    name: 'Saad Al-Otaibi',
    nameAr: 'سعد العتيبي',
    role: 'USER',
    employeeId: 8,
    titleEn: 'Storekeeper',
    titleAr: 'أمين المستودع',
    whatToTryEn: 'Products, warehouses and stock movements only: receive, '
        'issue and add products.',
    whatToTryAr: 'الأصناف والمستودعات وحركات المخزون بس: إضافة وصرف مخزون '
        'وأصناف جديدة.',
    modules: ['inventory'],
    permissions: [
      'products:list',
      'products:view',
      'products:create',
      'products:edit',
      'warehouses:list',
      'warehouses:view',
      'stock-movements:list',
      'stock-movements:view',
      'stock-movements:create',
    ],
  ),
  DemoAccount(
    id: '12',
    email: 'cashier@demo.plans',
    name: 'Mona Al-Subaie',
    nameAr: 'منى السبيعي',
    role: 'USER',
    employeeId: 9,
    titleEn: 'Cashier',
    titleAr: 'كاشير نقاط البيع',
    whatToTryEn: 'The point of sale only: sells, sees today\'s receipts '
        'and the stock it sells from.',
    whatToTryAr: 'نقاط البيع بس: يبيع ويشوف مبيعات اليوم والأصناف اللي '
        'بيبيع منها.',
    modules: ['pos'],
    permissions: [
      'pos-sales:list',
      'pos-sales:view',
      'pos-sales:create',
      'products:list',
      'products:view',
    ],
  ),
];

/// Other sign-ins the demo backend accepts, mapped onto a demo account: the
/// public CFO 360 demo account behind the login screen's demo button.
const Map<String, (String password, String accountEmail)> kDemoAliases = {
  'cfo@plansksa.cloud': ('CfoDemo@2026', 'cfo@demo.plans'),
};

/// Whether [raw] is one of the sign-ins the local backend knows by name — a
/// sample account, the client account or an alias — and so may be typed
/// into the login form even though it is not on the `LoginPolicy` domain.
bool isDemoSignInAddress(String? raw) {
  final email = (raw ?? '').trim().toLowerCase();
  if (email.isEmpty) return false;
  if (kDemoAliases.containsKey(email)) return true;
  if (email == kClientAccount.email) return true;
  for (final account in kDemoAccounts) {
    if (account.email == email) return true;
  }
  return false;
}
