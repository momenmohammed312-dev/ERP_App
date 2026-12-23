---
id: FEAT-047
title: Per-employee custom additions/bonuses (GET/POST/DELETE /api/v1/staff/rewards) and mohasseb UI
status: closed
priority: P1
module: Attendance / Local HR API & mohasseb
created: 2026-12-09
---

# FEAT-047: Per-Employee Custom Additions & Bonuses (`rewards` API + `mohasseb` UI)

- **Status:** closed

## Requirements
1. **MADAR (`StaffManagementDao`, `AttendanceReportService`, `LocalHrApiServer`):**
   - Reuse existing `rewards_penalties` table (`type = 'reward'`, `status = 'active'`, soft-delete `status = 'cancelled'`) with zero schema migration.
   - Add `cancelRewardPenalty(int rewardId)` in `StaffManagementDao`.
   - Add `createRewardFromApi`, `listRewardsForApi`, and `deleteRewardFromApi` in `AttendanceReportService` (atomic DB transactions).
   - Expose `GET /api/v1/staff/rewards`, `POST /api/v1/staff/rewards`, and `DELETE /api/v1/staff/rewards/:id` in `LocalHrApiServer`, gated behind `X-API-Key` and `allowSalaryApiExport`.
2. **`mohasseb` (`routes/web.php`, `MadarAttendanceController`, `madar_general.blade.php`):**
   - Add `POST /reports/madar/rewards` and `POST /reports/madar/rewards/{id}/delete` routes.
   - Support `tab=rewards` (`تقرير المكافآت والإضافي`) with per-row delete confirmation, totals row, and summary box.
   - Add `+ إضافة مكافأة / إضافي` button + pure-JS modal (`#add_reward_overlay`) supporting per-employee selection, custom reward title + quick presets (`مكافأة إنتاج`, `حافز انتظام`, `إضافي شغل`, `بدل مواصلات`), amount, effective date quick buttons, and optional notes.
3. **Verification:**
   - End-to-end Dart scenario tests in `test/unit/services/weekly_settlement_api_test.dart` (auth/guards, validation, multi-employee isolated additions, settlement reflection, soft-delete revert).
   - `flutter analyze` clean on all modified Dart files.
   - `mohasseb` PHP lint (`php -n -l`), Laravel Blade render verification (`tab=payroll` and `tab=rewards`), and JS syntax verification.

## Verification Results
- `flutter test --no-pub test/unit/services/weekly_settlement_api_test.dart test/unit/services/attendance_report_service_test.dart`: **18/18 tests passed** (`00:04 +18: All tests passed!`).
- `flutter analyze --no-pub lib/core/database/dao/staff_management_dao.dart lib/services/attendance/attendance_report_service.dart lib/services/attendance/local_hr_api_server.dart test/unit/services/weekly_settlement_api_test.dart`: **No issues found!**.
- `mohasseb` PHP lint (`php -n -l` on `routes/web.php` & `MadarAttendanceController.php`), Blade render (`verify_rewards_php.php` for `tab=payroll` and `tab=rewards`), and JS syntax (`node`): **all passed**, and `mohasseb` / `mohasseb_updates` are byte-identical (`SYNC_3_FILES_IDENTICAL=YES`).
- Production deployment verified live on 2026-12-09; ticket confirmed closed.
