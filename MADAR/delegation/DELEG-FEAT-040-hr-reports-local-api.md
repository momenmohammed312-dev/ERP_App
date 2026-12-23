# DELEG-FEAT-040 — عزل `Flavor.hr` وتقارير الحضور الموحدة وطبقة Local REST API

> توثيق التنفيذ بنظام التفويض متعدد الوكلاء (`madar-delegation` + `opencode-delegate`) لتذكرة `FEAT-040`.

---

## 1. البيانات الأساسية

| الحقل | القيمة |
|---|---|
| **الرقم المرجعي** | DELEG-FEAT-040 |
| **عنوان الميزة** | نكهة `Flavor.hr` + محرك تقارير الحضور الموحدة + خادم Local Loopback REST API وSnapshot Cache |
| **النوع** | ميزة جديدة معمارية |
| **الأولوية** | P1 حرجة |
| **الحالة** | reviewing |
| **الـ Flavor المتأثر** | `hr` (نكهة جديدة معزولة — مع عدم المساس بسلوك `base` / `vegetable` / `clothing`) |
| **الفرع** | `feat/hr-reports-api-sync` من `integration/all-agents` |
| **التاريخ** | 2026-11-28 |

---

## 2. طاقم الوكلاء المفوّض (Model Delegation Fleet)

| الدور | الموديل المعتمد | هل حدث Failover؟ | الموديل البديل المستخدم (إن وجد) |
|---|---|---|---|
| **التفكير والتخطيط المعماري** | Antigravity Planning Model (Gemini 4 Neon) | ☐ لا | — |
| **التنفيذ المحدود + الحوكمة + المراجعة** | Antigravity Orchestrator | — | — |
| **التنفيذ البرمجي والاختبارات (OpenCode Zen — $0.00)** | `opencode/deepseek-v4.1-flash-free` | ☒ نعم | `opencode/big-pickle` (بسبب توقف استجابة `deepseek-v4.1-flash-free` أثناء الاستكشاف الأولي) |

---

## 3. محور التفكير والتخطيط المعماري (Thinking & Architecture Phase)

### 3.1 تحليل المشكلة وثوابت النطاق
* **العزل بين العملاء:** كان `build_release.ps1` يحقن `SUPABASE_URL` من ملف أسرار واحد لكل الإصدارات؛ فتمت إضافة `-Flavor`, `-SecretsFile`, `-DisableCloudSync` وتخصيص نكهة `Flavor.hr` بقاعدة بيانات مستقلة (`pos_hr_database`) وواجهتي الموظفين وتقارير الحضور فقط.
* **الـ API المحلي بدل السحابة:** مع تشغيل التطبيقين على نفس المضيف المحلي، صُمم `LocalHrApiServer` على `127.0.0.1` بمفتاح `X-API-Key` / `Bearer` (قراءة فقط `GET`) مع Atomic Snapshot Cache (`employees.json`, `today.json`, `current_month_general.json`, `meta.json`) لضمان استمرار القراءة حتى عند إغلاق نافذة MADAR.
* **قانون التطابق (Parity Invariant):** كل من `generateEmployeeReport` و`generateGeneralReport` يستدعيان دالة `_buildSummary` واحدة مشتركة، فلا يمكن أن يختلف التقرير العام عن مجموع التقارير الفردية.

### 3.2 البدائل المرفوضة وتبرير الرفض
| البديل المقترح | سبب الرفض |
|---|---|
| إنشاء Flavor باسم عميل محدد | لا يتوسع مع نمو العملاء؛ نكهة `Flavor.hr` العامة تخدم أي عميل موارد بشرية وبصمة |
| إعادة حساب الحضور في التطبيق الخارجي | يسبّب تضارب أرقام التأخير والإضافي والغياب؛ تم حصر الحساب في MADAR وتصدير النتائج Read-Only |
| ربط الخادم المحلي على `0.0.0.0` | غير آمن بدون حاجة شبكية؛ الربط مقيد بـ `InternetAddress.loopbackIPv4` (`127.0.0.1`) |

---

## 4. محور التنفيذ البرمجي (Implementation Phase — `$0.00` OpenCode Zen)

| مسار الملف | نوع التعديل | المنفّذ | الغرض |
|---|---|---|---|
| `lib/core/config/app_flavor.dart` | تعديل | Orchestrator | إضافة `Flavor.hr` (`pos_hr_database`, `مِدار \| MADAR HR`) |
| `lib/core/config/app_features.dart` | تعديل | Orchestrator | إضافة `isHrOnly` و`hasSalesAndPos` وعزل الوحدات |
| `lib/main_hr.dart` | جديد | Orchestrator | نقطة دخول نكهة HR المستقلة |
| `build_release.ps1` | تعديل | Orchestrator | دعم `-Flavor` و`-SecretsFile` و`-DisableCloudSync` |
| `test/unit/flavor_hr_isolation_test.dart` | جديد | Orchestrator | اختبارات عزل نكهة HR وبقاء `base` سليماً |
| `lib/core/database/dao/staff_management_dao.dart` | تعديل | `opencode/big-pickle` | إضافة `getAttendanceByDateRange` |
| `lib/services/attendance/attendance_report_service.dart` | جديد | `opencode/big-pickle` | محرك التقارير الفردية والعامة والتحليلات + `toJson()` |
| `test/unit/services/attendance_report_service_test.dart` | جديد | `opencode/big-pickle` | 8 اختبارات وحدة للتصنيف والتطابق والحالات الحدية |
| `lib/core/services/settings_service.dart` | تعديل | `opencode/big-pickle` | إعدادات الـ API المحلي والمفتاح ومجلد الـ Snapshot |
| `lib/services/attendance/local_hr_api_server.dart` | جديد | `opencode/big-pickle` | خادم HTTP loopback آمن + كاتب Snapshot ذري |
| `lib/app_bootstrap.dart` | تعديل | `opencode/big-pickle` | تشغيل `LocalHrApiServer` تلقائياً على سطح المكتب عند التفعيل |
| `lib/services/attendance/attendance_sync_service.dart` | تعديل | `opencode/big-pickle` | تحديث الـ Snapshot تلقائياً بعد مزامنة البصمة |
| `test/unit/services/local_hr_api_server_test.dart` | جديد | `opencode/big-pickle` | 9 اختبارات تكامل HTTP حقيقية على `127.0.0.1:0` |
| `lib/ui/staff/attendance_reports_page.dart` | جديد | `opencode/big-pickle` + Orchestrator fix | شاشة التقارير (عام/فردي + تحليلات + PDF RTL/Excel + حوار الـ API) |
| `lib/ui/staff/employee_dashboard_page.dart` | تعديل | `opencode/big-pickle` + Orchestrator fix | زر فتح تقارير الحضور والانصراف |
| `lib/ui/reports/reports_page.dart` | تعديل | Orchestrator | بطاقة تقارير الحضور والانصراف في صفحة التقارير |
| `lib/ui/home/modern_home.dart` | تعديل | Orchestrator | وضع تبويبتي `Flavor.hr` فقط دون مساس بباقي النكهات |
| `test/widget/attendance_reports_page_test.dart` | جديد | Orchestrator | اختبارات الواجهة (داكن/فاتح + RTL + تبويبات `Flavor.hr`) |
| `scripts/backup_external_sqlite_to_cloud.ps1` | جديد | Orchestrator | نسخ احتياطي آمن لقواعد SQLite الخارجية (`sqlite3.backup` + SHA-256) |
| `docs/hr_api_integration_guide.md` | جديد | Orchestrator | دليل التكامل القياسي + عقد الـ REST API ومقتطف Laravel/Guzzle |

---

## 5. محور المراجعة والتحقق (Orchestrator Re-Verification Gates)

| الأمر المُنفَّذ | النتيجة الحرفية | الحالة |
|---|---|---|
| `flutter analyze` (17 ملفاً جديداً ومعدّلاً) | `No issues found! (ran in 9.1s)` | ☒ ناجح |
| `flutter test` (8 ملفات: flavor + reports + API + widget + 3 attendance regression) | `00:40 +74: All tests passed!` (74/74) | ☒ ناجح |
| Dry-run لـ `scripts/backup_external_sqlite_to_cloud.ps1` | `SHA-256 matched + 100% row restore verified (WAL mode)` | ☒ ناجح |
| فحص سرية بيانات العملاء (`Select-String`) | `0 matches` | ☒ ناجح |

* **التكلفة الإجمالية للتفويض على OpenCode Zen:** `$0.00`.
* **قرار المراجع:** APPROVED for `FEAT-040` internal merge & on-site pilot.
