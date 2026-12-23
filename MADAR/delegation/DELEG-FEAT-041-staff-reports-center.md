# DELEG-FEAT-041 — تفويض تطوير مركز تقارير الموظفين الشامل داخل مدار ERP

| الحقل | القيمة |
|---|---|
| **التذكرة** | `FEAT-041` ([FEAT-041-staff-reports-center.md](file:///g:/development/POS-Offline-Desktop-main/MADAR/bug%20issues/FEAT-041-staff-reports-center.md)) |
| **مهمة Notion** | `426ac9ca-77d5-8178-93dd-e8e8464b14b2` |
| **تاريخ التنفيذ** | 2026-11-28 |
| **نموذج التخطيط والمراجعة** | Claude / Antigravity Orchestrator |
| **نموذج التنفيذ المفوّض** | `opencode/big-pickle` via `opencode-delegate` (`relay.mjs`) — التكلفة: `$0.00` |
| **النتيجة النهائية** | **Passed 41/41 tests** + **`No issues found!`** على 13 ملفاً |

---

## 1. ملخص المراحل المفوّضة

1. **طبقة المحرك الخلفي والتصدير والـ API (`ses_ddc728ccfffeeKxrZzawG4zgng`):**
   - `lib/core/database/dao/staff_management_dao.dart`: إضافة استعلامات الفترة الزمنية الدفعية للرواتب والسلف والإجازات والمكافآت والجزاءات دون أي تغيير على Schema أو Migrations.
   - `lib/services/staff/staff_reports_center_service.dart`: محرك التقارير الموحّد لـ 6 أنواع تقارير (`comprehensive`, `payroll`, `attendance`, `departure`, `advances`, `permissions`)، ونطاقي (`allEmployees`, `singleEmployee`)، مع احترام صلاحيات الرواتب والخط الزمني للحركات.
   - `lib/services/staff/staff_report_export_builder.dart`: مصدّر Dataset موحّد يضمن تطابق إجماليات الشاشة مع CSV (UTF-8 BOM) وExcel `.xlsx` وPDF RTL.
   - `lib/services/attendance/local_hr_api_server.dart` و`lib/app_bootstrap.dart`: إضافة `/api/v1/staff/reports/summary` و`/api/v1/staff/reports/employee/{staffId}` مع حراسة `403 SALARY_ACCESS_DENIED`.

2. **واجهة المركز والربط داخل التطبيق (`ses_ddc5e4a25ffeU5JAsdCUSCgPVR`):**
   - `lib/ui/staff/staff_reports_center_page.dart`: شاشة مركز التقارير الداعمة للوضعين الليلي والفاتح والاتجاه العربي RTL والفرز والبحث والتصفية والتصدير.
   - ربط الدخول من `EmployeeDashboardPage` و`StaffDetailsPage` و`ReportsPage` وتبويب `ModernHomeScreen` لنكهة `Flavor.hr`.

---

## 2. تدقيق الكود والتحسينات المضافة من المنسق (Code Review Delta)

- **إصلاح تحميل خط PDF العربي:** استبدال المرجع غير الموجود `NotoNaskhArabic-Bold.ttf` بالخط المتوفر فعلياً `NotoNaskhArabic-Regular.ttf` في `StaffReportExportBuilder.buildPdfBytes`.
- **حماية `include_salaries=true` في الـ API:** تعزيز فحص `403 SALARY_ACCESS_DENIED` لمنع تمرير الرواتب عبر `type=comprehensive&include_salaries=true` عند تعطيل `allowSalaryApiExport`.
- **دقة حساب عدم تسجيل الانصراف:** استثناء أيام `absent` و`leave` وتقييد `missingCheckOut` بالأيام التي سُجّل فيها حضور بدون انصراف فعلي (`checkInTime != null && checkOutTime == null`).
- **دعم فلتر `'الكل'` العربي:** تطبيع `'الكل'` بجانب `'all'` داخل `_normalizedFilter`.
- **معالجة تشوّه نصوص Shell `$` من OpenCode:** إصلاح متغيرات Dart String Interpolation في `staff_reports_center_page.dart` وتحديث `DropdownButtonFormField` لاستخدام `ValueKey` + `initialValue` لإزالة تحذيرات Flutter الموقوفة (`deprecated_member_use`).
- **اختبارات شاملة:** كتابة وتمرير `test/unit/services/staff_reports_center_service_test.dart` (8/8) و`test/widget/staff_reports_center_page_test.dart` (4/4) وتحديث توقع عنوان التبويب الثاني في `test/widget/attendance_reports_page_test.dart`.
