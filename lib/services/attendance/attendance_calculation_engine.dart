import 'package:drift/drift.dart';
import 'package:pos_offline_desktop/core/database/app_database.dart';
import 'package:pos_offline_desktop/core/database/dao/attendance_device_dao.dart';
import 'package:pos_offline_desktop/core/database/dao/staff_management_dao.dart';
import 'package:pos_offline_desktop/services/attendance/attendance_deduction_calculator.dart';
import 'package:pos_offline_desktop/services/attendance/attendance_shift_bounds.dart';

/// Work schedule configuration for an employee
class ScheduleConfig {
  final int workStartHour;
  final int workStartMinute;
  final int workEndHour;
  final int workEndMinute;
  final List<int> workDays; // 0=Sunday ... 6=Saturday
  final int weekendDay; // 0=Sunday ... 6=Saturday
  final int gracePeriodMinutes;
  final double standardHoursPerDay;
  final double overtimeRateMultiplier;
  final int overtimeGraceMinutes; // مهلة بعد نهاية الدوام قبل بدء الإضافي (افتراضي 30)
  final bool restBreakEnabled;
  final int restBreakStartHour;
  final int restBreakStartMinute;
  final int restBreakEndHour;
  final int restBreakEndMinute;

  const ScheduleConfig({
    required this.workStartHour,
    required this.workStartMinute,
    required this.workEndHour,
    required this.workEndMinute,
    required this.workDays,
    required this.weekendDay,
    required this.gracePeriodMinutes,
    required this.standardHoursPerDay,
    required this.overtimeRateMultiplier,
    this.overtimeGraceMinutes = 30,
    this.restBreakEnabled = false,
    this.restBreakStartHour = 13,
    this.restBreakStartMinute = 0,
    this.restBreakEndHour = 14,
    this.restBreakEndMinute = 0,
  });

  DateTime get workStartToday {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day, workStartHour, workStartMinute);
  }

  DateTime get workEndToday {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day, workEndHour, workEndMinute);
  }

  int get workStartMinutesSinceMidnight => workStartHour * 60 + workStartMinute;
  int get workEndMinutesSinceMidnight => workEndHour * 60 + workEndMinute;

  int get restBreakStartMinutesSinceMidnight =>
      restBreakStartHour * 60 + restBreakStartMinute;
  int get restBreakEndMinutesSinceMidnight =>
      restBreakEndHour * 60 + restBreakEndMinute;

  int get restBreakMinutes {
    if (!restBreakEnabled) return 0;
    final span = restBreakEndMinutesSinceMidnight - restBreakStartMinutesSinceMidnight;
    return span > 0 ? span : 0;
  }

  int get standardMinutesPerDay {
    final span = workEndMinutesSinceMidnight - workStartMinutesSinceMidnight;
    // A shift that ends earlier in the clock than it starts (e.g. 20:00-02:30)
    // has a negative raw span; add a day so callers get a real length.
    // 08:00-17:00 stays 540.
    final totalSpan = span <= 0 ? span + 1440 : span;
    if (!restBreakEnabled) return totalSpan;

    final shiftStart = workStartMinutesSinceMidnight;
    final shiftEnd = workEndMinutesSinceMidnight <= workStartMinutesSinceMidnight
        ? workEndMinutesSinceMidnight + 1440
        : workEndMinutesSinceMidnight;
    final overlap = AttendanceDeductionRules.calculateWindowOverlap(
      windowAStart: shiftStart,
      windowAEnd: shiftEnd,
      windowBStart: restBreakStartMinutesSinceMidnight,
      windowBEnd: restBreakEndMinutesSinceMidnight,
    );
    final net = totalSpan - overlap;
    return net > 0 ? net : totalSpan;
  }
  int get standardMinutesTotal => standardMinutesPerDay; // alias for clarity
}

/// Result of attendance status calculation
class AttendanceCalcResult {
  final String status; // 'present', 'late', 'early_leave', 'absent'
  final double workingHours;
  final double overtimeHours;
  final int lateMinutes;
  final bool isWorkDay;

  const AttendanceCalcResult({
    required this.status,
    required this.workingHours,
    required this.overtimeHours,
    required this.lateMinutes,
    required this.isWorkDay,
  });
}

/// Engine that calculates attendance status, working hours, overtime, and late penalties
class AttendanceCalculationEngine {
  final AppDatabase _db;
  // ignore: unused_field
  final AttendanceDeviceDao _deviceDao;
  final StaffManagementDao _staffDao;

  AttendanceCalculationEngine(this._db, this._deviceDao, this._staffDao);

  /// Parses a time string like '09:00' into (hour, minute)
  static (int hour, int minute) _parseTime(String time) {
    final parts = time.split(':');
    if (parts.length != 2) return (9, 0);
    final h = int.tryParse(parts[0]) ?? 9;
    final m = int.tryParse(parts[1]) ?? 0;
    return (h, m);
  }

  /// Parses work days string like 'sun,mon,tue,wed,thu' into list of day indices
  static List<int> _parseWorkDays(String? daysStr) {
    if (daysStr == null || daysStr.isEmpty) {
      return [0, 1, 2, 3, 4]; // Default: Sun-Thu
    }
    final dayMap = {
      'sun': 0, 'mon': 1, 'tue': 2, 'wed': 3,
      'thu': 4, 'fri': 5, 'sat': 6,
    };
    return daysStr
        .split(',')
        .map((d) => dayMap[d.trim().toLowerCase()])
        .whereType<int>()
        .toList();
  }

  /// Parses weekend day string like 'fri' into day index
  static int _parseWeekendDay(String? dayStr) {
    if (dayStr == null || dayStr.isEmpty) return 5; // Default: Friday
    final dayMap = {
      'sun': 0, 'mon': 1, 'tue': 2, 'wed': 3,
      'thu': 4, 'fri': 5, 'sat': 6,
    };
    return dayMap[dayStr.trim().toLowerCase()] ?? 5;
  }

  /// Fetches a setting value from attendance_settings table
  Future<String> _getSetting(String key, String defaultValue) async {
    try {
      final result = await (_db.select(_db.attendanceSettings)
            ..where((s) => s.settingKey.equals(key)))
          .getSingleOrNull();
      return result?.settingValue ?? defaultValue;
    } catch (e) {
      return defaultValue;
    }
  }

  /// Gets the schedule configuration for a specific staff member
  /// Falls back to default settings if the employee has no custom schedule
  Future<ScheduleConfig> getScheduleForStaff(String staffId) async {
    final staff = await _staffDao.getStaffById(staffId);
    final restBreakEnabled =
        (await _getSetting('rest_break_enabled', 'false')).toLowerCase() == 'true';
    final restBreakStartStr = await _getSetting('rest_break_start', '13:00');
    final restBreakEndStr = await _getSetting('rest_break_end', '14:00');
    final restStart = _parseTime(restBreakStartStr);
    final restEnd = _parseTime(restBreakEndStr);

    // Check if employee has custom schedule
    if (staff != null && !staff.useDefaultSchedule) {
      final start = staff.workScheduleStart != null
          ? _parseTime(staff.workScheduleStart!)
          : (9, 0);
      final end = staff.workScheduleEnd != null
          ? _parseTime(staff.workScheduleEnd!)
          : (17, 0);
      final days = _parseWorkDays(staff.workDays);
      final weekend = _parseWeekendDay(staff.weekendDay);

      return ScheduleConfig(
        workStartHour: start.$1,
        workStartMinute: start.$2,
        workEndHour: end.$1,
        workEndMinute: end.$2,
        workDays: days.isEmpty ? [0, 1, 2, 3, 4] : days,
        weekendDay: weekend,
        gracePeriodMinutes: int.tryParse(await _getSetting('grace_period_minutes', '15')) ?? 15,
        standardHoursPerDay: double.tryParse(await _getSetting('overtime_threshold_hours', '8')) ?? 8.0,
        overtimeRateMultiplier: double.tryParse(await _getSetting('overtime_rate_multiplier', '1.5')) ?? 1.5,
        overtimeGraceMinutes: int.tryParse(await _getSetting('overtime_grace_minutes', '30')) ?? 30,
        restBreakEnabled: restBreakEnabled,
        restBreakStartHour: restStart.$1,
        restBreakStartMinute: restStart.$2,
        restBreakEndHour: restEnd.$1,
        restBreakEndMinute: restEnd.$2,
      );
    }

    // Use default settings
    final startStr = await _getSetting('default_work_start', '09:00');
    final endStr = await _getSetting('default_work_end', '17:00');
    final workDaysStr = await _getSetting('default_work_days', 'sun,mon,tue,wed,thu');
    final weekendStr = await _getSetting('default_weekend', 'fri');
    final graceStr = await _getSetting('grace_period_minutes', '15');
    final hoursStr = await _getSetting('overtime_threshold_hours', '8');
    final rateStr = await _getSetting('overtime_rate_multiplier', '1.5');

    final start = _parseTime(startStr);
    final end = _parseTime(endStr);

    return ScheduleConfig(
      workStartHour: start.$1,
      workStartMinute: start.$2,
      workEndHour: end.$1,
      workEndMinute: end.$2,
      workDays: _parseWorkDays(workDaysStr),
      weekendDay: _parseWeekendDay(weekendStr),
      gracePeriodMinutes: int.tryParse(graceStr) ?? 15,
      standardHoursPerDay: double.tryParse(hoursStr) ?? 8.0,
      overtimeRateMultiplier: double.tryParse(rateStr) ?? 1.5,
      overtimeGraceMinutes:
          int.tryParse(await _getSetting('overtime_grace_minutes', '30')) ?? 30,
      restBreakEnabled: restBreakEnabled,
      restBreakStartHour: restStart.$1,
      restBreakStartMinute: restStart.$2,
      restBreakEndHour: restEnd.$1,
      restBreakEndMinute: restEnd.$2,
    );
  }

  /// Checks if a given date is a work day for the employee
  bool isWorkDay(DateTime date, ScheduleConfig schedule) {
    // DateTime.weekday: 1=Monday ... 7=Sunday
    // Our mapping: 0=Sunday ... 6=Saturday
    final dartWeekday = date.weekday; // 1-7
    // Convert to our format: Sunday=0, Monday=1, ... Saturday=6
    final dayIndex = dartWeekday % 7; // Sunday(7)%7=0, Monday(1)%7=1, ... Saturday(6)%7=6
    return schedule.workDays.contains(dayIndex);
  }

  /// Calculates attendance status and working hours for a check-in/check-out pair
  AttendanceCalcResult calculateAttendance({
    required DateTime checkInTime,
    DateTime? checkOutTime,
    required ScheduleConfig schedule,
  }) {
    final checkInMinutes = checkInTime.hour * 60 + checkInTime.minute;
    final scheduleStart = schedule.workStartMinutesSinceMidnight;
    final scheduleEnd = schedule.workEndMinutesSinceMidnight;
    final graceEnd = scheduleStart + schedule.gracePeriodMinutes;
    final isOvernight = AttendanceShiftBounds.isOvernightSchedule(
      workStartMinutes: scheduleStart,
      workEndMinutes: scheduleEnd,
    );
    final effectiveCheckInMinutes = isOvernight
        ? AttendanceShiftBounds.overnightCheckInMinutes(
            checkIn: checkInTime,
            workStartMinutes: scheduleStart,
            workEndMinutes: scheduleEnd,
          )
        : checkInMinutes;

    // Determine status
    String status;
    int lateMinutes = 0;

    // v73: derived from the two timestamps alone - no new parameter. A
    // check-in at or after the scheduled END is an alternative start, not
    // lateness: the shift she was "late" to had already closed. Requires the
    // day to have actually run past that end, so a genuinely late employee who
    // simply leaves shortly after 17:00 is still 'late'.
    final offScheduleStart = !isOvernight &&
        checkInMinutes >= scheduleEnd &&
        AttendanceShiftBounds.isOffScheduleMidnightCrossing(
          co: checkOutTime,
          ci: checkInTime,
        );

    if (effectiveCheckInMinutes <= scheduleStart) {
      status = 'present';
    } else if (effectiveCheckInMinutes <= graceEnd) {
      status = 'present'; // Within grace period
    } else if (offScheduleStart) {
      status = 'present';
    } else {
      status = 'late';
      // Bug 4(a): count only minutes past the grace END, not the whole
      // overage from schedule start (grace minutes are allowed, not late).
      lateMinutes = effectiveCheckInMinutes - graceEnd;
    }

    // Calculate working hours and overtime.
    // Restored old rule: overtime accrues only past the scheduled end plus
    // the overtime grace (strict: exactly at grace = 0), measured from the
    // scheduled end itself — not from the span of the shift.
    double workingHours = 0;
    double overtimeHours = 0;

    if (checkOutTime != null) {
      // v73: a check-out that lands BEFORE the check-in is a shift that crossed
      // midnight, stamped on the shift's own calendar day. Roll it forward one
      // day so the span is measured correctly instead of coming out negative.
      // No-op whenever checkOut > checkIn, i.e. for every normal same-day shift.
      final effectiveCheckOut =
          checkOutTime.isBefore(checkInTime)
              ? checkOutTime.add(const Duration(days: 1))
              : checkOutTime;

      final totalMinutes = effectiveCheckOut.difference(checkInTime).inMinutes;
      final checkOutMinutes = checkOutTime.hour * 60 + checkOutTime.minute;

      int restOverlap = 0;
      if (schedule.restBreakEnabled && totalMinutes > 0) {
        final inMinutes = checkInTime.hour * 60 + checkInTime.minute;
        final outMinutes = inMinutes + totalMinutes;
        restOverlap = AttendanceDeductionRules.calculateWindowOverlap(
          windowAStart: inMinutes,
          windowAEnd: outMinutes,
          windowBStart: schedule.restBreakStartMinutesSinceMidnight,
          windowBEnd: schedule.restBreakEndMinutesSinceMidnight,
        );
      }
      final netWorkedMinutes = totalMinutes - restOverlap;
      // Clamp: worked hours can never be negative. A malformed pair with no
      // recoverable rollover reads as 0 rather than as a phantom deduction.
      workingHours = netWorkedMinutes < 0 ? 0.0 : netWorkedMinutes / 60.0;

      // وقت الانصراف + مهلة الإضافي = بداية استحقاق الوقت الإضافي
      // (مقارنة صارمة: عند المهلة تماماً = صفر)
      //
      // v73: measured as ELAPSED time from the scheduled end rather than as a
      // difference of clock minutes. The scheduled end is materialised on the
      // check-in's calendar day, +1 day when the schedule itself is an overnight
      // one. For a same-day check-out the two formulations are algebraically
      // identical, so normal shifts are unaffected; for a check-out past
      // midnight the clock form collapsed to 0 and credited nothing.
      late final DateTime scheduleEndFinal;
      if (isOvernight) {
        final cutoff = AttendanceShiftBounds.overnightCheckoutCutoffMinutes(
          workStartMinutes: scheduleStart,
          workEndMinutes: scheduleEnd,
        );
        final checkInDay = AttendanceShiftBounds.dateOnly(checkInTime);
        final shiftWorkDate = checkInMinutes < cutoff
            ? checkInDay.subtract(const Duration(days: 1))
            : checkInDay;
        final nextDay = shiftWorkDate.add(const Duration(days: 1));
        scheduleEndFinal = DateTime(
          nextDay.year,
          nextDay.month,
          nextDay.day,
          schedule.workEndHour,
          schedule.workEndMinute,
        );
      } else {
        final scheduleEndAt = DateTime(
          checkInTime.year,
          checkInTime.month,
          checkInTime.day,
          schedule.workEndHour,
          schedule.workEndMinute,
        );
        scheduleEndFinal = scheduleEnd <= scheduleStart
            ? scheduleEndAt.add(const Duration(days: 1))
            : scheduleEndAt;
      }
      final overtimeStart = scheduleEndFinal
          .add(Duration(minutes: schedule.overtimeGraceMinutes));
      if (effectiveCheckOut.isAfter(overtimeStart)) {
        overtimeHours =
            effectiveCheckOut.difference(scheduleEndFinal).inMinutes / 60.0;
      } else {
        overtimeHours = 0;
      }

      // Early leave: checked out before scheduled end
      //
      // v73: a midnight crossing is not an early leave. Its check-out clock
      // (00:00) reads before the scheduled end (17:00), so without this guard
      // the row now that status is 'present' would enter this branch - before
      // v73 it only escaped because the status happened to be 'late'.
      if (isOvernight) {
        if (effectiveCheckOut.isBefore(scheduleEndFinal) && status != 'late') {
          if (netWorkedMinutes < schedule.standardMinutesPerDay * 0.5) {
            status = 'early_leave';
          }
        }
      } else if (checkOutMinutes < scheduleEnd &&
          status != 'late' &&
          !AttendanceShiftBounds.isOffScheduleMidnightCrossing(
            co: checkOutTime,
            ci: checkInTime,
          )) {
        // If they left early but were present, mark as early leave
        // (but keep 'present' if they worked enough hours against standard net day)
        if (netWorkedMinutes < schedule.standardMinutesPerDay * 0.5) {
          status = 'early_leave';
        }
      }
    }

    return AttendanceCalcResult(
      status: status,
      workingHours: workingHours,
      overtimeHours: overtimeHours,
      lateMinutes: lateMinutes,
      isWorkDay: true,
    );
  }

  /// Generates absence records for employees who didn't check in on a work day
  /// Returns the number of absence records created
  Future<int> generateAbsencesForDate(DateTime date) async {    int created = 0;
    final activeStaff = await _staffDao.getActiveStaff();
    final dateOnly = DateTime(date.year, date.month, date.day);
    final nextDay = dateOnly.add(const Duration(days: 1));

    // Batch: fetch all attendance records for all staff for this date in one query
    final allStaffIds = activeStaff.map((s) => s.staffId).toList();
    final allRecords = await Future.wait(
      allStaffIds.map((id) => _staffDao.getAttendanceByStaff(id, startDate: dateOnly, endDate: nextDay)),
    );

    // Build a set of staff IDs that already have attendance for this date
    final staffWithAttendance = <String>{};
    for (int i = 0; i < allRecords.length; i++) {
      final todayRecord = allRecords[i].where((a) {
        final aDate = DateTime(a.date.year, a.date.month, a.date.day);
        return aDate == dateOnly;
      }).toList();
      if (todayRecord.isNotEmpty) {
        staffWithAttendance.add(allStaffIds[i]);
      }
    }

    // Create absences only for staff without records
    for (final staff in activeStaff) {
      if (staffWithAttendance.contains(staff.staffId)) continue;

      final schedule = await getScheduleForStaff(staff.staffId);
      if (!isWorkDay(date, schedule)) continue;

      await _staffDao.addAttendance(AttendanceTableCompanion.insert(
        staffId: staff.staffId,
        date: dateOnly,
        status: 'absent',
        source: const Value('auto_generated'),
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ));
      created++;
    }

    return created;
  }

  /// يولّد سجلات غياب لنطاق أيام **مغلقة** فقط (قبل اليوم الحالي).
  ///
  /// يُستدعى بعد كل مزامنة/استيراد ناجح للفترة التي وصلت عنها بصمات،
  /// فيُسجَّل الغياب لكل موظف نشط بلا سجل في أيام العمل المغلقة.
  /// يتجاهل: اليوم الحالي والمستقبل (اليوم مفتوح)، أيام العطلة حسب الجدول،
  /// الأيام السابقة لتاريخ تعيين الموظف، والأيام التي لها سجل أياً كان.
  /// Returns the number of absence records created.
  Future<int> generateAbsencesForRange(DateTime from, DateTime to) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    var start = DateTime(from.year, from.month, from.day);
    var end = DateTime(to.year, to.month, to.day);
    // الأيام المغلقة فقط: ما قبل اليوم
    if (end.isAfter(today.subtract(const Duration(days: 1)))) {
      end = today.subtract(const Duration(days: 1));
    }
    if (end.isBefore(start)) return 0;
    // حماية من نطاقات شاسعة بالخطأ (سنة كاملة تكفي لأي استيراد شرعي)
    if (end.difference(start).inDays > 366) {
      start = end.subtract(const Duration(days: 366));
    }

    final activeStaff = await _staffDao.getActiveStaff();
    if (activeStaff.isEmpty) return 0;

    var created = 0;
    for (final staff in activeStaff) {
      final rows = await _staffDao.getAttendanceByStaff(
        staff.staffId,
        startDate: start,
        endDate: end,
      );
      final existingDays = <DateTime>{
        for (final r in rows)
          DateTime(r.date.year, r.date.month, r.date.day),
      };
      final schedule = await getScheduleForStaff(staff.staffId);
      final hireDay = DateTime(
        staff.hireDate.year,
        staff.hireDate.month,
        staff.hireDate.day,
      );
      var day = start;
      while (!day.isAfter(end)) {
        if (!existingDays.contains(day) &&
            !day.isBefore(hireDay) &&
            isWorkDay(day, schedule)) {
          await _staffDao.addAttendance(AttendanceTableCompanion.insert(
            staffId: staff.staffId,
            date: day,
            status: 'absent',
            source: const Value('auto_generated'),
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
          ));
          created++;
          existingDays.add(day);
        }
        day = day.add(const Duration(days: 1));
      }
    }
    return created;
  }

  /// Processes a check-in with smart status detection
  /// Returns the calculated status ('present' or 'late')
  Future<String> processCheckIn(String staffId, {DateTime? checkInTime}) async {
    final time = checkInTime ?? DateTime.now();
    final schedule = await getScheduleForStaff(staffId);
    final result = calculateAttendance(checkInTime: time, schedule: schedule);
    return result.status;
  }

  /// Processes a check-out with working hours and overtime calculation
  /// Returns the calculated result
  Future<AttendanceCalcResult> processCheckOut(
    String staffId, {
    required DateTime checkInTime,
    DateTime? checkOutTime,
  }) async {
    final time = checkOutTime ?? DateTime.now();
    final schedule = await getScheduleForStaff(staffId);
    return calculateAttendance(
      checkInTime: checkInTime,
      checkOutTime: time,
      schedule: schedule,
    );
  }
}
