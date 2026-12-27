class AppStrings {
  static bool isArabic = true;

  static void setLocale(String code) {
    isArabic = code.toLowerCase() != 'en';
  }

  static String t(String ar, String en) => isArabic ? ar : en;

  // Navigation
  static const String appTitle = 'DoneExpress';
  static String get dashboard => isArabic ? 'لوحة التحكم' : 'Dashboard';
  static String get shipments => isArabic ? 'سجل الشحنات' : 'Shipments';
  static String get newShipment => isArabic ? 'إنشاء شحنة' : 'New Shipment';
  static String get tracking => isArabic ? 'تتبع الشحنات' : 'Tracking';
  static String get calculator => isArabic ? 'حاسبة التكلفة' : 'Cost Calculator';
  static String get contract => isArabic ? 'العقد والأسعار' : 'Contract & Rates';
  static String get financials => isArabic ? 'كشف الحساب' : 'Financials';
  static String get addresses => isArabic ? 'دفتر العناوين' : 'Address Book';
  static String get settings => isArabic ? 'الإعدادات' : 'Settings';
  static String get logout => isArabic ? 'تسجيل الخروج' : 'Logout';

  // Common
  static String get searchPlaceholder => isArabic
      ? 'بحث وتتبع برقم البوليصة أو الهاتف...'
      : 'Search & track by waybill or phone...';
  static String get sar => isArabic ? 'ر.س' : 'SAR';
  static String get kg => isArabic ? 'كجم' : 'kg';
  static String get retry => isArabic ? 'إعادة المحاولة' : 'Retry';
  static String get save => isArabic ? 'حفظ' : 'Save';
  static String get cancel => isArabic ? 'إلغاء' : 'Cancel';
  static String get next => isArabic ? 'التالي' : 'Next';
  static String get previous => isArabic ? 'السابق' : 'Previous';
  static String get confirm => isArabic ? 'تأكيد' : 'Confirm';
  static String get loading => isArabic ? 'جاري التحميل...' : 'Loading...';
  static String get noData => isArabic ? 'لا توجد بيانات متاحة' : 'No data available';
  static String get copySuccess =>
      isArabic ? 'تم النسخ إلى الحافظة' : 'Copied to clipboard';

  // Auth
  static String get loginTitle =>
      isArabic ? 'تسجيل الدخول لبوابة الشحن' : 'Sign in to Shipping Portal';
  static String get loginSubtitle => isArabic
      ? 'أدخل بيانات حساب المتجر للمتابعة'
      : 'Enter your store account credentials to continue';
  static String get username =>
      isArabic ? 'اسم المستخدم / البريد' : 'Username / Email';
  static String get password => isArabic ? 'كلمة المرور' : 'Password';
  static String get dbName => isArabic ? 'قاعدة البيانات' : 'Database';
  static String get loginBtn => isArabic ? 'تسجيل الدخول' : 'Sign In';
  static String get loginError => isArabic
      ? 'فشل تسجيل الدخول، يرجى التأكد من البيانات'
      : 'Login failed, please check your credentials';

  // Dashboard
  static String get welcomeBack => isArabic ? 'مرحباً بك،' : 'Welcome back,';
  static String get activeContract =>
      isArabic ? 'عقد تجاري ساري' : 'Active Commercial Contract';
  static String get totalShipments =>
      isArabic ? 'إجمالي الشحنات' : 'Total Shipments';
  static String get inTransit => isArabic ? 'شحنات في الطريق' : 'In Transit';
  static String get delivered => isArabic ? 'تم التسليم بنجاح' : 'Delivered';
  static String get returned => isArabic ? 'شحنات مرتجعة' : 'Returned';
  static String get codCollected =>
      isArabic ? 'مبالغ تم تحصيلها' : 'COD Collected';
  static String get codPending =>
      isArabic ? 'مبالغ قيد التحصيل' : 'COD Pending';
  static String get recentShipments =>
      isArabic ? 'أحدث الشحنات' : 'Recent Shipments';
  static String get viewAll => isArabic ? 'عرض الكل' : 'View All';

  // Shipments Filter
  static String get tabAll => isArabic ? 'كافة الشحنات' : 'All Shipments';
  static String get tabInTransit => isArabic ? 'في الطريق' : 'In Transit';
  static String get tabDelivered => isArabic ? 'تم التسليم' : 'Delivered';
  static String get tabCreated => isArabic ? 'قيد المعالجة' : 'Processing';
  static String get tabCancelled => isArabic ? 'ملغية' : 'Cancelled';

  // New Shipment Steps
  static String get step1Title =>
      isArabic ? 'المسار والفرع' : 'Route & Branch';
  static String get step2Title =>
      isArabic ? 'بيانات المستلم' : 'Recipient Details';
  static String get step3Title =>
      isArabic ? 'مواصفات الطرد' : 'Package Details';
  static String get step4Title =>
      isArabic ? 'المالية والمراجعة' : 'Financials & Review';

  // Operations / Employee Strings
  static String get opsHub => isArabic ? 'مركز العمليات' : 'Operations Hub';
  static String get opsReceive =>
      isArabic ? 'استلام وبكجات' : 'Receive & Packages';
  static String get opsTrips => isArabic ? 'رحلات النقل' : 'Trips';
  static String get opsLookup => isArabic ? 'استعلام سريع' : 'Quick Lookup';
  static String get opsDelivery =>
      isArabic ? 'تسليم لعميل' : 'Customer Delivery';
  static String get receiveShipment => isArabic
      ? 'استلام الشحنة وتحديد البكج'
      : 'Receive Shipment & Set Package';
  static String get pendingReceipt =>
      isArabic ? 'شحنات قيد الانتظار' : 'Pending Receipt';
  static String get importShipments =>
      isArabic ? 'شحنات استيراد' : 'Import Shipments';
  static String get localShipments =>
      isArabic ? 'شحنات محلية' : 'Local Shipments';
  static String get newTrip =>
      isArabic ? 'إنشاء رحلة نقل جديدة' : 'Create New Trip';
  static String get consolidateTrip =>
      isArabic ? 'تجميع الشحنات في الرحلة' : 'Consolidate Shipments';
  static String get deconsolidateTrip =>
      isArabic ? 'تفكيك ومطابقة الشحنات' : 'Deconsolidate & Match';
  static String get scanBarcode =>
      isArabic ? 'مسح أو إدخال الباركود' : 'Scan or Enter Barcode';
  static String get scanToLoad =>
      isArabic ? 'مسح لتحميل الشحنة بالرحلة' : 'Scan to Load Shipment';
  static String get scanToUnload =>
      isArabic ? 'مسح لتفريغ واستلام الشحنة' : 'Scan to Unload & Receive';
  static String get departTrip => isArabic ? 'انطلاق الرحلة' : 'Depart Trip';
  static String get arriveTrip => isArabic ? 'وصول الرحلة' : 'Arrive Trip';
  static String get closeTrip => isArabic ? 'إغلاق الرحلة' : 'Close Trip';
  static String get deliverHandover =>
      isArabic ? 'تسليم مباشر للعميل' : 'Direct Customer Handover';
  static String get codCollection =>
      isArabic ? 'تحصيل الدفع عند الاستلام' : 'COD Collection';
  static String get packageClassify =>
      isArabic ? 'تصنيف البكج والوزن' : 'Package Class & Weight';

  // Addresses
  static String get addAddress =>
      isArabic ? 'إضافة عنوان جديد' : 'Add New Address';
  static String get editAddress =>
      isArabic ? 'تعديل العنوان' : 'Edit Address';
  static String get deleteAddress =>
      isArabic ? 'حذف العنوان' : 'Delete Address';
  static String get defaultAddress =>
      isArabic ? 'العنوان الافتراضي' : 'Default Address';

  // Calculator
  static String get calculateCost =>
      isArabic ? 'حساب التكلفة' : 'Calculate Cost';
  static String get estimatedCost =>
      isArabic ? 'التكلفة التقديرية' : 'Estimated Cost';
  static String get weight => isArabic ? 'الوزن' : 'Weight';
  static String get fromBranch => isArabic ? 'من فرع' : 'From Branch';
  static String get toBranch => isArabic ? 'إلى فرع' : 'To Branch';

  // Settings
  static String get darkMode =>
      isArabic ? 'الوضع الليلي (Dark Mode)' : 'Dark Mode';
  static String get appLanguage =>
      isArabic ? 'لغة التطبيق' : 'App Language';
  static String get arabicLabel => 'العربية';
  static String get englishLabel => 'English';
}
