/// The ERP catalog: the 28 modules, the business domains they roll up to,
/// the entities (documents) inside them, and the actions on those entities.
///
/// Source: "Plans ERP Executive Reference" pp.10–11 (module catalog) and p.19
/// (actions and the reference state machine).
library;

/// The functional domains of the role matrix on p.3. A role's grant is
/// decided per domain, then refined per entity.
enum ErpDomain {
  salesCrm,
  finance, // GL / AR / AP / Treasury / Tax / Assets / Budget
  purchasingInventory, // Purchasing, Inventory, MFG materials
  pos,
  hrPayroll,
  projectsMfg,
  accessConfig, // Access, Config, Integrations, Website, Audit
  self, // Self-service and notifications
  reports,
}

/// The 28 modules of the catalog (pp.10–11), by their codes.
enum ErpModule {
  dash('DASH', ErpDomain.reports, 'لوحة المعلومات', 'Dashboard'),
  crm('CRM', ErpDomain.salesCrm, 'العملاء و CRM', 'Customers & CRM'),
  sales('SALES', ErpDomain.salesCrm, 'المبيعات', 'Sales'),
  purchase('PURCHASE', ErpDomain.purchasingInventory, 'المشتريات', 'Purchasing'),
  ar('AR', ErpDomain.finance, 'الذمم المدينة', 'Receivables'),
  ap('AP', ErpDomain.finance, 'الذمم الدائنة', 'Payables'),
  gl('GL', ErpDomain.finance, 'المحاسبة العامة', 'General ledger'),
  treasury('TREASURY', ErpDomain.finance, 'البنوك والخزينة', 'Banks & treasury'),
  inventory('INVENTORY', ErpDomain.purchasingInventory, 'المخزون', 'Inventory'),
  pos('POS', ErpDomain.pos, 'نقاط البيع', 'Point of sale'),
  hr('HR', ErpDomain.hrPayroll, 'شؤون الموظفين', 'Human resources'),
  payroll('PAYROLL', ErpDomain.hrPayroll, 'الرواتب', 'Payroll'),
  projects('PROJECTS', ErpDomain.projectsMfg, 'المشاريع', 'Projects'),
  assets('ASSETS', ErpDomain.finance, 'الأصول الثابتة', 'Fixed assets'),
  expense('EXPENSE', ErpDomain.hrPayroll, 'المصروفات والسلف', 'Expenses & advances'),
  mfg('MFG', ErpDomain.projectsMfg, 'التصنيع', 'Manufacturing'),
  tax('TAX', ErpDomain.finance, 'الضرائب والفوترة الإلكترونية', 'Tax & e-invoicing'),
  budget('BUDGET', ErpDomain.finance, 'الموازنات', 'Budgets'),
  report('REPORT', ErpDomain.reports, 'التقارير والتحليلات', 'Reports & analytics'),
  approval('APPROVAL', ErpDomain.self, 'الموافقات', 'Approvals'),
  document('DOCUMENT', ErpDomain.self, 'المستندات والمرفقات', 'Documents'),
  website('WEBSITE', ErpDomain.accessConfig, 'منشئ المواقع', 'Website builder'),
  integration('INTEGRATION', ErpDomain.accessConfig, 'التكاملات', 'Integrations'),
  config('CONFIG', ErpDomain.accessConfig, 'إعدادات الشركة', 'Company settings'),
  access('ACCESS', ErpDomain.accessConfig, 'المستخدمون والصلاحيات', 'Users & roles'),
  audit('AUDIT', ErpDomain.accessConfig, 'سجل التدقيق', 'Audit log'),
  selfService('SELF', ErpDomain.self, 'الخدمة الذاتية', 'Self-service'),
  notify('NOTIFY', ErpDomain.self, 'الإشعارات', 'Notifications');

  const ErpModule(this.code, this.domain, this.nameAr, this.nameEn);

  final String code;
  final ErpDomain domain;
  final String nameAr;
  final String nameEn;

  String label(bool isArabic) => isArabic ? nameAr : nameEn;
}

/// Actions, with the stable codes the backend and the action registry use
/// (p.18: "the backend sends actions identified by fixed codes").
enum ErpAction {
  list('LIST'),
  view('VIEW'),
  create('CREATE'),
  edit('EDIT'),
  delete('DELETE'),
  submit('SUBMIT'),
  approve('APPROVE'),
  reject('REJECT'),
  post('POST'),
  reverse('REVERSE'),
  cancel('CANCEL'),
  pay('PAY'),
  receive('RECEIVE'),
  refund('REFUND'),
  release('RELEASE'),
  export('EXPORT');

  const ErpAction(this.code);

  final String code;

  /// Lower-case code, as used in permission keys (`sales-invoices:create`).
  String get key => code.toLowerCase();

  static ErpAction? fromCode(String? code) {
    final normalized = code?.trim().toUpperCase();
    for (final action in values) {
      if (action.code == normalized) return action;
    }
    return null;
  }

  bool get isRead =>
      this == ErpAction.list || this == ErpAction.view;

  /// Creating or changing a document that has no financial effect yet.
  bool get isWrite => const {
        ErpAction.create,
        ErpAction.edit,
        ErpAction.delete,
        ErpAction.submit,
        ErpAction.cancel,
      }.contains(this);

  /// A decision on someone else's document.
  bool get isDecision =>
      this == ErpAction.approve || this == ErpAction.reject;

  /// Has accounting or cash effect (p.2: every POST / APPROVE / REVERSE / PAY
  /// / REFUND must be audited).
  bool get isFinancial => const {
        ErpAction.post,
        ErpAction.reverse,
        ErpAction.pay,
        ErpAction.receive,
        ErpAction.refund,
        ErpAction.release,
      }.contains(this);

  String label(bool isArabic) => switch (this) {
        ErpAction.list => isArabic ? 'عرض القائمة' : 'List',
        ErpAction.view => isArabic ? 'عرض' : 'View',
        ErpAction.create => isArabic ? 'إضافة' : 'Create',
        ErpAction.edit => isArabic ? 'تعديل' : 'Edit',
        ErpAction.delete => isArabic ? 'حذف' : 'Delete',
        ErpAction.submit => isArabic ? 'تقديم للاعتماد' : 'Submit',
        ErpAction.approve => isArabic ? 'اعتماد' : 'Approve',
        ErpAction.reject => isArabic ? 'رفض' : 'Reject',
        ErpAction.post => isArabic ? 'ترحيل' : 'Post',
        ErpAction.reverse => isArabic ? 'عكس القيد' : 'Reverse',
        ErpAction.cancel => isArabic ? 'إلغاء' : 'Cancel',
        ErpAction.pay => isArabic ? 'صرف' : 'Pay',
        ErpAction.receive => isArabic ? 'قبض' : 'Receive',
        ErpAction.refund => isArabic ? 'رد مبلغ' : 'Refund',
        ErpAction.release => isArabic ? 'إطلاق الصرف' : 'Release',
        ErpAction.export => isArabic ? 'تصدير' : 'Export',
      };
}

/// Documents and records the policy can be asked about.
///
/// [key] is the resource name used in permission keys and REST paths
/// (`sales-invoices`), matching the design's `Entity = sales-invoices` (p.12).
enum ErpEntity {
  // Sales & CRM
  customer('customers', ErpModule.crm),
  quotation('quotations', ErpModule.sales),
  salesOrder('sales-orders', ErpModule.sales),
  salesInvoice('sales-invoices', ErpModule.sales),
  creditNote('credit-notes', ErpModule.sales),

  // Receivables / payables / treasury
  customerReceipt('customer-receipts', ErpModule.ar),
  vendorPayment('vendor-payments', ErpModule.ap),
  bankAccount('bank-accounts', ErpModule.treasury),
  bankTransfer('bank-transfers', ErpModule.treasury),
  journalEntry('journal-entries', ErpModule.gl),

  // Purchasing & inventory
  purchaseRequisition('purchase-requisitions', ErpModule.purchase),
  purchaseOrder('purchase-orders', ErpModule.purchase),
  supplierBill('supplier-bills', ErpModule.purchase),
  product('products', ErpModule.inventory),
  warehouse('warehouses', ErpModule.inventory),

  /// A receipt into, or an issue out of, one warehouse
  /// (`/inventory/stock-movements`, as on the website).
  stockMovement('stock-movements', ErpModule.inventory),
  stockTransfer('stock-transfers', ErpModule.inventory),
  stockAdjustment('stock-adjustments', ErpModule.inventory),

  // POS
  posSale('pos-sales', ErpModule.pos),
  posShift('pos-shifts', ErpModule.pos),
  posRefund('pos-refunds', ErpModule.pos),

  // HR / payroll / self-service
  employee('employees', ErpModule.hr),
  leaveRequest('leave-requests', ErpModule.hr),
  attendance('attendance', ErpModule.hr),
  payrollRun('payroll-runs', ErpModule.payroll),
  payslip('payslips', ErpModule.payroll),
  expenseClaim('expense-claims', ErpModule.expense),

  // Projects
  project('projects', ErpModule.projects),
  timesheet('timesheets', ErpModule.projects),

  // Administration
  user('users', ErpModule.access),
  role('roles', ErpModule.access),
  companySettings('company-settings', ErpModule.config),
  integration('integrations', ErpModule.integration),
  auditLog('audit-logs', ErpModule.audit),
  report('reports', ErpModule.report),
  dashboard('dashboard', ErpModule.dash),
  notification('notifications', ErpModule.notify);

  const ErpEntity(this.key, this.module);

  final String key;
  final ErpModule module;

  ErpDomain get domain => module.domain;

  /// Financial documents: approve/post/pay on them is a financial decision,
  /// which the technical Admin never makes by virtue of the role (p.5).
  bool get isFinancialDocument => const {
        ErpEntity.salesInvoice,
        ErpEntity.creditNote,
        ErpEntity.customerReceipt,
        ErpEntity.vendorPayment,
        ErpEntity.bankTransfer,
        ErpEntity.journalEntry,
        ErpEntity.supplierBill,
        ErpEntity.payrollRun,
        ErpEntity.posRefund,
        ErpEntity.expenseClaim,
      }.contains(this);

  /// Sensitive personal data (payroll, salaries, bank details): never visible
  /// outside the authorised HR scope or the employee's own record (p.8).
  bool get isSensitivePersonal => const {
        ErpEntity.payrollRun,
        ErpEntity.payslip,
      }.contains(this);
}
