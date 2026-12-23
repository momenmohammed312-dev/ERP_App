# FEAT-041 — مركز تقارير الموظفين الشامل داخل مدار ERP

> تذكرة تطوير ميزة قياسية في MADAR ERP: إضافة مركز تقارير شامل داخل وحدة الموظفين يعرض تقارير مجمعة لكل الموظفين وتقارير تفصيلية لموظف محدد، ويغطي الرواتب والحضور والانصراف والسلف والأذونات والتقرير الشامل، مع احترام صلاحيات المستخدمين وتطابق الأرقام عبر الشاشة والملفات المصدّرة وطبقة API Read-Only.

---

## 1. البيانات الأساسية

| الحقل | القيمة |
|---|---|
| **الرقم** | FEAT-041 |
| **العنوان** | مركز تقارير الموظفين الشامل داخل مدار ERP |
| **النوع** | ميزة جديدة معمارية |
| **الأولوية** | P1 |
| **الحالة** | review |
| **المساحة** | ERP — وحدة الموظفين والتقارير |
| **الطلب** | مالك المشروع (Notion Task: `426ac9ca-77d5-8178-93dd-e8e8464b14b2`) |
| **التاريخ** | 2026-11-28 |
| **مرتبط بـ** | `FEAT-040` (#77) |

## 2. القيمة والسبب التجاري

- **المشكلة التي يحلها:**
  - رغم وجود تقرير الحضور الموحد في `FEAT-040` وشاشة صرف الرواتب في `StaffExpensesReport`، يفتقر نظام الموظفين إلى **مركز تقارير موحّد** داخل وحدة الموظفين يجمع كل حركات الموظف (الرواتب، الحضور، الانصراف، السلف، الأذونات، والملف الشامل) في شاشة واحدة سواءً لعموم الموظفين أو لموظف محدد.
- **النتيجة المتوقعة:**
  - الوصول المباشر لتقارير الموظفين من داخل وحدة الموظفين (`EmployeeDashboardPage` و`StaffDetailsPage` وتبويب `Flavor.hr` وشاشة التقارير العامة).
  - تطابق 100% بين الأرقام المعروضة على الشاشة وملفات التصدير (PDF RTL / Excel / CSV) ومخرجات الـ API Read-Only، باستخدام قواعد مدار الحالية كمصدر وحيد للحقيقة دون إعادة حساب في الواجهة.
  - حماية بيانات الرواتب والاستقطاعات وفق مصفوفة الصلاحيات (`Permission.viewSalaries` / `Permission.manageSalaries`).

## 3. المتطلبات ونطاق الـ Feature

- [x] إضافة مدخل **تقارير الموظفين** داخل شاشة الموظفين (`EmployeeDashboardPage` و`StaffDetailsPage`).
- [x] إضافة اختيار نطاق التقرير: كل الموظفين أو موظف محدد.
- [x] إضافة فلاتر الفترة الزمنية، القسم، الوظيفة، حالة الموظف، والبحث، ونوع التقرير، والفرز.
- [x] إضافة تقرير الرواتب: إجمالي الرواتب، صافي المستحق، البدلات، الخصومات، الإضافي، والسلف/الاستقطاعات.
- [x] إضافة تقرير الحضور: أيام وساعات الحضور، الغياب، التأخير، العمل الإضافي، ونسبة الالتزام.
- [x] إضافة تقرير الانصراف: أوقات الانصراف، الانصراف المبكر، وأيام عدم تسجيل الانصراف، وساعات العمل الفعلية.
- [x] إضافة تقرير السلف: السلف المصروفة، المسددة، المتبقية، وجدول الخصم.
- [x] إضافة تقرير الأذونات: عدد الأذونات، أنواعها، مدتها، وحالتها.
- [x] إضافة تقرير شامل لملف الموظف يجمع كل ما سبق في عرض واحد + الخط الزمني للحركات.
- [x] دعم العرض الجدولي مع الإجماليات، الفرز، البحث، والتصفية.
- [x] دعم الطباعة والتصدير إلى PDF وExcel وCSV، مع الحفاظ على نفس الأرقام الظاهرة داخل النظام.
- [x] تطبيق صلاحيات الوصول بحيث لا تظهر بيانات الرواتب إلا للمستخدمين المصرح لهم.
- [x] تجهيز طبقة API Read-Only لإتاحة التقارير للتطبيقات المرتبطة دون إعادة احتساب البيانات (`/api/v1/staff/reports/summary` و`/api/v1/staff/reports/employee/{staffId}`).

**قواعد العمل الدقيقة:**
> - إعادة استخدام `StaffTable`, `AttendanceTable`, `PayrollTable`, `StaffAdvances`, `Vacations`, `RewardsPenalties` بدون أي تغييرات في Schema أو Migrations.
> - الاعتماد على `AttendanceReportService` ومحرك الحضور المخزن كـ Single Source of Truth، وقراءة كشوف الرواتب المخزنة في `PayrollTable` دون إعادة احتسابها.
> - حجب بيانات الرواتب بالكامل عن المستخدمين غير المصرح لهم (`!PermissionValidator.hasPermission(user, Permission.viewSalaries)`) وتقييد مسارات الرواتب في API بـ `403 SALARY_ACCESS_DENIED` ما لم يُفعّل التصدير صراحةً.

## 4. معايير القبول (Acceptance Criteria)

- [x] AC1: يمكن فتح التقارير من داخل وحدة الموظفين (`EmployeeDashboardPage` و`StaffDetailsPage`) دون الانتقال إلى شاشة خارجية غير مرتبطة بالسياق.
- [x] AC2: يمكن إنشاء تقرير عام لكل الموظفين، أو تقرير تفصيلي لموظف واحد، مع تحديد فترة زمنية.
- [x] AC3: تشمل أنواع التقارير الرواتب، الحضور، الانصراف، السلف، الأذونات، والتقرير الشامل.
- [x] AC4: تتطابق الإجماليات في الشاشة مع ملفات PDF وExcel وCSV المصدّرة (مُتحقّق آلياً عبر `StaffReportExportBuilder` وUnit Test).
- [x] AC5: تظهر حالات عدم وجود بيانات برسالة واضحة، ولا يحدث تعارض أو تكرار في الإجماليات.
- [x] AC6: تحترم التقارير صلاحيات المستخدمين وتحمي بيانات الرواتب والاستقطاعات في الواجهة والمحرك والـ API.
- [x] AC7: تعمل التقارير في وضع Offline داخل MADAR، مع قابلية استهلاكها للقراءة فقط عبر طبقة الـ API المحلية على `127.0.0.1`.

## 5. الأثر التقني

| البُعد | التقييم |
|---|---|
| **الطبقات المتأثرة** | `dao/` · `services/staff/` · `services/attendance/` · `ui/staff/` · `ui/reports/` · `ui/home/` |
| **جدول جديد؟** | ☒ لا — إعادة استخدام كاملة لجداول `StaffTable` و`AttendanceTable` و`PayrollTable` و`StaffAdvances` و`Vacations` و`RewardsPenalties` |
| **Migration؟** | ☒ لا — صفر تغييرات على Schema أو خطوات `onUpgrade` |
| **المناطق الحساسة** | ☒ رواتب · ☒ حضور · ☒ صلاحيات · ☒ مزامنة API |
| **Flavors** | دعم كامل داخل نكهات الموظفين وتحديث التبويب الثاني في `Flavor.hr` (`تقارير الموظفين`) دون أي مساس بـ `Flavor.base` |
| **الأداء** | استعلامات دفعية مفهرسة بالتاريخ في `StaffManagementDao` وتجميع خطي في الذاكرة O(N) |

## 6. الملفات المنفّذة ونتائج التحقق

**الملفات الجديدة والمعدّلة:**
- `lib/core/database/dao/staff_management_dao.dart`
- `lib/services/staff/staff_reports_center_service.dart`
- `lib/services/staff/staff_report_export_builder.dart`
- `lib/services/attendance/local_hr_api_server.dart`
- `lib/app_bootstrap.dart`
- `lib/ui/staff/staff_reports_center_page.dart`
- `lib/ui/staff/employee_dashboard_page.dart`
- `lib/ui/staff/staff_details_page.dart`
- `lib/ui/reports/reports_page.dart`
- `lib/ui/home/modern_home.dart`
- `test/unit/services/staff_reports_center_service_test.dart`
- `test/widget/staff_reports_center_page_test.dart`
- `test/widget/attendance_reports_page_test.dart`
- `MADAR/delegation/DELEG-FEAT-041-staff-reports-center.md`

**نتائج التحقق الفعلية:**
| الفحص | النطاق | النتيجة |
|---|---|---|
| Static Analysis (`flutter analyze --no-pub`) | 13 ملفاً (Backend + Export + API + UI + Tests) | `No issues found!` |
| Unit + API + Export (`staff_reports_center_service_test.dart`, `attendance_report_service_test.dart`, `local_hr_api_server_test.dart`) | محرك التقارير + الحضور الموحّد + التصدير + الـ API | `25/25 All tests passed!` |
| Widget + Flavor Isolation (`staff_reports_center_page_test.dart`, `attendance_reports_page_test.dart`, `flavor_hr_isolation_test.dart`, `app_flavor_test.dart`) | واجهة المركز (ليلي/نهاري RTL + RBAC + Empty State) + عزل `Flavor.hr` | `16/16 All tests passed!` |
| PII Audit | جميع ملفات `FEAT-041` | `0` مطابقات لبيانات عملاء حقيقية |

## 7. سجل الحالة

| التاريخ | من | التغيير |
|---|---|---|
| 2026-11-28 | Antigravity | فتح التذكرة `FEAT-041` مطابقةً لمهمة Notion `426ac9ca-77d5-8178-93dd-e8e8464b14b2` والبدء بالتنفيذ |
| 2026-11-28 | Antigravity + OpenCode (`big-pickle`) | إتمام المحرك والواجهة والربط والـ API والتصدير واجتياز 41/41 اختباراً بدون أخطاء ساكنة وتحويل الحالة إلى `review` |
