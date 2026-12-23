# FEAT-043 — تعميم نافذة معاينة الـ PDF التفاعلية داخل التطبيق على جميع التقارير وكشوف الحسابات

> تذكرة تطوير في MADAR ERP: تعميم نافذة المعاينة المباشرة `PdfPreviewDialog` (التكبير/التصغير، التمرير، تبديل حجم الصفحة والاتجاه، الطباعة المباشرة، المشاركة، وزر `حفظ PDF`) بدلاً من التحويل التلقائي لمربع الطباعة/الحفظ الخارجي عبر كل التقارير وكشوف الحسابات في النظام.

---

## 1. البيانات الأساسية

| الحقل | القيمة |
|---|---|
| **الرقم** | FEAT-043 |
| **العنوان** | تعميم معاينة الـ PDF داخل التطبيق على جميع التقارير وكشوف الحسابات |
| **النوع** | ميزة تجربه مستخدم موحّدة |
| **الأولوية** | P1 |
| **الحالة** | review |
| **المساحة** | `ui/widgets/` · `core/router/` · `core/services/` · `ui/staff/` · `ui/customer/` · `ui/supplier/` · `ui/reports/` |
| **التاريخ** | 2026-11-29 |
| **مرتبط بـ** | `FEAT-042` (#80) |

## 2. النطاق والتغطية

- [x] ترقية `StaffPdfPreviewDialog` إلى مكوّن مشترك `PdfPreviewDialog` (`lib/ui/widgets/pdf_preview_dialog.dart`) مع دالة `presentPdf` ومفتاح ملاح مسجّل بأمان في `go_router.dart` مع إبقاء `StaffPdfPreviewDialog` متوافقاً.
- [x] ربط كشوف المرتبات وقسائم الرواتب وسند الصرف المجمع (`StaffPayrollStatementGenerator`).
- [x] ربط كشوف حسابات العملاء المفصلة والمختصرة وتقرير العملاء الشهري الكامل (`EnhancedCustomerStatementGenerator`, `CustomerMonthlyReportPage`).
- [x] ربط كشوف حسابات الموردين المفصلة والمختصرة وكشف كل الموردين (`SupplierStatementGenerator`).
- [x] ربط تقارير المبيعات، النقدية/اليومية، المشتريات، ملخص العملاء، ومديونيات العملاء (`ExportService`, `PurchasesPdfService`).
- [x] ربط قائمة أسعار المنتجات (`PriceListPrintService`).
- [x] إضافة اختبارات التحقق لفتح المعاينة عبر السياق المباشر وعبر مفتاح الملاح التلقائي دون أي تأثير على مسارات التوجيه أو الاختبارات القائمة.

> **خارج النطاق عن قصد:** إيصالات الكاشير الحرارية (`printer_service.dart`)، ملصقات الباركود (`label_print_service.dart`)، معاينة الفواتير الموجودة مسبقاً (`invoice_preview_dialog.dart`)، وشاشات التصنيع التي تستخدم `PdfPreview` بالفعل تم الإبقاء عليها دون تعديل.

## 3. الملفات المعدّلة والتحقق

### الملفات ضمن التذكرة (14 ملفاً)
1. `lib/ui/widgets/pdf_preview_dialog.dart`
2. `lib/ui/staff/widgets/staff_pdf_preview_dialog.dart`
3. `lib/core/router/go_router.dart`
4. `lib/ui/staff/services/staff_payroll_statement_generator.dart`
5. `lib/ui/reports/widgets/customer_monthly_report_page.dart`
6. `lib/ui/customer/services/enhanced_customer_statement_generator.dart`
7. `lib/ui/customer/customer_statement_screen.dart`
8. `lib/ui/supplier/services/supplier_statement_generator.dart`
9. `lib/ui/supplier/supplier_statement_screen.dart`
10. `lib/core/services/purchases_pdf_service.dart`
11. `lib/core/services/price_list_print_service.dart`
12. `lib/core/services/export_service.dart`
13. `test/widget/pdf_preview_dialog_universal_test.dart`
14. `MADAR/bug issues/FEAT-043-universal-in-app-pdf-preview-for-all-reports.md`

### نتائج التحقق الإلزامي
| الفحص | الأمر / النطاق | النتيجة |
|---|---|---|
| التحليل الساكن | `flutter analyze --no-pub` (13 ملف Dart ضمن التذكرة) | ناجح — `No issues found! (ran in 12.9s)` |
| الاختبارات | `flutter test --no-pub` (7 ملفات اختبار: `pdf_preview_dialog_universal_test.dart`, `staff_reports_center_page_test.dart`, `attendance_reports_page_test.dart`, `staff_pdf_rtl_bug040_test.dart`, `payroll_voucher_totals_test.dart`, `activation_route_redirect_test.dart`, `trial_expiration_enforcement_test.dart`) | ناجح — `44/44 passed` |

## 4. سجل الحالة

| التاريخ | من | التغيير |
|---|---|---|
| 2026-11-29 | Antigravity | فتح التذكرة بناءً على طلب المستخدم بتعميم المعاينة على كل التقارير |
| 2026-11-29 | Antigravity | إتمام التنفيذ والتحقق (analyze + 44/44 tests) ونقل الحالة إلى review |
