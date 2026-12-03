# BUG-040 — انعكاس وتقطّع الحروف العربية في تقارير PDF للحضور والموظفين

> تذكرة إصلاح خطأ قياسية في MADAR ERP: الحروف العربية في تقارير الحضور والانصراف ومركز تقارير الموظفين المصدّرة بصيغة PDF كانت تظهر معكوسة ومفككة الاتجاه نتيجة استخدام `PdfBidiHelper.reorder` مع `pw.TextDirection.rtl` معاً.

---

## 1. البيانات الأساسية

| الحقل | القيمة |
|---|---|
| **الرقم** | BUG-040 |
| **العنوان** | انعكاس الحروف العربية في تقارير PDF للحضور والانصراف ومركز تقارير الموظفين |
| **الأولوية** | P1 |
| **الحالة** | review |
| **المساحة** | `ui/staff/` · `services/staff/` (PDF Export) |
| **التاريخ** | 2026-11-29 |

## 2. السبب الجذري (Root Cause)

في حزمة `pdf ^3.11.3` (`lib/src/widgets/text.dart:933-937`):
- عند تعيين `textDirection: pw.TextDirection.rtl` على `pw.MultiPage`، تقوم الحزمة تلقائياً بتشغيل `arabic.convert(span.text!)` الذي يعالج **التشكيل وربط الحروف + القلب إلى RTL**.
- في الملفين التاليين تم تمرير النصوص عبر `PdfBidiHelper.reorder(...)` **بالإضافة** إلى `pw.TextDirection.rtl`:
  1. [attendance_reports_page.dart](file:///g:/development/POS-Offline-Desktop-main/lib/ui/staff/attendance_reports_page.dart#L821-L955) (`_exportGeneralPdf`, `_exportIndividualPdf`)
  2. [staff_report_export_builder.dart](file:///g:/development/POS-Offline-Desktop-main/lib/services/staff/staff_report_export_builder.dart#L1173-L1259) (`StaffReportExportBuilder.buildPdfBytes`)
- أدى ذلك إلى **عكس مزدوج** للنصوص العربية (`تقرير الحضور والانصراف العام` ← `ماعلا فارصنلاو روضحلا ريرقت`، `الكود` ← `دوكلا`).
- كما أن `pw.TableHelper.fromTextArray` ترسم الأعمدة من اليسار لليمين افتراضياً، ما جعل عمودي `الكود` و`الاسم` يظهران في أقصى اليسار بدلاً من اليمين في الجداول العربية.

## 3. ما تم تنفيذه ومعايير القبول

- [x] إزالة `PdfBidiHelper.reorder` من `attendance_reports_page.dart` و`staff_report_export_builder.dart` وإبقاء النصوص العربية بترتيبها المنطقي مع `pw.TextDirection.rtl` وتمرير `headerDirection: pw.TextDirection.rtl` و`tableDirection: pw.TextDirection.rtl`.
- [x] عكس ترتيب أعمدة الجداول (`reversed`) لوضع الأعمدة الأساسية (`الكود`، `الاسم`، `التاريخ`) في أقصى اليمين للعرض العربي السليم، وتعيين `PdfPageFormat.a4.landscape` لجدول الحضور العام ذي الـ 11 عموداً.
- [x] استخراج دوال ثابتة قابلة للاختبار (`AttendanceReportsPage.buildGeneralAttendancePdfBytes` و`buildIndividualAttendancePdfBytes`).
- [x] إضافة اختبار انحدار في `test/unit/services/staff_pdf_rtl_bug040_test.dart` يثبت سلامة توليد الـ PDF وخلو الملفين من العكس المزدوج.

## 4. نتائج التحقق والاختبار

| الفحص | النطاق | النتيجة |
|---|---|---|
| Static Analysis (`flutter analyze --no-pub`) | 6 ملفات (`attendance_reports_page.dart`, `staff_report_export_builder.dart`, و4 ملفات اختبار) | `No issues found!` |
| Regression & RTL PDF Suite | `staff_pdf_rtl_bug040_test.dart` + `staff_reports_center_service_test.dart` + `attendance_reports_page_test.dart` + `staff_reports_center_page_test.dart` | `18/18 All tests passed!` |

## 5. سجل الحالة

| التاريخ | من | التغيير |
|---|---|---|
| 2026-11-29 | Antigravity | فتح التذكرة وتحديد السبب الجذري في السطر والملف قبل أي تعديل كود |
| 2026-11-29 | Antigravity | إزالة العكس المزدوج وضبط اتجاه الجداول لليمين واجتياز `18/18` اختبار والتحويل إلى `review` |
