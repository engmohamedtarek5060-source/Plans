/// Bilingual strings of the inventory screens (stock entries, the register,
/// product detail, new product).
abstract final class InventoryStrings {
  // Actions
  static String addStock(bool ar) => ar ? 'إضافة مخزون' : 'Add stock';
  static String issueStock(bool ar) => ar ? 'صرف مخزون' : 'Issue stock';
  static String newProduct(bool ar) => ar ? 'صنف جديد' : 'New product';
  static String movements(bool ar) => ar ? 'حركات المخزون' : 'Stock movements';
  static String movementsShort(bool ar) => ar ? 'الحركات' : 'Movements';
  static String newMovement(bool ar) => ar ? 'حركة جديدة' : 'New movement';
  static String viewAllMovements(bool ar) =>
      ar ? 'كل الحركات' : 'All movements';

  // Filters
  static String all(bool ar) => ar ? 'الكل' : 'All';
  static String low(bool ar) => ar ? 'منخفض' : 'Low';
  static String out(bool ar) => ar ? 'نفد' : 'Out';
  static String inStock(bool ar) => ar ? 'متوفر' : 'In stock';
  static String service(bool ar) => ar ? 'خدمة' : 'Service';
  static String receipts(bool ar) => ar ? 'إضافات' : 'Receipts';
  static String issues(bool ar) => ar ? 'مصروفات مخزنية' : 'Issues';

  // Stock entry composer
  static String entryTitle(bool ar, {required bool isIn}) => isIn
      ? (ar ? 'إضافة مخزون' : 'Add stock')
      : (ar ? 'صرف مخزون' : 'Issue stock');
  static String entrySubtitle(bool ar) => ar
      ? 'سجّل استلام أو صرف عدة أصناف دفعة واحدة؛ كل صنف يُسجَّل كحركة في '
          'سجل المخزون.'
      : 'Record a delivery or an issue of several items at once; each item '
          'becomes a movement in the stock register.';
  static String stepMovement(bool ar) =>
      ar ? 'نوع الحركة والمستودع' : 'Movement & warehouse';
  static String stepItems(bool ar) => ar ? 'الأصناف' : 'Items';
  static String stepNotes(bool ar) => ar ? 'المرجع والملاحظات' : 'Reference & notes';
  static String stepReview(bool ar) => ar ? 'المراجعة' : 'Review';
  static String warehouse(bool ar) => ar ? 'المستودع' : 'Warehouse';
  static String chooseWarehouse(bool ar) =>
      ar ? 'اختيار المستودع' : 'Choose warehouse';
  static String noWarehouses(bool ar) => ar
      ? 'لا توجد مستودعات. أضف مستودعًا من لوحة الإدارة أولًا.'
      : 'No warehouses yet. Add one in the back office first.';
  static String movementDate(bool ar) => ar ? 'تاريخ الحركة' : 'Date';
  static String reference(bool ar, {required bool isIn}) => isIn
      ? (ar
          ? 'المرجع (فاتورة مورد / أمر شراء)'
          : 'Reference (supplier invoice / PO)')
      : (ar ? 'المرجع (مشروع / طلب صرف)' : 'Reference (project / request)');
  static String notes(bool ar) => ar ? 'ملاحظات' : 'Notes';
  static String noItems(bool ar) => ar ? 'لا توجد أصناف بعد.' : 'No items yet.';
  static String addItem(bool ar) => ar ? 'إضافة صنف' : 'Add item';
  static String editItem(bool ar) => ar ? 'تعديل الصنف' : 'Edit item';
  static String removeItem(bool ar) => ar ? 'حذف الصنف' : 'Remove item';
  static String product(bool ar) => ar ? 'الصنف' : 'Product';
  static String chooseProduct(bool ar) => ar ? 'اختيار الصنف' : 'Choose product';
  static String productRequired(bool ar) => ar ? 'اختر الصنف' : 'Choose a product';
  static String quantity(bool ar) => ar ? 'الكمية' : 'Quantity';
  static String quantityInvalid(bool ar) => ar
      ? 'أدخل عددًا صحيحًا أكبر من صفر'
      : 'Enter a whole number above zero';
  static String unitCost(bool ar) => ar ? 'تكلفة الوحدة' : 'Unit cost';
  static String unitCostInvalid(bool ar) =>
      ar ? 'أدخل تكلفة صحيحة' : 'Enter a valid cost';
  static String averageCostNote(bool ar) => ar
      ? 'الصرف يُحتسب بمتوسط التكلفة الحالي.'
      : 'Issues are costed at the current average cost.';
  static String available(bool ar, String quantity) =>
      ar ? 'المتوفر في المستودع: $quantity' : 'In this warehouse: $quantity';
  static String availableTotal(bool ar, String quantity) =>
      ar ? 'إجمالي الرصيد: $quantity' : 'Total on hand: $quantity';
  static String exceeds(bool ar) => ar
      ? 'الكمية أكبر من المتوفر في المستودع'
      : 'More than the warehouse holds';
  static String done(bool ar) => ar ? 'تم' : 'Done';
  static String saveAndAddAnother(bool ar) =>
      ar ? 'حفظ وإضافة آخر' : 'Save & add another';
  static String itemsCount(bool ar) => ar ? 'عدد الأصناف' : 'Items';
  static String totalQuantity(bool ar) => ar ? 'إجمالي الكمية' : 'Total quantity';
  static String totalValue(bool ar) => ar ? 'إجمالي القيمة' : 'Total value';
  static String valueEstimate(bool ar) => ar
      ? 'القيمة تقديرية؛ الخادم يحتسب التكلفة النهائية عند الحفظ.'
      : 'Estimate only — the server books the final cost when you save.';
  /// "n items" in Arabic, with the dual and the count agreement Arabic
  /// readers expect (صنف واحد، صنفان، ٣ أصناف، ١١ صنفًا).
  static String _arItems(int n) {
    if (n == 1) return 'صنف واحد';
    if (n == 2) return 'صنفين';
    if (n >= 3 && n <= 10) return '$n أصناف';
    return '$n صنفًا';
  }

  static String saveIn(bool ar) => ar ? 'تسجيل الإضافة' : 'Record receipt';
  static String saveOut(bool ar) => ar ? 'تسجيل الصرف' : 'Record issue';
  static String saved(bool ar, int lines, {required bool isIn}) => ar
      ? (isIn
          ? 'تمت إضافة ${_arItems(lines)} إلى المخزون.'
          : 'تم صرف ${_arItems(lines)} من المخزون.')
      : (isIn
          ? 'Received $lines ${lines == 1 ? 'item' : 'items'} into stock.'
          : 'Issued $lines ${lines == 1 ? 'item' : 'items'} from stock.');
  static String partiallySaved(bool ar, int saved) => ar
      ? 'تم تسجيل ${_arItems(saved)}. صحّح الصنف '
          'المميّز ثم أعد الحفظ؛ لن يتكرر ما سُجّل.'
      : '$saved ${saved == 1 ? 'item was' : 'items were'} recorded. Fix the '
          'highlighted item and save again; nothing recorded is repeated.';
  static String insufficientStock(bool ar) =>
      ar ? 'الرصيد غير كافٍ في المستودع.' : 'Not enough stock in the warehouse.';
  static String notAllowed(bool ar) => ar ? 'غير مسموح' : 'Not allowed';
  static String notAllowedStock(bool ar) => ar
      ? 'لا تملك صلاحية تسجيل حركات المخزون.'
      : 'You are not allowed to record stock movements.';
  static String servicesExcluded(bool ar) => ar
      ? 'الخدمات لا تُخزَّن، لذلك لا تظهر هنا.'
      : 'Services are not stocked, so they are not listed.';

  // Register
  static String registerSubtitle(bool ar) => ar
      ? 'كل ما دخل وخرج من المستودعات'
      : 'Everything that came in and went out';
  static String noMovements(bool ar) =>
      ar ? 'لا توجد حركات بعد' : 'No movements yet';
  static String noMovementsHint(bool ar) => ar
      ? 'سجّل إضافة أو صرف مخزون لتظهر هنا.'
      : 'Record a receipt or an issue to see it here.';
  static String by(bool ar, String name) => ar ? 'بواسطة $name' : 'by $name';

  // Product detail
  static String onHand(bool ar) => ar ? 'الرصيد الحالي' : 'On hand';
  static String reorderAt(bool ar) => ar ? 'حد إعادة الطلب' : 'Reorder point';
  static String averageCost(bool ar) => ar ? 'متوسط التكلفة' : 'Average cost';
  static String sellingPrice(bool ar) => ar ? 'سعر البيع' : 'Selling price';
  static String stockAtCost(bool ar) =>
      ar ? 'قيمة المخزون بالتكلفة' : 'Stock at cost';
  static String margin(bool ar) => ar ? 'هامش الربح' : 'Margin';
  static String byWarehouse(bool ar) =>
      ar ? 'الرصيد حسب المستودع' : 'Stock by warehouse';
  static String noSplit(bool ar) => ar
      ? 'لا يوجد رصيد في أي مستودع.'
      : 'No stock in any warehouse.';
  static String recentMovements(bool ar) =>
      ar ? 'آخر الحركات' : 'Recent movements';
  static String serviceNote(bool ar) => ar
      ? 'هذا الصنف خدمة: يُباع ولا يُخزَّن.'
      : 'This item is a service: sold, never stocked.';

  // Product composer
  static String productSubtitle(bool ar) => ar
      ? 'بيانات الصنف كما في لوحة الإدارة، مع رصيد افتتاحي اختياري.'
      : 'The product as in the back office, with an optional opening balance.';
  static String stepIdentity(bool ar) => ar ? 'بيانات الصنف' : 'Product details';
  static String stepPricing(bool ar) => ar ? 'التسعير' : 'Pricing';
  static String stepStock(bool ar) => ar ? 'المخزون' : 'Stock';
  static String isService(bool ar) =>
      ar ? 'خدمة (لا تُخزَّن)' : 'Service (not stocked)';
  static String isServiceHint(bool ar) => ar
      ? 'مثل الإشراف أو تأجير المعدات: تُباع بدون رصيد.'
      : 'Like supervision or equipment hire: sold with no stock.';
  static String unit(bool ar) => ar ? 'وحدة القياس' : 'Unit of measure';
  static String openingQuantity(bool ar) =>
      ar ? 'الرصيد الافتتاحي (اختياري)' : 'Opening quantity (optional)';
  static String openingWarehouse(bool ar) =>
      ar ? 'مستودع الرصيد الافتتاحي' : 'Opening stock warehouse';
  static String openingNote(bool ar) => ar
      ? 'يُسجَّل كحركة إضافة بتكلفة الصنف.'
      : 'Recorded as a receipt at the cost price.';
  static String openingReference(bool ar) => ar ? 'رصيد افتتاحي' : 'Opening balance';
  static String priceBelowCost(bool ar) => ar
      ? 'تنبيه: سعر البيع أقل من التكلفة.'
      : 'Warning: the selling price is below cost.';
  static String productSaved(bool ar) =>
      ar ? 'تم حفظ الصنف.' : 'Product saved.';
  static String productSavedOpeningFailed(bool ar) => ar
      ? 'تم حفظ الصنف، لكن تعذّر تسجيل الرصيد الافتتاحي. أعد المحاولة.'
      : 'The product was saved, but the opening stock could not be recorded. '
          'Try again.';
  static String notAllowedProduct(bool ar) => ar
      ? 'لا تملك صلاحية إضافة أصناف.'
      : 'You are not allowed to add products.';
}
