# BUG-047 — المزامنة التلقائية للبصمة لا تبدأ عند تشغيل التطبيق

---

## 1. البيانات الأساسية

| الحقل | القيمة |
|---|---|
| **رقم البلاغ** | BUG-047 |
| **العنوان** | المزامنة التلقائية لأجهزة البصمة (`startAutoSync`) لا تبدأ عند تشغيل التطبيق حتى يفتح المستخدم شاشة إدارة أجهزة الحضور |
| **النوع** | Defect |
| **الأولوية** | P1 حرجة |
| **الحالة** | done |
| **الأبلغ** | عميل / مطوّر |
| **تاريخ البلاغ** | 2026-12-03 |
| **تاريخ الاكتشاف** | عند عميل (أثناء مراجعة أيام حضور مفقودة في تقارير API المحلي) |
| **نسخة التطبيق** | 2.3.0+1 |
| **الفرع المتأثر** | `integration/all-agents` |

## 2. النطاق التقني

| الحقل | القيمة |
|---|---|
| **الشاشات / المسارات** | `lib/app_bootstrap.dart` · `lib/core/provider/app_database_provider.dart` · `lib/services/attendance/attendance_sync_service.dart` |
| **الـ Feature Flag** | `AppFeatures.hasStaffModule` |
| **الـ Flavors المتأثرة** | `hr` · `base` · `all` (لا يؤثر على `vegetable` أو `clothing`) |
| **منطقة حساسة** | ☒ حضور/ZKTeco ☒ مزامنة |
| **مستوى المخاطرة** | متوسط |

## 3. إعادة الإنتاج (إجباري قبل أي إصلاح)

**الخطوات:**
1. تشغيل التطبيق (`Flavor.hr` أو `Flavor.base`) مع وجود جهاز بصمة `tcp_ip` نشط مسجّل في قاعدة البيانات.
2. ترك التطبيق مفتوحاً على الشاشة الرئيسية أو شاشة تسجيل الدخول دون فتح صفحة `DeviceManagementPage` (`إدارة أجهزة الحضور`).
3. انتظار أكثر من دقيقتين (فترة `startAutoSync` المفترضة).

**البيئة:** Windows · Flutter 3.x · `Flavor.hr` / `Flavor.base`
**النتيجة المتوقعة:** يبدأ `attendanceSyncServiceProvider` فور تشغيل التطبيق، وينفذ مزامنة فورية واستطلاعاً دورياً كل دقيقتين لجلب أي بصمات جديدة.
**النتيجة الفعلية:** لا يتم إنشاء `attendanceSyncServiceProvider` مطلقاً لأنه `Provider` كسول (lazy)، وبالتالي لا يبدأ `Timer` المزامنة التلقائية ولا تُسحب أي بصمات من الجهاز تلقائياً.
**قابل للتكرار؟** دائماً

## 4. السبب الجذري

- **السطحي:** أيام حضور كاملة لا تصل لقاعدة البيانات أو `LocalHrApiServer` رغم ترك البرنامج مفتوحاً.
- **الجذري:**
  1. `attendanceSyncServiceProvider` معرّف في `lib/core/provider/app_database_provider.dart:71-86` كـ Riverpod `Provider` (lazy)، ولا يُقرأ في `bootstrapApp()` داخل `lib/app_bootstrap.dart:98-169`.
  2. دالة `AttendanceSyncService.startAutoSync` في `lib/services/attendance/attendance_sync_service.dart:122-132` تبدأ `Timer.periodic` دون تشغيل مزامنة فورية وقت البدء ودون حارس `_autoSyncInFlight` لمنع تداخل دورات المؤقت إذا استغرق فحص الأجهزة وقتاً.
- **لماذا لم يمسكه الاختبار الموجود:** اختبارات `AttendanceSyncService` الموجودة تنشئ الخدمة مباشرة يدوياً ولا تختبر تفعيلها عند بدء تشغيل التطبيق عبر `bootstrapApp` / `ProviderContainer`.
- **هل هو Regression؟** لا — ربط الإقلاع لم يكن مضافاً في `app_bootstrap.dart`.

## 5. الحل

- **ما تم تغييره:**
  1. إضافة دالة `initializeAttendanceAutoSync(ProviderContainer container, {bool waitForInitialSync = false})` في `lib/app_bootstrap.dart:48-78` واستدعاؤها عند الإقلاع في `bootstrapApp()` (`lib/app_bootstrap.dart:197-200`) بعد تشغيل `LocalHrApiServer`. تقوم الدالة بالاستماع إلى `attendanceSyncServiceProvider` (`fireImmediately: true`) لتشغيل مؤقت المزامنة التلقائية (كل دقيقتين) فوراً مع ضمان إعادة تفعيله تلقائياً لو أعيد بناء `appDatabaseProvider` بعد الاستعادة، وتبدأ سحباً فورياً غير معطِّل للواجهة (`triggeredBy: 'app_start'`).
  2. إضافة حارس `_autoSyncInFlight` ومعامل `runImmediately` في `AttendanceSyncService.startAutoSync` (`lib/services/attendance/attendance_sync_service.dart:109,125-146`) لمنع تداخل دورات المؤقت إذا استغرق فحص الأجهزة وقتاً.
- **لماذا هذا هو الجذري وليس العَرَضي:** يضمن تفعيل مؤقت المزامنة التلقائية فعلياً بمجرد إقلاع التطبيق وإعادة تفعيله تلقائياً عند إعادة تهيئة `appDatabaseProvider` (مثل بعد الاستعادة من نسخة احتياطية)، دون الحاجة لفتح شاشة إدارة الأجهزة.
- **ملفات معدّلة:**
  - `lib/app_bootstrap.dart:35,48-78,197-200`
  - `lib/services/attendance/attendance_sync_service.dart:109,125-146`
  - `test/unit/services/attendance_auto_sync_bootstrap_test.dart`
- **بدائل مرفوضة ولماذا:** الاكتفاء بزر مزامنة يدوي في الواجهة أو في API الخارجي؛ لأنه لا يعالج توقف السحب التلقائي المستمر في الخلفية.

## 6. الاختبارات والتحقق (إجباري)

| البند | القيمة |
|---|---|
| **اختبار انحدار أُضيف** | `test/unit/services/attendance_auto_sync_bootstrap_test.dart` |
| **الحالة التي يغطيها** | تفعيل المزامنة التلقائية عبر `initializeAttendanceAutoSync`، السحب الفوري عند الإقلاع، عدم البدء في نكهات بدون موديول الموظفين، ومنع تداخل دورات `auto_sync` |
| **الأمر المُنفَّذ** | `flutter test --no-pub test/unit/services/attendance_auto_sync_bootstrap_test.dart test/unit/attendance_sync_cursor_test.dart` |
| **النتيجة الفعلية** | `00:03 +9: All tests passed!` (9/9) |
| **تحليل ثابت** | `flutter analyze lib/app_bootstrap.dart lib/services/attendance/attendance_sync_service.dart test/unit/services/attendance_auto_sync_bootstrap_test.dart` ← `No issues found! (ran in 166.0s)` |
| **بناء Drift** | غير مطلوب (لا تعديل على الجداول أو الـDAOs) |

## 7. الأثر الخلفي

- هل يتغير حساب مالي قائم؟ ☒ لا ☐ نعم
- هل يلزم Migration؟ ☒ لا (schemaVersion = 84 كما هو) ☐ نعم
- هل يلزم تحديث النسخ الاحتياطي (قوائم الجداول)؟ ☒ لا ☐ نعم
- خطة الرجوع (Rollback): استرجاع التعديل على `lib/app_bootstrap.dart` و`lib/services/attendance/attendance_sync_service.dart`.

## 8. سجل الحالة

| التاريخ | من | التغيير |
|---|---|---|
| 2026-12-03 | Antigravity | إنشاء البلاغ وتوثيق السبب الجذري في `app_bootstrap.dart` و`attendance_sync_service.dart` |
| 2026-12-03 | Antigravity | تطبيق الإصلاح وتشغيل اختبارات الانحدار (`9/9`) و`flutter analyze` (`No issues found`) |
