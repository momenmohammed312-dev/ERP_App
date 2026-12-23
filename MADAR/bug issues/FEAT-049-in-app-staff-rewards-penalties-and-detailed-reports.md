---
id: FEAT-049
title: In-app per-employee rewards/penalties management UI and detailed staff reports
status: closed
priority: P1
module: Staff / Reports Center & Employee Details
created: 2026-12-09
---

# FEAT-049: In-App Per-Employee Rewards/Penalties & Detailed Staff Reports

- **Status:** closed

## Requirements
1. **DAO Layer (`StaffManagementDao`):**
   - Reuse existing `rewards_penalties` table (no schema migration required).
   - Add `getRewardsPenaltiesByStaff(String staffId)` (active/non-cancelled records ordered by `effectiveDate DESC, id DESC`).
   - Add `getActiveRewardsPenaltiesByDateRange(DateTime startDate, DateTime endDate)` (`status == 'active'`).
   - Add `addRewardPenalty(RewardsPenaltiesCompanion entry)`.
   - Reuse `cancelRewardPenalty(int rewardId)` and `AttendanceReportService.createRewardFromApi` / `deleteRewardFromApi` for atomic writes and cancellations.
2. **Reports Service & Export (`StaffReportsCenterService` & `StaffReportExportBuilder`):**
   - Add `StaffReportType.rewards` and `StaffReportType.penalties`.
   - Add `RewardPenaltyReportEntry`, `EmployeeRewardsPenaltiesSummary`, `RewardsPenaltiesReportTotals`, and `RewardsPenaltiesReport`.
   - Include active rewards/penalties in `EmployeeComprehensiveDossier`, `StaffReportBundle`, and timeline events (`reward` / `penalty`), keeping full parity with payroll & weekly-settlement calculations.
   - Support PDF/Excel/CSV exports and detailed dossier sections for `rewards`, `penalties`, and comprehensive dossiers.
3. **In-App Flutter UI (`lib/ui/staff/`):**
   - `RewardPenaltyDialog` (`lib/ui/staff/widgets/reward_penalty_dialog.dart`): reusable dialog to add rewards/additions or penalties/deductions either for a preselected employee or by picking an active employee.
   - `RewardsPenaltiesPage` (`lib/ui/staff/rewards_penalties_page.dart`): per-employee tab showing summary KPIs, type filters, add reward/penalty buttons, and soft-cancel with confirmation.
   - `StaffDetailsPage` (`lib/ui/staff/staff_details_page.dart`): 7th tab (`المكافآت والخصومات`) + `initialTabIndex` support + quick header action triggers.
   - `StaffListPage` (`lib/ui/staff/staff_list_page.dart`): per-employee quick menu actions (`إضافة مكافأة / إضافي`, `إضافة خصم / جزاء`, `السلف`, `المكافآت والخصومات`).
   - `StaffReportsCenterPage` (`lib/ui/staff/staff_reports_center_page.dart`): `المكافآت والإضافي` and `الخصومات والجزاءات` chips, `+ إضافة مكافأة` / `- إضافة خصم` header buttons, detailed record tables (including detailed advances & rewards/penalties tables) with per-row delete, and updated timeline categories.
   - `EmployeeDashboardPage` (`lib/ui/staff/employee_dashboard_page.dart`): quick links to `تقرير السلف` and `تقرير المكافآت والخصومات`.
4. **Verification:**
   - Unit tests in `test/unit/services/staff_reports_center_service_test.dart`.
   - Widget tests in `test/widget/staff_rewards_penalties_ui_test.dart` & `test/widget/staff_reports_center_page_test.dart`.
   - `flutter analyze` and `flutter test` clean pass.

## Verification Results
- `flutter analyze --no-pub` on all modified/created Dart files (including DAO, services, UI pages, and tests): **No issues found!**.
- `flutter test --no-pub -j 1 test/unit/services/staff_reports_center_service_test.dart`: **9/9 passed** (`00:04 +9: All tests passed!`).
- `flutter test --no-pub -j 1 test/widget/staff_reports_center_page_test.dart`: **5/5 passed** (`00:13 +5: All tests passed!`).
- `flutter test --no-pub -j 1 test/widget/staff_rewards_penalties_ui_test.dart`: **3/3 passed** (`00:07 +3: All tests passed!`).
- `flutter test --no-pub -j 1 test/unit/services/weekly_settlement_api_test.dart`: **11/11 passed** (`00:03 +11: All tests passed!`).
