---
id: BUG-043
title: "إصلاح وضوح النصوص في شاشة الموظف بالوضع الفاتح وتغيير اسم نافذة التطبيق إلى MADAR ERP"
status: testing
severity: P2
area: staff_ui_and_windows_branding
reported_at: 2026-12-01
---

# BUG-043 — Light Mode Text Contrast in StaffFormPage & Windows App Title

## 1. الوصف (Description)
1. في شاشة إضافة/تعديل الموظف (`lib/ui/staff/staff_form_page.dart`) عند تفعيل **الوضع الفاتح (Light Mode)**، نصوص قائمة نوع التوظيف (`راتب أسبوعي` / `دوام كامل`) وتاريخ التعيين وأوقات العمل غير ظاهرة لأنها تستخدم `MadarColors.textLight` (نص أبيض ثابت) على خلفية فاتحة.
2. نافذة تطبيق Windows وبيانات النسخة (`windows/runner/Runner.rc` و `windows/runner/main.cpp`) ما زالت تعرض `pos_offline_desktop` بدلاً من `MADAR ERP`.

## 2. السبب الجذري (Root Cause)
- `lib/ui/staff/staff_form_page.dart:328,446,470,609,632,646,666`: استخدام `MadarColors.textLight` الثابت بدلاً من `context.textPrimary`.
- `windows/runner/Runner.rc:93,95,98` و `windows/runner/main.cpp:78,103`: نصوص `pos_offline_desktop` / `POS System`.

## 3. خطة الإصلاح (Fix Plan)
1. استبدال `MadarColors.textLight` في `lib/ui/staff/staff_form_page.dart` بـ `context.textPrimary` (مع إزالة `const` حيث يلزم).
2. تحديث `FileDescription` و `ProductName` في `Runner.rc` و `window.Create` في `main.cpp` إلى `MADAR ERP` (مع الإبقاء على `OriginalFilename = "pos_offline_desktop.exe"`).
3. إضافة اختبار Widget في `test/widget/staff_form_light_mode_test.dart` للتحقق من تباين النص في الوضع الفاتح.
