# FEAT-042 — نافذة معاينة PDF داخل التطبيق وإصلاح ملاءمة الجداول العريضة RTL

> تذكرة تطوير وتحسين في MADAR ERP: إضافة نافذة معاينة PDF تفاعلية داخل التطبيق (تكبير/تصغير، تنقل بين الصفحات، تبديل حجم الصفحة `A4` / `A3` / `Letter` وتبديل الاتجاه، طباعة مباشرة، وحفظ إلى ملف) لمركزي تقارير الموظفين وتقارير الحضور، مع إصلاح اقتصاص الجداول العريضة وبطاقات المؤشرات على الحافة اليمنى.

---

## 1. البيانات الأساسية

| الحقل | القيمة |
|---|---|
| **الرقم** | FEAT-042 |
| **العنوان** | نافذة معاينة PDF داخل التطبيق وإصلاح ملاءمة الجداول العريضة RTL |
| **النوع** | ميزة + تحسين عرض PDF |
| **الأولوية** | P1 |
| **الحالة** | review |
| **المساحة** | `ui/staff/` · `services/staff/` |
| **التاريخ** | 2026-11-29 |
| **مرتبط بـ** | `FEAT-040` (#77) · `FEAT-041` (#78) · `BUG-040` (#79) |

## 2. المشكلة التي يحلها

1. الضغط على زر PDF كان يفتح مربع الطباعة/الحفظ الخارجي مباشرةً فيضطر المستخدم لحفظ الملف وفتحه من المتصفح لمعاينة الشكل.
2. في التقرير الشامل وتقرير الرواتب (حتى 20 عموداً)، استخدام `pw.TableHelper.fromTextArray` بعرض تلقائي مع `pw.Wrap` لمؤشرات الـ KPI كان يتجاوز عرض `A4 landscape` ويُخفي أعمدة البداية اليمنى (`الكود`، `الاسم`، `القسم`، وأولى بطاقات KPI).
3. فصل صف الإجمالي في جدول مستقل عن جدول البيانات كان يسبب عدم تطابق أوتوماتيكي لعروض الأعمدة.

## 3. المتطلبات ومعايير القبول (تم التحقق بالكامل)

- [x] إنشاء [staff_pdf_preview_dialog.dart](file:///g:/development/POS-Offline-Desktop-main/lib/ui/staff/widgets/staff_pdf_preview_dialog.dart) باستخدام `PdfPreview` متجاوب مع ثيم مدار الفاتح والداكن ويوفر تبديل حجم الصفحة والاتجاه وزر **حفظ PDF** والطباعة والمشاركة.
- [x] ربط [staff_reports_center_page.dart](file:///g:/development/POS-Offline-Desktop-main/lib/ui/staff/staff_reports_center_page.dart) (تحديث الزر إلى **معاينة / PDF**) و[attendance_reports_page.dart](file:///g:/development/POS-Offline-Desktop-main/lib/ui/staff/attendance_reports_page.dart) بالمعاينة المباشرة مع إعادة التوليد الحية حسب حجم واتجاه الصفحة المختار.
- [x] إصلاح ملاءمة الجداول العريضة وبطاقات KPI في [staff_report_export_builder.dart](file:///g:/development/POS-Offline-Desktop-main/lib/services/staff/staff_report_export_builder.dart) و`AttendanceReportsPage` باستخدام `pw.TableWidth.max` + `pw.FlexColumnWidth` وتدريج الخط والهوامش وصف الإجمالي الموحّد داخل الجدول، وتوزيع بطاقات KPI عبر صفوف `pw.Row` مجزّأة (4 بطاقات/صف).
- [x] إضافة اختبارات الوحدة والواجهة للتحقق من فتح `StaffPdfPreviewDialog` وعدم حدوث Overflow أو قص في ملفات 20 عموداً على `A4.landscape` و`A3.landscape`.

## 4. نتائج التحقق والاختبار

| الفحص | النطاق | النتيجة |
|---|---|---|
| Static Analysis (`flutter analyze --no-pub`) | 7 ملفات (Dialog + Builder + Pages + 3 ملفات اختبار) | `No issues found! (7.7s)` |
| Unit & RTL Wide-Table + Widget Suite | `staff_pdf_rtl_bug040_test` + `staff_reports_center_service_test` + `staff_reports_center_page_test` + `attendance_reports_page_test` | **`20/20 All tests passed!`** |

## 5. سجل الحالة

| التاريخ | من | التغيير |
|---|---|---|
| 2026-11-29 | Antigravity | فتح التذكرة بناءً على طلب المستخدم بعد معاينة لقطة التقرير الشامل |
| 2026-11-29 | Antigravity | بناء نافذة المعاينة المباشرة وإصلاح الجداول العريضة واجتياز `20/20` اختباراً والتحويل إلى `review` |
