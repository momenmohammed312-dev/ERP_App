# BUG-041 — حزمة تحصين ما قبل الإطلاق (توافق إصدار النسخ الاحتياطي، إلغاء حفظ PDF، فحص صحة API، وبناء نظيف)

> بلاغ هندسي وقائي منبثق عن مراجعة ما قبل الإطلاق الميداني (`deploy-checklist`, `deployment-patterns`, `pdf`, `flutter-add-widget-test`, `flutter-add-integration-test`).

---

## 1. البيانات الأساسية

| الحقل | القيمة |
|---|---|
| **رقم البلاغ** | BUG-041 |
| **العنوان** | حد إصدار الاسترجاع مثبّت عند 80 رغم وصول القاعدة إلى 84 + تصفير `user_version` أثناء فحص النسخة + حفظ PDF عند الإلغاء + فحص صحة API سطحي + بناء Release بدون تنظيف صريح |
| **النوع** | Data / Defect / Security / Readiness |
| **الأولوية** | P1 |
| **الحالة** | review |
| **الأبلغ** | مراجعة ما قبل الإطلاق (Antigravity + `skills.sh` audit) |
| **تاريخ البلاغ** | 2026-11-29 |
| **تاريخ الاكتشاف** | مراجعة الجاهزية الميدانية قبل السفر للعميل |
| **نسخة التطبيق** | `2.3.0+1` |
| **الفرع المتأثر** | `integration/all-agents` |

## 2. النطاق التقني

| الحقل | القيمة |
|---|---|
| **الشاشات / المسارات** | `lib/core/database/app_database.dart` · `lib/services/enhanced_backup_service.dart` · `lib/ui/widgets/pdf_preview_dialog.dart` · `lib/services/attendance/local_hr_api_server.dart` · `build_release.ps1` |
| **الـ Feature Flag** | `AppFeatures.isHrOnly` / جميع النكهات عبر المكونات المشتركة |
| **الـ Flavors المتأثرة** | جميع النكهات (`base`, `vegetable`, `clothing`, `hr`, `all`) — تحصين مشترك مع الحفاظ على سلوك `base` |
| **منطقة حساسة** | ☑ نسخ احتياطي · ☑ حضور/ZKTeco · ☑ تقارير PDF · ☑ سكربت البناء |
| **مستوى المخاطرة** | عالٍ — يمس موثوقية استرجاع قواعد البيانات ومراقبة API وتنظيف بناء الإنتاج |

## 3. إعادة الإنتاج والملاحظة المباشرة

1. فحص [enhanced_backup_service.dart](file:///g:/development/POS-Offline-Desktop-main/lib/services/enhanced_backup_service.dart#L449-L455) مع [app_database.dart](file:///g:/development/POS-Offline-Desktop-main/lib/core/database/app_database.dart#L268-L269): `AppDatabase.schemaVersion` يساوي `84` بينما `maxSupportedVersion` كان مثبّتاً عند `80`، والأخطر أن `_verifyDatabaseFile` و`_getDatabaseUserVersion` كانتا تستخدمان `NativeDatabase.ensureOpen(_CheckUser())` (`schemaVersion => 1`) مما كان يكتب `PRAGMA user_version = 1` فوق ترويسة النسخة الاحتياطية قبل ضغطها، فيُفقد رقم الإصدار الحقيقي `84` ويجبر التطبيق على إعادة تشغيل الهجرات بعد الاستعادة.
2. وجود خطأ تنسيق سجل الحجم في `enhanced_backup_service.dart:271` (`$_formatBytes(size)`).
3. في [pdf_preview_dialog.dart](file:///g:/development/POS-Offline-Desktop-main/lib/ui/widgets/pdf_preview_dialog.dart#L125-L138): ضغط المستخدم على `إلغاء` داخل نافذة حفظ الويندوز كان يرجع `null` فيُسقطه الكود تلقائياً إلى الحفظ داخل `Documents\`، كما لم يكن هناك تعقيم لاسم الملف من محارف ويندوز المحظورة.
4. في [local_hr_api_server.dart](file:///g:/development/POS-Offline-Desktop-main/lib/services/attendance/local_hr_api_server.dart#L192-L199): مسار `/api/v1/health` كان يُرجع `200 OK` ثابتاً دون فحص اتصال SQLite الفعلي أو إظهار حالة آخر `Snapshot`.
5. في [build_release.ps1](file:///g:/development/POS-Offline-Desktop-main/build_release.ps1): عدم وجود خيار `-Clean` لمسح بقايا البناء عند التبديل بين النكهات.

## 4. السبب الجذري والحل (Root Cause & Fix)

- **[app_database.dart](file:///g:/development/POS-Offline-Desktop-main/lib/core/database/app_database.dart):** استخراج الثابت الواحد `AppDatabase.currentSchemaVersion = 84` وإسناده إلى `@override int get schemaVersion`.
- **[enhanced_backup_service.dart](file:///g:/development/POS-Offline-Desktop-main/lib/services/enhanced_backup_service.dart):**
  - استبدال `const maxSupportedVersion = 80;` بـ `_db?.schemaVersion ?? AppDatabase.currentSchemaVersion`.
  - تحويل `_verifyDatabaseFile` للفتح بوضع القراءة فقط `sqlite3.open(..., mode: OpenMode.readOnly)` لتشغيل `PRAGMA integrity_check;` بدون تعديل الترويسة أو `user_version`.
  - تحويل `_getDatabaseUserVersion` لقراءة أول 64 بايت من ملف SQLite مباشرة عبر `RandomAccessFile` / `ByteData` (التحقق من توقيع `'SQLite format 3\x00'` وقراءة حقل `user_version` عند الإزاحة `60..63` بصيغة Big-Endian) بدون فتح Drift.
  - إصلاح سجل الحجم `${_formatBytes(size)}`.
- **[pdf_preview_dialog.dart](file:///g:/development/POS-Offline-Desktop-main/lib/ui/widgets/pdf_preview_dialog.dart):**
  - إضافة `PdfPreviewDialog.sanitizeFileName` لإزالة المحارف المحظورة في ويندوز وضمان امتداد `.pdf`.
  - التمييز بين إلغاء المستخدم الصريح (خروج هادئ بدون كتابة أي ملف) وتعذر `FilePicker` (تراجع إلى `Documents`) مع خطاف `@visibleForTesting saveFilePickerOverride`.
- **[local_hr_api_server.dart](file:///g:/development/POS-Offline-Desktop-main/lib/services/attendance/local_hr_api_server.dart):**
  - تحديث `/api/v1/health` لفحص جاهزية قاعدة البيانات فعلياً عبر `_reportService.listEmployeesForApi(limit: 1)` وإرجاع `200` (`status: ok`, `database: ok`) أو `503` (`status: degraded`, `database: error`) مع `lastSnapshotAt` و`lastSnapshotError`.
- **[build_release.ps1](file:///g:/development/POS-Offline-Desktop-main/build_release.ps1):**
  - إضافة المعامل `[switch]$Clean` لتنفيذ `flutter clean` و`flutter pub get` قبل بناء الإصدار عند التبديل بين النكهات.

## 5. الملفات المعدّلة والتحقق (9 ملفات)

1. `lib/core/database/app_database.dart`
2. `lib/services/enhanced_backup_service.dart`
3. `lib/ui/widgets/pdf_preview_dialog.dart`
4. `lib/services/attendance/local_hr_api_server.dart`
5. `build_release.ps1`
6. `test/unit/services/backup_schema_version_bug041_test.dart`
7. `test/widget/pdf_preview_dialog_universal_test.dart`
8. `test/unit/services/local_hr_api_server_test.dart`
9. `MADAR/bug issues/BUG-041-pre-deployment-backup-schema-cap-pdf-cancel-and-api-health.md`

### نتائج التحقق الإلزامي بعد آخر تعديل
| الفحص | النطاق | النتيجة |
|---|---|---|
| فحص PowerShell | `Parser::ParseFile` على `build_release.ps1` | `PS_PARSE_ERRORS=0` |
| التحليل الساكن | `flutter analyze --no-pub` (8 ملفات Dart) | `No issues found! (ran in 4.5s)` |
| اختبارات النسخ الذري التسلسلية | `flutter test --no-pub -j 1 test/unit/services/safe_atomic_backup_test.dart` | `10/10 All tests passed!` |
| اختبارات التغطية والتكامل (6 ملفات) | `backup_schema_version_bug041_test.dart`, `pdf_preview_dialog_universal_test.dart`, `local_hr_api_server_test.dart`, `flavor_hr_isolation_test.dart`, `attendance_reports_page_test.dart`, `staff_reports_center_page_test.dart` | `30/30 All tests passed!` |
| **الإجمالي المعتمد** | **7 ملفات اختبار + التحليل + PowerShell** | **`40/40 passed` + `0` تحذيرات** |

## 6. الأثر الخلفي وسجل الحالة

- **تغييرات Schema / Migration:** لا — لم تتغير أي جداول أو خطوات هجرة (`schemaVersion` ثابت عند `84`).
- **سجل الحالة:**
  - `2026-11-29`: فتح البلاغ وتنفيذ الإصلاحات والتحقق (`40/40 passed`) ونقل الحالة إلى `review`.
