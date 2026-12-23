---
id: FEAT-044
title: "إضافة API التصفية الأسبوعية (7 أعمدة) وخيار الشبكة المحلية LAN في LocalHrApiServer"
status: testing
priority: P1
area: attendance_api_and_reports
created_at: 2026-11-30
---

# FEAT-044 — Weekly Settlement API & LAN Access Option

## 1. المتطلبات (Acceptance Criteria)
1. **Endpoint التصفية الأسبوعية (`GET /api/v1/attendance/reports/weekly-settlement`):**
   - يقبل `from`, `to`, `department` (اختياري), `roundTo5` (افتراضي `true`).
   - محمي بنفس صلاحية الرواتب (`allowSalaryApiExport == true`).
   - يرجّع لكل موظف نشط: `staffId`, `name`, `department`, `workDays`, `lateHours` (`totalLateMinutes / 60`), `deductions`, `additions`, `loans`, `netPayable`، وإجمالي `totalNetPayable`.
2. **خيار الشبكة المحلية (LAN Bind):**
   - إضافة إعداد `localHrApiAllowLan` (افتراضي `false` -> `127.0.0.1`؛ وعند التفعيل -> `0.0.0.0` مع إلزام `X-API-Key`).
   - إضافة مفتاح التبديل في `LocalHrApiSettingsDialog`.
3. **الاختبارات:**
   - اختبارات وحدة وتكامل HTTP للـ Endpoint وخيار `allowLanAccess`.
