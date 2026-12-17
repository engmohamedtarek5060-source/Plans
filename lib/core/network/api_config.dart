/// Network configuration for the Plans ERP backend.
class ApiConfig {
  const ApiConfig._();

  /// Overridable at build time:
  ///   flutter run --dart-define=API_BASE_URL=https://other.host/api
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://admin.plansksa.cloud/api',
  );

  static const Duration connectTimeout = Duration(seconds: 20);
  static const Duration receiveTimeout = Duration(seconds: 30);
  static const Duration sendTimeout = Duration(seconds: 30);
}

/// Every endpoint the app talks to, in one place.
class ApiEndpoints {
  const ApiEndpoints._();

  // Auth
  static const String login = '/auth/login';
  static const String register = '/auth/register';
  static const String logout = '/auth/logout';
  static const String refresh = '/auth/refresh';
  static const String me = '/auth/me';

  // Dashboard / reports
  static const String dashboard = '/reports/dashboard';
  static const String salesReport = '/reports/sales';

  // Sales
  static const String invoices = '/sales/invoices';
  static const String customers = '/sales/customers';

  /// One invoice: GET (verified), PATCH a draft, DELETE a draft.
  static String invoice(Object id) => '/sales/invoices/$id';

  /// A state-machine action on an invoice: `submit`, `approve`, `reject`,
  /// `post`, `reverse`, `cancel`.
  ///
  /// UNVERIFIED for sales: the sales section of the OpenAPI spec could not be
  /// read. The `/{id}/{verb}` shape is the one this backend uses where it was
  /// readable — `/finance/treasury/receipts/{id}/reverse`,
  /// `/finance/policies/versions/{id}/approve` — so it is the best evidence.
  /// If the backend differs, this one function is the only place to change.
  static String invoiceAction(Object id, String verb) =>
      '/sales/invoices/$id/$verb';

  // Inventory — every path below is the one the website's `inventoryApi`
  // calls (captured from admin.plansksa.cloud).
  static const String products = '/inventory/products';
  static const String stockAlerts = '/inventory/stock-alerts';

  /// One product: GET (with `byWarehouse` where the server sends it).
  static String product(Object id) => '/inventory/products/$id';

  /// GET the list, POST a new warehouse.
  static const String warehouses = '/inventory/warehouses';

  /// GET the register (`?productId=&warehouseId=&type=`), POST one movement:
  /// `{productId, warehouseId, type: IN|OUT, quantity, unitCost?, date?,
  ///   reference?, notes?}`.
  static const String stockMovements = '/inventory/stock-movements';

  /// On-hand quantity of one product, optionally in one warehouse
  /// (`?warehouseId=`).
  static String stockLevel(Object productId) =>
      '/inventory/stock-level/$productId';

  // Point of sale
  /// `POST`: one till sale — pricing, VAT, stock and payment in a single
  /// all-or-nothing call that returns the receipt. `GET ?from=ISO`: receipts
  /// since then.
  ///
  /// Answered by the local backend (`DemoBackend`). The production backend
  /// does not expose it yet; the contract it needs is documented on
  /// `PosSalePayload` and `PosReceiptModel`, and this is the only place to
  /// change if it lands on a different path.
  static const String posSales = '/pos/sales';

  // Treasury
  static const String bankAccounts = '/banking/accounts';

  // Finance — verified to exist in the OpenAPI spec (request bodies not yet
  // mapped). Used by the next phase: receipts, supplier payments, journals.
  static const String treasuryReceipts = '/finance/treasury/receipts';
  static const String treasuryReceiptsContext =
      '/finance/treasury/receipts/context';
  static const String treasuryReceiptsValidate =
      '/finance/treasury/receipts/validate';
  static const String treasuryReceiptsPost = '/finance/treasury/receipts/post';
  static const String supplierPayments = '/finance/treasury/supplier-payments';
  static const String journalValidate = '/finance/journal/validate';
  static const String fiscalPeriods = '/finance/periods';
  static const String paymentApprovalLimits =
      '/finance/payment-approval-limits';

  // Expenses / HR
  static const String expenseClaims = '/hr/expense-claims';

  /// One claim with its lines.
  static String expenseClaim(Object id) => '/hr/expense-claims/$id';

  /// A decision on a claim: `approve`, `reject` (body `{reason}`) or
  /// `reimburse`.
  ///
  /// UNVERIFIED on the live server, like [invoiceAction]: the `/{id}/{verb}`
  /// shape is the one this backend uses where it could be read. If the
  /// backend differs, this one function is the only place to change.
  static String expenseClaimAction(Object id, String verb) =>
      '/hr/expense-claims/$id/$verb';

  /// Needed by the Add Expense form: a claim is filed against an employee id.
  static const String employees = '/hr/employees';

  // Modules enabled for the tenant (the website gates its menu on these
  // slugs, e.g. `cfo360`). Verified from the website's traffic.
  static const String myModules = '/system-builder/my-modules';

  // CFO 360 — the finance office add-on. Every path below was captured from
  // the website (admin.plansksa.cloud) while signed in as the demo CFO.
  static const String cfoOverview = '/cfo360/platform/overview';
  static const String cfoCriticalControls = '/cfo360/controls/critical';
  static const String cfoServices = '/cfo360/platform/services';
  static const String cfoCatalogue = '/cfo360/platform/catalogue';
  static const String cfoTeam = '/cfo360/team';
  static const String cfoWorkload = '/cfo360/team/workload';
  static const String cfoEngagements = '/cfo360/engagements';
  static String cfoEngagement(Object id) => '/cfo360/engagements/$id';
  static const String cfoEngagementComposer = '/cfo360/engagements/composer';
  static const String cfoSlaWatch = '/cfo360/engagements/sla/watch';
  static const String cfoRecipes = '/cfo360/operations/recipes';
  static const String cfoRuns = '/cfo360/operations/runs';

  // Notifications
  static const String notifications = '/notifications';
  static const String notificationsUnreadCount = '/notifications/unread-count';
  static const String notificationsReadAll = '/notifications/read-all';
  static String notificationRead(Object id) => '/notifications/$id/read';
}
