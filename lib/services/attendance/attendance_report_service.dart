import 'package:drift/drift.dart' show Value;
import 'package:pos_offline_desktop/core/database/app_database.dart';
import 'package:pos_offline_desktop/core/database/dao/staff_management_dao.dart';
import 'package:pos_offline_desktop/services/attendance/attendance_calculation_engine.dart';
import 'package:pos_offline_desktop/services/attendance/attendance_deduction_calculator.dart';

/// One attendance day as it appears in an employee report.
class AttendanceDayEntry {
  const AttendanceDayEntry({
    required this.date,
    this.checkInTime,
    this.checkOutTime,
    required this.status,
    required this.workingHours,
    required this.lateMinutes,
    required this.overtimeHours,
    required this.excused,
    required this.excusedHours,
    required this.permissionHours,
    this.source,
    this.notes,
  });

  final String date;
  final DateTime? checkInTime;
  final DateTime? checkOutTime;
  final String status;
  final double workingHours;
  final int lateMinutes;
  final double overtimeHours;
  final bool excused;
  final double excusedHours;
  final double permissionHours;
  final String? source;
  final String? notes;

  Map<String, dynamic> toJson() => {
    'date': date,
    'checkInTime': checkInTime?.toIso8601String(),
    'checkOutTime': checkOutTime?.toIso8601String(),
    'status': status,
    'workingHours': workingHours,
    'lateMinutes': lateMinutes,
    'overtimeHours': overtimeHours,
    'excused': excused,
    'excusedHours': excusedHours,
    'permissionHours': permissionHours,
    'source': source,
    'notes': notes,
  };
}

/// Aggregated figures for one employee over the requested period.
class EmployeeAttendanceSummary {
  const EmployeeAttendanceSummary({
    required this.staffId,
    required this.staffName,
    required this.department,
    required this.position,
    required this.totalDaysInRange,
    required this.recordedDays,
    required this.presentDays,
    required this.lateDays,
    required this.absentDays,
    required this.leaveDays,
    required this.excusedDays,
    required this.totalWorkingHours,
    required this.totalOvertimeHours,
    required this.totalLateMinutes,
    required this.totalExcusedHours,
    required this.totalPermissionHours,
    required this.attendanceRatePercent,
  });

  final String staffId;
  final String staffName;
  final String? department;
  final String position;
  final int totalDaysInRange;
  final int recordedDays;
  final int presentDays;
  final int lateDays;
  final int absentDays;
  final int leaveDays;
  final int excusedDays;
  final double totalWorkingHours;
  final double totalOvertimeHours;
  final int totalLateMinutes;
  final double totalExcusedHours;
  final double totalPermissionHours;
  final double attendanceRatePercent;

  Map<String, dynamic> toJson() => {
    'staffId': staffId,
    'staffName': staffName,
    'department': department,
    'position': position,
    'totalDaysInRange': totalDaysInRange,
    'recordedDays': recordedDays,
    'presentDays': presentDays,
    'lateDays': lateDays,
    'absentDays': absentDays,
    'leaveDays': leaveDays,
    'excusedDays': excusedDays,
    'totalWorkingHours': totalWorkingHours,
    'totalOvertimeHours': totalOvertimeHours,
    'totalLateMinutes': totalLateMinutes,
    'totalExcusedHours': totalExcusedHours,
    'totalPermissionHours': totalPermissionHours,
    'attendanceRatePercent': attendanceRatePercent,
  };
}

/// Detailed per-day report for a single employee.
class EmployeeAttendanceReport {
  const EmployeeAttendanceReport({
    required this.employee,
    required this.fromDate,
    required this.toDate,
    required this.generatedAt,
    required this.summary,
    required this.entries,
  });

  final Map<String, dynamic> employee;
  final String fromDate;
  final String toDate;
  final DateTime generatedAt;
  final EmployeeAttendanceSummary summary;
  final List<AttendanceDayEntry> entries;

  Map<String, dynamic> toJson() => {
    'employee': Map<String, dynamic>.from(employee),
    'fromDate': fromDate,
    'toDate': toDate,
    'generatedAt': generatedAt.toIso8601String(),
    'summary': summary.toJson(),
    'entries': entries.map((entry) => entry.toJson()).toList(),
  };
}

/// A ranked employee with the numeric value used for the ranking.
class AttendanceRankingItem {
  const AttendanceRankingItem({
    required this.staffId,
    required this.staffName,
    required this.department,
    required this.value,
  });

  final String staffId;
  final String staffName;
  final String? department;
  final double value;

  Map<String, dynamic> toJson() => {
    'staffId': staffId,
    'staffName': staffName,
    'department': department,
    'value': value,
  };
}

/// Company-wide aggregates and rankings for a reporting period.
class AttendanceAnalytics {
  const AttendanceAnalytics({
    required this.totalActiveStaff,
    required this.totalRecordedDays,
    required this.totalPresentDays,
    required this.totalLateDays,
    required this.totalAbsentDays,
    required this.totalLeaveDays,
    required this.totalExcusedDays,
    required this.totalWorkingHours,
    required this.totalOvertimeHours,
    required this.totalLateMinutes,
    required this.averageAttendanceRatePercent,
    required this.topCompliantEmployees,
    required this.mostLateEmployees,
    required this.mostAbsentEmployees,
  });

  final int totalActiveStaff;
  final int totalRecordedDays;
  final int totalPresentDays;
  final int totalLateDays;
  final int totalAbsentDays;
  final int totalLeaveDays;
  final int totalExcusedDays;
  final double totalWorkingHours;
  final double totalOvertimeHours;
  final int totalLateMinutes;
  final double averageAttendanceRatePercent;
  final List<AttendanceRankingItem> topCompliantEmployees;
  final List<AttendanceRankingItem> mostLateEmployees;
  final List<AttendanceRankingItem> mostAbsentEmployees;

  Map<String, dynamic> toJson() => {
    'totalActiveStaff': totalActiveStaff,
    'totalRecordedDays': totalRecordedDays,
    'totalPresentDays': totalPresentDays,
    'totalLateDays': totalLateDays,
    'totalAbsentDays': totalAbsentDays,
    'totalLeaveDays': totalLeaveDays,
    'totalExcusedDays': totalExcusedDays,
    'totalWorkingHours': totalWorkingHours,
    'totalOvertimeHours': totalOvertimeHours,
    'totalLateMinutes': totalLateMinutes,
    'averageAttendanceRatePercent': averageAttendanceRatePercent,
    'topCompliantEmployees':
        topCompliantEmployees.map((item) => item.toJson()).toList(),
    'mostLateEmployees': mostLateEmployees.map((item) => item.toJson()).toList(),
    'mostAbsentEmployees':
        mostAbsentEmployees.map((item) => item.toJson()).toList(),
  };
}

/// General report containing one summary row per employee plus analytics.
class GeneralAttendanceReport {
  const GeneralAttendanceReport({
    required this.fromDate,
    required this.toDate,
    required this.departmentFilter,
    required this.statusFilter,
    required this.generatedAt,
    required this.analytics,
    required this.employees,
  });

  final String fromDate;
  final String toDate;
  final String? departmentFilter;
  final String? statusFilter;
  final DateTime generatedAt;
  final AttendanceAnalytics analytics;
  final List<EmployeeAttendanceSummary> employees;

  Map<String, dynamic> toJson() => {
    'fromDate': fromDate,
    'toDate': toDate,
    'departmentFilter': departmentFilter,
    'statusFilter': statusFilter,
    'generatedAt': generatedAt.toIso8601String(),
    'analytics': analytics.toJson(),
    'employees': employees.map((employee) => employee.toJson()).toList(),
  };
}

/// One employee row in the weekly settlement report (7 payroll columns).
class WeeklySettlementItem {
  const WeeklySettlementItem({
    required this.staffId,
    required this.name,
    required this.department,
    required this.employmentType,
    required this.basicSalary,
    required this.workDays,
    required this.lateHours,
    required this.deductions,
    required this.additions,
    required this.loans,
    required this.netPayable,
  });

  final String staffId;
  final String name;
  final String? department;
  final String employmentType;
  final double basicSalary;
  final int workDays;
  final double lateHours;
  final double deductions;
  final double additions;
  final double loans;
  final double netPayable;

  Map<String, dynamic> toJson() => {
    'staffId': staffId,
    'name': name,
    'department': department,
    'employmentType': employmentType,
    'basicSalary': basicSalary,
    'workDays': workDays,
    'lateHours': lateHours,
    'deductions': deductions,
    'additions': additions,
    'loans': loans,
    'netPayable': netPayable,
  };
}

/// Weekly settlement bundle returned by
/// `GET /api/v1/attendance/reports/weekly-settlement`.
class WeeklySettlementReport {
  const WeeklySettlementReport({
    required this.fromDate,
    required this.toDate,
    required this.roundTo5,
    required this.totalNetPayable,
    required this.items,
  });

  final String fromDate;
  final String toDate;
  final bool roundTo5;
  final double totalNetPayable;
  final List<WeeklySettlementItem> items;

  Map<String, dynamic> toJson() => {
    'fromDate': fromDate,
    'toDate': toDate,
    'roundTo5': roundTo5,
    'totalNetPayable': totalNetPayable,
    'items': items.map((item) => item.toJson()).toList(),
  };
}

/// Builds individual and general attendance reports from a single shared
/// classification path, so both outputs always agree.
class AttendanceReportService {
  AttendanceReportService(this._dao);

  final StaffManagementDao _dao;

  Future<EmployeeAttendanceReport?> generateEmployeeReport({
    required String staffId,
    required DateTime from,
    required DateTime to,
  }) async {
    final fromDay = _day(from);
    final toDay = _day(to);
    _validateRange(fromDay, toDay);

    final staff = await _dao.getStaffById(staffId);
    if (staff == null || staff.status.toLowerCase() == 'deleted') {
      return null;
    }

    final allRecords = await _dao.getAttendanceByDateRange(fromDay, toDay);
    final records =
        allRecords.where((record) => record.staffId == staffId).toList();
    final engine = _tryEngine();
    final schedule = await _resolveSchedule(engine, staff.staffId);

    return EmployeeAttendanceReport(
      employee: _employeeJson(staff),
      fromDate: _formatDay(fromDay),
      toDate: _formatDay(toDay),
      generatedAt: DateTime.now(),
      summary: _buildSummary(
        staff,
        records,
        fromDay,
        toDay,
        schedule: schedule,
      ),
      entries: [
        for (final record in records)
          AttendanceDayEntry(
            date: _formatDay(record.date),
            checkInTime: record.checkInTime,
            checkOutTime: record.checkOutTime,
            status: record.status,
            workingHours: _round2(record.workingHours),
            lateMinutes: _effectiveLateMinutes(record, schedule),
            overtimeHours: _round2(record.overtimeHours),
            excused: _isExcused(record),
            excusedHours: _round2(record.excusedHours),
            permissionHours: _round2(record.permissionHours),
            source: record.source,
            notes: record.notes,
          ),
      ],
    );
  }

  Future<GeneralAttendanceReport> generateGeneralReport({
    required DateTime from,
    required DateTime to,
    String? department,
    String? statusFilter,
    bool activeOnly = true,
  }) async {
    final fromDay = _day(from);
    final toDay = _day(to);
    _validateRange(fromDay, toDay);

    final departmentFilter = _normalizedFilter(department);
    final normalizedStatusFilter = _normalizedFilter(statusFilter);

    var staff = await _dao.getAllStaff();
    if (activeOnly) {
      staff =
          staff
              .where(
                (s) => s.isActive && s.status.toLowerCase() == 'active',
              )
              .toList();
    }
    if (departmentFilter != null) {
      final wanted = departmentFilter.toLowerCase();
      staff =
          staff
              .where(
                (s) => (s.department ?? '').trim().toLowerCase() == wanted,
              )
              .toList();
    }

    final allRecords = await _dao.getAttendanceByDateRange(fromDay, toDay);
    final recordsByStaff = <String, List<Attendance>>{};
    for (final record in allRecords) {
      recordsByStaff.putIfAbsent(record.staffId, () => []).add(record);
    }

    final engine = _tryEngine();
    final summaries = <EmployeeAttendanceSummary>[];
    for (final member in staff) {
      var records = recordsByStaff[member.staffId] ?? const <Attendance>[];
      if (normalizedStatusFilter != null) {
        records =
            records
                .where(
                  (record) =>
                      _matchesStatusFilter(record, normalizedStatusFilter),
                )
                .toList();
      }
      final schedule = await _resolveSchedule(engine, member.staffId);
      summaries.add(
        _buildSummary(member, records, fromDay, toDay, schedule: schedule),
      );
    }
    summaries.sort((a, b) => a.staffId.compareTo(b.staffId));

    return GeneralAttendanceReport(
      fromDate: _formatDay(fromDay),
      toDate: _formatDay(toDay),
      departmentFilter: departmentFilter,
      statusFilter: normalizedStatusFilter,
      generatedAt: DateTime.now(),
      analytics: _buildAnalytics(
        summaries,
        staff.where((s) => s.isActive && s.status.toLowerCase() == 'active').length,
      ),
      employees: summaries,
    );
  }

  Future<GeneralAttendanceReport> generateTodayReport({
    String? department,
  }) {
    final now = DateTime.now();
    final today = _day(now);
    return generateGeneralReport(from: today, to: today, department: department);
  }

  /// Computes a weekly salary settlement (7 columns) for every active employee
  /// in [department].
  ///
  /// Base pay follows the same rule as the payroll engine: daily staff are paid
  /// `basicSalary × presentDays`, everyone else gets `basicSalary` for the
  /// chosen period. Attendance deductions come from the shared
  /// [computeAttendanceDeductions] calculator so the API can never disagree
  /// with the payroll screen.
  Future<WeeklySettlementReport> generateWeeklySettlement({
    required DateTime from,
    required DateTime to,
    String? department,
    bool roundTo5 = true,
  }) async {
    final fromDay = _day(from);
    final toDay = _day(to);
    _validateRange(fromDay, toDay);

    final general = await generateGeneralReport(
      from: fromDay,
      to: toDay,
      department: department,
      activeOnly: true,
    );

    final db = _dao.attachedDatabase;
    final allStaff = await _dao.getAllStaff();
    final staffById = {for (final member in allStaff) member.staffId: member};

    final records = await _dao.getAttendanceByDateRange(fromDay, toDay);
    final recordsByStaff = <String, List<Attendance>>{};
    for (final record in records) {
      recordsByStaff.putIfAbsent(record.staffId, () => <Attendance>[]).add(
        record,
      );
    }

    final rewards = await _dao.getRewardsPenaltiesByDateRange(fromDay, toDay);
    final advances = await _dao.getAdvancesByDateRange(fromDay, toDay);

    final settings = <String, String>{};
    try {
      for (final row in await db.select(db.attendanceSettings).get()) {
        settings[row.settingKey] = row.settingValue;
      }
    } catch (_) {}

    final absenceMultiplier =
        double.tryParse(settings['absence_penalty_days_multiplier'] ?? '') ??
        1.0;
    final absenceMode = settings['absence_deduction_mode'] == 'fixed'
        ? 'fixed'
        : 'day_wage';
    final fixedAbsenceAmount =
        double.tryParse(settings['absence_penalty_amount'] ?? '') ?? 0.0;
    final lateMultiplier = AttendanceDeductionRules.resolveLateMultiplier(
      double.tryParse(
        settings['late_penalty_per_hour'] ??
            settings['late_penalty_multiplier'] ??
            '',
      ),
    );

    final engine = _tryEngine();

    final items = <WeeklySettlementItem>[];
    for (final summary in general.employees) {
      final member = staffById[summary.staffId];
      if (member == null) continue;

      final schedule = await _resolveSchedule(engine, member.staffId);

      final deduction = computeAttendanceDeductions(
        records: recordsByStaff[member.staffId] ?? const <Attendance>[],
        staff: member,
        weeklyPeriod: member.employmentType == 'weekly',
        workStartMinutes: schedule?.workStartMinutesSinceMidnight ?? 9 * 60,
        workEndMinutes: schedule?.workEndMinutesSinceMidnight ?? 17 * 60,
        graceMinutes: schedule?.gracePeriodMinutes ?? 15,
        lateMultiplier: lateMultiplier,
        absenceMultiplier: absenceMultiplier,
        absenceMode: absenceMode,
        fixedAbsenceAmount: fixedAbsenceAmount,
        standardHoursPerDay:
            schedule?.standardHoursPerDay ??
            AttendanceDeductionRules.defaultStandardHoursPerDay,
        restBreakEnabled: schedule?.restBreakEnabled ?? false,
        restBreakStartMinutes:
            schedule?.restBreakStartMinutesSinceMidnight ?? 13 * 60,
        restBreakEndMinutes:
            schedule?.restBreakEndMinutesSinceMidnight ?? 14 * 60,
      );

      final overtimeMultiplier = schedule?.overtimeRateMultiplier ?? 1.5;
      final overtimePay =
          summary.totalOvertimeHours * deduction.hourly * overtimeMultiplier;

      var rewardsTotal = 0.0;
      var allowancesTotal = 0.0;
      var penaltiesTotal = 0.0;
      for (final entry in rewards) {
        if (entry.staffId != member.staffId) continue;
        if (entry.status.toLowerCase() != 'active') continue;
        final amount = entry.amount ?? 0.0;
        if (entry.category == 'allowance') {
          allowancesTotal += amount;
        } else if (entry.type == 'reward') {
          rewardsTotal += amount;
        } else if (entry.type == 'penalty') {
          penaltiesTotal += amount;
        }
      }

      var loansTotal = 0.0;
      for (final advance in advances) {
        if (advance.staffId != member.staffId) continue;
        final status = advance.status.toLowerCase();
        if (status != 'approved' && status != 'paid') continue;
        loansTotal += advance.amount;
      }

      final isWeekly = member.employmentType == 'weekly';
      final isDaily = member.employmentType == 'daily';
      final basePay = isDaily
          ? member.basicSalary * summary.presentDays
          : isWeekly
          ? (member.basicSalary / 6.0) * summary.presentDays
          : member.basicSalary;
      final additions = overtimePay + rewardsTotal + allowancesTotal;
      // For daily/weekly employees paid per worked day, absenceDeduction is
      // already reflected by unpaid days; only late/permission/penalties apply.
      final attendanceDeduction = (isDaily || isWeekly)
          ? (deduction.lateDeduction + deduction.permissionDeduction)
          : deduction.total;
      final deductions = attendanceDeduction + penaltiesTotal;
      final netBeforeRounding = basePay + additions - deductions - loansTotal;
      var netPayable = (isWeekly || isDaily) && summary.presentDays == 0
          ? 0.0
          : (netBeforeRounding < 0 ? 0.0 : netBeforeRounding);
      if (roundTo5 && netPayable > 0) {
        netPayable = (netPayable / 5).ceil() * 5.0;
      }

      final effectiveLateMinutes = deduction.totalLateMinutes > 0
          ? deduction.totalLateMinutes
          : summary.totalLateMinutes;

      items.add(
        WeeklySettlementItem(
          staffId: member.staffId,
          name: member.name,
          department: member.department,
          employmentType: member.employmentType,
          basicSalary: _round2(member.basicSalary),
          workDays: summary.presentDays,
          lateHours: _round2(effectiveLateMinutes / 60.0),
          deductions: _round2(deductions),
          additions: _round2(additions),
          loans: _round2(loansTotal),
          netPayable: _round2(netPayable),
        ),
      );
    }

    items.sort((a, b) => a.staffId.compareTo(b.staffId));
    final totalNet = items.fold<double>(
      0.0,
      (sum, item) => sum + item.netPayable,
    );

    return WeeklySettlementReport(
      fromDate: _formatDay(fromDay),
      toDate: _formatDay(toDay),
      roundTo5: roundTo5,
      totalNetPayable: _round2(totalNet),
      items: items,
    );
  }

  /// Creates an advance record atomically for an existing staff member.
  /// Returns `null` if [staffId] does not exist.
  Future<Map<String, dynamic>?> createAdvanceFromApi({
    required String staffId,
    required double amount,
    DateTime? requestDate,
    String status = 'approved',
    String? notes,
  }) async {
    final staff = await _dao.getStaffById(staffId);
    if (staff == null) return null;
    final now = DateTime.now();
    final effectiveDate = requestDate ?? DateTime(now.year, now.month, now.day);
    final normalizedStatus = status.trim().toLowerCase();
    final isApprovedOrPaid =
        normalizedStatus == 'approved' || normalizedStatus == 'paid';
    final cleanNotes = notes?.trim();
    final db = _dao.attachedDatabase;
    final insertedId = await db.transaction(() async {
      return db.into(db.staffAdvances).insert(
        StaffAdvancesCompanion.insert(
          staffId: staff.staffId,
          amount: amount,
          requestDate: effectiveDate,
          status: normalizedStatus,
          approvedBy: Value(isApprovedOrPaid ? 'api' : null),
          approvedAt: Value(isApprovedOrPaid ? now : null),
          reason: Value(
            cleanNotes == null || cleanNotes.isEmpty ? null : cleanNotes,
          ),
          createdAt: now,
          updatedAt: now,
        ),
      );
    });
    return <String, dynamic>{
      'id': insertedId,
      'staffId': staff.staffId,
      'staffName': staff.name,
      'amount': _round2(amount),
      'requestDate': _formatDay(effectiveDate),
      'status': normalizedStatus,
      'notes': cleanNotes == null || cleanNotes.isEmpty ? null : cleanNotes,
    };
  }

  /// Soft-deletes a staff advance by [advanceId] atomically.
  /// Returns `false` if no active advance with [advanceId] exists.
  Future<bool> deleteAdvanceFromApi(int advanceId) async {
    final updated = await _dao.attachedDatabase.transaction(
      () => _dao.softDeleteAdvance(advanceId),
    );
    return updated > 0;
  }

  /// Creates an active reward/addition (or penalty) record atomically for an
  /// existing staff member. Returns `null` if [staffId] does not exist.
  Future<Map<String, dynamic>?> createRewardFromApi({
    required String staffId,
    required String title,
    required double amount,
    DateTime? effectiveDate,
    String category = 'bonus',
    String type = 'reward',
    String? notes,
    String issuedBy = 'api',
  }) async {
    final staff = await _dao.getStaffById(staffId);
    if (staff == null || staff.status.toLowerCase() == 'deleted') return null;
    final now = DateTime.now();
    final targetDate = effectiveDate ?? DateTime(now.year, now.month, now.day);
    final cleanTitle = title.trim();
    final cleanNotes = notes?.trim();
    final cleanIssuedBy = issuedBy.trim().isEmpty ? 'api' : issuedBy.trim();
    final normalizedType = type.trim().toLowerCase() == 'penalty'
        ? 'penalty'
        : 'reward';
    final cleanCategory = category.trim().isEmpty ? 'bonus' : category.trim();
    final db = _dao.attachedDatabase;
    final insertedId = await db.transaction(() async {
      return db.into(db.rewardsPenalties).insert(
        RewardsPenaltiesCompanion.insert(
          staffId: staff.staffId,
          type: normalizedType,
          category: cleanCategory,
          title: cleanTitle,
          amount: Value(amount),
          incidentDate: targetDate,
          issuedBy: cleanIssuedBy,
          status: 'active',
          effectiveDate: targetDate,
          notes: Value(
            cleanNotes == null || cleanNotes.isEmpty ? null : cleanNotes,
          ),
          createdAt: now,
          updatedAt: now,
        ),
      );
    });
    return <String, dynamic>{
      'id': insertedId,
      'staffId': staff.staffId,
      'staffName': staff.name,
      'type': normalizedType,
      'category': cleanCategory,
      'title': cleanTitle,
      'amount': _round2(amount),
      'effectiveDate': _formatDay(targetDate),
      'issuedBy': cleanIssuedBy,
      'status': 'active',
      'notes': cleanNotes == null || cleanNotes.isEmpty ? null : cleanNotes,
    };
  }

  /// Lists active reward/addition (or penalty) entries in `[from, to]`.
  Future<Map<String, dynamic>> listRewardsForApi({
    required DateTime from,
    required DateTime to,
    String? staffId,
    String? type,
  }) async {
    final fromDay = _day(from);
    final toDay = _day(to);
    _validateRange(fromDay, toDay);

    final allStaff = await _dao.getAllStaff();
    final staffById = {for (final s in allStaff) s.staffId: s};
    final rows = await _dao.getRewardsPenaltiesByDateRange(fromDay, toDay);
    final wantedStaffId = _normalizedFilter(staffId);
    final wantedType = _normalizedFilter(type)?.toLowerCase();

    final entries = <Map<String, dynamic>>[];
    var totalAmount = 0.0;
    for (final row in rows) {
      if (row.status.toLowerCase() != 'active') continue;
      if (wantedStaffId != null && row.staffId != wantedStaffId) continue;
      if (wantedType != null && row.type.toLowerCase() != wantedType) continue;
      final amount = _round2(row.amount ?? 0.0);
      totalAmount += amount;
      entries.add(<String, dynamic>{
        'id': row.id,
        'staffId': row.staffId,
        'staffName': staffById[row.staffId]?.name ?? row.staffId,
        'type': row.type,
        'category': row.category,
        'title': row.title,
        'amount': amount,
        'effectiveDate': _formatDay(row.effectiveDate),
        'status': row.status,
        'notes': row.notes,
      });
    }
    entries.sort((a, b) {
      final dateCmp = (b['effectiveDate'] as String).compareTo(
        a['effectiveDate'] as String,
      );
      if (dateCmp != 0) return dateCmp;
      return (b['id'] as int).compareTo(a['id'] as int);
    });

    return <String, dynamic>{
      'fromDate': _formatDay(fromDay),
      'toDate': _formatDay(toDay),
      'totalAmount': _round2(totalAmount),
      'entries': entries,
    };
  }

  /// Soft-cancels an active reward/penalty record by [rewardId] atomically.
  Future<bool> deleteRewardFromApi(int rewardId) async {
    final updated = await _dao.attachedDatabase.transaction(
      () => _dao.cancelRewardPenalty(rewardId),
    );
    return updated > 0;
  }

  Future<List<String>> listDepartments() async {
    final staff = await _dao.getAllStaff();
    final departments = <String>{};
    for (final member in staff) {
      final department = (member.department ?? '').trim();
      if (department.isNotEmpty) {
        departments.add(department);
      }
    }
    final sorted = departments.toList()..sort();
    return sorted;
  }

  Future<({
    List<Map<String, dynamic>> items,
    int total,
    int page,
    int limit,
    int totalPages,
  })> listEmployeesForApi({
    String status = 'active',
    String? department,
    int page = 1,
    int limit = 50,
  }) async {
    final safePage = page < 1 ? 1 : page;
    final safeLimit = limit < 1 ? 1 : (limit > 200 ? 200 : limit);
    final normalizedStatus = status.trim().toLowerCase();
    final departmentFilter = _normalizedFilter(department);

    var staff = await _dao.getAllStaff();
    if (normalizedStatus == 'active') {
      staff =
          staff
              .where((s) => s.isActive && s.status.toLowerCase() == 'active')
              .toList();
    }
    if (departmentFilter != null) {
      final wanted = departmentFilter.toLowerCase();
      staff =
          staff
              .where(
                (s) => (s.department ?? '').trim().toLowerCase() == wanted,
              )
              .toList();
    }
    staff.sort((a, b) => a.staffId.compareTo(b.staffId));

    final total = staff.length;
    final totalPages = total == 0 ? 0 : (total + safeLimit - 1) ~/ safeLimit;
    final start = (safePage - 1) * safeLimit;
    final end = start + safeLimit;
    final slice = start >= total
        ? <Staff>[]
        : staff.sublist(start, end > total ? total : end);

    return (
      items: [for (final member in slice) _employeeJson(member)],
      total: total,
      page: safePage,
      limit: safeLimit,
      totalPages: totalPages,
    );
  }

  AttendanceCalculationEngine? _tryEngine() {
    try {
      final db = _dao.attachedDatabase;
      return AttendanceCalculationEngine(db, db.attendanceDeviceDao, _dao);
    } catch (_) {
      return null;
    }
  }

  Future<ScheduleConfig?> _resolveSchedule(
    AttendanceCalculationEngine? engine,
    String staffId,
  ) async {
    if (engine == null) return null;
    try {
      return await engine.getScheduleForStaff(staffId);
    } catch (_) {
      return null;
    }
  }

  int _effectiveLateMinutes(Attendance record, ScheduleConfig? schedule) {
    if (record.lateMinutes > 0) return record.lateMinutes;
    return AttendanceDeductionRules.lateMinutesOf(
      record,
      workStartMinutes: schedule?.workStartMinutesSinceMidnight ?? 9 * 60,
      workEndMinutes: schedule?.workEndMinutesSinceMidnight ?? 17 * 60,
      graceMinutes: schedule?.gracePeriodMinutes ?? 15,
    );
  }

  EmployeeAttendanceSummary _buildSummary(
    Staff member,
    List<Attendance> records,
    DateTime fromDay,
    DateTime toDay, {
    ScheduleConfig? schedule,
  }) {
    var presentDays = 0;
    var lateDays = 0;
    var absentDays = 0;
    var leaveDays = 0;
    var excusedDays = 0;
    var workingHours = 0.0;
    var overtimeHours = 0.0;
    var lateMinutes = 0;
    var excusedHours = 0.0;
    var permissionHours = 0.0;

    for (final record in records) {
      final isAbsent = record.status == 'absent';
      final isLeave = record.status == 'leave';
      final isExcused = _isExcused(record);
      final effectiveLate = _effectiveLateMinutes(record, schedule);
      final isLate =
          record.status == 'late' ||
          record.status == 'excused_late' ||
          effectiveLate > 0;
      final isPresent = !isAbsent && !isLeave;

      if (isPresent) presentDays++;
      if (isLate) lateDays++;
      if (isAbsent) absentDays++;
      if (isLeave) leaveDays++;
      if (isExcused) excusedDays++;

      workingHours += _safeDouble(record.workingHours);
      overtimeHours += _safeDouble(record.overtimeHours);
      lateMinutes += effectiveLate;
      excusedHours += _safeDouble(record.excusedHours);
      permissionHours += _safeDouble(record.permissionHours);
    }

    final denom = presentDays + absentDays;
    final attendanceRate =
        denom > 0 ? _round1((presentDays / denom) * 100.0) : 0.0;

    return EmployeeAttendanceSummary(
      staffId: member.staffId,
      staffName: member.name,
      department: member.department,
      position: member.position,
      totalDaysInRange:
          toDay.isBefore(fromDay) ? 0 : toDay.difference(fromDay).inDays + 1,
      recordedDays: records.length,
      presentDays: presentDays,
      lateDays: lateDays,
      absentDays: absentDays,
      leaveDays: leaveDays,
      excusedDays: excusedDays,
      totalWorkingHours: _round2(workingHours),
      totalOvertimeHours: _round2(overtimeHours),
      totalLateMinutes: lateMinutes,
      totalExcusedHours: _round2(excusedHours),
      totalPermissionHours: _round2(permissionHours),
      attendanceRatePercent: attendanceRate,
    );
  }

  AttendanceAnalytics _buildAnalytics(
    List<EmployeeAttendanceSummary> summaries,
    int totalActiveStaff,
  ) {
    var totalRecordedDays = 0;
    var totalPresentDays = 0;
    var totalLateDays = 0;
    var totalAbsentDays = 0;
    var totalLeaveDays = 0;
    var totalExcusedDays = 0;
    var workingHours = 0.0;
    var overtimeHours = 0.0;
    var lateMinutes = 0;
    var rateSum = 0.0;

    for (final summary in summaries) {
      totalRecordedDays += summary.recordedDays;
      totalPresentDays += summary.presentDays;
      totalLateDays += summary.lateDays;
      totalAbsentDays += summary.absentDays;
      totalLeaveDays += summary.leaveDays;
      totalExcusedDays += summary.excusedDays;
      workingHours += summary.totalWorkingHours;
      overtimeHours += summary.totalOvertimeHours;
      lateMinutes += summary.totalLateMinutes;
      rateSum += summary.attendanceRatePercent;
    }

    final compliant = List<EmployeeAttendanceSummary>.from(summaries)..sort((
      a,
      b,
    ) {
      final rate = b.attendanceRatePercent.compareTo(a.attendanceRatePercent);
      if (rate != 0) return rate;
      final present = b.presentDays.compareTo(a.presentDays);
      if (present != 0) return present;
      final late = a.totalLateMinutes.compareTo(b.totalLateMinutes);
      if (late != 0) return late;
      return a.staffId.compareTo(b.staffId);
    });

    final mostLate =
        summaries.where((s) => s.totalLateMinutes > 0).toList()
          ..sort((a, b) {
            final minutes = b.totalLateMinutes.compareTo(a.totalLateMinutes);
            if (minutes != 0) return minutes;
            return a.staffId.compareTo(b.staffId);
          });

    final mostAbsent =
        summaries.where((s) => s.absentDays > 0).toList()
          ..sort((a, b) {
            final absent = b.absentDays.compareTo(a.absentDays);
            if (absent != 0) return absent;
            return a.staffId.compareTo(b.staffId);
          });

    return AttendanceAnalytics(
      totalActiveStaff: totalActiveStaff,
      totalRecordedDays: totalRecordedDays,
      totalPresentDays: totalPresentDays,
      totalLateDays: totalLateDays,
      totalAbsentDays: totalAbsentDays,
      totalLeaveDays: totalLeaveDays,
      totalExcusedDays: totalExcusedDays,
      totalWorkingHours: _round2(workingHours),
      totalOvertimeHours: _round2(overtimeHours),
      totalLateMinutes: lateMinutes,
      averageAttendanceRatePercent:
          summaries.isEmpty ? 0.0 : _round1(rateSum / summaries.length),
      topCompliantEmployees:
          compliant.take(5).map(_rankingItemForCompliance).toList(),
      mostLateEmployees: mostLate.take(5).map(_rankingItemForLate).toList(),
      mostAbsentEmployees: mostAbsent.take(5).map(_rankingItemForAbsent).toList(),
    );
  }

  AttendanceRankingItem _rankingItemForCompliance(
    EmployeeAttendanceSummary summary,
  ) => AttendanceRankingItem(
    staffId: summary.staffId,
    staffName: summary.staffName,
    department: summary.department,
    value: summary.attendanceRatePercent,
  );

  AttendanceRankingItem _rankingItemForLate(
    EmployeeAttendanceSummary summary,
  ) => AttendanceRankingItem(
    staffId: summary.staffId,
    staffName: summary.staffName,
    department: summary.department,
    value: summary.totalLateMinutes.toDouble(),
  );

  AttendanceRankingItem _rankingItemForAbsent(
    EmployeeAttendanceSummary summary,
  ) => AttendanceRankingItem(
    staffId: summary.staffId,
    staffName: summary.staffName,
    department: summary.department,
    value: summary.absentDays.toDouble(),
  );

  Map<String, dynamic> _employeeJson(Staff member) => {
    'staffId': member.staffId,
    'name': member.name,
    'department': member.department,
    'position': member.position,
    'employmentType': member.employmentType,
    'status': member.status,
    'isActive': member.isActive,
  };

  bool _isExcused(Attendance record) =>
      record.excused ||
      record.status == 'excused' ||
      record.status == 'excused_late';

  bool _matchesStatusFilter(Attendance record, String filter) {
    switch (filter) {
      case 'excused':
        return _isExcused(record);
      case 'late':
        return _isLate(record);
      default:
        return record.status == filter;
    }
  }

  bool _isLate(Attendance record) =>
      record.status == 'late' ||
      record.status == 'excused_late' ||
      record.lateMinutes > 0;

  String? _normalizedFilter(String? value) {
    if (value == null) return null;
    final trimmed = value.trim();
    if (trimmed.isEmpty || trimmed.toLowerCase() == 'all') return null;
    return trimmed.toLowerCase();
  }

  void _validateRange(DateTime fromDay, DateTime toDay) {
    if (fromDay.isAfter(toDay)) {
      throw ArgumentError('from must not be after to');
    }
  }

  DateTime _day(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  String _formatDay(DateTime day) =>
      '${day.year.toString().padLeft(4, '0')}-'
      '${day.month.toString().padLeft(2, '0')}-'
      '${day.day.toString().padLeft(2, '0')}';

  double _safeDouble(double? value) {
    if (value == null || value.isNaN || value.isInfinite) return 0.0;
    return value;
  }

  double _round2(double? value) {
    final safe = _safeDouble(value);
    return (safe * 100).round() / 100.0;
  }

  double _round1(double? value) {
    final safe = _safeDouble(value);
    return (safe * 10).round() / 10.0;
  }
}
