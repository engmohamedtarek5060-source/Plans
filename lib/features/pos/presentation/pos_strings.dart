/// Bilingual copy for the point of sale, kept with the feature.
abstract final class PosStrings {
  static String title(bool isArabic) => isArabic ? 'نقاط البيع' : 'Point of sale';
  static String subtitle(bool isArabic) => isArabic
      ? 'بيع سريع نقدًا أو بالبطاقة'
      : 'Quick cash and card sales';

  static String searchHint(bool isArabic) => isArabic
      ? 'ابحث بالاسم أو امسح الباركود / SKU'
      : 'Search by name, or scan a barcode / SKU';
  static String allCategories(bool isArabic) => isArabic ? 'الكل' : 'All';
  static String inStock(bool isArabic, int count) =>
      isArabic ? 'المتوفر: $count' : '$count in stock';
  static String outOfStock(bool isArabic) =>
      isArabic ? 'نفد من المخزون' : 'Out of stock';
  static String noProductsTitle(bool isArabic) =>
      isArabic ? 'لا توجد منتجات مطابقة' : 'No matching products';
  static String noProductsSubtitle(bool isArabic) => isArabic
      ? 'جرّب كلمة بحث أخرى أو صنفًا آخر.'
      : 'Try another search or category.';
  static String codeNotFound(bool isArabic, String code) => isArabic
      ? 'لا يوجد منتج بالرمز «$code».'
      : 'No product with code "$code".';
  static String stockLimitReached(bool isArabic) => isArabic
      ? 'وصلت للكمية المتوفرة في المخزون.'
      : 'That is all the stock there is.';

  static String cart(bool isArabic) => isArabic ? 'السلة' : 'Cart';
  static String items(bool isArabic, int count) =>
      isArabic ? 'القطع: $count' : (count == 1 ? '1 item' : '$count items');
  static String emptyCartTitle(bool isArabic) =>
      isArabic ? 'السلة فارغة' : 'The cart is empty';
  static String emptyCartSubtitle(bool isArabic) => isArabic
      ? 'اضغط على أي منتج لإضافته.'
      : 'Tap a product to add it.';
  static String clearCart(bool isArabic) => isArabic ? 'تفريغ' : 'Clear';
  static String clearCartTitle(bool isArabic) =>
      isArabic ? 'تفريغ السلة؟' : 'Clear the cart?';
  static String clearCartBody(bool isArabic) => isArabic
      ? 'سيتم حذف كل المنتجات من السلة.'
      : 'Every item will be removed from the cart.';
  static String discardSaleTitle(bool isArabic) =>
      isArabic ? 'إلغاء عملية البيع؟' : 'Discard this sale?';
  static String discardSaleBody(bool isArabic) => isArabic
      ? 'السلة فيها منتجات لم يتم دفعها بعد.'
      : 'The cart has items that have not been paid for.';
  static String discard(bool isArabic) => isArabic ? 'إلغاء البيع' : 'Discard';
  static String keep(bool isArabic) => isArabic ? 'متابعة البيع' : 'Keep selling';
  static String remove(bool isArabic) => isArabic ? 'حذف' : 'Remove';
  static String available(bool isArabic, int count) =>
      isArabic ? 'المتوفر $count فقط' : 'Only $count available';

  static String subtotal(bool isArabic) =>
      isArabic ? 'المجموع قبل الضريبة' : 'Subtotal';
  static String discount(bool isArabic) => isArabic ? 'الخصم' : 'Discount';
  static String addDiscount(bool isArabic) =>
      isArabic ? 'إضافة خصم' : 'Add a discount';
  static String vat(bool isArabic) =>
      isArabic ? 'ضريبة القيمة المضافة 15%' : 'VAT 15%';
  static String total(bool isArabic) => isArabic ? 'الإجمالي' : 'Total';
  static String pay(bool isArabic) => isArabic ? 'الدفع' : 'Pay';
  static String viewCart(bool isArabic) => isArabic ? 'السلة' : 'Cart';

  static String discountTitle(bool isArabic) =>
      isArabic ? 'خصم على الفاتورة' : 'Sale discount';
  static String discountAmount(bool isArabic) =>
      isArabic ? 'مبلغ (ر.س)' : 'Amount (SAR)';
  static String discountPercent(bool isArabic) =>
      isArabic ? 'نسبة %' : 'Percent %';
  static String discountValue(bool isArabic) =>
      isArabic ? 'قيمة الخصم' : 'Discount';
  static String discountInvalid(bool isArabic) =>
      isArabic ? 'أدخل رقمًا صحيحًا.' : 'Enter a valid number.';
  static String discountOverPercent(bool isArabic) =>
      isArabic ? 'النسبة لا تتجاوز 100%.' : 'At most 100 %.';
  static String discountOverSubtotal(bool isArabic) => isArabic
      ? 'الخصم لا يتجاوز قيمة السلة.'
      : 'Cannot exceed the cart value.';
  static String removeDiscount(bool isArabic) =>
      isArabic ? 'إزالة الخصم' : 'Remove discount';
  static String apply(bool isArabic) => isArabic ? 'تطبيق' : 'Apply';

  static String checkoutTitle(bool isArabic) =>
      isArabic ? 'الدفع' : 'Payment';
  static String amountDue(bool isArabic) =>
      isArabic ? 'المبلغ المطلوب' : 'Amount due';
  static String cashReceived(bool isArabic) =>
      isArabic ? 'المبلغ المستلم' : 'Cash received';
  static String change(bool isArabic) =>
      isArabic ? 'الباقي للعميل' : 'Change due';
  static String shortBy(bool isArabic) =>
      isArabic ? 'المبلغ ناقص' : 'Short by';
  static String exact(bool isArabic) => isArabic ? 'المبلغ بالضبط' : 'Exact';
  static String cardHint(bool isArabic) => isArabic
      ? 'سيتم خصم الإجمالي بالضبط من البطاقة.'
      : 'The card is charged the exact total.';
  static String confirmPayment(bool isArabic) =>
      isArabic ? 'تأكيد الدفع' : 'Confirm payment';

  static String saleCompleted(bool isArabic) =>
      isArabic ? 'تمت عملية البيع' : 'Sale completed';
  static String simplifiedTaxInvoice(bool isArabic) =>
      isArabic ? 'فاتورة ضريبية مبسطة' : 'Simplified tax invoice';
  static String receiptNo(bool isArabic) =>
      isArabic ? 'رقم الإيصال' : 'Receipt no.';
  static String invoiceNo(bool isArabic) =>
      isArabic ? 'رقم الفاتورة' : 'Invoice no.';
  static String dateTime(bool isArabic) =>
      isArabic ? 'التاريخ والوقت' : 'Date & time';
  static String cashier(bool isArabic) => isArabic ? 'الكاشير' : 'Cashier';
  static String paymentMethod(bool isArabic) =>
      isArabic ? 'طريقة الدفع' : 'Payment method';
  static String paid(bool isArabic) => isArabic ? 'المدفوع' : 'Paid';
  static String newSale(bool isArabic) => isArabic ? 'بيع جديد' : 'New sale';
  static String copyReceipt(bool isArabic) =>
      isArabic ? 'نسخ الإيصال' : 'Copy receipt';
  static String receiptCopied(bool isArabic) =>
      isArabic ? 'تم نسخ الإيصال.' : 'Receipt copied.';
  static String openInvoice(bool isArabic) =>
      isArabic ? 'عرض الفاتورة' : 'Open invoice';
  static String thankYou(bool isArabic) =>
      isArabic ? 'شكرًا لتسوقكم معنا' : 'Thank you for shopping with us';

  static String todaySales(bool isArabic) =>
      isArabic ? 'مبيعات اليوم' : "Today's sales";
  static String todaySummary(bool isArabic, int count, String total) =>
      isArabic ? '$count عملية · $total' : '$count sales · $total';
  static String noSalesToday(bool isArabic) =>
      isArabic ? 'لا توجد مبيعات اليوم بعد' : 'No sales yet today';
  static String noSalesTodaySubtitle(bool isArabic) => isArabic
      ? 'أول عملية بيع ستظهر هنا.'
      : 'The first sale of the day will show here.';
  static String refresh(bool isArabic) => isArabic ? 'تحديث' : 'Refresh';

  static String insufficientStock(bool isArabic) => isArabic
      ? 'الكمية المطلوبة من أحد المنتجات لم تعد متوفرة. تم تحديث المخزون، راجع السلة.'
      : 'An item is no longer in stock in that quantity. Stock was refreshed; '
          'check the cart.';
  static String priceChanged(bool isArabic) => isArabic
      ? 'تغيّر سعر أحد المنتجات. تم تحديث الأسعار، راجع الإجمالي قبل الدفع.'
      : 'A price changed. Prices were refreshed; check the total before '
          'paying.';
}
