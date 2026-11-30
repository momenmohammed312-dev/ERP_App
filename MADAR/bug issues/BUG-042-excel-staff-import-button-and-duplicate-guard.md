---
id: BUG-042
title: "إضافة زر استيراد Excel داخل أجهزة الحضور ومنع تكرار الموظفين عند الاستيراد"
status: testing
severity: P2
area: staff_biometric_import
reported_at: 2026-11-30
---

# BUG-042 — زر استيراد Excel داخل أجهزة الحضور ومنع التكرار

## 1. الوصف (Description)
1. شاشة `ExcelStaffImportPage` (`lib/ui/staff/excel_staff_import_page.dart`) غير مربوطة بأي زر داخل واجهة التطبيق؛ المطلوب ربطها بزر واضح داخل شاشة **إدارة أجهزة الحضور** (`lib/ui/staff/device_management_page.dart`) لجلب أسماء ومرتبات الموظفين وربطها بأجهزة البصمة.
2. عند استيراد الموظفين من Excel أو بعد استيرادهم من جهاز البصمة (`موظف 7` إلخ)، قد يحدث تكرار أو فشل غير واضح بسبب:
   - عدم تطبيع `externalId` (مثل مسافات زائدة) وعدم التحقق من تكرار الاسم المُطبّع.
   - عدم وجود خيار/آلية لتحديث بيانات الموظف المربوط مسبقاً بنفس رقم البصمة (`externalUserId`) على نفس الجهاز (تحديث الاسم والوظيفة والمرتب الأساسي بدلاً من إنشاء صف مكرر أو رفض الصف).

## 2. السبب الجذري (Root Cause)
- `lib/ui/staff/device_management_page.dart`: لا يحتوي على زر انتقال إلى `ExcelStaffImportPage`.
- `lib/core/services/staff_excel_import_service.dart`: دالة `preview` و `import` تقارن `externalUserId` خام بدون `.trim()`، ولا تفحص تكرار الاسم المُطبّع، ولا تدعم تحديث الموظف المربوط مسبقاً بنفس `externalUserId` عند اختيار وضع التحديث (`updateExistingLinked`).

## 3. خطة الإصلاح (Fix Plan)
1. إضافة زر **استيراد Excel** داخل `DeviceManagementPage` (`AppBar` و/أو بطاقة الجهاز) لفتح `ExcelStaffImportPage`.
2. تحسين `StaffExcelImportService`:
   - تطبيع `externalId` و`name` (`trim()` وتوحيد المسافات).
   - كشف تكرار الاسم في الملف وفي قاعدة البيانات.
   - دعم `updateExistingLinked` لتحديث الاسم/الوظيفة/المرتب الأساسي للموظف المربوط مسبقاً بنفس `externalUserId` بدلاً من إنشاء موظف مكرر.
3. إضافة/تحديث اختبارات `test/unit/services/staff_excel_import_service_test.dart` للتحقق من منع التكرار والتحديث الآمن.
