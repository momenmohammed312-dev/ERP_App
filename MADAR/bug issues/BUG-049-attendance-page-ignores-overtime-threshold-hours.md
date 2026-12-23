# BUG-049 — كارت خصومات الحضور في شاشة الموظف يتجاهل إعداد ساعات العمل اليومية (`overtime_threshold_hours`)

---

## 1. البيانات الأساسية

| الحقل | القيمة |
|---|---|
| **رقم البلاغ** | BUG-049 |
| **العنوان** | `AttendancePage` يحسب سعر الساعة وخصم التأخير/الإذن على 8 ساعات ثابتة ويتجاهل `overtime_threshold_hours` خلافاً لكشف المرتب وAPI |
| **النوع** | Defect |
| **الأولوية** | P2 عالية |
| **الحالة** | open |
| **الأبلغ** | عميل / مطوّر |
| **تاريخ البلاغ** | 2026-12-03 |
| **تاريخ الاكتشاف** | أثناء مراجعة تطابق خصومات الحضور مع إعدادات `AttendanceSettingsPage` |
| **نسخة التطبيق** | 2.3.0+1 |
| **الفرع المتأثر** | `integration/all-agents` |

## 2. النطاق التقني

| الحقل | القيمة |
|---|---|
| **الشاشات / المسارات** | `lib/ui/staff/attendance_page.dart` |
| **الـ Feature Flag** | `AppFeatures.hasStaffModule` |
| **الـ Flavors المتأثرة** | `hr` · `base` · `all` |
| **منطقة حساسة** | ☒ رواتب ☒ حضور/ZKTeco |
| **مستوى المخاطرة** | متوسط |

## 3. إعادة الإنتاج (إجباري قبل أي إصلاح)

**الخطوات:**
1. فتح `إعدادات الحضور والانصراف` (`AttendanceSettingsPage`) وتعيين `ساعات العمل اليومية` (`overtime_threshold_hours`) إلى `10` أو `12` ساعة.
2. وجود موظف (شهري أو أسبوعي دون `hourlyRate` يدوي) لديه تأخير أو إذن ساعي.
3. مقارنة خصم التأخير المعروض في كارت الحضور داخل `AttendancePage` مع قيمة الخصم في كشف المرتب (`StaffManagementService.calculatePayroll`) وتقرير `/api/v1/attendance/reports/weekly-settlement`.

**البيئة:** Windows · Flutter 3.x · `Flavor.hr` / `Flavor.base`
**النتيجة المتوقعة:** تطابق تام في سعر الساعة وخصم التأخير والإذن بين كارت الحضور وكشف المرتب والـ API.
**النتيجة الفعلية:** كشف المرتب و`LocalHrApiServer` يقسمان على `10` أو `12` ساعة (حسب الإعداد)، بينما كارت الحضور في `AttendancePage` يقسم على `8.0` ساعات افتراضية فيعرض خصماً أكبر.
**قابل للتكرار؟** دائماً

## 4. السبب الجذري

- **السطحي:** اختلاف قيمة خصم التأخير والإذن في كارت شاشة الحضور عن كشف المرتب عند تغيير ساعات العمل اليومية عن 8 ساعات.
- **الجذري:**
  1. `AttendancePage` (`lib/ui/staff/attendance_page.dart:131-160`) لا يقرأ `overtime_threshold_hours` من `attendance_settings`.
  2. `_computeDeductions` (`lib/ui/staff/attendance_page.dart:967-986`) يستدعي `computeAttendanceDeductions(...)` دون تمرير `standardHoursPerDay`، فيعتمد القيمة الافتراضية `8.0` (`AttendanceDeductionRules.defaultStandardHoursPerDay`)، على عكس `StaffManagementService.calculatePayroll` (`lib/services/staff_management_service.dart:1152-1154`) و`AttendanceReportService.generateWeeklySettlement` (`lib/services/attendance/attendance_report_service.dart:541-543`).
- **لماذا لم يمسكه الاختبار الموجود:** اختبارات تطابق الحضور والمرتب تستخدم الإعداد الافتراضي (`8` ساعات).
- **هل هو Regression؟** لا.

## 5. الحل

- **الحل المطلوب برمجياً (قيد التنفيذ لاحقاً):**
  1. قراءة `overtime_threshold_hours` في `AttendancePage` (أو جلب `ScheduleConfig` عبر `AttendanceCalculationEngine.getScheduleForStaff`).
  2. تمرير `standardHoursPerDay` إلى `computeAttendanceDeductions` داخل `_computeDeductions` في `lib/ui/staff/attendance_page.dart:968-986`.

## 6. الاختبارات والتحقق

| البند | القيمة |
|---|---|
| **اختبار انحدار مطلوب** | اختبار وحدة/ودجت يثبت تطابق خصم `AttendancePage` مع `StaffManagementService` عند `overtime_threshold_hours = 12` |

## 7. الأثر الخلفي

- هل يتغير حساب مالي قائم؟ ☒ لا (توحيد عرض كارت الحضور مع كشف المرتب والـ API).
- هل يلزم Migration؟ ☒ لا (`schemaVersion = 84`).

## 8. سجل الحالة

| التاريخ | من | التغيير |
|---|---|---|
| 2026-12-03 | Antigravity | إنشاء البلاغ وتحديد موضع السبب الجذري في `attendance_page.dart` |
