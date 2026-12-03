---
id: BUG-046
title: Compute effective late minutes dynamically in attendance reports and weekly settlement when stored late_minutes is zero
status: closed
priority: P1
module: Attendance / Local HR API
created: 2026-12-02
---

# BUG-046: Zero `lateHours` / `totalLateMinutes` in attendance reports when deductions > 0

## Symptom
In `mohasseb` (`reports/madar/general`) and MADAR's `/api/v1/attendance/reports/general`, `/employee`, and `/weekly-settlement` APIs, employees with late attendance deductions (`deductions > 0`) show `ساعات التأخير = 0` (`totalLateMinutes = 0` / `lateHours = 0`).

## Root Cause
- Biometric attendance records in `attendance_table` store `late_minutes = 0` while `check_in_time` is later than shift start.
- `computeAttendanceDeductions` in `lib/services/attendance/attendance_deduction_calculator.dart:473-482` computes lateness dynamically from `AttendanceDeductionRules.lateMinutesOf(record, ...)`, producing non-zero `lateDeduction`.
- `AttendanceReportService` (`lib/services/attendance/attendance_report_service.dart:357,613,781`) read only the raw `record.lateMinutes` column (`0`) instead of falling back to `AttendanceDeductionRules.lateMinutesOf` / `deduction.totalLateMinutes`.

## Fix Plan
1. Add `_tryEngine`, `_resolveSchedule`, and `_effectiveLateMinutes` helpers in `AttendanceReportService`.
2. Use `_effectiveLateMinutes(record, schedule)` in `_buildSummary` and `generateEmployeeReport` (for both `summary.totalLateMinutes` and `entries[].lateMinutes`).
3. Use `deduction.totalLateMinutes > 0 ? deduction.totalLateMinutes : summary.totalLateMinutes` for `lateHours` in `generateWeeklySettlement`.
4. Add regression test in `test/unit/services/weekly_settlement_api_test.dart`, verify against copied client DB, run `flutter test` & `flutter analyze`, and rebuild `hr` Release.
