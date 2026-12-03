# BUG-038 — إضافة سلفة على مرتاد الأسبوع لا تُنفذ وتظل معلقة

> مبنية على `_template-bug.md`.
> المرجع في Notion Tasks: `BUG-038` (صفحة `41dac9ca-77d5-81f0-b850-d03b2dd9a903`) — الموجودة في قاعدة الأخطاء `a63061e4-eebe-4040-a057-a9dbd4454dc9`.
> **الحالة: `in-progress`** — بدأ العمل بناءً على طلب المستخدم.

---

## 1. البيانات الأساسية

| الحقل | القيمة |
|---|---|
| **رقم البلاغ** | BUG-038 |
| **العنوان** | إضافة سلفة على مرتاد الأسبوع لا تُنفذ وتظل معلقة |
| **النوع** | Defect |
| **الأولوية** | P2 (Severity: High — Notion) |
| **الحالة** | review (تم الحل — في انتظار تأكيد صاحب المشروع قبل الدمج) |
| **الأبلغ** | صاحب المشروع (بوابة Notion — صفحة BUG-038) |
| **تاريخ البلاغ** | 2026-11-19 (تاريخ إنشاء صفحة Notion) |
| **تاريخ الاكتشاف** | نفذته العملية التجريبية — تقرير Notion (Environment: Production) |
| **نسخة التطبيق** | 2.3.0+1 (`pubspec.yaml`) |
| **الفرع المتأثر** | `integration/all-agents` |

## 2. النطاق التقني

| الحقل | القيمة |
|---|---|
| **الشاشات / المسارات** | `lib/services/staff_management_service.dart:989-998` (`calculatePayroll`) · `lib/ui/staff/advances_page.dart` (طلب السلفة + إنشاؤها) · `lib/ui/staff/payroll_page.dart:566-568` (توليد فترة الراتب الأسبوعية) |
| **Feature Flag** | مستقل عن `AppFeatures` — شاشات الموظفين التي تستخدم السلفات |
| **الـ Flavors المتأثرة** | الكل (المنطق غير ملفوف بـ flavor) |
| **منطقة حساسة** | ☑ **رواتب** |
| **مستوى المخاطرة** | متوسط — يمس حسابات الموظفين (خصم من الراتب) |

> ⚠️ **قاعدة إيقاف:** منطقة حساسة (رواتب) ⇒ تحقق من الحساب إضافة/خصم من رواتب الموظفين + اختبار انحدار إجباري في `test/unit/` + موافقة صاحب المشروع قبل الدمج.

## 3. إعادة الإنتاج (قبل الإصلاح)

**الخطوات:**
1. إضافة سلفة لموظف من `AdvancesPage` — الحقول: المبلغ، السبب، شهر الخصم + السنة (بدون أقساط).
2. تنفيذ الراتب الأسبوعي للموظف عبر `PayrollPage` (فرع payrollType != monthly) — `calculatePayroll(user, staffId, 'YYYY-MM-Wn')`.
3. فتح `AdvancesPage` — تأكد أن `PayrollTable.advances == 0`.

**البيئة:** Windows / Flutter 3.41.4 via FVM — الفرع الحالي (`G:\development\POS-Offline-Desktop-main`).

**النتيجة المتوقعة:** تظهر السلفة بحالة مقبول، وخصم الراتب الأسبوعي يحتويه (`PayrollTable.advances == amount`) — تنفيذ سلفة على مرتاد الأسبوع.
**النتيجة الفعلية (قبل الإصلاح):** `PayrollTable.advances == 0` — السلفة غير منفذة (تظهر بحالة معلقة/غير منفذة).
**قابل للتكرار؟** دائمًا — السلفة غير المنفذة تبقى عاجزة إلى الأبد عند W2+ (بعد الأسبوع الأول).

## 4. السبب الجذري

- **السطحي:** السلفة المطلوبة للشهر M (`deductOnPeriod='YYYY-MM'`) لا تُخصم من فترات الراتب الأسبوعية بعد أول أسبوع (W2..W5).
- **الجذري (في `lib/services/staff_management_service.dart:989-998`):** تصفية `eligibleAdvances` — فرع السلفات الواحدة (Single advance) للفترات الأسبوعية:
  ```dart
  if (payrollPeriod.contains('-W')) {
    if (a.deductOnPeriod == payrollPeriod) return true;          // (1)
    final w1Code = '$dedYear-${dedMonth.toString().padLeft(2, '0')}-W1';
    return payrollPeriod == w1Code;                              // (2)
  }
  ```
  - الفرع (1): `a.deductOnPeriod == payrollPeriod` — الـ AdvancesPage يخزن `deductOnPeriod` كـ **'YYYY-MM' (شهر فقط)** — `lib/ui/staff/advances_page.dart:595-596` (و`:644-646`) — فلا يساوي أبداً 'YYYY-MM-Wn'.
  - الفرع (2): يقبل فقط `payrollPeriod == 'YYYY-MM-W1'` — أول أسبوع من الشهر.
  → إذا طُلبت السلفة في الأسبوع W2+ (أو طُلبت بعد بدء الأسبوع الحالي) — السلفة غير مستحقة في أي فترة راتب أسبوعية — لا تُنفذ.
- **لماذا لم يمسكه الاختبار الموجود:** `test/unit/advance_and_bonus_payroll_test.dart` — اختبارات الفترات المالية لا تغطي فترات راتب أسبوعية ('-W') مع تخزين `deductOnPeriod` بصيغة 'YYYY-MM' غير W1.
- **هل هو Regression؟** نعم — منطق الأهلية (w1Code) منذ commit `81d263c` (FEAT-032 & BUG-032 — "advance deduction month selection and instant approval workflow").

## 5. الحل

- **ما تم تغييره:** في `lib/services/staff_management_service.dart:989-998` — إضافة فرع: للسلفات ذات `deductOnPeriod` بصيغة شهر 'YYYY-MM' — تكون مستحقة في **فترة الراتب الأسبوعية للأسبوع الذي تم طلب السلفة فيه** (أي `payrollWeek == weekPeriodForDate(effectiveDate).week`).
- **الكود المقترح:**
  ```dart
  // Single advance:
  if (dedYear != null && dedMonth != null) {
    if (payrollPeriod.contains('-W')) {
      if (a.deductOnPeriod == payrollPeriod) return true;
      final w1Code = '$dedYear-${dedMonth.toString().padLeft(2, '0')}-W1';
      if (payrollPeriod == w1Code) return true;
      // NEW (BUG-038): the AdvancesPage stores deductOnPeriod as
      // 'YYYY-MM' (month only). For weekly payrolls, also deduct in the
      // weekly payroll of the month of the advance's effective date —
      // the week it was requested — otherwise an advance requested
      // after the first weekly payroll runs is never executed.
      final monthCode = '$dedYear-${dedMonth.toString().padLeft(2, '0')}';
      if (a.deductOnPeriod == monthCode) {
        final effectiveDate = a.paymentDate ?? a.requestDate;
        final effectiveWeek = weekPeriodForDate(effectiveDate);
        if (effectiveWeek.year == dedYear &&
            effectiveWeek.month == dedMonth) {
          final payrollWeek = int.tryParse(
            payrollPeriod.substring(payrollPeriod.lastIndexOf('W') + 1),
          );
          if (payrollWeek == effectiveWeek.week) return true;
        }
      }
    } else {
      return periodStart.year == dedYear && periodStart.month == dedMonth;
    }
  }
  ```
- **لماذا هذا هو الجذري وليس العَرَضي:** تم الفحص الجذري — تغيير في دالة الأهلية نفسها (`calculatePayroll`) — وليس "إخفاء" الخطأ.
- **ملفات معدّلة:** `lib/services/staff_management_service.dart:989-998`
- **بدائل مرفوضة ولماذا:**
  - جعل `calculatePayroll` تخصم السلفة في كل فترة راتب أسبوعية للشهر (W2, W3, W4...) — ❌ خطر تكرار الخصم متعدد المرات.
  - تغيير صيغة `deductOnPeriod` في AdvancesPage إلى أكواد '-W' — ❌ يعطل الاستمرارية الشهرية الموجودة (فرع else) ويغير بيانات موجودة.

## 6. الاختبارات والتحقق

| البند | القيمة |
|---|---|
| **اختبار انحدار أُضيف** | `test/unit/advance_and_bonus_payroll_test.dart` — 2 tests في المجموعة `Advance period filtering in calculatePayroll` |
| **الحالة التي يغطيها** | (1) سلفة `deductOnPeriod='2026-11'` — طلب في أسبوع Nov 15 (week 3) — payroll '2026-11-W3' — IS deducted (advances == 500, netSalary == 5500). (2) نفس السلفة — payroll '2026-11-W4' — NOT deducted (advances == 0). |
| **الأمر المُنفَّذ** | `flutter test test/unit/advance_and_bonus_payroll_test.dart` — (`fvm` غير موجود؛ `flutter` من G:\development\flutter) |
| **النتيجة الفعلية** | `00:03 +10: All tests passed!` — جميع الاختبارات (10) ناجحة — بما فيهم الاختباران الجديدان: `single advance with month deductOnPeriod IS deducted in the weekly payroll of the request week` (+6) و`single advance is NOT deducted in the weekly payroll of the week after the request week` (+7) |
| **تحليل ثابت** | `flutter analyze` — `95 issues found` — جميعها مسبقة (ملفات أخرى: manufacturing_order_dao، mo_detail_screen، attendance_page...) — لا مشاكل في الملفات المعدّلة (`lib/services/staff_management_service.dart`، `test/unit/advance_and_bonus_payroll_test.dart`) |
| **بناء Drift** | لا حاجة (لا تغيير جداول/DAOs) |

## 7. الأثر الخلفي

- هل يتغير حساب مالي قائم؟ ☑ نعم — السلفات على الفترات الأسبوعية W2+ التي لم تُنفذ سابقاً تُنفذ الآن (هذا هو الإصلاح) — سلفات أخرى غير متأثرة (W1/شهرية/أقساط). الرواتب المحسوبة سابقاً لا تُعاد حسابها تلقائياً.
- هل يلزم Migration؟ ☐ لا
- هل يلزم تحديث النسخ الاحتياطي؟ ☑ نعم — يُنصح بإجبارية نسخة يدوية قبل الدمج إلى `integration/all-agents` (يتم عبر Backup Service أصلاً).
- Rollback: `git revert <commit>` على `integration/all-agents`.

## 8. سجل الحالة

| التاريخ | من | التغيير |
|---|---|---|
| 2026-11-20 | وكيل التنفيذ | إنشاء التذكرة (من صفحة Notion BUG-038) — بدء العمل |
| 2026-11-20 | وكيل التنفيذ | تنفيذ الإصلاح في `lib/services/staff_management_service.dart:989-998` + 2 اختبار انحدار في `test/unit/advance_and_bonus_payroll_test.dart` |
| 2026-11-20 | وكيل التنفيذ | `flutter test test/unit/advance_and_bonus_payroll_test.dart` → `00:03 +10: All tests passed!` — `flutter analyze` → `95 issues found` (مسبقة، لا مشاكل في الملفات المعدّلة) — الحالة = review (في انتظار تأكيد صاحب المشروع قبل الدمج) |
