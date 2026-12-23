# BUG-053 — Offline Clock Rollback Can Un-Expire a Signed RS256 Lease

## 1. البيانات الأساسية

| الحقل | القيمة |
|---|---|
| **رقم البلاغ** | BUG-053 |
| **العنوان** | إرجاع ساعة الجهاز للخلف أثناء العمل أوفلاين يعيد تفعيل ترخيص RS256 منتهي الصلاحية |
| **النوع** | Security / Defect |
| **الأولوية** | P2 عالية |
| **الحالة** | done |
| **الأبلغ** | صاحب المشروع (مراجعة أمنية قبل التسليم) |
| **تاريخ البلاغ** | 2026-12-23 |
| **تاريخ الاكتشاف** | مراجعة كود التراخيص |
| **نسخة التطبيق** | `2.3.0+1` |
| **الفرع المتأثر** | `integration/all-agents` |

## 2. النطاق التقني

| الحقل | القيمة |
|---|---|
| **الشاشات / المسارات** | `lib/services/license_manager.dart` |
| **الـ Feature Flag** | غير مرتبط بفلاج خاص |
| **الـ Flavors المتأثرة** | جميع النكهات (`base` / `vegetable` / `clothing` / `hr` / `all`) |
| **منطقة حساسة** | ☑ ترخيص |
| **مستوى المخاطرة** | عالٍ |

## 3. إعادة الإنتاج (إجباري قبل أي إصلاح)

**الخطوات:**
1. فعّل مفتاح ترخيص موقّع بـ `RS256` محدود المدة (مثل 7 أيام أو 30 يومًا) في اليوم 0 (`server_time = Day 0`).
2. استخدم الجهاز أوفلاين مع تقدم الوقت يوميًا حتى اليوم 8 (ينتهي الترخيص فعليًا).
3. ارجع ساعة النظام (Windows Clock) إلى اليوم 2.
4. أعد فتح التطبيق أو اقرأ `LicenseManager().isLicenseActive()`.

**البيئة:** Windows / Flutter · Signed RS256 lease (`Priority 1` in `_readCurrentLicense`).
**النتيجة المتوقعة:** يظل الترخيص مرفوضًا / منتهيًا ولا يعود للعمل بإرجاع الساعة للخلف.
**النتيجة الفعلية:** مقارنة الساعة كانت تتم فقط مع `server_time - 1 day` (اليوم -1)، فاليوم 2 يبدو صالحًا ويُعاد فتح الترخيص.
**قابل للتكرار؟** دائمًا.

## 4. السبب الجذري

- **السطحي:** انتهاء الترخيص أوفلاين يمكن تجاوزه بإرجاع تاريخ ويندوز للخلف بعد انتهاء المدة.
- **الجذري:** `lib/services/license_manager.dart:510-530` داخل `_readCurrentLicense()` (فرع `Priority 1` للتراخيص الموقّعة بـ `RS256`) يتحقق فقط من `data.licenseJson['server_time']` دون حفظ علامة زمنية تصاعدية (`max_observed_utc`) أو فحص مدة الاستخدام التراكمية (`sessionElapsedMs`) للتحقق من تجاوز المدة الأصلية للترخيص محدود الزمن.
- **لماذا لم يمسكه الاختبار الموجود:** اختبارات `clock rollback` في `test/services/license_lease_test.dart` تختبر فقط حالة `server_time` المتقدم بـ 3 أيام عن الساعة المحلية، ولا تختبر التقدم أوفلاين حتى الانتهاء ثم الرجوع بالساعة.
- **هل هو Regression؟** لا، ثغرة تصميمية قائمة في فرع الـ RS256 lease.

## 5. الحل

- **ما تم تغييره:**
  1. في `lib/services/license_manager.dart`:
     - إضافة علامة زمنية تصاعدية `max_observed_utc` داخل `data.licenseJson` تتقدم فقط عندما يتحرك الوقت للأمام بمقدار `>= 1 دقيقة` و `< 24 ساعة` (لتجنب تسميمها بقفزة CMOS خاطئة لسنوات، وللحفاظ على ثبات القراءات المتتالية في أقل من دقيقة).
     - رفض الترخيص (إرجاع `null` في النسخ غير المجانية الدائمة) إذا كان `nowUtc` أقدم بأكثر من يوم من `maxObserved` أو `server_time`.
     - للتراخيص محدودة المدة (`totalTerm.inDays < LicenseConfig.permanentFreeThresholdDays`): إذا تجاوز `trackedSessionMs` مدة الترخيص أو تجاوز `maxObserved` تاريخ `expiryDate`، يتم إرجاع كائن `License` منتهي الصلاحية (`isValid == false`).
     - في `saveLease()`: تصفير `sessionElapsedMs` عند تغيّر المفتاح/التصريح، وتحديث `max_observed_utc` من `serverTime ?? now.toUtc()` لضمان تعافي التفعيل/التجديد الشرعي بعد تصحيح الساعة.
- **ملفات معدّلة:**
  - `lib/services/license_manager.dart`
  - `test/services/license_lease_test.dart`

## 6. الاختبارات والتحقق

| البند | القيمة |
|---|---|
| **اختبار انحدار أُضيف** | `test/services/license_lease_test.dart` (group: `BUG-053 — offline clock rollback cannot un-expire a finite license`) |
| **الحالة التي يغطيها** | انتهاء ترخيص 7 أيام أوفلاين، رفض إرجاع الساعة بعد الانتهاء أو في منتصف المدة، عدم تسمم `max_observed_utc` بقفزة أمامية ضخمة، وتعافي التجديد الشرعي عبر `saveLease()` |
| **الأمر المُنفَّذ** | `flutter test -j 1 test/services/license_lease_test.dart test/unit/services/license_expiration_consistency_test.dart test/unit/services/license_update_safety_test.dart test/unit/services/license_import_test.dart test/unit/services/license_entitlement_test.dart` |
| **النتيجة الفعلية** | `00:13 +130: All tests passed!` (0 failed) |
| **تحليل ثابت** | `flutter analyze lib/services/license_manager.dart test/services/license_lease_test.dart` → `No issues found! (ran in 88.1s)` |

## 7. الأثر الخلفي

- هل يتغير حساب مالي قائم؟ ☑ لا
- هل يلزم Migration؟ ☑ لا (حقل اختياري داخل `secure_license.dat` JSON)
- هل يلزم تحديث النسخ الاحتياطي؟ ☑ لا
- خطة الرجوع (Rollback): إرجاع التعديل على `lib/services/license_manager.dart`

## 8. سجل الحالة

| التاريخ | من | التغيير |
|---|---|---|
| 2026-12-23 | مراجعة أمنية | إنشاء البلاغ `BUG-053` وبدء الإصلاح |
| 2026-12-23 | المطور | إغلاق الثغرة بـ `max_observed_utc` وفحص `sessionElapsedMs`؛ نجاح `130/130` اختبارًا وتحليل ثابت نظيف (`done`) |
