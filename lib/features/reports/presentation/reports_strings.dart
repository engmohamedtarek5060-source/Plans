/// Wording of the reports screen, Arabic first.
abstract final class ReportsStrings {
  static String title(bool ar) => ar ? 'التقارير' : 'Reports';
  static String subtitle(bool ar) => ar
      ? 'ملخص المبيعات والمصروفات والمخزون من بيانات شركتك'
      : 'Sales, expenses and stock at a glance, from your company data';
  static String tileSubtitle(bool ar) => ar
      ? 'المبيعات والمصروفات والمخزون في شاشة واحدة'
      : 'Sales, expenses and stock on one screen';

  // Overview
  static String overview(bool ar) => ar ? 'نظرة عامة — هذا الشهر' : 'This month';
  static String salesThisMonth(bool ar) => ar ? 'مبيعات الشهر' : 'Sales';
  static String expensesThisMonth(bool ar) =>
      ar ? 'مصروفات الشهر' : 'Expenses';
  static String netThisMonth(bool ar) => ar ? 'الصافي' : 'Net';
  static String salesChange(
    bool ar, {
    required bool up,
    required String percent,
  }) =>
      ar
          ? 'مبيعات الشهر ${up ? 'أعلى' : 'أقل'} بنسبة $percent من الشهر الماضي.'
          : 'Sales are $percent ${up ? 'above' : 'below'} last month.';

  // Sales
  static String sales(bool ar) => ar ? 'المبيعات' : 'Sales';
  static String salesHint(bool ar) => ar
      ? 'الفواتير المرحّلة فقط، بدون المسودات والملغاة والمعكوسة'
      : 'Posted invoices only — no drafts, cancelled or reversed ones';
  static String billedTotal(bool ar) => ar ? 'إجمالي المفوتر' : 'Billed';
  static String unpaid(bool ar) => ar ? 'غير مسددة' : 'Unpaid';
  static String overdue(bool ar) => ar ? 'متأخرة السداد' : 'Overdue';
  static String invoices(bool ar, int n) => ar
      ? switch (n) {
          0 => 'لا فواتير',
          1 => 'فاتورة واحدة',
          2 => 'فاتورتان',
          >= 3 && <= 10 => '$n فواتير',
          _ => '$n فاتورة',
        }
      : '$n ${n == 1 ? 'invoice' : 'invoices'}';
  static String byMonth(bool ar, int months) =>
      ar ? 'المبيعات آخر $months أشهر' : 'Sales, last $months months';
  static String topCustomers(bool ar) => ar ? 'أكبر العملاء' : 'Top customers';
  static String noSales(bool ar) =>
      ar ? 'لا توجد فواتير مرحّلة بعد.' : 'No posted invoices yet.';

  // Expenses
  static String expenses(bool ar) => ar ? 'المصروفات' : 'Expenses';
  static String expensesHint(bool ar) => ar
      ? 'مطالبات المصروفات، بدون المرفوضة'
      : 'Expense claims, rejected ones left out';
  static String pending(bool ar) => ar ? 'بانتظار الاعتماد' : 'Awaiting approval';
  static String awaitingPayout(bool ar) =>
      ar ? 'معتمدة لم تُصرف' : 'Approved, not paid';
  static String reimbursed(bool ar) => ar ? 'تم صرفها' : 'Paid out';
  static String byCategory(bool ar) => ar ? 'حسب نوع المصروف' : 'By category';
  static String claims(bool ar, int n) => ar
      ? switch (n) {
          0 => 'لا مطالبات',
          1 => 'مطالبة واحدة',
          2 => 'مطالبتان',
          >= 3 && <= 10 => '$n مطالبات',
          _ => '$n مطالبة',
        }
      : '$n ${n == 1 ? 'claim' : 'claims'}';
  static String noExpenses(bool ar) =>
      ar ? 'لا توجد مطالبات مصروفات بعد.' : 'No expense claims yet.';

  // Inventory
  static String inventory(bool ar) => ar ? 'المخزون' : 'Stock';
  static String inventoryHint(bool ar) => ar
      ? 'الأصناف المخزنية فقط؛ الخدمات لا تُخزَّن'
      : 'Stocked products only; services hold no stock';
  static String costValue(bool ar) => ar ? 'القيمة بالتكلفة' : 'At cost';
  static String retailValue(bool ar) => ar ? 'القيمة بسعر البيع' : 'At price';
  static String expectedMargin(bool ar) =>
      ar ? 'ربح متوقع عند البيع' : 'Margin if sold';
  static String valueByCategory(bool ar) =>
      ar ? 'قيمة المخزون حسب التصنيف' : 'Stock value by category';
  static String reorder(bool ar) => ar ? 'أصناف تحتاج طلب' : 'To reorder';
  static String reorderNone(bool ar) => ar
      ? 'كل الأصناف فوق حد إعادة الطلب.'
      : 'Every product is above its reorder point.';
  static String outOfStock(bool ar) => ar ? 'نفد' : 'Out';
  static String onHand(bool ar, String qty, String min) => ar
      ? 'الرصيد $qty · حد الطلب $min'
      : '$qty on hand · reorder at $min';
  static String noStock(bool ar) =>
      ar ? 'لا توجد أصناف مخزنية بعد.' : 'No stocked products yet.';

  static String noAccess(bool ar) => ar
      ? 'لا توجد تقارير متاحة لصلاحياتك.'
      : 'No reports are available to your role.';
}
