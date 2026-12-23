# BUG-054 — Cloud License Module Updates Not Synced on Restart & Server URL Exposed in Release

## 1. البيانات الأساسية

| الحقل | القيمة |
|---|---|
| **رقم البلاغ** | BUG-054 |
| **العنوان** | تعديلات الموديولات من لوحة التحكم لا تصل عند إعادة تشغيل التطبيق + ظهور حقل عنوان السيرفر السحابي في نسخة الإنتاج |
| **النوع** | Defect / UX |
| **الأولوية** | P2 عالية |
| **الحالة** | done |
| **الأبلغ** | صاحب المشروع (أثناء التجربة الحية) |
| **تاريخ البلاغ** | 2026-12-23 |
| **تاريخ الاكتشاف** | تجربة حية بعد تفعيل مفتاح `+3 د` |
| **نسخة التطبيق** | `2.3.0+1` |
| **الفرع المتأثر** | `integration/all-agents` |

## 2. النطاق التقني

| الحقل | القيمة |
|---|---|
| **الشاشات / المسارات** | `lib/screens/license/activation_screen.dart` · `lib/screens/splash_screen.dart` |
| **الـ Feature Flag** | غير مرتبط بفلاج خاص |
| **الـ Flavors المتأثرة** | جميع النكهات |
| **منطقة حساسة** | ☑ ترخيص |
| **مستوى المخاطرة** | عالٍ |

## 3. إعادة الإنتاج

**الخطوات:**
1. فعّل مفتاح ترخيص أونلاين بـ 9 موديولات أساسية على نسخة Release مبنية بـ `LICENSE_API_URL`.
2. من لوحة التحكم (`http://localhost:4173`) أضف موديولات إضافية لنفس الترخيص واحفظ.
3. أغلق التطبيق وأعد فتحه.
4. لاحظ أيضًا وجود زر `إعدادات عنوان السيرفر (IP / URL)` في شاشة التفعيل مع تلميح `192.168.0.16:8000` وأولوية العنوان القديم في `SharedPreferences`.

**النتيجة المتوقعة:**
- عنوان السيرفر السحابي يكون ثابتًا ومخفيًا في نسخة الإنتاج المبنية بـ `LICENSE_API_URL`، وأي `custom_license_api_url` قديم محفوظ محليًا يُمسح تلقائيًا.
- عند إعادة فتح التطبيق مع وجود إنترنت، تُسحب الموديولات الجديدة/التمديد/الإيقاف تلقائيًا في الخلفية بدون انتظار 24 ساعة.

**النتيجة الفعلية:**
- `ActivationScreen` أظهرت إعدادات السيرفر واستخدمت `custom_license_api_url` القديم بدل الرابط السحابي المبني داخل النسخة.
- `SplashScreen._runCheckinInBackground` نادت `performCheckinIfNeeded()` المقيّدة بفاصل 24 ساعة، فلم تتصل بالسيرفر عند إعادة التشغيل.

## 4. السبب الجذري

1. `lib/screens/license/activation_screen.dart:41-64, 898-980` يعرض إعدادات عنوان السيرفر دائمًا ويُقدّم `custom_license_api_url` المحفوظ في `SharedPreferences` على `LicenseConfig.licenseApiUrl`.
2. `lib/screens/splash_screen.dart:152-184` ينادي `OnlineLicenseService().performCheckinIfNeeded(licenseKey)` التي تتخطى الشبكة لمدة 24 ساعة (`_checkinInterval = Duration(days: 1)` في `lib/services/online_license_service.dart:62`).

## 5. الحل

- في `lib/screens/license/activation_screen.dart`:
  - قصر إتاحة عنوان السيرفر المخصص على `_allowCustomServerUrl => kDebugMode || LicenseConfig.licenseApiUrl.isEmpty`.
  - مسح أي `custom_license_api_url` قديم من `SharedPreferences` وتصفير `OnlineLicenseService.runtimeUrlOverride` في نسخ الإنتاج.
  - إخفاء قسم `إعدادات عنوان السيرفر (IP / URL)` تمامًا في نسخ الإنتاج وتحديث `hintText` إلى `'https://... (للمطورين فقط)'`.
- في `lib/screens/splash_screen.dart`:
  - استبدال `performCheckinIfNeeded(licenseKey)` بـ `forceRefreshLicense(licenseKey)` داخل `_runCheckinInBackground` (غير حاجب `unawaited`) لمزامنة الموديولات والباقة والانتهاء والإيقاف عند كل تشغيل للتطبيق مع بقاء العمل أوفلاين سليمًا عند انقطاع الإنترنت.
- إبقاء `performCheckinIfNeeded` بفاصل 24 ساعة للـ Timer الدوري بدون تغيير.

## 6. الاختبارات والتحقق

| البند | القيمة |
|---|---|
| **اختبار انحدار أُضيف** | `test/services/license_lease_test.dart` (group: `BUG-054 — forceRefreshLicense syncs updated modules on restart`) |
| **الأمر المُنفَّذ** | `flutter test -j 1 test/services/license_lease_test.dart test/unit/services/license_entitlement_test.dart test/unit/services/license_expiration_consistency_test.dart` |
| **النتيجة الفعلية** | `00:18 +104: All tests passed!` (0 failed) |
| **تحليل ثابت** | `flutter analyze lib/screens/license/activation_screen.dart lib/screens/splash_screen.dart test/services/license_lease_test.dart` → `No issues found!` |

## 7. الأثر الخلفي

- هل يتغير حساب مالي قائم؟ ☑ لا
- هل يلزم Migration؟ ☑ لا
- خطة الرجوع (Rollback): إرجاع التعديل على `activation_screen.dart` و`splash_screen.dart`

## 8. سجل الحالة

| التاريخ | من | التغيير |
|---|---|---|
| 2026-12-23 | صاحب المشروع | تسجيل البلاغ `BUG-054` وبدء الإصلاح |
| 2026-12-23 | المطور | إخفاء إعدادات عنوان السيرفر في الإنتاج + المزامنة الفورية عبر `forceRefreshLicense` عند كل تشغيل؛ `flutter analyze` نظيف و`104/104` اختبارًا ناجحًا (`done`) |
