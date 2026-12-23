---
id: BUG-045
title: Prorate weekly settlement by actual workDays (6-day week) and zero netPayable when workDays == 0
status: closed
priority: P1
module: Attendance / Local HR API
created: 2026-12-01
---

# BUG-045: Weekly settlement gives full basicSalary when `workDays == 0`

## Symptom
In `/api/v1/attendance/reports/weekly-settlement`, weekly employees with `workDays == 0` still receive `basicSalary - recordedAbsenceDeductions` instead of `0`.

## Root Cause
`lib/services/attendance/attendance_report_service.dart:582-588` sets `basePay = member.basicSalary` for non-daily employees regardless of `summary.presentDays`, and only subtracts recorded absence rows.

## Fix Plan
1. For `member.employmentType == 'weekly'`:
   - If `summary.presentDays == 0`, set `netPayable = 0.0` (and `basePay = 0.0`).
   - Otherwise prorate `basePay = (member.basicSalary / 6.0) * summary.presentDays`, and exclude `absenceDeduction` from `deductions` (`lateDeduction + permissionDeduction + penaltiesTotal`) so unworked days are not deducted twice.
2. Update `test/unit/services/weekly_settlement_api_test.dart` for `weekly` (`workDays == 0` -> `0`, `workDays == 1` -> `basicSalary / 6`).
3. Run `flutter test`, `flutter analyze`, and rebuild `hr` Release.
