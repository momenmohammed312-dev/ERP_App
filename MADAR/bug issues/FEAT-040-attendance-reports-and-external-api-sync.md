# FEAT-040 — تقارير الحضور الموحدة (فردي وعام + تحليلات) ونكهة `Flavor.hr` وطبقة Local REST API + Snapshot Cache

> تذكرة تطوير ميزة قياسية في MADAR ERP: عزل نكهة `Flavor.hr` لعملاء الموارد البشرية فقط + محرك تقارير الحضور والتحليلات الموحّد + طبقة Local Loopback REST API (`127.0.0.1:47821`) وSnapshot Cache معزولين عن Supabase لمنع أي تعارض بين العملاء.

---

## 1. البيانات الأساسية

| الحقل | القيمة |
|---|---|
| **الرقم** | FEAT-040 |
| **العنوان** | تقارير الحضور الموحدة (فردي وعام + تحليلات) ونكهة `Flavor.hr` وطبقة Local REST API |
| **النوع** | ميزة جديدة معمارية |
| **الأولوية** | P1 |
| **الحالة** | review |
| **الطلب** | صاحب المشروع (تفعيل وحدة الموظفين والبصمة والتقارير كمنتج معزول مع API للتكامل المحلي) |
| **التاريخ** | 2026-11-28 |
| **الفرع** | `feat/hr-reports-api-sync` من `integration/all-agents` |

## 2. القيمة والسبب التجاري

- **المشكلة التي يحلها:**
  1. وحدة الموظفين والبصمة في MADAR ERP كانت تفتقد خدمة تقارير موحّدة تُنتج تقرير حضور فردي، وتقرير حضور عام لكل الموظفين، وتحليلات حضور مجمّعة (التأخير، الغياب، الإضافي، ساعات العمل، نسبة الالتزام) بصيغة قابلة للعرض والطباعة والتصدير عبر API.
  2. بناء نسخ الإصدار كان يمرّر `SUPABASE_URL` مشتركاً من `build_secrets.local.json` مما يعرّض العملاء غير السحابيين لخطر الاتصال ببيئة سحابية مشتركة، كما كانت جميع النكهات تحمّل وحدات المبيعات والمخازن.
- **النتيجة المتوقعة:**
  - نكهة مستقلة `Flavor.hr` (`lib/main_hr.dart` + `pos_hr_database`) وخيار `-DisableCloudSync` و`-SecretsFile` في `build_release.ps1` لضمان عزل كامل بين العملاء.
  - جعل MADAR ERP المصدر الوحيد للحقيقة (Single Source of Truth) لبيانات الموظفين والحضور والحسابات عبر `AttendanceReportService`.
  - تطابق 100% بين أرقام شاشات MADAR، وملفات PDF/Excel RTL المصدّرة، ومخرجات الـ Local Loopback REST API (`127.0.0.1:47821`) والـ Atomic Snapshot Cache.
- **لو اتأجل، ما الضرر:** احتمال تداخل إعدادات السحابة بين العملاء أو تضارب حسابات الحضور بين MADAR والأنظمة الخارجية.

## 3. المتطلبات (Requirements)

**يجب أن يفعل (Must):**
1. إضافة نكهة `Flavor.hr` في `AppFlavor` و`AppFeatures` (`isHrOnly`, `hasSalesAndPos`) و`lib/main_hr.dart` و`ModernHomeScreen` (تبويبتان فقط: الموظفين + تقارير الحضور) دون أي مساس بـ `Flavor.base`، وتحديث `build_release.ps1` لدعم `-Flavor` و`-SecretsFile` و`-DisableCloudSync`.
2. إضافة `StaffManagementDao.getAttendanceByDateRange(startDate, endDate)` وإنشاء `AttendanceReportService` (`lib/services/attendance/attendance_report_service.dart`) لإنتاج `EmployeeAttendanceReport` و`GeneralAttendanceReport` و`AttendanceAnalytics` من نفس دالة `_buildSummary`.
3. إنشاء شاشة `AttendanceReportsPage` (`lib/ui/staff/attendance_reports_page.dart`) بتبويبي التقرير العام والفردي وبطاقات التحليلات وتصدير PDF عربي RTL وExcel `.xlsx` + نافذة `LocalHrApiSettingsDialog`، وربطها في `EmployeeDashboardPage` و`ReportsPage` و`ModernHomeScreen`.
4. إنشاء خادم `LocalHrApiServer` (`lib/services/attendance/local_hr_api_server.dart`) مربوط حصراً بـ `127.0.0.1` بمفتاح `X-API-Key` / `Authorization: Bearer` ذي مقارنة زمنية ثابتة، و5 نقاط نهاية للقراءة فقط (`/api/v1/health`, `/api/v1/employees`, `/api/v1/attendance/reports/today`, `/api/v1/attendance/reports/general`, `/api/v1/attendance/reports/employee/{staffId}`)، مع كاتب Atomic Snapshot (`employees.json`, `today.json`, `current_month_general.json`, `meta.json`) يعمل عند البدء وبعد مزامنة البصمة.
5. توفير سكربت باك أب سحابي آمن لقواعد SQLite الخارجية (`scripts/backup_external_sqlite_to_cloud.ps1` عبر `sqlite3.Connection.backup()` + `.sha256`) ودليل تكامل معياري (`docs/hr_api_integration_guide.md`).

**لا يجب أن يفعل (Out of scope):**
- ربط أو تعديل وحدات نقاط البيع، المبيعات، المشتريات، العملاء، الموردين، أو التصنيع.
- بناء نسخة Web أو Mobile من تطبيق MADAR نفسه (يعمل MADAR على Desktop LAN فقط).
- تعديل سجلات الحضور أو الموظفين ثنائي الاتجاه من الأنظمة الخارجية (واجهة الـ API الخارجية للقراءة فقط Read-Only).

**قواعد العمل الدقيقة:**
> - مصدر الحقيقة للحسابات هو `AttendanceCalculationEngine` و`StaffTable` (وليس `Employees` القديم).
> - قانون التطابق: `Σ(employee rows in GeneralAttendanceReport) == Σ(EmployeeAttendanceReport per staff)` لنفس الفترة ونفس الفلتر.
> - الخادم المحلي يربط حصراً على `InternetAddress.loopbackIPv4` (`127.0.0.1`) ويرفض أي طلب غير `GET` برمز `405` وأي مفتاح غير صالح برمز `401`.

## 4. معايير القبول (Acceptance Criteria) — إجبارية قبل التنفيذ

- [x] AC1: `AttendanceReportService` ينتج تقريراً فردياً وعاماً وتحليلات متطابقة 100% لنفس البيانات، ويدعم `toJson()` مطابقاً لعقد الـ API (`8/8` unit tests passed).
- [x] AC2: شاشة `AttendanceReportsPage` تعرض التقرير العام والفردي وبطاقات التحليلات وتصدّر PDF عربي RTL وExcel سليمي التنسيق والاتجاه والأرقام في الوضعين الفاتح والداكن (`3/3` widget tests passed).
- [x] AC3: جميع اختبارات الحالات الحدية تمر: يوم عمل بدون بصمة (غياب)، تأخير ضمن فترة السماح vs بعدها، إذن جزئي، إضافي، موظف محذوف/غير موجود، فترة فارغة بدون `NaN`/`Infinity`.
- [x] AC4: نكهة `Flavor.hr` تعزل قاعدة البيانات (`pos_hr_database`) والواجهات (تبويبتان HR فقط) و`build_release.ps1 -DisableCloudSync` يعزل إعدادات Supabase دون أي مساس بـ `Flavor.base` (`9/9` isolation tests passed).
- [x] AC5: نقاط الـ API المحمية على `127.0.0.1` ترفض الطلبات غير المصرح بها (`401`) والطرق غير `GET` (`405`) والتواريخ الخاطئة (`400`) وتُرجع JSON مطابقاً للعقد، والـ Snapshot يُحدّث ذرياً (`9/9` server integration tests passed).
- [x] AC6: سلوك عربي RTL سليم في شاشات التقارير و`AttendanceReportsPage`.
- [x] AC7: نجاح اختبار `scripts/backup_external_sqlite_to_cloud.ps1` عملياً (Dry-run مع WAL mode + تحقق SHA-256 + مطابقة الصفوف بعد الاسترجاع) — بانتظار التنفيذ الميداني النهائي للربط على بيئة التشغيل.

## 5. الأثر التقني

| البُعد | التقييم |
|---|---|
| **الطبقات المتأثرة** | `config/` · `dao/` · `services/attendance/` · `core/services/` · `ui/staff/` · `ui/reports/` · `ui/home/` · `scripts/` · `docs/` |
| **جدول جديد؟** | ☒ لا — إعادة استخدام كاملة لـ `StaffTable` و`AttendanceTable` و`BiometricDevices` دون تغيير الـ Schema |
| **Migration؟** | ☒ لا — صفر تغييرات على جداول SQLite أو خطوات `onUpgrade` |
| **المناطق الحساسة** | ☒ ترخيص · ☐ رواتب · ☐ تصنيع · ☐ دفتر · ☐ فواتير · ☐ نقد · ☒ نسخ · ☒ حضور · ☒ مزامنة |
| **Flavors** | نكهة `Flavor.hr` معزولة عبر `AppFeatures.isHrOnly` / `hasSalesAndPos` و`lib/main_hr.dart` بدون المساس بـ `Flavor.base` |
| **Atomicity** | كتابة ملفات Snapshot تتم عبر `.tmp` + `rename`، وبقراءة غير متداخلة مع مسار سحب البصمة |
| **الأداء** | جلب الحضور للفترة عبر استعلام واحد مفهرس (`getAttendanceByDateRange`) والتجميع في الذاكرة O(N) |
| **التراجع** | يمكن تعطيل الخادم المحلي عبر `SettingsService.setLocalHrApiEnabled(false)` دون أي أثر على العمل المحلي في MADAR |

## 6. خطة التنفيذ والاختبار

**خطوات التنفيذ المنفذة:**
1. عزل النكهة وإعدادات الإصدار (`app_flavor.dart`, `app_features.dart`, `main_hr.dart`, `modern_home.dart`, `build_release.ps1`).
2. محرك تقارير الحضور الموحّد (`staff_management_dao.dart`, `attendance_report_service.dart`).
3. خادم الـ Local Loopback REST API وSnapshot Cache (`settings_service.dart`, `local_hr_api_server.dart`, `app_bootstrap.dart`, `attendance_sync_service.dart`).
4. واجهة التقارير والتحكم وتصدير PDF/Excel (`attendance_reports_page.dart`, `employee_dashboard_page.dart`, `reports_page.dart`, `modern_home.dart`).
5. حزمة الباك أب ودليل التكامل (`scripts/backup_external_sqlite_to_cloud.ps1`, `docs/hr_api_integration_guide.md`).

**نتائج الاختبارات الفعلية:**
| النوع | الملف | النتيجة |
|---|---|---|
| Static Analysis | `flutter analyze` (17 ملفاً) | `No issues found! (ran in 9.1s)` |
| Unit (Flavors) | `test/unit/app_flavor_test.dart` + `test/unit/flavor_hr_isolation_test.dart` | `9/9 passed` |
| Unit (Reports) | `test/unit/services/attendance_report_service_test.dart` | `8/8 passed` |
| Integration (API) | `test/unit/services/local_hr_api_server_test.dart` | `9/9 passed` |
| Widget (UI + HR tabs) | `test/widget/attendance_reports_page_test.dart` | `3/3 passed` |
| Regression (Attendance) | `attendance_sync_cursor_test` + `attendance_device_engine_test` + `attendance_deduction_calculator_test` | `All passed (74/74 total across all 8 suites)` |
| Backup Dry-Run | `scripts/backup_external_sqlite_to_cloud.ps1` | `SHA-256 matched + 100% row restore verified` |

## 7. قرار النطاق / التسعير (عند طلب عميل)

| البند | القرار |
|---|---|
| ما هو داخل العقد الحالي؟ | موديول الموظفين + البصمة + تقارير الحضور (فردي وعام + تحليلات) + Local REST API & Snapshot + النسخ الاحتياطي المشفر |
| ما يحتاج إضافة مدفوعة؟ | اسم الدومين السنوي (~$10–12/سنة على حساب العميل) + أي موديولات إضافية لاحقاً كمرحلة ثانية منفصلة |
| تقدير الجهد / الجدول | تم إنجاز التطوير الداخلي والاختبارات؛ المتبقي التركيب الميداني والربط النهائي |
| **موافقة صاحب المشروع** | ☒ موافق — التاريخ: 2026-11-28 |

## 8. سجل الحالة

| التاريخ | من | التغيير |
|---|---|---|
| 2026-11-28 | Antigravity | إنشاء التذكرة `FEAT-040` واعتماد نطاق مرحلة 1 |
| 2026-11-28 | Antigravity + OpenCode (`big-pickle`) | إتمام تنفيذ المراحل 1–5 واجتياز 74/74 اختبار وتحليل نظيف وتحويل الحالة إلى `review` |
