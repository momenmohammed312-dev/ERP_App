---
id: FEAT-045
title: Add POST /api/v1/staff/advances API endpoint and export column selector in Attendance Reports
status: closed
priority: P1
module: Attendance / Local HR API & Reports UI
created: 2026-12-01
---

# FEAT-045: Staff Advances `POST` API + Export Column Picker

## Requirements
1. **Local HR API (`POST /api/v1/staff/advances`):**
   - Protected by `X-API-Key` and `allowSalaryApiExport`.
   - Accepts JSON body: `staffId` (required), `amount` (> 0, required), `requestDate` (optional YYYY-MM-DD, defaults to today), `status` (optional, defaults to `'approved'`), `notes` (optional).
   - Verifies the staff member exists, inserts atomically into `StaffAdvances`, and returns `201 Created` with the created advance record.
2. **MADAR Reports Export Column Picker (`attendance_reports_page.dart`):**
   - Add a column-selection button/dialog (Checkboxes) for the General Attendance Report so the user can choose which columns are included in PDF, Excel, and CSV exports.
3. **Verification:**
   - Unit tests for `POST /api/v1/staff/advances` (auth, salary-export guard, validation, persistence) and column filtering in PDF/Excel export.
   - `flutter analyze` and `hr` Release build.
