# BUG-052 — فشل إضافة موظف جديد وتضارب `staff_id` بعد الحذف الناعم لآخر الموظفين

---

## 1. البيانات الأساسية

| الحقل | القيمة |
|---|---|
| **رقم البلاغ** | BUG-052 |
| **العنوان** | فشل إضافة موظف جديد (يدوياً أو من البصمة أو الاستيراد) بخطأ `UNIQUE constraint failed: staff_table.staff_id` بعد الحذف الناعم لأعلى الموظفين ترقيماً |
| **النوع** | Data / Defect |
| **الأولوية** | P1 حرجة |
| **الحالة** | review |
| **الأبلغ** | عميل |
| **تاريخ البلاغ** | 2026-12-17 |
| **تاريخ الاكتشاف** | عند عميل (أثناء إضافة موظف جديد بعد حذف موظفين سابقين) |
| **نسخة التطبيق** | 2.3.0+1 |
| **الفرع المتأثر** | `integration/all-agents` |

## 2. النطاق التقني

| الحقل | القيمة |
|---|---|
| **الشاشات / المسارات** | `lib/core/database/dao/staff_management_dao.dart` · `lib/services/staff_management_service.dart` · `lib/services/staff_management_service_simple.dart` · `lib/services/attendance/attendance_sync_service.dart` · `lib/core/services/staff_excel_import_service.dart` · `lib/ui/staff/unmatched_attendance_page.dart` |
| **الـ Feature Flag** | `AppFeatures.hasStaffModule` |
| **الـ Flavors المتأثرة** | `hr` · `base` · `all` |
| **منطقة حساسة** | ☒ رواتب ☒ حضور/ZKTeco ☒ مزامنة |
| **مستوى المخاطرة** | متوسط — إصلاح منطق توليد `staff_id` فقط دون تعديل الجداول أو الحسابات المالية |

## 3. إعادة الإنتاج (إجباري قبل أي إصلاح)

**الخطوات:**
1. إضافة موظفين تجريبيين بأكواد `STAFF0001` و`STAFF0002` و`STAFF0003`.
2. حذف الموظف الأعلى ترقيماً (`STAFF0002` و`STAFF0003`) عبر الحذف الناعم (`deleteStaff`).
3. محاولة إضافة موظف جديد من شاشة الموظفين (`StaffFormPage`)، أو مزامنة بصمة لموظف جديد من جهاز الحضور، أو استيراد موظف من Excel بدون كود.

**البيئة:** Windows · Flutter 3.x · `Flavor.hr` / `Flavor.base`
**النتيجة المتوقعة:** يتم توليد الكود التالي `STAFF0004` وإضافة الموظف بنجاح دون أي تعارض مع الصفوف المحذوفة ناعماً.
**النتيجة الفعلية:** تفشل الإضافة باستثناء `SqliteException(2067): UNIQUE constraint failed: staff_table.staff_id` بسبب محاولة إعادة توليد `STAFF0002` المحذوف.
**قابل للتكرار؟** دائمًا
**الأخطاء أو السجلات:**
> بيانات اختبار وهمية: `STAFF0001` نشط، و`STAFF0002` و`STAFF0003` بحالة `status = 'deleted'`.
> `SqliteException(2067): while executing statement, UNIQUE constraint failed: staff_table.staff_id, constraint failed (code 2067)`

## 4. السبب الجذري (يُملأ بعد الفحص، قبل الإصلاح)

- **السطحي:** عدم ظهور الموظف الجديد بعد الحفظ أو بعد مزامنة جهاز البصمة، وظهور خطأ تكرار `staff_table.staff_id`.
- **الجذري:**
  1. عمود `staffTable.staffId` في `lib/core/database/tables/staff_management_tables.dart:8` يحمل قيد `unique()`، والحذف في `StaffManagementDao.deleteStaff` (`lib/core/database/dao/staff_management_dao.dart:55-61`) هو حذف ناعم (`status = 'deleted'`).
  2. دالة `StaffManagementDao.getAllStaff()` (`lib/core/database/dao/staff_management_dao.dart:27-29`) تستبعد الصفوف ذات `status = 'deleted'`.
  3. جميع المواضع الخمسة المسؤولة عن توليد `STAFFxxxx` كانت تحسب `maxId + 1` اعتماداً على `getAllStaff()` بدلاً من فحص كل الصفوف في `staff_table`:
     - `lib/services/staff_management_service.dart:20-28` (`generateStaffId`)
     - `lib/services/attendance/attendance_sync_service.dart:1633-1640` (`_autoCreateStaffForExternalId`)
     - `lib/core/services/staff_excel_import_service.dart:192-200,269-270,408-409,508-519` (`_generateStaffId` و`existingStaffIds`)
     - `lib/ui/staff/unmatched_attendance_page.dart:104-111`
     - `lib/services/staff_management_service_simple.dart:19-27`
- **لماذا لم يمسكه الاختبار الموجود:** اختبارات `staff_delete_feat027_test.dart` تحققت من استبعاد المحذوف من `getAllStaff()` دون اختبار إنشاء موظف جديد بكود تلقائي بعد حذف آخر صف.
- **هل هو Regression؟** لا — قصور تصميمي منذ اعتماد الحذف الناعم للموظفين.

## 5. الحل

- **ما تم تغييره:**
  1. إضافة `getAllStaffIdsIncludingDeleted()` و`generateNextStaffId({Set<String> extraReserved = const {}})` في `StaffManagementDao` (`lib/core/database/dao/staff_management_dao.dart:31-62`) كمرجع موحد يفحص كل صفوف `staff_table` بما فيها المحذوفة ناعماً (`status = 'deleted'`) مع حلقة أمان ضد أي تصادم.
  2. توحيد جميع مواضع توليد `STAFFxxxx` الخمسة لاستدعاء `generateNextStaffId()` وفحص `getAllStaffIdsIncludingDeleted()` بدلاً من `getAllStaff()`.
  3. استبدال حلقة `while` في `StaffExcelImportService.import()` باستدعاء آمن يمرر `extraReserved: {...existingStaffIds, ...seenStaff}` لمنع أي حلقة لا نهائية أو تصادم أثناء الاستيراد الدفعي.
- **لماذا هذا هو الجذري وليس العَرَضي:** قيد `UNIQUE` في SQLite مفروض على مستوى الجدول كله (نشط ومحذوف)، فاستعلام `staff_id` على كامل الجدول يضمن استحالة إعادة توليد كود مستخدم سابقاً لأي مسار إنشاء موظف.
- **ملفات معدّلة:**
  - `lib/core/database/dao/staff_management_dao.dart:31-62`
  - `lib/services/staff_management_service.dart:20`
  - `lib/services/staff_management_service_simple.dart:19`
  - `lib/services/attendance/attendance_sync_service.dart:1633`
  - `lib/core/services/staff_excel_import_service.dart:192-196,269-271,408-410,508-511`
  - `lib/ui/staff/unmatched_attendance_page.dart:104`
  - `test/unit/bug_052_staff_id_collision_after_delete_test.dart`
- **بدائل مرفوضة ولماذا:**
  - حذف الصفوف المحذوفة نهائياً (Hard Delete): مرفوض لأنه يكسر المراجع المحاسبية والتاريخية للرواتب والحضور.
  - إضافة `try/catch` وإعادة المحاولة عند `SqliteException(2067)`: مرفوض كحل رئيسي لأنه يرقع العرض بدل قراءة كل الأكواد المحجوزة من البداية.

## 6. الاختبارات والتحقق (إجباري)

| البند | القيمة |
|---|---|
| **اختبار انحدار أُضيف** | `test/unit/bug_052_staff_id_collision_after_delete_test.dart` |
| **الحالة التي يغطيها** | 1) `generateNextStaffId` يتجاوز الصفوف المحذوفة ويلتزم بـ `extraReserved`، 2) `StaffManagementService.addNewStaff` بعد حذف آخر موظف، 3) `AttendanceSyncService.syncDevice` ينشئ موظف بصمة جديد دون تصادم، 4) `AttendanceSyncService.processPendingEvents` يعيد معالجة حركة `error` سابقة، 5) `StaffExcelImportService` يتجاوز الأكواد المحذوفة ويرفض الكود المحذوف الصريح |
| **الأمر المُنفَّذ** | `flutter test --no-pub test/unit/bug_052_staff_id_collision_after_delete_test.dart test/unit/staff_delete_feat027_test.dart test/unit/attendance_sync_cursor_test.dart test/unit/services/staff_excel_import_service_test.dart` |
| **النتيجة الفعلية** | `00:13 +18: All tests passed!` (18/18 ناجح) |
| **تحليل ثابت** | `flutter analyze --no-pub lib/core/database/dao/staff_management_dao.dart lib/services/staff_management_service.dart lib/services/staff_management_service_simple.dart lib/services/attendance/attendance_sync_service.dart lib/core/services/staff_excel_import_service.dart lib/ui/staff/unmatched_attendance_page.dart test/unit/bug_052_staff_id_collision_after_delete_test.dart` ← `No issues found! (ran in 13.8s)` |
| **بناء Drift** | غير مطلوب (لا تعديل على الجداول أو المولد) |
| **اختبار يدوي** | بانتظار موافقة صاحب المشروع وبناء النسخة للعميل |

## 7. الأثر الخلفي

- هل يتغير حساب مالي قائم؟ ☒ لا ☐ نعم
- هل يلزم Migration؟ ☒ لا (`schemaVersion = 84` كما هو) ☐ نعم
- هل يلزم تحديث النسخ الاحتياطي (قوائم الجداول)؟ ☒ لا ☐ نعم
- خطة الرجوع (Rollback): استرجاع التعديلات على الملفات الستة المذكورة في القسم 2.

## 8. سجل الحالة

| التاريخ | من | التغيير |
|---|---|---|
| 2026-12-17 | Antigravity | إنشاء البلاغ وتوثيق السبب الجذري في مواضع توليد `staff_id` الخمسة |
| 2026-12-17 | Antigravity | تطبيق الإصلاح الجذري وتشغيل اختبارات الانحدار (`18/18`) و`flutter analyze` (`No issues found`) — الحالة `review` |
