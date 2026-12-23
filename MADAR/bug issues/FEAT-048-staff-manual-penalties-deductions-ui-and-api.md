---
id: FEAT-048
title: Per-employee manual penalties/deductions (damage/breakage) via MADAR HR API and mohasseb UI
status: closed
priority: P1
module: Attendance / Local HR API & mohasseb
created: 2026-12-09
---

# FEAT-048: Per-Employee Manual Penalties & Deductions (`penalties` UI + `rewards` API)

- **Status:** closed

## Requirements
1. **MADAR (`LocalHrApiServer`):**
   - Extend `_handleCreateReward` `allowedCategories` to include `'penalty'`, `'damage'`, and `'behavior'` alongside `'bonus'`, `'allowance'`, `'performance'`, `'attendance'`, reusing `/api/v1/staff/rewards` (`type: 'penalty'`).
2. **`mohasseb` (`routes/web.php`, `MadarAttendanceController`, `madar_general.blade.php`):**
   - Add `POST /reports/madar/penalties` (`reports.madar.penalties`) and `POST /reports/madar/penalties/{id}/delete` (`reports.madar.penalties.delete`).
   - Support `tab=penalties` (`تقرير الخصومات والجزاءات`) with per-row delete confirmation, totals row, and summary box.
   - Add `- إضافة خصم / جزاء` button + pure-JS modal (`#add_penalty_overlay`) with employee dropdown, custom `title` + presets (`إتلاف / كسر`, `تلف خامات`, `جزاء مخالفة`, `خصم إداري`), `amount`, `effective_date`, and optional `notes`.
3. **Verification:**
   - End-to-end Dart scenario test in `test/unit/services/weekly_settlement_api_test.dart` covering `type: 'penalty'`, `category: 'damage'`, `GET ?type=penalty`, `weekly-settlement` deduction/netPayable isolation, and soft-cancel revert.
   - `flutter analyze` clean on modified Dart files.
   - `mohasseb` PHP lint, Blade render (`tab=payroll`, `tab=rewards`, `tab=penalties`), JS syntax, and round-trip SHA-256 verification of combined deploy batches.

## Verification Results
- `flutter test --no-pub test/unit/services/weekly_settlement_api_test.dart test/unit/services/attendance_report_service_test.dart`: **19/19 tests passed** (`00:03 +19: All tests passed!`).
- `flutter analyze --no-pub lib/services/attendance/local_hr_api_server.dart test/unit/services/weekly_settlement_api_test.dart`: **No issues found!**.
- `mohasseb` PHP lint (`php -n -l` on `routes/web.php` & `MadarAttendanceController.php`), Blade render (`verify_penalties_php.php` for `tab=payroll` and `tab=penalties`), and JS syntax (`node`): **all passed**, and `mohasseb` / `mohasseb_updates` are byte-identical (`SYNC_3_FILES_IDENTICAL=YES`).
- Production deployment verified live on 2026-12-09; ticket confirmed closed.
