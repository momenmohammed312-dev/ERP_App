import 'package:drift/drift.dart';
import 'package:pos_offline_desktop/core/database/app_database.dart';
import 'package:pos_offline_desktop/core/database/tables/staff_management_tables.dart'
    as staff_tables;
import 'package:pos_offline_desktop/services/attendance/attendance_deduction_calculator.dart';

part 'staff_management_dao.g.dart';

@DriftAccessor(
  tables: [
    staff_tables.StaffTable,
    staff_tables.AttendanceTable,
    staff_tables.Vacations,
    staff_tables.StaffAdvances,
    staff_tables.PayrollTable,
    staff_tables.RewardsPenalties,
    staff_tables.PerformanceReviews,
    staff_tables.StaffDocuments,
  ],
)
class StaffManagementDao extends DatabaseAccessor<AppDatabase>
    with _$StaffManagementDaoMixin {
  StaffManagementDao(super.db);

  // STAFF MANAGEMENT

  Future<List<Staff>> getAllStaff() => (select(
    staffTable,
  )..where((s) => s.status.equals('deleted').not())).get();

  /// Returns every `staff_id` in `staff_table`, including soft-deleted rows,
  /// so ID generation and uniqueness checks never collide with deleted rows.
  Future<List<String>> getAllStaffIdsIncludingDeleted() async {
    final query = selectOnly(staffTable)..addColumns([staffTable.staffId]);
    final rows = await query.get();
    return rows
        .map((row) => row.read(staffTable.staffId))
        .whereType<String>()
        .toList();
  }

  /// Generates the next `UNIQUE`-safe `STAFFxxxx` identifier across ALL rows
  /// in `staff_table` (including `status = 'deleted'`) plus any [extraReserved]
  /// in-flight IDs (e.g. during batch imports).
  Future<String> generateNextStaffId({
    Set<String> extraReserved = const {},
  }) async {
    final existingIds = (await getAllStaffIdsIncludingDeleted()).toSet()
      ..addAll(extraReserved);
    var maxId = 0;
    for (final staffId in existingIds) {
      final numericPart =
          int.tryParse(staffId.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
      if (numericPart > maxId) maxId = numericPart;
    }
    var next = maxId + 1;
    var candidate = 'STAFF${next.toString().padLeft(4, '0')}';
    while (existingIds.contains(candidate)) {
      next++;
      candidate = 'STAFF${next.toString().padLeft(4, '0')}';
    }
    return candidate;
  }

  Future<Staff?> getStaffById(String staffId) => (select(
    staffTable,
  )..where((s) => s.staffId.equals(staffId))).getSingleOrNull();

  Future<List<Staff>> getActiveStaff() => (select(
    staffTable,
  )..where((s) => s.isActive.equals(true) & s.status.equals('active'))).get();

  Future<void> addStaff(StaffTableCompanion entry) =>
      into(staffTable).insert(entry);

  Future<void> updateStaff(Staff entry) => update(staffTable).replace(entry);

  Future<void> deleteStaff(String staffId) async {
    // 1. فحص العهد المالية المفتوحة لمنع فقدان وسقوط العهد النشطة
    final openCustodies = await (select(db.cashCustodies)
      ..where((c) => c.staffId.equals(staffId) & c.status.equals('open')))
      .get();
    if (openCustodies.isNotEmpty) {
      throw Exception('لا يمكن حذف الموظف لوجود عهدة مالية مفتوحة مسجلة باسمه');
    }

    // 2. تطبيق الحذف الآمن (Soft Delete) وإلغاء ربط أجهزة البصمة ذرياً
    await db.transaction(() async {
      await (update(staffTable)..where((s) => s.staffId.equals(staffId))).write(
        StaffTableCompanion(
          status: const Value('deleted'),
          isActive: const Value(false),
          updatedAt: Value(DateTime.now()),
        ),
      );

      await (delete(db.staffBiometricMappings)
        ..where((m) => m.staffId.equals(staffId))).go();
    });
  }

  Future<int> getStaffCount() async {
    final countExp = staffTable.id.count();
    final result = await (selectOnly(
      staffTable,
    )
      ..where(staffTable.status.equals('deleted').not())
      ..addColumns([countExp])).getSingle();
    return result.read(countExp) ?? 0;
  }

  // WATCH STREAMS FOR REAL-TIME UPDATES

  Stream<List<Staff>> watchAllStaff() => (select(
    staffTable,
  )..where((s) => s.status.equals('deleted').not())).watch();

  Stream<List<Staff>> watchActiveStaff() => (select(
    staffTable,
  )..where((s) => s.isActive.equals(true) & s.status.equals('active'))).watch();

  // ATTENDANCE MANAGEMENT

  Future<List<Attendance>> getAttendanceByStaff(
    String staffId, {
    DateTime? startDate,
    DateTime? endDate,
  }) {
    final query = select(attendanceTable)
      ..where((a) => a.staffId.equals(staffId));

    if (startDate != null) {
      query.where((a) => a.date.isBiggerOrEqualValue(startDate));
    }
    if (endDate != null) {
      query.where((a) => a.date.isSmallerOrEqualValue(endDate));
    }

    return query.get();
  }

  Future<List<Attendance>> getAttendanceOnDate(String staffId, DateTime date) {
    final day = DateTime(date.year, date.month, date.day);
    final nextDay = day.add(const Duration(days: 1));
    return (select(attendanceTable)..where(
          (a) =>
              a.staffId.equals(staffId) &
              a.date.isBiggerOrEqualValue(day) &
              a.date.isSmallerThanValue(nextDay),
        ))
        .get();
  }

  Future<List<Attendance>> getAttendanceByDateRange(
    DateTime startDate,
    DateTime endDate,
  ) {
    final startDay = DateTime(startDate.year, startDate.month, startDate.day);
    final endExclusive = DateTime(
      endDate.year,
      endDate.month,
      endDate.day,
    ).add(const Duration(days: 1));
    return (select(attendanceTable)
          ..where(
            (a) =>
                a.date.isBiggerOrEqualValue(startDay) &
                a.date.isSmallerThanValue(endExclusive),
          )
          ..orderBy([
            (a) => OrderingTerm.asc(a.date),
            (a) => OrderingTerm.asc(a.staffId),
          ]))
        .get();
  }

  Future<void> addAttendance(AttendanceTableCompanion entry) {
    final localDate = entry.date.value.toLocal();
    return into(attendanceTable).insert(
      entry.copyWith(
        date: Value(DateTime(localDate.year, localDate.month, localDate.day)),
      ),
    );
  }

  /// Returns the auto-generated ID after inserting an attendance record
  Future<int> addAttendanceReturningId(AttendanceTableCompanion entry) {
    final localDate = entry.date.value.toLocal();
    return into(attendanceTable).insert(
      entry.copyWith(
        date: Value(DateTime(localDate.year, localDate.month, localDate.day)),
      ),
    );
  }

  Future<Attendance?> getAttendanceById(int id) => (select(
    attendanceTable,
  )..where((a) => a.id.equals(id))).getSingleOrNull();

  Future<void> updateAttendance(Attendance entry) {
    final localDate = entry.date.toLocal();
    final normalizedEntry = entry
        .toCompanion(false)
        .copyWith(
          date: Value(DateTime(localDate.year, localDate.month, localDate.day)),
        );
    return update(attendanceTable).replace(normalizedEntry);
  }

  Future<int> deleteAttendanceById(int id) =>
      (delete(attendanceTable)..where((row) => row.id.equals(id))).go();

  Future<void> checkIn(
    String staffId, {
    String? location,
    String source = 'manual',
    int? sourceDeviceId,
    int? rawEventId,
    String status = 'present',
  }) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = today.add(const Duration(days: 1));

    // Check if a record already exists for today
    final existing =
        await (select(attendanceTable)
              ..where((a) => a.staffId.equals(staffId))
              ..where((a) => a.date.isBetweenValues(today, tomorrow)))
            .get();

    if (existing.isNotEmpty) {
      // Update existing record with check-in time
      final record = existing.first;
      await updateAttendance(
        record.copyWith(
          checkInTime: Value(now),
          checkInLocation: Value(location),
          source: Value(source),
          sourceDeviceId: Value(sourceDeviceId),
          rawEventId: Value(rawEventId),
          status: status,
          updatedAt: now,
        ),
      );
    } else {
      await addAttendance(
        AttendanceTableCompanion.insert(
          staffId: staffId,
          date: today,
          status: status,
          checkInTime: Value(now),
          checkInLocation: Value(location),
          source: Value(source),
          sourceDeviceId: Value(sourceDeviceId),
          rawEventId: Value(rawEventId),
          createdAt: now,
          updatedAt: now,
        ),
      );
    }
  }

  /// Returns true if checkout was successful, false if no attendance record exists for today
  Future<bool> checkOut(
    String staffId, {
    String? location,
    String source = 'manual',
    int? sourceDeviceId,
    int? rawEventId,
    double? workingHours,
    double? overtimeHours,
    String? status,
  }) async {
    final now = DateTime.now();
    // Find today's attendance record
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = today.add(const Duration(days: 1));

    final attendanceRecords =
        await (select(attendanceTable)
              ..where((a) => a.staffId.equals(staffId))
              ..where((a) => a.date.isBetweenValues(today, tomorrow)))
            .get();

    if (attendanceRecords.isEmpty) {
      return false;
    }

    final record = attendanceRecords.first;

    // Calculate working hours if not provided
    double? finalWorkingHours = workingHours;
    double? finalOvertimeHours = overtimeHours;
    String? finalStatus = status;

    if (finalWorkingHours == null && record.checkInTime != null) {
      int diffMinutes = now.difference(record.checkInTime!).inMinutes;
      try {
        final restRow = await (db.select(db.attendanceSettings)
              ..where((s) => s.settingKey.equals('rest_break_enabled')))
            .getSingleOrNull();
        if (restRow?.settingValue.toLowerCase() == 'true' && diffMinutes > 0) {
          final startRow = await (db.select(db.attendanceSettings)
                ..where((s) => s.settingKey.equals('rest_break_start')))
              .getSingleOrNull();
          final endRow = await (db.select(db.attendanceSettings)
                ..where((s) => s.settingKey.equals('rest_break_end')))
              .getSingleOrNull();
          final startStr = startRow?.settingValue ?? '13:00';
          final endStr = endRow?.settingValue ?? '14:00';
          final sp = startStr.split(':');
          final ep = endStr.split(':');
          final rs = (int.tryParse(sp[0]) ?? 13) * 60 +
              (int.tryParse(sp.length > 1 ? sp[1] : '0') ?? 0);
          final re = (int.tryParse(ep[0]) ?? 14) * 60 +
              (int.tryParse(ep.length > 1 ? ep[1] : '0') ?? 0);
          final inM =
              record.checkInTime!.hour * 60 + record.checkInTime!.minute;
          final outM = now.hour * 60 + now.minute;
          final overlap = AttendanceDeductionRules.calculateWindowOverlap(
            windowAStart: inM,
            windowAEnd: outM,
            windowBStart: rs,
            windowBEnd: re,
          );
          diffMinutes = (diffMinutes - overlap).clamp(0, diffMinutes);
        }
      } catch (_) {}
      finalWorkingHours = diffMinutes / 60.0;
    }

    // If status not provided, keep existing
    finalStatus ??= record.status;

    await updateAttendance(
      record.copyWith(
        checkOutTime: Value(now),
        checkOutLocation: Value(location),
        workingHours: Value(finalWorkingHours),
        overtimeHours: finalOvertimeHours ?? 0,
        status: finalStatus,
        source: Value(source),
        sourceDeviceId: Value(sourceDeviceId),
        rawEventId: Value(rawEventId),
        updatedAt: now,
      ),
    );
    return true;
  }

  // VACATION MANAGEMENT

  Future<List<Vacation>> getVacationsByStaff(String staffId) =>
      (select(vacations)..where((v) => v.staffId.equals(staffId))).get();

  Future<void> addVacation(VacationsCompanion entry) =>
      into(vacations).insert(entry);

  Future<void> approveVacation(int vacationId, String approvedBy) =>
      (update(vacations)..where((v) => v.id.equals(vacationId))).write(
        VacationsCompanion(
          status: const Value('approved'),
          approvedBy: Value(approvedBy),
          approvedAt: Value(DateTime.now()),
          updatedAt: Value(DateTime.now()),
        ),
      );

  Future<void> rejectVacation(
    int vacationId,
    String approvedBy,
    String reason,
  ) => (update(vacations)..where((v) => v.id.equals(vacationId))).write(
    VacationsCompanion(
      status: const Value('rejected'),
      approvedBy: Value(approvedBy),
      approvedAt: Value(DateTime.now()),
      rejectionReason: Value(reason),
      updatedAt: Value(DateTime.now()),
    ),
  );

  Future<List<Vacation>> getPendingVacations() =>
      (select(vacations)..where((v) => v.status.equals('pending'))).get();

  Stream<List<Vacation>> watchPendingVacations() =>
      (select(vacations)..where((v) => v.status.equals('pending'))).watch();

  // ADVANCE MANAGEMENT

  Future<List<StaffAdvance>> getAdvancesByStaff(String staffId) =>
      (select(staffAdvances)
            ..where(
              (a) => a.staffId.equals(staffId) & a.status.equals('Deleted').not(),
            ))
          .get();

  Future<void> addAdvance(StaffAdvancesCompanion entry) =>
      into(staffAdvances).insert(entry);

  Future<void> approveAdvance(int advanceId, [String? approvedBy]) =>
      (update(staffAdvances)..where((a) => a.id.equals(advanceId))).write(
        StaffAdvancesCompanion(
          status: const Value('approved'),
          approvedBy: Value(approvedBy),
          approvedAt: Value(DateTime.now()),
          updatedAt: Value(DateTime.now()),
        ),
      );

  Future<int> softDeleteAdvance(int advanceId) =>
      (update(staffAdvances)..where(
            (a) => a.id.equals(advanceId) & a.status.equals('Deleted').not(),
          ))
          .write(
            StaffAdvancesCompanion(
              status: const Value('Deleted'),
              updatedAt: Value(DateTime.now()),
            ),
          );

  Future<void> rejectAdvance(int advanceId, [String? reason]) =>
      (update(staffAdvances)..where((a) => a.id.equals(advanceId))).write(
        StaffAdvancesCompanion(
          status: const Value('rejected'),
          rejectionReason: Value(reason),
          updatedAt: Value(DateTime.now()),
        ),
      );

  // PAYROLL MANAGEMENT

  Future<void> addPayroll(PayrollTableCompanion entry) =>
      into(payrollTable).insert(entry);

  Future<List<Payroll>> getPayrollByStaff(String staffId) =>
      (select(payrollTable)..where((p) => p.staffId.equals(staffId))).get();

  Future<void> updatePayroll(Payroll entry) =>
      update(payrollTable).replace(entry);

  Future<void> approvePayroll(int payrollId, String approvedBy) =>
      (update(payrollTable)..where((p) => p.id.equals(payrollId))).write(
        PayrollTableCompanion(
          status: const Value('approved'),
          approvedBy: Value(approvedBy),
          approvedAt: Value(DateTime.now()),
          updatedAt: Value(DateTime.now()),
        ),
      );

  Future<void> markPayrollPaid(
    int payrollId, {
    required DateTime paymentDate,
    required String paymentMethod,
  }) => (update(payrollTable)..where((p) => p.id.equals(payrollId))).write(
    PayrollTableCompanion(
      status: const Value('paid'),
      paymentDate: Value(paymentDate),
      paymentMethod: Value(paymentMethod),
      updatedAt: Value(DateTime.now()),
    ),
  );

  Future<Payroll?> getPayrollById(int payrollId) => (select(
    payrollTable,
  )..where((p) => p.id.equals(payrollId))).getSingleOrNull();

  Future<void> deletePayroll(int payrollId) =>
      (delete(payrollTable)..where((p) => p.id.equals(payrollId))).go();

  // PERFORMANCE MANAGEMENT

  Future<List<PerformanceReview>> getReviewsByStaff(String staffId) => (select(
    performanceReviews,
  )..where((pr) => pr.staffId.equals(staffId))).get();

  Future<void> addPerformanceReview(PerformanceReviewsCompanion entry) =>
      into(performanceReviews).insert(entry);

  // READ-ONLY BATCH QUERIES FOR STAFF REPORTS

  Future<List<Payroll>> getPayrollsByDateRange(
    DateTime startDate,
    DateTime endDate,
  ) {
    final startDay = DateTime(startDate.year, startDate.month, startDate.day);
    final endExclusive = DateTime(
      endDate.year,
      endDate.month,
      endDate.day,
    ).add(const Duration(days: 1));
    return (select(payrollTable)
          ..where(
            (p) =>
                p.status.equals('cancelled').not() &
                p.periodEnd.isBiggerOrEqualValue(startDay) &
                p.periodStart.isSmallerThanValue(endExclusive),
          )
          ..orderBy([
            (p) => OrderingTerm.asc(p.periodStart),
            (p) => OrderingTerm.asc(p.staffId),
          ]))
        .get();
  }

  Future<List<StaffAdvance>> getAdvancesByDateRange(
    DateTime startDate,
    DateTime endDate,
  ) {
    final startDay = DateTime(startDate.year, startDate.month, startDate.day);
    final endExclusive = DateTime(
      endDate.year,
      endDate.month,
      endDate.day,
    ).add(const Duration(days: 1));
    return (select(staffAdvances)
          ..where(
            (a) =>
                a.status.equals('Deleted').not() &
                ((a.requestDate.isBiggerOrEqualValue(startDay) &
                        a.requestDate.isSmallerThanValue(endExclusive)) |
                    (a.paymentDate.isNotNull() &
                        a.paymentDate.isBiggerOrEqualValue(startDay) &
                        a.paymentDate.isSmallerThanValue(endExclusive))),
          )
          ..orderBy([
            (a) => OrderingTerm.desc(a.requestDate),
            (a) => OrderingTerm.desc(a.id),
          ]))
        .get();
  }

  Future<List<StaffAdvance>> getAllAdvances() => (select(staffAdvances)
        ..where((a) => a.status.equals('Deleted').not())
        ..orderBy([
          (a) => OrderingTerm.desc(a.requestDate),
          (a) => OrderingTerm.desc(a.id),
        ]))
      .get();

  Future<List<Vacation>> getVacationsByDateRange(
    DateTime startDate,
    DateTime endDate,
  ) {
    final startDay = DateTime(startDate.year, startDate.month, startDate.day);
    final endExclusive = DateTime(
      endDate.year,
      endDate.month,
      endDate.day,
    ).add(const Duration(days: 1));
    return (select(vacations)
          ..where(
            (v) =>
                v.endDate.isBiggerOrEqualValue(startDay) &
                v.startDate.isSmallerThanValue(endExclusive),
          )
          ..orderBy([(v) => OrderingTerm.desc(v.startDate)]))
        .get();
  }

  Future<List<RewardPenalty>> getRewardsPenaltiesByStaff(String staffId) =>
      (select(rewardsPenalties)
            ..where(
              (r) => r.staffId.equals(staffId) & r.status.equals('cancelled').not(),
            )
            ..orderBy([
              (r) => OrderingTerm.desc(r.effectiveDate),
              (r) => OrderingTerm.desc(r.id),
            ]))
          .get();

  Future<List<RewardPenalty>> getRewardsPenaltiesByDateRange(
    DateTime startDate,
    DateTime endDate,
  ) {
    final startDay = DateTime(startDate.year, startDate.month, startDate.day);
    final endExclusive = DateTime(
      endDate.year,
      endDate.month,
      endDate.day,
    ).add(const Duration(days: 1));
    return (select(rewardsPenalties)
          ..where(
            (r) =>
                r.effectiveDate.isBiggerOrEqualValue(startDay) &
                r.effectiveDate.isSmallerThanValue(endExclusive),
          )
          ..orderBy([(r) => OrderingTerm.desc(r.effectiveDate)]))
        .get();
  }

  Future<List<RewardPenalty>> getActiveRewardsPenaltiesByDateRange(
    DateTime startDate,
    DateTime endDate,
  ) {
    final startDay = DateTime(startDate.year, startDate.month, startDate.day);
    final endExclusive = DateTime(
      endDate.year,
      endDate.month,
      endDate.day,
    ).add(const Duration(days: 1));
    return (select(rewardsPenalties)
          ..where(
            (r) =>
                r.status.equals('active') &
                r.effectiveDate.isBiggerOrEqualValue(startDay) &
                r.effectiveDate.isSmallerThanValue(endExclusive),
          )
          ..orderBy([
            (r) => OrderingTerm.desc(r.effectiveDate),
            (r) => OrderingTerm.desc(r.id),
          ]))
        .get();
  }

  Future<int> addRewardPenalty(RewardsPenaltiesCompanion entry) =>
      into(rewardsPenalties).insert(entry);

  /// Soft-cancels an active reward/penalty record by [rewardId].
  Future<int> cancelRewardPenalty(int rewardId) =>
      (update(rewardsPenalties)
            ..where((r) => r.id.equals(rewardId) & r.status.equals('active')))
          .write(
            RewardsPenaltiesCompanion(
              status: const Value('cancelled'),
              updatedAt: Value(DateTime.now()),
            ),
          );
}
