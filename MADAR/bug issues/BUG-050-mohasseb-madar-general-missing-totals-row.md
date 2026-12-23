# BUG-050 — اختفاء صف وصندوق الإجمالي (المستحقات/السلف/الخصومات) من تقرير الحضور والرواتب الموحّد في نظام العميل (`mohasseb`)

---

## 1. البيانات الأساسية

| الحقل | القيمة |
|---|---|
| **رقم البلاغ** | BUG-050 |
| **العنوان** | عدم ظهور إجمالي المستحقات والأعمدة الرقمية أسفل جدول التقرير الموحّد (`madar_general.blade.php`) على الشاشة وفي الطباعة PDF وتصدير Excel |
| **النوع** | Regression / UI |
| **الأولوية** | P2 عالية |
| **الحالة** | in-progress |
| **الأبلغ** | عميل |
| **تاريخ البلاغ** | 2026-12-06 |
| **تاريخ الاكتشاف** | عند عميل (تكامل `mohasseb` + MADAR HR) |
| **نسخة التطبيق** | 2.3.0+1 |
| **الفرع المتأثر** | `integration/all-agents` |

## 2. النطاق التقني

| الحقل | القيمة |
|---|---|
| **الشاشات / المسارات** | `mohasseb/resources/views/reports/madar_general.blade.php` · `mohasseb/app/Http/Controllers/MadarAttendanceController.php` |
| **الـ Feature Flag** | `AppFeatures.hasStaffModule` (التكامل الخارجي عبر `LocalHrApiServer`) |
| **الـ Flavors المتأثرة** | `hr` (واجهة التكامل `mohasseb`) |
| **منطقة حساسة** | ☒ رواتب ☒ حضور/ZKTeco |
| **مستوى المخاطرة** | متوسط — خطأ عرض/تصدير في واجهة التكامل الخارجية بدون تعديل حسابات قاعدة البيانات |

## 3. إعادة الإنتاج (إجباري قبل أي إصلاح)

**الخطوات:**
1. فتح شاشة كشف الرواتب والحضور الموحّد (`/reports/madar/general`) في نظام `mohasseb` لتبويب `كشف المستحقات (الأصل)` أو `تقرير المرتبات` أو `تقرير الحضور فقط` أو `تقرير السلف`.
2. مراجعة أسفل الجدول في الصفحة الرئيسية.
3. الضغط على `طباعة / PDF` أو `تصدير Excel`.

**البيئة:** Windows · Laravel 7 (`mohasseb`) · تكامل مع MADAR HR `2.3.0+1`
**النتيجة المتوقعة:** ظهور صف إجمالي في `<tfoot>` تحت كل عمود رقمي (متوافق مع تخصيص الأعمدة)، وظهور صندوق ملخص لإجمالي المستحقات/السلف، وتضمين صف الإجمالي في الطباعة PDF وملف CSV/Excel.
**النتيجة الفعلية:** الجدول ينتهي عند `</tbody>` بدون `<tfoot>` وبدون صندوق إجمالي؛ وبالتالي لا يظهر الإجمالي على الشاشة ولا في PDF ولا في تصدير CSV.
**قابل للتكرار؟** دائمًا
**الأخطاء أو السجلات:**
> بيانات اختبار وهمية: موظفان وهميان بمستحقات `565` و`1235` (الإجمالي `1800.00`) وسلفتين بقيمة `200` و`350` (الإجمالي `550.00`).

## 4. السبب الجذري (يُملأ بعد الفحص، قبل الإصلاح)

- **السطحي:** اختفاء إجمالي المستحقات والإجماليات الأخرى من التقرير العام الموحّد وفي ملفات PDF وExcel المصدّرة منه.
- **الجذري:**
  1. دمج مسار `MadarAttendanceController::payroll` إلى `reports.madar.general` (`MadarAttendanceController.php:289-292`) استمر في حساب وتمرير `$totalNet` (`MadarAttendanceController.php:123,159`)، إلا أن العرض الموحّد `madar_general.blade.php:130-178` أُنشئ بـ `<thead>` و`<tbody>` فقط دون نقل كتلة `اجمالي الرواتب` التي كانت في `madar_payroll.blade.php:83-104` و`employees.blade.php:83-88`.
  2. دالة التصدير `#btnExportCsv` (`madar_general.blade.php:308-327`) والطباعة `window.print()` يعتمدان مباشرة على صفوف `tr` الظاهرة داخل `#madarTable`، فغاب الإجمالي من الثلاثة (الشاشة، PDF، Excel).
  3. في تبويب السلف (`tab === 'advances'`، `madar_general.blade.php:85-111`) غاب صف الإجمالي أيضاً، وزر `btnToggleCols` لم يكن محمياً عند غياب `#colPicker`.
- **لماذا لم يمسكه الاختبار الموجود:** فحص `verify_views.php` السابق تحقق من عرض اسم الموظف ووجود أزرار الطباعة وإضافة السلفة فقط ولم يتحقق من وجود `<tfoot>` أو صندوق الإجمالي.
- **هل هو Regression؟** نعم — سلوك كان موجوداً في `employees.blade.php` و`madar_payroll.blade.php` وفُقد عند توحيد التقرير في `madar_general.blade.php`.

## 5. الحل

- **ما تم تغييره:**
  1. إضافة `<tfoot id="madarTotalsFoot">` داخل `#madarTable` في `madar_general.blade.php` يحتوي على 18 خلية `<td>` مطابقة 1-لـ-1 لأعمدة `<thead>` **بدون استخدام `colspan`** لكي يعمل `applyCols()` (تخصيص الأعمدة) و`#btnExportCsv` (تصدير Excel) وتصدير الطباعة تلقائياً وبالمحاذاة الصحيحة.
  2. إضافة صندوق ملخص `.madar-summary-box` أسفل الجدول يعرض عدد الموظفين وإجمالي المستحقات والخصومات والإضافي والسلف (أو أيام/ساعات العمل والإضافي في تبويب الحضور)، مع قاعدة `@media print { .madar-tbl tfoot { display: table-row-group; } }` لمنع تكرار صف الإجمالي بين صفحات الـ PDF.
  3. إضافة دالة `recalcTotals()` في JavaScript تُستدعى عند البحث السريع (`#tblSearch`) لتحديث `<tfoot>` وصندوق الملخص ديناميكياً وفق الصفوف الظاهرة فقط.
  4. إضافة `<tfoot>` بـ 6 خلايا وصندوق ملخص لإجمالي السلف في تبويب `advances`، وإخفاء زر `btnToggleCols` بأمان عند عدم وجود `#colPicker`.
- **لماذا هذا هو الجذري وليس العَرَضي:** التوحيد داخل `<tfoot>` بنفس عدد الأعمدة يضمن تزامن الشاشة وتخصيص الأعمدة والبحث والطباعة PDF وتصدير Excel من مصدر DOM واحد بدون كسر المحاذاة أو تكرار حسابات منفصلة.
- **ملفات معدّلة:**
  - `G:\development\mohasseb_review\mohasseb_updates\resources\views\reports\madar_general.blade.php`
  - `G:\development\mohasseb_review\mohasseb\resources\views\reports\madar_general.blade.php`
- **بدائل مرفوضة ولماذا:**
  - استخدام `colspan` في `<tfoot>` مرفوض لأنه يكسر محاذاة الأعمدة عند إخفاء/إظهار أي عمود عبر `تخصيص الأعمدة ⚙️`.
  - تعديل كود Flutter/Dart مرفوض لأن `LocalHrApiServer` و`AttendanceReportService` يرسلان `totalNetPayable` بالفعل وتقارير MADAR الداخلية تعرض `totalsRow` بصورة طبيعية.

## 6. الاختبارات والتحقق (إجباري)

| البند | القيمة |
|---|---|
| **اختبار انحدار أُضيف** | سكريبت تحقق Blade/HTML محلي (`verify_madar_general_totals.php`) + فحص صيغة JS عبر Node |
| **الحالة التي يغطيها** | تطابق 18 عموداً بين `thead` و`tfoot` بدون `colspan`، صحة جمع الإجماليات في تبويبات `payroll` و`attendance` و`advances`، وقاعدة الطباعة، وسلامة جافاسكريبت |
| **الأمر المُنفَّذ** | `php.exe -n -d extension_dir=... verify_madar_general_totals.php` و`node -e "new Function(...)"` |
| **النتيجة الفعلية** | `payroll_thead_cols=18`, `payroll_tfoot_cols=18`, `payroll_tfoot_has_colspan=NO`, `payroll_tfoot_has_1800=YES`, `payroll_summary_has_1800=YES`, `payroll_print_tfoot_rule=YES`, `attendance_tfoot_cols=18`, `advances_tfoot_cols=6`, `advances_tfoot_has_550=YES`, `JS_SYNTAX_OK` |
| **تحليل ثابت** | غير مطلوب لمشروع Flutter (لم يتم تعديل أي ملف في `lib/` أو `test/`) |
| **بناء Drift** | غير مطلوب (لا يوجد تعديل على جداول أو DAOs) |
| **اختبار يدوي** | بانتظار نشر الملف على جهاز العميل وتجربة الشاشة والطباعة وتصدير Excel |

## 7. الأثر الخلفي

- هل يتغير حساب مالي قائم؟ ☒ لا — يعرض ويجمع نفس القيم المحسوبة بالفعل من `MadarAttendanceController`.
- هل يلزم Migration؟ ☒ لا (`schemaVersion = 84`).
- هل يلزم تحديث النسخ الاحتياطي (قوائم الجداول)؟ ☒ لا.
- خطة الرجوع (Rollback): استرجاع النسخة الاحتياطية لـ `madar_general.blade.php` من مجلد النسخ الاحتياطي ثم مسح `storage/framework/views/*.php`.

## 8. سجل الحالة

| التاريخ | من | التغيير |
|---|---|---|
| 2026-12-06 | Antigravity | رصد السبب الجذري وتطبيق الإصلاح والتحقق منه محلياً في `mohasseb_review` (بانتظار النشر عند العميل) |
