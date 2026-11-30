diff --git a/lib/core/app_state.dart b/lib/core/app_state.dart
index ddbc6aa..f43b05d 100644
--- a/lib/core/app_state.dart
+++ b/lib/core/app_state.dart
@@ -42,6 +42,15 @@ class AppState extends ChangeNotifier {
   String profileLevel = 'B1';
   String profileGoal = '';
 
+  /// 'general' | 'teacher' | 'learner'
+  String role = 'general';
+
+  /// Role-specific profile fields (keys such as tSpec, lTarget, gEmail).
+  Map<String, String> pf = {};
+
+  /// Settings preferences (notifications, accessibility, AI, privacy).
+  Map<String, String> prefs = {};
+
   static Future<AppState> load() async {
     final p = await SharedPreferences.getInstance();
     final s = AppState._(p);
@@ -56,6 +65,9 @@ class AppState extends ChangeNotifier {
     profileName = _p.getString('p_name') ?? '';
     profileLevel = _p.getString('p_level') ?? 'B1';
     profileGoal = _p.getString('p_goal') ?? '';
+    role = _p.getString('role') ?? 'general';
+    pf = _readMap('pf');
+    prefs = _readMap('prefs');
 
     final raw = _p.getString('chats');
     if (raw == null) {
@@ -78,8 +90,25 @@ class AppState extends ChangeNotifier {
 
   void _sort() => chats.sort((a, b) => b.updated.compareTo(a.updated));
 
-  void _saveChats() =>
-      _p.setString('chats', jsonEncode(chats.map((c) => c.toJson()).toList()));
+  Map<String, String> _readMap(String key) {
+    final raw = _p.getString(key);
+    if (raw == null) return {};
+    try {
+      return Map<String, String>.from(jsonDecode(raw) as Map);
+    } catch (_) {
+      return {};
+    }
+  }
+
+  void _writeMap(String key, Map<String, String> m) => _p.setString(key, jsonEncode(m));
+
+  void _saveChats() {
+    if (!saveHistory) {
+      _p.setString('chats', '[]');
+      return;
+    }
+    _p.setString('chats', jsonEncode(chats.map((c) => c.toJson()).toList()));
+  }
 
   Chat get current {
     for (final c in chats) {
@@ -150,6 +179,7 @@ class AppState extends ChangeNotifier {
       prompt: t,
       options: meta,
       history: List<Message>.of(chat.messages),
+      preferences: {...pf, ...prefs, 'role': role},
     ));
 
     chat.messages.add(Message(
@@ -209,6 +239,44 @@ class AppState extends ChangeNotifier {
     notifyListeners();
   }
 
+  void saveRoleProfile(String newRole, Map<String, String> data) {
+    role = newRole;
+    pf = {...pf, ...data};
+    _p.setString('role', role);
+    _writeMap('pf', pf);
+    notifyListeners();
+  }
+
+  void setPref(String key, String value) {
+    prefs[key] = value;
+    _writeMap('prefs', prefs);
+    if (key == 'saveHistory') _saveChats();
+    notifyListeners();
+  }
+
+  bool pref(String key, {bool def = false}) =>
+      prefs.containsKey(key) ? prefs[key] == '1' : def;
+
+  bool get saveHistory => pref('saveHistory', def: true);
+  bool get boldText => pref('bold');
+  double get textScale => double.tryParse(prefs['textScale'] ?? '') ?? 1.0;
+
+  /// Clears the local profile, role fields and chats (theme and language stay).
+  void resetProfileAndData() {
+    profileName = '';
+    profileLevel = 'B1';
+    profileGoal = '';
+    role = 'general';
+    pf = {};
+    chats.clear();
+    activeId = null;
+    for (final k in ['p_name', 'p_level', 'p_goal', 'role', 'pf']) {
+      _p.remove(k);
+    }
+    _saveChats();
+    notifyListeners();
+  }
+
   int get messageCount => chats.fold(0, (n, c) => n + c.messages.length);
 
   LearningMode get currentMode => modeById(current.modeId);
diff --git a/lib/core/l10n.dart b/lib/core/l10n.dart
index 273b81e..70389bc 100644
--- a/lib/core/l10n.dart
+++ b/lib/core/l10n.dart
@@ -1,5 +1,7 @@
 import 'package:flutter/material.dart';
 
+import 'l10n_profile.dart';
+
 /// Lightweight localization: English, Persian, Turkish, Arabic, Chinese.
 /// RTL (Persian/Arabic) is handled by Flutter's Directionality via the locale.
 class L {
@@ -21,7 +23,7 @@ class L {
 
   static String t(BuildContext c, String key) {
     final code = Localizations.localeOf(c).languageCode;
-    return _s[code]?[key] ?? _s['en']![key] ?? key;
+    return _s[code]?[key] ?? L2.s[code]?[key] ?? _s['en']![key] ?? L2.s['en']![key] ?? key;
   }
 
   static String mode(BuildContext c, String id) {
diff --git a/lib/core/l10n_profile.dart b/lib/core/l10n_profile.dart
new file mode 100644
index 0000000..5e0f8c4
--- /dev/null
+++ b/lib/core/l10n_profile.dart
@@ -0,0 +1,386 @@
+/// Strings for the role-based Profile and the expanded Settings screens.
+/// Looked up by `L.t` after the main table (see l10n.dart).
+class L2 {
+  static const Map<String, Map<String, String>> s = {
+    'en': {
+      'role': 'Role',
+      'roleTeacher': 'Teacher',
+      'roleLearner': 'Learner',
+      'roleGeneral': 'General user',
+      'roleTeacherD': 'Teaching, assessment and material design tools',
+      'roleLearnerD': 'Track your level, goals and progress',
+      'roleGeneralD': 'Personal details and app preferences',
+      'secPersonal': 'Personal',
+      'secRole': 'Role details',
+      'tSpec': 'Teaching specialization',
+      'tSpecH': 'e.g. Exam preparation, Young learners',
+      'tQual': 'Qualifications',
+      'tQualH': 'e.g. PhD in TEFL, CELTA',
+      'tExp': 'Years of experience',
+      'tLangs': 'Languages (taught / spoken)',
+      'tInst': 'Institution',
+      'tPro': 'Professional information',
+      'lTarget': 'Target language',
+      'lSkills': 'Skills to improve',
+      'lProgress': 'Self-assessed progress',
+      'gEmail': 'Email (optional)',
+      'gCountry': 'Country',
+      'gLang': 'Preferred language',
+      'gInterests': 'Interests',
+      'gPrefs': 'App preferences',
+      'gPrefsD': 'Theme, language, notifications and AI options',
+      'openSettings': 'Open settings',
+      'skSpeaking': 'Speaking',
+      'skListening': 'Listening',
+      'skReading': 'Reading',
+      'skWriting': 'Writing',
+      'skGrammar': 'Grammar',
+      'skVocabulary': 'Vocabulary',
+      'inTravel': 'Travel',
+      'inBusiness': 'Business',
+      'inAcademic': 'Academic',
+      'inTech': 'Technology',
+      'inCulture': 'Culture',
+      'inExams': 'Exams',
+      'sDir': 'Text direction',
+      'sDirNote': 'Right-to-left is applied automatically for Persian and Arabic.',
+      'dirLtr': 'Left to right',
+      'dirRtl': 'Right to left',
+      'sNotif': 'Notifications',
+      'nPush': 'Push notifications',
+      'nReminders': 'Study reminders',
+      'nTips': 'Learning tips',
+      'nNote': 'Preferences are saved on this device. Delivery requires a connected backend.',
+      'aiPrefs': 'AI preferences',
+      'aiDepth': 'Answer detail',
+      'aiLang': 'Explain in',
+      'aiCorr': 'Error correction',
+      'aiPrefNote': 'Saved now and applied once an AI service is connected.',
+      'dConcise': 'Concise',
+      'dBalanced': 'Balanced',
+      'dDetailed': 'Detailed',
+      'lEnglish': 'English',
+      'lUi': 'App language',
+      'cInstant': 'Instant',
+      'cEnd': 'At the end',
+      'cOff': 'Off',
+      'sAccess': 'Accessibility',
+      'aText': 'Text size',
+      'aBold': 'Bold text',
+      'aSample': 'Sample text',
+      'sPriv': 'Privacy & security',
+      'pvHistory': 'Save chat history',
+      'pvHistoryD': 'When off, chats are not kept after you close the app.',
+      'pvLocal': 'Your data stays on this device. No account or cloud sync is connected.',
+      'sAccount': 'Account',
+      'accSignIn': 'Sign in and sync',
+      'accSoon': 'Available with the Supabase integration',
+      'accDelete': 'Delete profile and local data',
+      'accDeleteQ': 'Delete your profile and all chats on this device?',
+    },
+    'fa': {
+      'role': 'نقش',
+      'roleTeacher': 'معلم',
+      'roleLearner': 'زبان‌آموز',
+      'roleGeneral': 'کاربر عمومی',
+      'roleTeacherD': 'ابزار تدریس، ارزیابی و طراحی مواد',
+      'roleLearnerD': 'سطح، اهداف و پیشرفت خود را دنبال کنید',
+      'roleGeneralD': 'اطلاعات شخصی و تنظیمات برنامه',
+      'secPersonal': 'شخصی',
+      'secRole': 'جزئیات نقش',
+      'tSpec': 'تخصص تدریس',
+      'tSpecH': 'مثلاً آمادگی آزمون، کودکان',
+      'tQual': 'مدارک و صلاحیت‌ها',
+      'tQualH': 'مثلاً دکتری TEFL، CELTA',
+      'tExp': 'سال‌های سابقه',
+      'tLangs': 'زبان‌ها (تدریس / تسلط)',
+      'tInst': 'مؤسسه',
+      'tPro': 'اطلاعات حرفه‌ای',
+      'lTarget': 'زبان هدف',
+      'lSkills': 'مهارت‌های موردنظر برای بهبود',
+      'lProgress': 'پیشرفت (خودارزیابی)',
+      'gEmail': 'ایمیل (اختیاری)',
+      'gCountry': 'کشور',
+      'gLang': 'زبان ترجیحی',
+      'gInterests': 'علایق',
+      'gPrefs': 'تنظیمات برنامه',
+      'gPrefsD': 'تم، زبان، اعلان‌ها و گزینه‌های هوش مصنوعی',
+      'openSettings': 'باز کردن تنظیمات',
+      'skSpeaking': 'مکالمه',
+      'skListening': 'شنیداری',
+      'skReading': 'خواندن',
+      'skWriting': 'نوشتن',
+      'skGrammar': 'گرامر',
+      'skVocabulary': 'واژگان',
+      'inTravel': 'سفر',
+      'inBusiness': 'کسب‌وکار',
+      'inAcademic': 'آکادمیک',
+      'inTech': 'فناوری',
+      'inCulture': 'فرهنگ',
+      'inExams': 'آزمون‌ها',
+      'sDir': 'جهت متن',
+      'sDirNote': 'برای فارسی و عربی، راست‌به‌چپ به‌طور خودکار اعمال می‌شود.',
+      'dirLtr': 'چپ به راست',
+      'dirRtl': 'راست به چپ',
+      'sNotif': 'اعلان‌ها',
+      'nPush': 'اعلان‌های فوری',
+      'nReminders': 'یادآور مطالعه',
+      'nTips': 'نکته‌های یادگیری',
+      'nNote': 'تنظیمات روی همین دستگاه ذخیره می‌شود. ارسال اعلان نیازمند اتصال به سرور است.',
+      'aiPrefs': 'ترجیحات هوش مصنوعی',
+      'aiDepth': 'میزان جزئیات پاسخ',
+      'aiLang': 'توضیح به زبان',
+      'aiCorr': 'اصلاح خطا',
+      'aiPrefNote': 'اکنون ذخیره می‌شود و پس از اتصال سرویس هوش مصنوعی اعمال خواهد شد.',
+      'dConcise': 'مختصر',
+      'dBalanced': 'متعادل',
+      'dDetailed': 'مفصل',
+      'lEnglish': 'انگلیسی',
+      'lUi': 'زبان برنامه',
+      'cInstant': 'فوری',
+      'cEnd': 'در پایان',
+      'cOff': 'خاموش',
+      'sAccess': 'دسترس‌پذیری',
+      'aText': 'اندازه متن',
+      'aBold': 'متن ضخیم',
+      'aSample': 'متن نمونه',
+      'sPriv': 'حریم خصوصی و امنیت',
+      'pvHistory': 'ذخیره تاریخچه گفتگو',
+      'pvHistoryD': 'در حالت خاموش، گفتگوها پس از بستن برنامه نگه داشته نمی‌شوند.',
+      'pvLocal': 'داده‌های شما روی همین دستگاه می‌ماند. حساب کاربری یا همگام‌سازی ابری متصل نیست.',
+      'sAccount': 'حساب کاربری',
+      'accSignIn': 'ورود و همگام‌سازی',
+      'accSoon': 'با اتصال Supabase در دسترس خواهد بود',
+      'accDelete': 'حذف پروفایل و داده‌های محلی',
+      'accDeleteQ': 'پروفایل و همه گفتگوهای این دستگاه حذف شود؟',
+    },
+    'tr': {
+      'role': 'Rol',
+      'roleTeacher': 'Öğretmen',
+      'roleLearner': 'Öğrenci',
+      'roleGeneral': 'Genel kullanıcı',
+      'roleTeacherD': 'Öğretim, ölçme ve materyal araçları',
+      'roleLearnerD': 'Seviyeni, hedeflerini ve ilerlemeni takip et',
+      'roleGeneralD': 'Kişisel bilgiler ve uygulama tercihleri',
+      'secPersonal': 'Kişisel',
+      'secRole': 'Rol ayrıntıları',
+      'tSpec': 'Öğretim uzmanlığı',
+      'tSpecH': 'örn. Sınav hazırlık, Genç öğrenenler',
+      'tQual': 'Nitelikler',
+      'tQualH': 'örn. TEFL doktora, CELTA',
+      'tExp': 'Deneyim yılı',
+      'tLangs': 'Diller (öğretilen / bilinen)',
+      'tInst': 'Kurum',
+      'tPro': 'Mesleki bilgiler',
+      'lTarget': 'Hedef dil',
+      'lSkills': 'Geliştirilecek beceriler',
+      'lProgress': 'Kendi değerlendirdiğim ilerleme',
+      'gEmail': 'E-posta (isteğe bağlı)',
+      'gCountry': 'Ülke',
+      'gLang': 'Tercih edilen dil',
+      'gInterests': 'İlgi alanları',
+      'gPrefs': 'Uygulama tercihleri',
+      'gPrefsD': 'Tema, dil, bildirimler ve yapay zekâ seçenekleri',
+      'openSettings': 'Ayarları aç',
+      'skSpeaking': 'Konuşma',
+      'skListening': 'Dinleme',
+      'skReading': 'Okuma',
+      'skWriting': 'Yazma',
+      'skGrammar': 'Dilbilgisi',
+      'skVocabulary': 'Kelime',
+      'inTravel': 'Seyahat',
+      'inBusiness': 'İş',
+      'inAcademic': 'Akademik',
+      'inTech': 'Teknoloji',
+      'inCulture': 'Kültür',
+      'inExams': 'Sınavlar',
+      'sDir': 'Metin yönü',
+      'sDirNote': 'Farsça ve Arapça için sağdan sola yön otomatik uygulanır.',
+      'dirLtr': 'Soldan sağa',
+      'dirRtl': 'Sağdan sola',
+      'sNotif': 'Bildirimler',
+      'nPush': 'Anlık bildirimler',
+      'nReminders': 'Çalışma hatırlatıcıları',
+      'nTips': 'Öğrenme ipuçları',
+      'nNote': 'Tercihler bu cihazda saklanır. Bildirim gönderimi için bağlı bir arka uç gerekir.',
+      'aiPrefs': 'Yapay zekâ tercihleri',
+      'aiDepth': 'Yanıt ayrıntısı',
+      'aiLang': 'Açıklama dili',
+      'aiCorr': 'Hata düzeltme',
+      'aiPrefNote': 'Şimdi kaydedilir, yapay zekâ servisi bağlandığında uygulanır.',
+      'dConcise': 'Kısa',
+      'dBalanced': 'Dengeli',
+      'dDetailed': 'Ayrıntılı',
+      'lEnglish': 'İngilizce',
+      'lUi': 'Uygulama dili',
+      'cInstant': 'Anında',
+      'cEnd': 'Sonunda',
+      'cOff': 'Kapalı',
+      'sAccess': 'Erişilebilirlik',
+      'aText': 'Yazı boyutu',
+      'aBold': 'Kalın yazı',
+      'aSample': 'Örnek metin',
+      'sPriv': 'Gizlilik ve güvenlik',
+      'pvHistory': 'Sohbet geçmişini kaydet',
+      'pvHistoryD': 'Kapalıyken sohbetler uygulama kapandıktan sonra saklanmaz.',
+      'pvLocal': 'Verilerin bu cihazda kalır. Bağlı bir hesap veya bulut eşitleme yok.',
+      'sAccount': 'Hesap',
+      'accSignIn': 'Giriş yap ve eşitle',
+      'accSoon': 'Supabase entegrasyonuyla kullanılabilir olacak',
+      'accDelete': 'Profili ve yerel verileri sil',
+      'accDeleteQ': 'Bu cihazdaki profil ve tüm sohbetler silinsin mi?',
+    },
+    'ar': {
+      'role': 'الدور',
+      'roleTeacher': 'معلم',
+      'roleLearner': 'متعلّم',
+      'roleGeneral': 'مستخدم عام',
+      'roleTeacherD': 'أدوات التدريس والتقييم وتصميم المواد',
+      'roleLearnerD': 'تابع مستواك وأهدافك وتقدّمك',
+      'roleGeneralD': 'المعلومات الشخصية وتفضيلات التطبيق',
+      'secPersonal': 'شخصي',
+      'secRole': 'تفاصيل الدور',
+      'tSpec': 'تخصص التدريس',
+      'tSpecH': 'مثل: التحضير للاختبارات، الصغار',
+      'tQual': 'المؤهلات',
+      'tQualH': 'مثل: دكتوراه TEFL، CELTA',
+      'tExp': 'سنوات الخبرة',
+      'tLangs': 'اللغات (التي تُدرَّس / التي تتقنها)',
+      'tInst': 'المؤسسة',
+      'tPro': 'معلومات مهنية',
+      'lTarget': 'اللغة المستهدفة',
+      'lSkills': 'المهارات المراد تحسينها',
+      'lProgress': 'التقدّم (تقييم ذاتي)',
+      'gEmail': 'البريد الإلكتروني (اختياري)',
+      'gCountry': 'الدولة',
+      'gLang': 'اللغة المفضّلة',
+      'gInterests': 'الاهتمامات',
+      'gPrefs': 'تفضيلات التطبيق',
+      'gPrefsD': 'المظهر واللغة والإشعارات وخيارات الذكاء الاصطناعي',
+      'openSettings': 'فتح الإعدادات',
+      'skSpeaking': 'المحادثة',
+      'skListening': 'الاستماع',
+      'skReading': 'القراءة',
+      'skWriting': 'الكتابة',
+      'skGrammar': 'القواعد',
+      'skVocabulary': 'المفردات',
+      'inTravel': 'السفر',
+      'inBusiness': 'الأعمال',
+      'inAcademic': 'الأكاديمي',
+      'inTech': 'التقنية',
+      'inCulture': 'الثقافة',
+      'inExams': 'الاختبارات',
+      'sDir': 'اتجاه النص',
+      'sDirNote': 'يُطبَّق الاتجاه من اليمين إلى اليسار تلقائيًا للفارسية والعربية.',
+      'dirLtr': 'من اليسار إلى اليمين',
+      'dirRtl': 'من اليمين إلى اليسار',
+      'sNotif': 'الإشعارات',
+      'nPush': 'الإشعارات الفورية',
+      'nReminders': 'تذكيرات الدراسة',
+      'nTips': 'نصائح التعلّم',
+      'nNote': 'تُحفظ التفضيلات على هذا الجهاز. يتطلب إرسال الإشعارات خادمًا متصلًا.',
+      'aiPrefs': 'تفضيلات الذكاء الاصطناعي',
+      'aiDepth': 'مستوى تفصيل الإجابة',
+      'aiLang': 'الشرح بلغة',
+      'aiCorr': 'تصحيح الأخطاء',
+      'aiPrefNote': 'تُحفظ الآن وتُطبَّق عند ربط خدمة الذكاء الاصطناعي.',
+      'dConcise': 'موجز',
+      'dBalanced': 'متوازن',
+      'dDetailed': 'مفصّل',
+      'lEnglish': 'الإنجليزية',
+      'lUi': 'لغة التطبيق',
+      'cInstant': 'فوري',
+      'cEnd': 'في النهاية',
+      'cOff': 'متوقف',
+      'sAccess': 'سهولة الوصول',
+      'aText': 'حجم النص',
+      'aBold': 'نص عريض',
+      'aSample': 'نص تجريبي',
+      'sPriv': 'الخصوصية والأمان',
+      'pvHistory': 'حفظ سجل المحادثات',
+      'pvHistoryD': 'عند الإيقاف لا تُحفظ المحادثات بعد إغلاق التطبيق.',
+      'pvLocal': 'تبقى بياناتك على هذا الجهاز. لا يوجد حساب أو مزامنة سحابية متصلة.',
+      'sAccount': 'الحساب',
+      'accSignIn': 'تسجيل الدخول والمزامنة',
+      'accSoon': 'سيتوفر مع تكامل Supabase',
+      'accDelete': 'حذف الملف الشخصي والبيانات المحلية',
+      'accDeleteQ': 'هل تريد حذف الملف الشخصي وجميع المحادثات على هذا الجهاز؟',
+    },
+    'zh': {
+      'role': '角色',
+      'roleTeacher': '教师',
+      'roleLearner': '学习者',
+      'roleGeneral': '普通用户',
+      'roleTeacherD': '教学、评估与教材设计工具',
+      'roleLearnerD': '跟踪你的水平、目标与进度',
+      'roleGeneralD': '个人信息与应用偏好',
+      'secPersonal': '个人',
+      'secRole': '角色详情',
+      'tSpec': '教学专长',
+      'tSpecH': '例如：考试备考、青少年',
+      'tQual': '资历',
+      'tQualH': '例如：TEFL 博士、CELTA',
+      'tExp': '从业年限',
+      'tLangs': '语言（教授/掌握）',
+      'tInst': '所在机构',
+      'tPro': '职业信息',
+      'lTarget': '目标语言',
+      'lSkills': '待提升的技能',
+      'lProgress': '自评进度',
+      'gEmail': '电子邮箱（可选）',
+      'gCountry': '国家/地区',
+      'gLang': '偏好语言',
+      'gInterests': '兴趣',
+      'gPrefs': '应用偏好',
+      'gPrefsD': '主题、语言、通知与 AI 选项',
+      'openSettings': '打开设置',
+      'skSpeaking': '口语',
+      'skListening': '听力',
+      'skReading': '阅读',
+      'skWriting': '写作',
+      'skGrammar': '语法',
+      'skVocabulary': '词汇',
+      'inTravel': '旅行',
+      'inBusiness': '商务',
+      'inAcademic': '学术',
+      'inTech': '科技',
+      'inCulture': '文化',
+      'inExams': '考试',
+      'sDir': '文字方向',
+      'sDirNote': '波斯语和阿拉伯语会自动使用从右到左的排版。',
+      'dirLtr': '从左到右',
+      'dirRtl': '从右到左',
+      'sNotif': '通知',
+      'nPush': '推送通知',
+      'nReminders': '学习提醒',
+      'nTips': '学习小贴士',
+      'nNote': '偏好仅保存在此设备上。发送通知需要接入后端。',
+      'aiPrefs': 'AI 偏好',
+      'aiDepth': '回答详细程度',
+      'aiLang': '讲解语言',
+      'aiCorr': '纠错方式',
+      'aiPrefNote': '现在会保存，接入 AI 服务后生效。',
+      'dConcise': '简洁',
+      'dBalanced': '均衡',
+      'dDetailed': '详细',
+      'lEnglish': '英语',
+      'lUi': '应用语言',
+      'cInstant': '即时',
+      'cEnd': '结尾汇总',
+      'cOff': '关闭',
+      'sAccess': '无障碍',
+      'aText': '文字大小',
+      'aBold': '粗体文字',
+      'aSample': '示例文字',
+      'sPriv': '隐私与安全',
+      'pvHistory': '保存对话历史',
+      'pvHistoryD': '关闭后，退出应用时不会保留对话。',
+      'pvLocal': '你的数据仅保存在此设备上，未连接账号或云同步。',
+      'sAccount': '账号',
+      'accSignIn': '登录与同步',
+      'accSoon': '将随 Supabase 集成提供',
+      'accDelete': '删除个人资料和本地数据',
+      'accDeleteQ': '删除此设备上的个人资料和所有对话？',
+    },
+  };
+}
diff --git a/lib/features/profile/profile_screen.dart b/lib/features/profile/profile_screen.dart
index 0a839a1..fe37b10 100644
--- a/lib/features/profile/profile_screen.dart
+++ b/lib/features/profile/profile_screen.dart
@@ -2,10 +2,29 @@ import 'package:flutter/material.dart';
 
 import '../../core/app_state.dart';
 import '../../core/ext.dart';
+import '../../core/l10n.dart';
 import '../../core/widgets.dart';
 import '../../data/modes.dart';
 import '../shell/shell_scaffold.dart';
 
+const _skills = [
+  ('Speaking', 'skSpeaking'),
+  ('Listening', 'skListening'),
+  ('Reading', 'skReading'),
+  ('Writing', 'skWriting'),
+  ('Grammar', 'skGrammar'),
+  ('Vocabulary', 'skVocabulary'),
+];
+
+const _interests = [
+  ('Travel', 'inTravel'),
+  ('Business', 'inBusiness'),
+  ('Academic', 'inAcademic'),
+  ('Technology', 'inTech'),
+  ('Culture', 'inCulture'),
+  ('Exams', 'inExams'),
+];
+
 class ProfileScreen extends StatefulWidget {
   const ProfileScreen({super.key});
 
@@ -16,116 +35,312 @@ class ProfileScreen extends StatefulWidget {
 class _ProfileScreenState extends State<ProfileScreen> {
   late final TextEditingController _name;
   late final TextEditingController _goal;
+  final Map<String, TextEditingController> _c = {};
+  late final Map<String, String> _pf;
   late String _level;
+  late String _role;
+  late String _prefLang;
+  late Set<String> _skillSet;
+  late Set<String> _interestSet;
+  late double _progress;
+
+  Set<String> _csv(String? v) =>
+      (v ?? '').split(',').where((e) => e.isNotEmpty).toSet();
 
   @override
   void initState() {
     super.initState();
     final app = context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
+    _pf = Map<String, String>.of(app.pf);
     _name = TextEditingController(text: app.profileName);
     _goal = TextEditingController(text: app.profileGoal);
     _level = app.profileLevel;
+    _role = app.role;
+    _prefLang = _pf['gLang'] ?? app.locale.languageCode;
+    _skillSet = _csv(_pf['lSkills']);
+    _interestSet = _csv(_pf['gInterests']);
+    _progress = double.tryParse(_pf['lProgress'] ?? '') ?? 0;
   }
 
   @override
   void dispose() {
     _name.dispose();
     _goal.dispose();
+    for (final c in _c.values) {
+      c.dispose();
+    }
     super.dispose();
   }
 
+  TextEditingController _ctl(String key) =>
+      _c.putIfAbsent(key, () => TextEditingController(text: _pf[key] ?? ''));
+
+  InputDecoration _dec(String label, {String? hint}) => InputDecoration(
+        labelText: label,
+        hintText: hint,
+        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
+      );
+
+  Widget _field(String key, String labelKey,
+      {String? hintKey, int lines = 1, TextInputType? type}) {
+    return Padding(
+      padding: const EdgeInsets.only(bottom: 14),
+      child: TextField(
+        controller: _ctl(key),
+        minLines: lines,
+        maxLines: lines == 1 ? 1 : lines + 2,
+        keyboardType: type,
+        decoration: _dec(context.t(labelKey), hint: hintKey == null ? null : context.t(hintKey)),
+      ),
+    );
+  }
+
+  void _save(AppState app) {
+    app.saveProfile(name: _name.text, level: _level, goal: _goal.text);
+    app.saveRoleProfile(_role, {
+      for (final e in _c.entries) e.key: e.value.text.trim(),
+      'lSkills': _skillSet.join(','),
+      'gInterests': _interestSet.join(','),
+      'lProgress': _progress.round().toString(),
+      'gLang': _prefLang,
+    });
+    ScaffoldMessenger.of(context)
+      ..hideCurrentSnackBar()
+      ..showSnackBar(SnackBar(
+        content: Text(context.t('saved')),
+        duration: const Duration(seconds: 1),
+      ));
+  }
+
   @override
   Widget build(BuildContext context) {
     final app = context.app;
     final nir = context.nir;
     final initial = (_name.text.isEmpty ? 'N' : _name.text[0]).toUpperCase();
-
-    Widget stat(String label, int v) => Expanded(
-          child: Container(
-            padding: const EdgeInsets.symmetric(vertical: 14),
-            decoration: BoxDecoration(
-              color: nir.surface,
-              borderRadius: BorderRadius.circular(14),
-            ),
-            child: Column(
-              children: [
-                Text('$v', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
-                Text(label, style: TextStyle(fontSize: 12, color: nir.secondaryText)),
-              ],
-            ),
-          ),
-        );
+    final roleKey = switch (_role) {
+      'teacher' => 'roleTeacher',
+      'learner' => 'roleLearner',
+      _ => 'roleGeneral',
+    };
 
     return ShellScaffold(
       title: context.t('nav_profile'),
       body: Centered(
-        maxWidth: 560,
+        maxWidth: 600,
         child: ListView(
-          padding: const EdgeInsets.all(20),
+          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
           children: [
-            Center(
-              child: CircleAvatar(
-                radius: 40,
-                backgroundColor: context.cs.primary.withAlpha(50),
-                child: Text(initial,
-                    style: TextStyle(
-                        fontSize: 32,
-                        fontWeight: FontWeight.w700,
-                        color: context.cs.primary)),
+            // ---- header -------------------------------------------------
+            Container(
+              padding: const EdgeInsets.all(16),
+              decoration: BoxDecoration(
+                color: nir.surface,
+                borderRadius: BorderRadius.circular(18),
+              ),
+              child: Row(
+                children: [
+                  CircleAvatar(
+                    radius: 30,
+                    backgroundColor: context.cs.primary.withAlpha(50),
+                    child: Text(initial,
+                        style: TextStyle(
+                            fontSize: 26,
+                            fontWeight: FontWeight.w700,
+                            color: context.cs.primary)),
+                  ),
+                  const SizedBox(width: 14),
+                  Expanded(
+                    child: Column(
+                      crossAxisAlignment: CrossAxisAlignment.start,
+                      children: [
+                        Text(
+                          _name.text.isEmpty ? context.t('nav_profile') : _name.text,
+                          maxLines: 1,
+                          overflow: TextOverflow.ellipsis,
+                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
+                        ),
+                        const SizedBox(height: 4),
+                        Container(
+                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
+                          decoration: BoxDecoration(
+                            color: context.cs.primary.withAlpha(28),
+                            borderRadius: BorderRadius.circular(8),
+                          ),
+                          child: Text(context.t(roleKey),
+                              style: TextStyle(
+                                  fontSize: 12,
+                                  fontWeight: FontWeight.w600,
+                                  color: context.cs.primary)),
+                        ),
+                      ],
+                    ),
+                  ),
+                  _Stat(label: context.t('statChats'), value: app.chats.length),
+                  const SizedBox(width: 8),
+                  _Stat(label: context.t('statMsgs'), value: app.messageCount),
+                ],
               ),
             ),
-            const SizedBox(height: 20),
+
+            // ---- role selector -----------------------------------------
+            SectionLabel(context.t('role')),
             Row(
               children: [
-                stat(context.t('statChats'), app.chats.length),
-                const SizedBox(width: 12),
-                stat(context.t('statMsgs'), app.messageCount),
+                for (final r in <(String, IconData, String)>[
+                  ('teacher', Icons.school_outlined, 'roleTeacher'),
+                  ('learner', Icons.menu_book_outlined, 'roleLearner'),
+                  ('general', Icons.person_outline_rounded, 'roleGeneral'),
+                ])
+                  Expanded(
+                    child: Padding(
+                      padding: const EdgeInsetsDirectional.only(end: 8),
+                      child: _RoleTile(
+                        icon: r.$2,
+                        label: context.t(r.$3),
+                        selected: _role == r.$1,
+                        onTap: () => setState(() => _role = r.$1),
+                      ),
+                    ),
+                  ),
               ],
             ),
-            const SizedBox(height: 24),
-            TextField(
-              controller: _name,
-              onChanged: (_) => setState(() {}),
-              decoration: InputDecoration(
-                labelText: context.t('profileName'),
-                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
+            Padding(
+              padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
+              child: Text(
+                context.t(switch (_role) {
+                  'teacher' => 'roleTeacherD',
+                  'learner' => 'roleLearnerD',
+                  _ => 'roleGeneralD',
+                }),
+                style: TextStyle(fontSize: 12.5, color: nir.secondaryText),
               ),
             ),
-            SectionLabel(context.t('cefrLevel')),
-            Wrap(
-              spacing: 8,
-              children: [
-                for (final l in kLevels)
-                  ChoiceChip(
-                    label: Text(l),
-                    selected: _level == l,
-                    onSelected: (_) => setState(() => _level = l),
+
+            // ---- personal ----------------------------------------------
+            SectionLabel(context.t('secPersonal')),
+            _Card(children: [
+              TextField(
+                controller: _name,
+                onChanged: (_) => setState(() {}),
+                decoration: _dec(context.t('profileName')),
+              ),
+            ]),
+
+            // ---- role details ------------------------------------------
+            SectionLabel(context.t('secRole')),
+            _Card(children: [
+              if (_role == 'teacher') ...[
+                _field('tSpec', 'tSpec', hintKey: 'tSpecH'),
+                _field('tQual', 'tQual', hintKey: 'tQualH', lines: 2),
+                _field('tExp', 'tExp', type: TextInputType.number),
+                _field('tLangs', 'tLangs'),
+                _field('tInst', 'tInst'),
+                _field('tPro', 'tPro', lines: 3),
+              ],
+              if (_role == 'learner') ...[
+                _Label(context.t('cefrLevel')),
+                Wrap(
+                  spacing: 8,
+                  runSpacing: 4,
+                  children: [
+                    for (final l in kLevels)
+                      ChoiceChip(
+                        label: Text(l),
+                        selected: _level == l,
+                        onSelected: (_) => setState(() => _level = l),
+                      ),
+                  ],
+                ),
+                const SizedBox(height: 16),
+                _field('lTarget', 'lTarget'),
+                Padding(
+                  padding: const EdgeInsets.only(bottom: 14),
+                  child: TextField(
+                    controller: _goal,
+                    minLines: 2,
+                    maxLines: 4,
+                    decoration: _dec(context.t('goal')),
                   ),
+                ),
+                _Label(context.t('lSkills')),
+                Wrap(
+                  spacing: 8,
+                  runSpacing: 4,
+                  children: [
+                    for (final s in _skills)
+                      FilterChip(
+                        label: Text(context.t(s.$2)),
+                        selected: _skillSet.contains(s.$1),
+                        onSelected: (v) => setState(
+                            () => v ? _skillSet.add(s.$1) : _skillSet.remove(s.$1)),
+                      ),
+                  ],
+                ),
+                const SizedBox(height: 16),
+                Row(
+                  children: [
+                    Expanded(child: _Label(context.t('lProgress'))),
+                    Text('${_progress.round()}%',
+                        style: TextStyle(
+                            fontWeight: FontWeight.w600, color: context.cs.primary)),
+                  ],
+                ),
+                Slider(
+                  value: _progress,
+                  min: 0,
+                  max: 100,
+                  divisions: 20,
+                  onChanged: (v) => setState(() => _progress = v),
+                ),
               ],
-            ),
-            const SizedBox(height: 16),
-            TextField(
-              controller: _goal,
-              minLines: 2,
-              maxLines: 4,
-              decoration: InputDecoration(
-                labelText: context.t('goal'),
-                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
-              ),
-            ),
+              if (_role == 'general') ...[
+                _field('gEmail', 'gEmail', type: TextInputType.emailAddress),
+                _field('gCountry', 'gCountry'),
+                _Label(context.t('gLang')),
+                Wrap(
+                  spacing: 8,
+                  runSpacing: 4,
+                  children: [
+                    for (final e in L.nativeNames.entries)
+                      ChoiceChip(
+                        label: Text(e.value),
+                        selected: _prefLang == e.key,
+                        onSelected: (_) => setState(() => _prefLang = e.key),
+                      ),
+                  ],
+                ),
+                const SizedBox(height: 16),
+                _Label(context.t('gInterests')),
+                Wrap(
+                  spacing: 8,
+                  runSpacing: 4,
+                  children: [
+                    for (final s in _interests)
+                      FilterChip(
+                        label: Text(context.t(s.$2)),
+                        selected: _interestSet.contains(s.$1),
+                        onSelected: (v) => setState(
+                            () => v ? _interestSet.add(s.$1) : _interestSet.remove(s.$1)),
+                      ),
+                  ],
+                ),
+                const SizedBox(height: 8),
+                ListTile(
+                  contentPadding: EdgeInsets.zero,
+                  leading: const Icon(Icons.tune_rounded),
+                  title: Text(context.t('gPrefs')),
+                  subtitle: Text(context.t('gPrefsD')),
+                  trailing: const Icon(Icons.chevron_right_rounded),
+                  onTap: () => app.setSection(Section.settings),
+                ),
+              ],
+            ]),
+
             const SizedBox(height: 20),
             FilledButton(
-              onPressed: () {
-                app.saveProfile(name: _name.text, level: _level, goal: _goal.text);
-                ScaffoldMessenger.of(context)
-                  ..hideCurrentSnackBar()
-                  ..showSnackBar(SnackBar(
-                    content: Text(context.t('saved')),
-                    duration: const Duration(seconds: 1),
-                  ));
-              },
+              onPressed: () => _save(app),
               style: FilledButton.styleFrom(
-                minimumSize: const Size.fromHeight(48),
+                minimumSize: const Size.fromHeight(50),
                 shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
               ),
               child: Text(context.t('save')),
@@ -140,3 +355,100 @@ class _ProfileScreenState extends State<ProfileScreen> {
     );
   }
 }
+
+class _Card extends StatelessWidget {
+  const _Card({required this.children});
+  final List<Widget> children;
+
+  @override
+  Widget build(BuildContext context) {
+    return Container(
+      width: double.infinity,
+      padding: const EdgeInsets.all(16),
+      decoration: BoxDecoration(
+        color: context.nir.surface.withAlpha(110),
+        border: Border.all(color: context.nir.border),
+        borderRadius: BorderRadius.circular(18),
+      ),
+      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
+    );
+  }
+}
+
+class _Label extends StatelessWidget {
+  const _Label(this.text);
+  final String text;
+
+  @override
+  Widget build(BuildContext context) => Padding(
+        padding: const EdgeInsets.only(bottom: 8),
+        child: Text(text,
+            style: TextStyle(
+                fontSize: 13, fontWeight: FontWeight.w600, color: context.nir.secondaryText)),
+      );
+}
+
+class _Stat extends StatelessWidget {
+  const _Stat({required this.label, required this.value});
+  final String label;
+  final int value;
+
+  @override
+  Widget build(BuildContext context) => Column(
+        mainAxisSize: MainAxisSize.min,
+        children: [
+          Text('$value', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
+          Text(label, style: TextStyle(fontSize: 11, color: context.nir.secondaryText)),
+        ],
+      );
+}
+
+class _RoleTile extends StatelessWidget {
+  const _RoleTile({
+    required this.icon,
+    required this.label,
+    required this.selected,
+    required this.onTap,
+  });
+
+  final IconData icon;
+  final String label;
+  final bool selected;
+  final VoidCallback onTap;
+
+  @override
+  Widget build(BuildContext context) {
+    final accent = context.cs.primary;
+    return Material(
+      color: selected ? accent.withAlpha(28) : context.nir.surface.withAlpha(110),
+      shape: RoundedRectangleBorder(
+        borderRadius: BorderRadius.circular(16),
+        side: BorderSide(color: selected ? accent : context.nir.border, width: selected ? 1.5 : 1),
+      ),
+      child: InkWell(
+        borderRadius: BorderRadius.circular(16),
+        onTap: onTap,
+        child: Padding(
+          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
+          child: Column(
+            children: [
+              Icon(icon, color: selected ? accent : context.nir.secondaryText),
+              const SizedBox(height: 6),
+              Text(
+                label,
+                maxLines: 1,
+                overflow: TextOverflow.ellipsis,
+                textAlign: TextAlign.center,
+                style: TextStyle(
+                  fontSize: 13,
+                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
+                  color: selected ? accent : null,
+                ),
+              ),
+            ],
+          ),
+        ),
+      ),
+    );
+  }
+}
diff --git a/lib/features/settings/settings_screen.dart b/lib/features/settings/settings_screen.dart
index d224948..072849e 100644
--- a/lib/features/settings/settings_screen.dart
+++ b/lib/features/settings/settings_screen.dart
@@ -8,19 +8,18 @@ import '../shell/shell_scaffold.dart';
 class SettingsScreen extends StatelessWidget {
   const SettingsScreen({super.key});
 
-  Future<void> _confirmClear(BuildContext context) async {
-    final app = context.app;
+  Future<void> _confirm(BuildContext context, String messageKey, VoidCallback onYes) async {
     final ok = await showDialog<bool>(
       context: context,
       builder: (ctx) => AlertDialog(
-        content: Text(ctx.t('confirmClear')),
+        content: Text(ctx.t(messageKey)),
         actions: [
           TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(ctx.t('cancel'))),
           TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(ctx.t('delete'))),
         ],
       ),
     );
-    if (ok == true) app.clearHistory();
+    if (ok == true) onYes();
   }
 
   @override
@@ -28,14 +27,16 @@ class SettingsScreen extends StatelessWidget {
     final app = context.app;
     final nir = context.nir;
     final code = app.locale.languageCode;
+    final rtl = Directionality.of(context) == TextDirection.rtl;
 
     return ShellScaffold(
       title: context.t('nav_settings'),
       body: Centered(
         maxWidth: 640,
         child: ListView(
-          padding: const EdgeInsets.only(bottom: 32),
+          padding: const EdgeInsets.only(bottom: 40),
           children: [
+            // ---- appearance -------------------------------------------
             SectionLabel(context.t('appearance')),
             Padding(
               padding: const EdgeInsets.symmetric(horizontal: 16),
@@ -62,24 +63,138 @@ class SettingsScreen extends StatelessWidget {
                 onSelectionChanged: (s) => app.setTheme(s.first),
               ),
             ),
+
+            // ---- language + direction ---------------------------------
             SectionLabel(context.t('language')),
-            for (final e in L.nativeNames.entries)
+            _Group(children: [
+              for (final e in L.nativeNames.entries)
+                ListTile(
+                  title: Text(e.value),
+                  trailing: code == e.key
+                      ? Icon(Icons.check_rounded, color: context.cs.primary)
+                      : null,
+                  onTap: () => app.setLocale(e.key),
+                ),
               ListTile(
-                title: Text(e.value),
-                trailing: code == e.key ? Icon(Icons.check_rounded, color: context.cs.primary) : null,
-                onTap: () => app.setLocale(e.key),
+                leading: const Icon(Icons.format_textdirection_l_to_r_rounded),
+                title: Text(context.t('sDir')),
+                subtitle: Text(context.t('sDirNote')),
+                trailing: Text(context.t(rtl ? 'dirRtl' : 'dirLtr'),
+                    style: TextStyle(color: nir.secondaryText, fontSize: 13)),
               ),
-            SectionLabel(context.t('data')),
-            ListTile(
-              leading: const Icon(Icons.delete_sweep_outlined),
-              title: Text(context.t('clearHistory')),
-              onTap: () => _confirmClear(context),
-            ),
-            ListTile(
-              leading: const Icon(Icons.restore_rounded),
-              title: Text(context.t('restoreSamples')),
-              onTap: app.restoreSamples,
-            ),
+            ]),
+
+            // ---- notifications ----------------------------------------
+            SectionLabel(context.t('sNotif')),
+            _Group(children: [
+              _Switch(context.t('nPush'), app.pref('nPush', def: true), (v) => app.setPref('nPush', v ? '1' : '0')),
+              _Switch(context.t('nReminders'), app.pref('nReminders'), (v) => app.setPref('nReminders', v ? '1' : '0')),
+              _Switch(context.t('nTips'), app.pref('nTips', def: true), (v) => app.setPref('nTips', v ? '1' : '0')),
+            ]),
+            _Note(context.t('nNote')),
+
+            // ---- AI preferences ---------------------------------------
+            SectionLabel(context.t('aiPrefs')),
+            _Group(children: [
+              _Segments(
+                title: context.t('aiDepth'),
+                value: app.prefs['aiDepth'] ?? 'balanced',
+                options: {
+                  'concise': context.t('dConcise'),
+                  'balanced': context.t('dBalanced'),
+                  'detailed': context.t('dDetailed'),
+                },
+                onChanged: (v) => app.setPref('aiDepth', v),
+              ),
+              _Segments(
+                title: context.t('aiLang'),
+                value: app.prefs['aiLang'] ?? 'en',
+                options: {'en': context.t('lEnglish'), 'ui': context.t('lUi')},
+                onChanged: (v) => app.setPref('aiLang', v),
+              ),
+              _Segments(
+                title: context.t('aiCorr'),
+                value: app.prefs['aiCorr'] ?? 'end',
+                options: {
+                  'instant': context.t('cInstant'),
+                  'end': context.t('cEnd'),
+                  'off': context.t('cOff'),
+                },
+                onChanged: (v) => app.setPref('aiCorr', v),
+              ),
+            ]),
+            _Note(context.t('aiPrefNote')),
+
+            // ---- accessibility ----------------------------------------
+            SectionLabel(context.t('sAccess')),
+            _Group(children: [
+              Padding(
+                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
+                child: Row(
+                  children: [
+                    Expanded(
+                      child: Text(context.t('aText'),
+                          style: const TextStyle(fontWeight: FontWeight.w500)),
+                    ),
+                    Text('${(app.textScale * 100).round()}%',
+                        style: TextStyle(color: nir.secondaryText, fontSize: 13)),
+                  ],
+                ),
+              ),
+              Slider(
+                value: app.textScale,
+                min: 0.85,
+                max: 1.4,
+                divisions: 11,
+                onChanged: (v) => app.setPref('textScale', v.toStringAsFixed(2)),
+              ),
+              Padding(
+                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
+                child: Text(context.t('aSample'),
+                    style: TextStyle(color: nir.secondaryText)),
+              ),
+              _Switch(context.t('aBold'), app.boldText, (v) => app.setPref('bold', v ? '1' : '0')),
+            ]),
+
+            // ---- privacy & security -----------------------------------
+            SectionLabel(context.t('sPriv')),
+            _Group(children: [
+              _Switch(
+                context.t('pvHistory'),
+                app.saveHistory,
+                (v) => app.setPref('saveHistory', v ? '1' : '0'),
+                subtitle: context.t('pvHistoryD'),
+              ),
+              ListTile(
+                leading: const Icon(Icons.delete_sweep_outlined),
+                title: Text(context.t('clearHistory')),
+                onTap: () => _confirm(context, 'confirmClear', app.clearHistory),
+              ),
+              ListTile(
+                leading: const Icon(Icons.restore_rounded),
+                title: Text(context.t('restoreSamples')),
+                onTap: app.restoreSamples,
+              ),
+            ]),
+            _Note(context.t('pvLocal')),
+
+            // ---- account ----------------------------------------------
+            SectionLabel(context.t('sAccount')),
+            _Group(children: [
+              ListTile(
+                enabled: false,
+                leading: const Icon(Icons.sync_rounded),
+                title: Text(context.t('accSignIn')),
+                subtitle: Text(context.t('accSoon')),
+              ),
+              ListTile(
+                leading: Icon(Icons.person_remove_outlined, color: context.cs.error),
+                title: Text(context.t('accDelete'), style: TextStyle(color: context.cs.error)),
+                onTap: () => _confirm(context, 'accDeleteQ', app.resetProfileAndData),
+              ),
+            ]),
+
+            // ---- AI connection ----------------------------------------
             SectionLabel(context.t('aiConnection')),
             Padding(
               padding: const EdgeInsets.symmetric(horizontal: 16),
@@ -114,6 +229,8 @@ class SettingsScreen extends StatelessWidget {
                 ),
               ),
             ),
+
+            // ---- about --------------------------------------------------
             SectionLabel(context.t('about')),
             ListTile(
               title: const Text('NIR Intelligence'),
@@ -126,3 +243,104 @@ class SettingsScreen extends StatelessWidget {
     );
   }
 }
+
+/// Rounded surface that keeps ink splashes visible.
+class _Group extends StatelessWidget {
+  const _Group({required this.children});
+  final List<Widget> children;
+
+  @override
+  Widget build(BuildContext context) {
+    final nir = context.nir;
+    return Padding(
+      padding: const EdgeInsets.symmetric(horizontal: 16),
+      child: Material(
+        color: nir.surface.withAlpha(110),
+        clipBehavior: Clip.antiAlias,
+        shape: RoundedRectangleBorder(
+          borderRadius: BorderRadius.circular(16),
+          side: BorderSide(color: nir.border),
+        ),
+        child: Column(
+          children: [
+            for (var i = 0; i < children.length; i++) ...[
+              if (i > 0) Divider(height: 1, color: nir.border),
+              children[i],
+            ],
+          ],
+        ),
+      ),
+    );
+  }
+}
+
+class _Note extends StatelessWidget {
+  const _Note(this.text);
+  final String text;
+
+  @override
+  Widget build(BuildContext context) => Padding(
+        padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
+        child: Text(text,
+            style: TextStyle(fontSize: 12, height: 1.4, color: context.nir.secondaryText)),
+      );
+}
+
+class _Switch extends StatelessWidget {
+  const _Switch(this.title, this.value, this.onChanged, {this.subtitle});
+  final String title;
+  final String? subtitle;
+  final bool value;
+  final ValueChanged<bool> onChanged;
+
+  @override
+  Widget build(BuildContext context) => SwitchListTile(
+        title: Text(title),
+        subtitle: subtitle == null ? null : Text(subtitle!),
+        value: value,
+        onChanged: onChanged,
+      );
+}
+
+class _Segments extends StatelessWidget {
+  const _Segments({
+    required this.title,
+    required this.value,
+    required this.options,
+    required this.onChanged,
+  });
+
+  final String title;
+  final String value;
+  final Map<String, String> options;
+  final ValueChanged<String> onChanged;
+
+  @override
+  Widget build(BuildContext context) {
+    return Padding(
+      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
+      child: Column(
+        crossAxisAlignment: CrossAxisAlignment.start,
+        children: [
+          Text(title, style: const TextStyle(fontWeight: FontWeight.w500)),
+          const SizedBox(height: 8),
+          SizedBox(
+            width: double.infinity,
+            child: SegmentedButton<String>(
+              showSelectedIcon: false,
+              segments: [
+                for (final e in options.entries)
+                  ButtonSegment(
+                    value: e.key,
+                    label: Text(e.value, maxLines: 1, overflow: TextOverflow.ellipsis),
+                  ),
+              ],
+              selected: {value},
+              onSelectionChanged: (s) => onChanged(s.first),
+            ),
+          ),
+        ],
+      ),
+    );
+  }
+}
diff --git a/lib/main.dart b/lib/main.dart
index 8ccb034..c8293f7 100644
--- a/lib/main.dart
+++ b/lib/main.dart
@@ -31,6 +31,16 @@ class NirApp extends StatelessWidget {
         GlobalWidgetsLocalizations.delegate,
         GlobalCupertinoLocalizations.delegate,
       ],
+      builder: (context, child) {
+        final mq = MediaQuery.of(context);
+        return MediaQuery(
+          data: mq.copyWith(
+            textScaler: app.textScale == 1.0 ? mq.textScaler : TextScaler.linear(app.textScale),
+            boldText: app.boldText || mq.boldText,
+          ),
+          child: child!,
+        );
+      },
       home: const HomeRouter(),
     );
   }
diff --git a/lib/services/ai_service.dart b/lib/services/ai_service.dart
index 25c4948..1ad8f73 100644
--- a/lib/services/ai_service.dart
+++ b/lib/services/ai_service.dart
@@ -6,12 +6,16 @@ class AiRequest {
     required this.prompt,
     required this.options,
     required this.history,
+    this.preferences = const {},
   });
 
   final String modeId; // general, niron, nirvo, ...
   final String prompt; // what the learner typed
   final String options; // e.g. "Focus: Grammar · Level: B1"
   final List<Message> history;
+
+  /// Role, profile fields and AI/accessibility preferences (for a future backend).
+  final Map<String, String> preferences;
 }
 
 class AiReply {
