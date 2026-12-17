/// Centralized bilingual strings for the ERP app.
abstract final class AppStrings {
  // App
  static String appName(bool isArabic) => isArabic ? 'Plans ERP' : 'Plans ERP';
  static String splashTagline(bool isArabic) => isArabic
      ? 'إدارة أعمالك بذكاء وسلاسة'
      : 'Smart business management, made simple';

  // Navigation
  static String navDashboard(bool isArabic) => isArabic ? 'الرئيسية' : 'Home';
  static String navSales(bool isArabic) => isArabic ? 'المبيعات' : 'Sales';
  static String navInventory(bool isArabic) =>
      isArabic ? 'المخزون' : 'Inventory';
  static String navTreasury(bool isArabic) => isArabic ? 'الخزينة' : 'Treasury';
  static String navMore(bool isArabic) => isArabic ? 'المزيد' : 'More';

  // Dashboard
  static String greeting(bool isArabic) => isArabic ? 'مرحباً' : 'Welcome back';
  static String dashboardTitle(bool isArabic) =>
      isArabic ? 'لوحة التحكم' : 'Dashboard';
  static String revenue(bool isArabic) => isArabic ? 'الإيرادات' : 'Revenue';
  static String expenses(bool isArabic) => isArabic ? 'المصروفات' : 'Expenses';
  static String balance(bool isArabic) => isArabic ? 'الرصيد' : 'Balance';
  static String quickActions(bool isArabic) =>
      isArabic ? 'إجراءات سريعة' : 'Quick Actions';
  static String recentActivity(bool isArabic) =>
      isArabic ? 'النشاط الأخير' : 'Recent Activity';
  static String overview(bool isArabic) => isArabic ? 'نظرة عامة' : 'Overview';
  static String thisMonth(bool isArabic) =>
      isArabic ? 'هذا الشهر' : 'This month';

  // Sales
  static String salesTitle(bool isArabic) => isArabic ? 'المبيعات' : 'Sales';
  static String invoices(bool isArabic) => isArabic ? 'الفواتير' : 'Invoices';
  static String customers(bool isArabic) => isArabic ? 'العملاء' : 'Customers';
  static String newInvoice(bool isArabic) =>
      isArabic ? 'فاتورة جديدة' : 'New Invoice';
  static String paid(bool isArabic) => isArabic ? 'مدفوعة' : 'Paid';
  static String pending(bool isArabic) => isArabic ? 'معلقة' : 'Pending';
  static String overdue(bool isArabic) => isArabic ? 'متأخرة' : 'Overdue';
  static String invoiceDocument(bool isArabic) =>
      isArabic ? 'فاتورة' : 'Invoice';
  static String invoiceItems(bool isArabic) =>
      isArabic ? '{count} بنود' : '{count} items';
  static String billTo(bool isArabic) => isArabic ? 'فاتورة إلى' : 'Bill to';
  static String issueDate(bool isArabic) =>
      isArabic ? 'تاريخ الإصدار' : 'Issue date';
  static String dueDate(bool isArabic) =>
      isArabic ? 'تاريخ الاستحقاق' : 'Due date';
  static String invoiceItemsSection(bool isArabic) =>
      isArabic ? 'البنود' : 'Items';
  static String subtotal(bool isArabic) =>
      isArabic ? 'المجموع الفرعي' : 'Subtotal';
  static String discount(bool isArabic) => isArabic ? 'الخصم' : 'Discount';
  static String vat(bool isArabic) => isArabic ? 'الضريبة' : 'VAT';
  static String total(bool isArabic) => isArabic ? 'الإجمالي' : 'Total';
  static String amountPaid(bool isArabic) => isArabic ? 'المدفوع' : 'Paid';
  static String balanceDue(bool isArabic) =>
      isArabic ? 'المتبقي' : 'Balance due';
  static String notes(bool isArabic) => isArabic ? 'ملاحظات' : 'Notes';
  static String customer(bool isArabic) => isArabic ? 'العميل' : 'Customer';

  // Inventory
  static String inventoryTitle(bool isArabic) =>
      isArabic ? 'المخزون' : 'Inventory';
  static String totalProducts(bool isArabic) =>
      isArabic ? 'إجمالي المنتجات' : 'Total Products';
  static String lowStock(bool isArabic) =>
      isArabic ? 'مخزون منخفض' : 'Low Stock';
  static String stockValue(bool isArabic) =>
      isArabic ? 'قيمة المخزون' : 'Stock Value';

  // Expenses
  static String expensesTitle(bool isArabic) =>
      isArabic ? 'المصروفات' : 'Expenses';
  static String addExpense(bool isArabic) =>
      isArabic ? 'إضافة مصروف' : 'Add Expense';
  static String totalExpenses(bool isArabic) =>
      isArabic ? 'إجمالي المصروفات' : 'Total Expenses';

  // Add expense
  static String addExpenseTitle(bool isArabic) =>
      isArabic ? 'إضافة مصروف' : 'Add expense';
  static String addExpenseSubtitle(bool isArabic) => isArabic
      ? 'سجّل مطالبة مصروف لأحد الموظفين'
      : 'Record an expense claim for an employee';
  static String employee(bool isArabic) => isArabic ? 'الموظف' : 'Employee';
  static String employeeRequired(bool isArabic) =>
      isArabic ? 'اختر الموظف' : 'Select an employee';
  static String noEmployeesTitle(bool isArabic) =>
      isArabic ? 'لا يوجد موظفون' : 'No employees yet';
  static String noEmployeesSubtitle(bool isArabic) => isArabic
      ? 'تُسجَّل المصروفات على موظف. أضف موظفًا أولاً من نظام الموارد البشرية.'
      : 'An expense is claimed by an employee. Add one in HR first.';
  static String expenseCategory(bool isArabic) =>
      isArabic ? 'نوع المصروف' : 'Category';
  static String expenseCategoryRequired(bool isArabic) =>
      isArabic ? 'اختر نوع المصروف' : 'Select a category';
  static String expenseDate(bool isArabic) => isArabic ? 'التاريخ' : 'Date';
  static String amount(bool isArabic) => isArabic ? 'المبلغ' : 'Amount';
  static String amountRequired(bool isArabic) => isArabic
      ? 'أدخل مبلغًا أكبر من صفر'
      : 'Enter an amount greater than zero';
  static String description(bool isArabic) =>
      isArabic ? 'الوصف' : 'Description';
  static String descriptionRequired(bool isArabic) =>
      isArabic ? 'أدخل وصفًا (حرفان على الأقل)' : 'Enter a description';
  static String saveExpense(bool isArabic) =>
      isArabic ? 'حفظ المصروف' : 'Save expense';
  static String expenseCreated(bool isArabic) =>
      isArabic ? 'تم حفظ المصروف' : 'Expense saved';

  // Add product
  static String addProduct(bool isArabic) =>
      isArabic ? 'إضافة منتج' : 'Add product';
  static String addProductSubtitle(bool isArabic) => isArabic
      ? 'أضف منتجًا جديدًا إلى المخزون'
      : 'Add a new product to your inventory';
  static String productName(bool isArabic) =>
      isArabic ? 'اسم المنتج' : 'Product name';
  static String productNameRequired(bool isArabic) =>
      isArabic ? 'أدخل اسم المنتج (حرفان على الأقل)' : 'Enter a product name';
  static String productNameAr(bool isArabic) =>
      isArabic ? 'الاسم بالعربية (اختياري)' : 'Arabic name (optional)';
  static String productCategory(bool isArabic) =>
      isArabic ? 'التصنيف' : 'Category';
  static String productCategoryRequired(bool isArabic) =>
      isArabic ? 'أدخل التصنيف' : 'Enter a category';
  static String sku(bool isArabic) =>
      isArabic ? 'رمز المنتج (اختياري)' : 'SKU (optional)';
  static String costPrice(bool isArabic) =>
      isArabic ? 'سعر التكلفة' : 'Cost price';
  static String sellingPrice(bool isArabic) =>
      isArabic ? 'سعر البيع' : 'Selling price';
  static String priceRequired(bool isArabic) =>
      isArabic ? 'أدخل سعرًا صحيحًا' : 'Enter a valid price';
  static String unitOfMeasure(bool isArabic) =>
      isArabic ? 'وحدة القياس (اختياري)' : 'Unit of measure (optional)';
  static String reorderPoint(bool isArabic) =>
      isArabic ? 'حد إعادة الطلب (اختياري)' : 'Reorder point (optional)';
  static String wholeNumberRequired(bool isArabic) =>
      isArabic ? 'أدخل رقمًا صحيحًا' : 'Enter a whole number';
  static String saveProduct(bool isArabic) =>
      isArabic ? 'حفظ المنتج' : 'Save product';
  static String productCreated(bool isArabic) =>
      isArabic ? 'تم حفظ المنتج' : 'Product saved';

  // Common
  static String search(bool isArabic) => isArabic ? 'بحث...' : 'Search...';
  static String cancel(bool isArabic) => isArabic ? 'إلغاء' : 'Cancel';
  static String loading(bool isArabic) => isArabic ? 'جاري التحميل' : 'Loading';
  static String retry(bool isArabic) => isArabic ? 'إعادة المحاولة' : 'Retry';
  static String emptyTitle(bool isArabic) =>
      isArabic ? 'لا توجد بيانات' : 'No data yet';
  static String emptySubtitle(bool isArabic) =>
      isArabic ? 'ستظهر البيانات هنا عند توفرها' : 'Data will appear here';
  static String errorTitle(bool isArabic) =>
      isArabic ? 'حدث خطأ' : 'Something went wrong';
  static String theme(bool isArabic) => isArabic ? 'المظهر' : 'Appearance';
  static String language(bool isArabic) => isArabic ? 'اللغة' : 'Language';
  static String darkMode(bool isArabic) =>
      isArabic ? 'الوضع الداكن' : 'Dark mode';
  static String lightMode(bool isArabic) =>
      isArabic ? 'الوضع الفاتح' : 'Light mode';
  static String systemMode(bool isArabic) => isArabic ? 'تلقائي' : 'System';
  static String settings(bool isArabic) => isArabic ? 'الإعدادات' : 'Settings';
  static String viewAll(bool isArabic) => isArabic ? 'عرض الكل' : 'View all';

  // Auth
  static String loginTitle(bool isArabic) =>
      isArabic ? 'تسجيل الدخول' : 'Sign in';
  static String loginSubtitle(bool isArabic) => isArabic
      ? 'أدخل بياناتك للوصول إلى حسابك'
      : 'Enter your credentials to access your account';
  static String email(bool isArabic) =>
      isArabic ? 'البريد الإلكتروني' : 'Email';
  static String password(bool isArabic) =>
      isArabic ? 'كلمة المرور' : 'Password';
  static String forgotPassword(bool isArabic) =>
      isArabic ? 'نسيت كلمة المرور؟' : 'Forgot password?';
  static String signIn(bool isArabic) => isArabic ? 'دخول' : 'Sign in';
  static String noAccount(bool isArabic) =>
      isArabic ? 'ليس لديك حساب؟' : "Don't have an account?";
  static String signUp(bool isArabic) => isArabic ? 'إنشاء حساب' : 'Sign up';
  static String emailRequired(bool isArabic) =>
      isArabic ? 'أدخل البريد الإلكتروني' : 'Enter your email';
  static String emailInvalid(bool isArabic) =>
      isArabic ? 'بريد إلكتروني غير صالح' : 'Enter a valid email address';
  static String passwordRequired(bool isArabic) =>
      isArabic ? 'أدخل كلمة المرور' : 'Enter your password';
  static String passwordTooShort(bool isArabic, int min) => isArabic
      ? 'كلمة المرور يجب أن تكون $min أحرف على الأقل'
      : 'Password must be at least $min characters';
  /// The sign-in rule ("at least 8 letters or digits"), worded the way the
  /// login screen states it.
  static String loginPasswordTooShort(bool isArabic, int min) => isArabic
      ? 'كلمة المرور يجب ألا تقل عن $min أحرف أو أرقام'
      : 'Password must be at least $min letters or digits';

  /// [domain] without the `@`. The LRM keeps "@" attached to the domain when
  /// the sentence is laid out right-to-left.
  static String emailMustUseDomain(bool isArabic, String domain) => isArabic
      ? 'يجب أن ينتهي البريد الإلكتروني بـ ‎@$domain'
      : 'Use an email address ending in @$domain';

  /// Under the login form in local mode, so nobody has to guess the rule.
  static String loginRuleHint(bool isArabic, String domain, int min) =>
      isArabic
          ? 'ادخل بأي بريد ‎@$domain وكلمة مرور لا تقل عن $min أحرف أو أرقام.'
          : 'Sign in with any @$domain address and a password of at least '
              '$min letters or digits.';
  static String passwordNeedsLettersAndNumbers(bool isArabic) => isArabic
      ? 'يجب أن تحتوي كلمة المرور على أحرف وأرقام'
      : 'Password must contain letters and numbers';
  static String confirmPasswordRequired(bool isArabic) =>
      isArabic ? 'أعد إدخال كلمة المرور' : 'Re-enter your password';
  static String passwordsDoNotMatch(bool isArabic) =>
      isArabic ? 'كلمتا المرور غير متطابقتين' : 'Passwords do not match';
  static String nameRequired(bool isArabic) =>
      isArabic ? 'أدخل اسمك' : 'Enter your name';
  static String nameCannotBeNumbersOnly(bool isArabic) => isArabic
      ? 'يجب أن يحتوي الاسم على حرف واحد على الأقل'
      : 'Name must contain at least one letter';
  static String companyNameRequired(bool isArabic) =>
      isArabic ? 'أدخل اسم الشركة' : 'Enter your company name';

  // Registration
  static String fullName(bool isArabic) =>
      isArabic ? 'الاسم الكامل' : 'Full name';
  static String companyName(bool isArabic) =>
      isArabic ? 'اسم الشركة' : 'Company name';
  static String confirmPassword(bool isArabic) =>
      isArabic ? 'تأكيد كلمة المرور' : 'Confirm password';
  static String registerTitle(bool isArabic) =>
      isArabic ? 'إنشاء حساب شركة' : 'Create a company account';
  static String registerSubtitle(bool isArabic) => isArabic
      ? 'أنشئ شركتك وابدأ الإدارة'
      : 'Set up your company and start managing it';
  static String createAccount(bool isArabic) =>
      isArabic ? 'إنشاء الحساب' : 'Create account';
  static String haveAccount(bool isArabic) =>
      isArabic ? 'لديك حساب بالفعل؟' : 'Already have an account?';
  static String emailAlreadyRegistered(bool isArabic) => isArabic
      ? 'هذا البريد الإلكتروني مسجل بالفعل. سجّل الدخول بدلاً من ذلك.'
      : 'That email is already registered. Sign in instead.';

  /// Shown to the client role, which has no self-registration path: client
  /// access is provisioned by the company the client buys from.
  static String clientAccountsProvisioned(bool isArabic) => isArabic
      ? 'يتم إنشاء حسابات العملاء من قبل الشركة. تواصل معها للحصول على صلاحية الدخول.'
      : 'Client accounts are created by your company. Contact them for access.';
  static String invalidCredentials(bool isArabic) => isArabic
      ? 'البريد الإلكتروني أو كلمة المرور غير صحيحة'
      : 'Invalid email or password';
  static String sessionExpired(bool isArabic) => isArabic
      ? 'انتهت جلستك. يرجى تسجيل الدخول مرة أخرى'
      : 'Your session expired. Please log in again';
  static String logout(bool isArabic) => isArabic ? 'تسجيل الخروج' : 'Log out';
  static String pressBackAgainToExit(bool isArabic) =>
      isArabic ? 'اضغط رجوع مرة أخرى للخروج' : 'Press back again to exit';
  static String resetPassword(bool isArabic) =>
      isArabic ? 'إعادة تعيين كلمة المرور' : 'Reset password';
  static String resetPasswordHint(bool isArabic) => isArabic
      ? 'أدخل بريدك الإلكتروني وسنرسل لك رابط إعادة التعيين'
      : "Enter your email and we'll send you a reset link";
  static String sendResetLink(bool isArabic) =>
      isArabic ? 'إرسال الرابط' : 'Send reset link';
  static String backToLogin(bool isArabic) =>
      isArabic ? 'العودة لتسجيل الدخول' : 'Back to sign in';

  // Role selection
  static String chooseRoleTitle(bool isArabic) =>
      isArabic ? 'كيف ستستخدم التطبيق؟' : 'How will you use the app?';
  static String chooseRoleSubtitle(bool isArabic) => isArabic
      ? 'اختر نوع حسابك للمتابعة'
      : 'Choose your account type to continue';
  static String roleClient(bool isArabic) => isArabic ? 'عميل' : 'Client';
  static String roleClientDescription(bool isArabic) =>
      isArabic ? 'تابع طلباتك وفواتيرك' : 'Follow your orders and invoices';
  static String roleCompany(bool isArabic) =>
      isArabic ? 'صاحب شركة' : 'Company Owner';
  static String roleCompanyDescription(bool isArabic) => isArabic
      ? 'إدارة المبيعات والمخزون والخزينة'
      : 'Manage sales, inventory and treasury';
  static String continueLabel(bool isArabic) =>
      isArabic ? 'متابعة' : 'Continue';
  static String selected(bool isArabic) => isArabic ? 'محدد' : 'Selected';
  static String roleSaveFailed(bool isArabic) => isArabic
      ? 'تعذر حفظ اختيارك. حاول مرة أخرى'
      : "Couldn't save your choice. Please try again";
  static String switchRole(bool isArabic) =>
      isArabic ? 'تغيير نوع الحساب' : 'Switch account type';

  // Client
  static String clientHomeTitle(bool isArabic) =>
      isArabic ? 'بوابة العميل' : 'Client Portal';
  static String clientHomeEmptyTitle(bool isArabic) =>
      isArabic ? 'لا توجد طلبات بعد' : 'Nothing here yet';
  static String clientHomeEmptySubtitle(bool isArabic) => isArabic
      ? 'ستظهر طلباتك وفواتيرك هنا فور توفرها'
      : 'Your orders and invoices will appear here';

  // Unsupported role
  static String unsupportedRoleTitle(bool isArabic) =>
      isArabic ? 'نوع الحساب غير مدعوم' : 'Account type not supported';
  static String unsupportedRoleBody(bool isArabic, String role) => isArabic
      ? 'صلاحية حسابك ($role) غير مدعومة في هذا الإصدار من التطبيق. حدّث التطبيق أو تواصل مع مدير النظام.'
      : 'Your account role ($role) is not supported by this version of the '
          'app. Update the app or contact your administrator.';

  // Two-factor sign-in
  static String twoFactorTitle(bool isArabic) =>
      isArabic ? 'التحقق بخطوتين' : 'Two-step verification';
  static String twoFactorHint(bool isArabic) => isArabic
      ? 'أدخل الرمز المكوّن من 6 أرقام من تطبيق المصادقة، أو رمزًا احتياطيًا'
      : 'Enter the 6-digit code from your authenticator app, or a backup code';
  static String twoFactorCodeLabel(bool isArabic) =>
      isArabic ? 'رمز التحقق' : 'Verification code';
  static String twoFactorInvalid(bool isArabic) =>
      isArabic ? 'رمز التحقق غير صحيح' : 'That code is not valid';
  static String twoFactorCodeRequired(bool isArabic) => isArabic
      ? 'الرمز يتكوّن من 6 إلى 12 خانة'
      : 'The code is 6 to 12 characters';
  static String verify(bool isArabic) => isArabic ? 'تحقق' : 'Verify';
  static String backToSignIn(bool isArabic) =>
      isArabic ? 'العودة لتسجيل الدخول' : 'Back to sign in';

  // Rate limit
  static String tooManyAttempts(bool isArabic) => isArabic
      ? 'محاولات كثيرة. انتظر دقيقة ثم حاول مرة أخرى'
      : 'Too many attempts. Wait a minute and try again';

  // Password reset (no self-service endpoint on the backend)
  static String passwordResetByAdmin(bool isArabic) => isArabic
      ? 'إعادة تعيين كلمة المرور تتم عن طريق مدير النظام في شركتك. تواصل معه ليرسل لك كلمة مرور جديدة.'
      : 'Passwords are reset by your company administrator. Contact them to '
          'get a new password.';

  // Logout confirmation
  static String logoutConfirmTitle(bool isArabic) =>
      isArabic ? 'تسجيل الخروج؟' : 'Sign out?';
  static String logoutConfirmBody(bool isArabic) => isArabic
      ? 'ستحتاج لتسجيل الدخول مرة أخرى لاستخدام التطبيق'
      : "You'll need to sign in again to use the app";
}
