---
id: BUG-044
title: Expose allowSalaryApiExport toggle in LocalHrApiSettingsDialog and wire to SettingsService
status: closed
priority: P1
module: Attendance / Local HR API
created: 2026-12-01
---

# BUG-044: Expose `allowSalaryApiExport` toggle in Local HR API Settings

## Symptom
External HR consumer (`mohasseb`) receives `403 Forbidden` from `/api/v1/attendance/reports/weekly-settlement` and `/api/v1/staff/reports/summary` because `LocalHrApiServer.allowSalaryApiExport` defaults to `false` and has no UI toggle or `SettingsService` persistence.

## Root Cause
- `lib/services/attendance/local_hr_api_server.dart:23`: `final bool allowSalaryApiExport;` defaults to `false`.
- `lib/app_bootstrap.dart:140-145`: instantiates `LocalHrApiServer` without passing `allowSalaryApiExport`.
- `lib/ui/staff/attendance_reports_page.dart:1261-1265`: `LocalHrApiSettingsDialog` has no switch for `allowSalaryApiExport` and does not pass `staffReportsService`.

## Fix Plan
1. Add `isLocalHrApiAllowSalaryExport` / `setLocalHrApiAllowSalaryExport` in `SettingsService`.
2. Make `allowSalaryApiExport` mutable with `updateAllowSalaryApiExport(bool)` in `LocalHrApiServer`.
3. Wire `allowSalaryApiExport` (defaulting to `AppFeatures.isHrOnly` in `hr` flavor) in `app_bootstrap.dart` and `LocalHrApiSettingsDialog`.
4. Add unit test verifying `updateAllowSalaryApiExport` and `weekly-settlement` access.
5. Run `fvm flutter analyze`, unit tests, and rebuild `hr` Release.
