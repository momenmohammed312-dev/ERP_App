---
id: FEAT-046
title: Add DELETE /api/v1/staff/advances/:id API endpoint and delete button in mohasseb Advances tab
status: closed
priority: P1
module: Attendance / Local HR API & mohasseb
created: 2026-12-02
---

# FEAT-046: Delete Staff Advance (`DELETE` API + UI Button)

## Requirements
1. **MADAR (`StaffManagementDao`, `AttendanceReportService`, `LocalHrApiServer`):**
   - Soft-delete an advance (`status = 'Deleted'`) via `DELETE /api/v1/staff/advances/<id>` protected by `X-API-Key` and `allowSalaryApiExport`.
   - Exclude `Deleted` advances from `getAdvancesByStaff`, `getAdvancesByDateRange`, and `getAllAdvances`.
   - Include `'id'` in `POST /api/v1/staff/advances` response.
2. **`mohasseb` (`routes/web.php`, `MadarAttendanceController`, `madar_general.blade.php`):**
   - Add `POST /reports/madar/advances/{id}/delete` calling MADAR `DELETE /api/v1/staff/advances/{id}`.
   - Add a `حذف` button + confirmation prompt in the `تقرير السلف` tab alongside reason column.
3. **Verification:**
   - Unit test in `test/unit/services/weekly_settlement_api_test.dart` covering auth/guards, 404, 200 soft delete, and settlement revert.
   - `flutter analyze`, PHP syntax/route/view checks, and `hr` Release build.

## Verification Results
- `flutter test --no-pub test/unit/services/weekly_settlement_api_test.dart`: **8/8 tests passed**.
- `flutter analyze` on touched Dart files: **No issues found!**.
- `mohasseb` PHP lint (`php -l`), `artisan route:list --path=reports/madar`, and `artisan view:cache`: **passed**; packaged `mohasseb_updates.zip` (without `.env`).
- `.\build_release.ps1 -Flavor hr -DisableCloudSync`: **succeeded and verified** (`v2.3.0+1`).
