# BUG-051 — انعكاس بصمات الوردية الليلية (20:00 → 08:00) وكسر حساب التأخير والانصراف المبكر

---

## 1. البيانات الأساسية

| الحقل | القيمة |
|---|---|
| **رقم البلاغ** | BUG-051 |
| **العنوان** | بصمات الورديات الليلية التي ينتهي دوامها بعد `04:00` صباحاً تُنسب لليوم التالي وتنعكس (الخروج دخولاً والدخول خروجاً)، كما تفشل قواعد التأخير والانصراف المبكر للوردية الليلية |
| **النوع** | Defect / Data |
| **الأولوية** | P1 حرجة |
| **الحالة** | closed |
| **الأبلغ** | عميل / مطوّر |
| **تاريخ البلاغ** | 2026-12-09 |
| **تاريخ الاكتشاف** | عند عميل أثناء تشغيل وردية ليلية (`20:00` → `08:00`) |
| **نسخة التطبيق** | 2.3.0+1 |
| **الفرع المتأثر** | `integration/all-agents` |

## 2. النطاق التقني

| الحقل | القيمة |
|---|---|
| **الشاشات / المسارات** | `lib/services/attendance/attendance_shift_bounds.dart` · `lib/services/attendance/attendance_sync_service.dart` · `lib/services/attendance/attendance_calculation_engine.dart` · `lib/services/attendance/attendance_deduction_calculator.dart` · `lib/services/staff_management_service.dart` · `lib/ui/staff/attendance_page.dart` |
| **الـ Feature Flag** | `AppFeatures.hasStaffModule` |
| **الـ Flavors المتأثرة** | `hr` · `base` · `all` |
| **منطقة حساسة** | ☒ رواتب ☒ حضور/ZKTeco |
| **مستوى المخاطرة** | عالٍ |

## 3. إعادة الإنتاج (إجباري قبل أي إصلاح)

**الخطوات:**
1. إعداد جدول موظف مخصص لوردية ليلية: بدء العمل `20:00` ونهاية العمل `08:00` (متجاوز لمنتصف الليل).
2. وصول بصمات متتابعة من جهاز ZKTeco عبر عدة ليالٍ: دخول `20:03` يوم `D`، خروج `07:52` يوم `D+1`، دخول `22:19` يوم `D+1`، خروج `07:57` يوم `D+2`.
3. تشغيل `AttendanceSyncService.processPendingEvents` ثم حساب الحضور والخصومات.

**البيئة:** Windows / Flutter 3.41.4 · `Flavor.hr` · `AttendanceSyncService` + `AttendanceCalculationEngine` + `AttendanceDeductionRules`.

**النتيجة المتوقعة:**
- بصمة `07:52` يوم `D+1` تُربط كخروج لوردية يوم `D` (دخول `20:03` → خروج `07:52`، بدون تأخير).
- بصمة `22:19` يوم `D+1` تُسجَّل كدخول متأخر لوردية يوم `D+1` مع خروج `07:57` يوم `D+2`.
- حساب التأخير والانصراف المبكر يطابق الجدول الليلي `20:00 → 08:00` (بما في ذلك الدخول بعد منتصف الليل والانصراف المبكر قبل `08:00` أو قبل منتصف الليل).

**النتيجة الفعلية:**
- بسبب ثبوت حد `04:00` صباحاً في `_resolveWorkDate` و`_historyForGroup` و`_processGroup`، تُرمى بصمة الخروج `07:52` على يوم `D+1` فتظهر هي `checkInTime` وتظهر بصمة الدخول `22:19` كـ `checkOutTime` (انعكاس كامل).
- محرك الحساب والخصومات يقارن دقائق الساعة الخام (`0..1439`) ويُفعِّل استثناء `isOffScheduleMidnightCrossing` حتى على الوردية الليلية المجدولة.

**قابل للتكرار؟** دائمًا
**الأخطاء أو السجلات:**
> بيانات تمثيلية: `EMP_NIGHT_01` بجدول `20:00 -> 08:00`.

## 4. السبب الجذري (يُملأ بعد الفحص، قبل الإصلاح)

- **السطحي:** انعكاس الدخول والخروج في أيام الوردية الليلية، وحساب إضافي وتأخير وخصم انصراف مبكر غير صحيح.
- **الجذري:**
  1. `lib/services/attendance/attendance_sync_service.dart` (`_resolveWorkDate`, `_historyForGroup`, `_processGroup`) تثبت نهاية نافذة الوردية الليلية عند الساعة `04:00` فجراً بدل اشتقاقها من `schedule.workEnd` بهامش محسوب من الفجوة بين الشفتين.
  2. `lib/services/attendance/attendance_calculation_engine.dart` (`calculateAttendance`), `lib/services/attendance/attendance_deduction_calculator.dart` (`lateMinutesOf`, `isPermissionRecord`, `permissionMinutesOf`), `lib/services/staff_management_service.dart` (`getAttendanceSummary`), و`lib/ui/staff/attendance_page.dart` (`_isPermissionRecord` وإلغاء الإذن) تقارن دقائق الساعة مباشرة دون تطبيع الوردية الليلية (`workEndMinutes < workStartMinutes`) وتطبق `isOffScheduleMidnightCrossing` عليها.
- **لماذا لم يمسكه الاختبار الموجود:** الاختبارات السابقة غطّت الشفتات النهارية أو السهر العابر لمنتصف الليل لشفت نهاري (`17:00 -> 00:00` أو `20:00 -> 02:30` في `attendance_shift_bounds_test.dart`)، ولم تختبر شفتاً ليلياً مجدولاً ينتهي بعد `04:00` صباحاً مثل `20:00 -> 08:00` عبر عدة ليالٍ متصلة.
- **هل هو Regression؟** لا — قصور تصميمي في دعم الشفتات الليلية التي ينتهي دوامها بعد `04:00` صباحاً.

## 5. الحل

- **ما تم تغييره:**
  1. إضافة دوال موحدة للورديات الليلية في `AttendanceShiftBounds` (`isOvernightSchedule`، `overnightCheckoutCutoffMinutes` بهامش بحد أقصى 4 ساعات أو نصف الفجوة بين الشفتين، `overnightCheckInMinutes`، `overnightCheckOutMinutes`) مع الإبقاء التام على قواعد السهر غير المجدول (`isBoundedMidnightCrossing` و`isOffScheduleMidnightCrossing`) دون أي مساس.
  2. تحديث `AttendanceSyncService` (`_isOvernightSchedule`، `_resolveWorkDate`، `_historyForGroup`، `_processGroup`) لاستخدام نافذة الوردية الليلية المحسوبة `[D cutoff, (D+1) cutoff)` بدل الساعة `04:00` الثابتة، مما يربط بصمة خروج الصباح بالوردية الصحيحة ويمنع انعكاس الدخول والخروج أو تسرب بصمات الليلة السابقة لليلة التالية.
  3. تحديث `AttendanceCalculationEngine.calculateAttendance` لتطبيع وقت الدخول بعد منتصف الليل، وتعطيل استثناء `offScheduleStart` على الورديات الليلية المجدولة، وضبط `scheduleEndFinal` على `shiftWorkDate + 1` وحساب الانصراف المبكر مقابل نهاية الوردية الفعلية.
  4. تحديث `AttendanceDeductionRules` (`isPermissionRecord`، `permissionMinutesOf`، `lateMinutesOf`) و`computeAttendanceDeductions` لدعم `workStartMinutes` في الوردية الليلية وحساب التأخير والانصراف المبكر بدقة دون تفعيل استثناء `isOffScheduleMidnightCrossing`.
  5. تحديث `StaffManagementService.getAttendanceSummary` و`AttendancePage` (`_isPermissionRecord` وإلغاء الإذن) لتمرير وتطبيع مواعيد الوردية الليلية بنفس القواعد.
- **لماذا هذا هو الجذري وليس العَرَضي:** يعالج تقسيم الأيام في التجميع (`AttendanceSyncService`) والتطبيع الزمني عبر منتصف الليل في كل طبقات الحساب والعرض (`AttendanceCalculationEngine`، `AttendanceDeductionRules`، `StaffManagementService`، `AttendancePage`) مع الحفاظ على التطابق الكامل للشفتات النهارية.
- **ملفات معدّلة:**
  - `lib/services/attendance/attendance_shift_bounds.dart` (إضافة الدوال الليلية ابتداءً من السطر 92)
  - `lib/services/attendance/attendance_sync_service.dart` (الأسطر 12-16، 1145-1178، 1267-1325، 1353-1358، 1460-1479)
  - `lib/services/attendance/attendance_calculation_engine.dart` (الأسطر 254-396)
  - `lib/services/attendance/attendance_deduction_calculator.dart` (الأسطر 236-416، 484-530)
  - `lib/services/staff_management_service.dart` (الأسطر 8-10، 764-801)
  - `lib/ui/staff/attendance_page.dart` (الأسطر 9-12، 954-960، 2135-2165)
- **بدائل مرفوضة ولماذا:**
  - رفع حد `04:00` إلى `12:00` للجميع: مرفوض لأنه يخرّب الموظفين النهاريين الذين يبصمون باكراً أو ينسون بصمة الخروج لليوم التالي.
  - معالجة خاصة في شاشة واحدة فقط: مرفوض لأنه يسبب اختلافاً بين شاشة الحضور وكشف المرتب و`weekly-settlement` API.

## 6. الاختبارات والتحقق (إجباري)

| البند | القيمة |
|---|---|
| **اختبار انحدار أُضيف** | `test/unit/attendance_overnight_shift_test.dart` |
| **الحالة التي يغطيها** | دوال `AttendanceShiftBounds` للورديات الليلية، تجميع `AttendanceSyncService` على مدى 5 ليالٍ متتابعة + المزامنة التدريجية على دفعات + الإضافي + الانصراف المبكر قبل وبعد منتصف الليل، حساب `AttendanceCalculationEngine`، قواعد `AttendanceDeductionRules` و`StaffManagementService.getAttendanceSummary` و`AttendanceReportService.generateWeeklySettlement` |
| **الأمر المُنفَّذ** | `flutter test --no-pub test/unit/attendance_overnight_shift_test.dart test/services/attendance_shift_bounds_test.dart test/unit/attendance_offschedule_shift_test.dart test/unit/attendance_deduction_calculator_test.dart test/unit/attendance_device_engine_test.dart test/unit/attendance_late_penalty_test.dart test/unit/baseline_payroll_parity_test.dart test/unit/services/attendance_report_service_test.dart` |
| **النتيجة الفعلية** | `00:28 +152: All tests passed!` (152 اختبار ناجح، 0 فشل) |
| **تحليل ثابت** | `flutter analyze` على الملفات المعدّلة الـ6 + الاختبار الجديد: 0 errors، 0 warnings (فقط 12 `info` قديمة في سطور غير معدّلة من `attendance_page.dart`) |
| **بناء Drift** | غير مطلوب (لا تعديل على الجداول أو الـ DAOs) |
| **اختبار يدوي** | تم نشر نسخة الـ Release في بيئة الإنتاج وتحديث ورديات الموظفين الليلية والتحقق من انتظام الحضور والخصومات |

## 7. الأثر الخلفي

- هل يتغير حساب مالي قائم؟ ☒ لا للمواعيد النهارية (تظل مطابقة حرفياً) · ☒ نعم للورديات الليلية المجدولة (`workEnd < workStart`) حيث يصبح حساب الساعات والتأخير والانصراف المبكر صحيحاً.
- هل يلزم Migration؟ ☒ لا — الجداول الحالية تدعم `work_schedule_start` و`work_schedule_end`.
- هل يلزم تحديث النسخ الاحتياطي (قوائم الجداول)؟ ☒ لا
- خطة الرجوع (Rollback): إرجاع التعديلات في الملفات الستة المذكورة فقط.

## 8. سجل الحالة

| التاريخ | من | التغيير |
|---|---|---|
| 2026-12-09 | Agent | إنشاء البلاغ وبدء التحقيق واختبار الانحدار |
| 2026-12-09 | Agent | تنفيذ الإصلاح الجذري واجتياز 152 اختباراً مع تحليل ثابت نظيف؛ بانتظار النشر عند العميل |
| 2026-12-09 | Agent | تم النشر والتحقق في بيئة الإنتاج وإغلاق البلاغ |
