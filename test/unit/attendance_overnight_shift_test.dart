import 'package:drift/drift.dart' show InsertMode, Value;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pos_offline_desktop/core/database/app_database.dart';
import 'package:pos_offline_desktop/core/database/dao/attendance_device_dao.dart';
import 'package:pos_offline_desktop/core/database/dao/staff_management_dao.dart';
import 'package:pos_offline_desktop/services/attendance/attendance_calculation_engine.dart';
import 'package:pos_offline_desktop/services/attendance/attendance_deduction_calculator.dart';
import 'package:pos_offline_desktop/services/attendance/attendance_report_service.dart';
import 'package:pos_offline_desktop/services/attendance/attendance_shift_bounds.dart';
import 'package:pos_offline_desktop/services/attendance/attendance_sync_service.dart';
import 'package:pos_offline_desktop/services/staff_management_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
    const MethodChannel('plugins.flutter.io/path_provider'),
    (MethodCall call) async => '.',
  );

  const nightStartMinutes = 20 * 60; // 20:00
  const nightEndMinutes = 8 * 60; // 08:00
  const graceMinutes = 15;

  const nightSchedule = ScheduleConfig(
    workStartHour: 20,
    workStartMinute: 0,
    workEndHour: 8,
    workEndMinute: 0,
    workDays: [0, 1, 2, 3, 4, 6],
    weekendDay: 5,
    gracePeriodMinutes: graceMinutes,
    standardHoursPerDay: 12.0,
    overtimeRateMultiplier: 1.5,
    overtimeGraceMinutes: 30,
  );

  group('1. AttendanceShiftBounds overnight helpers', () {
    test('isOvernightSchedule detects overnight vs day vs equal', () {
      expect(
        AttendanceShiftBounds.isOvernightSchedule(
          workStartMinutes: 20 * 60,
          workEndMinutes: 8 * 60,
        ),
        isTrue,
      );
      expect(
        AttendanceShiftBounds.isOvernightSchedule(
          workStartMinutes: 8 * 60,
          workEndMinutes: 20 * 60,
        ),
        isFalse,
      );
      expect(
        AttendanceShiftBounds.isOvernightSchedule(
          workStartMinutes: 8 * 60,
          workEndMinutes: 8 * 60,
        ),
        isFalse,
      );
    });

    test('overnightCheckoutCutoffMinutes respects half-gap and 4h cap', () {
      expect(
        AttendanceShiftBounds.overnightCheckoutCutoffMinutes(
          workStartMinutes: 20 * 60,
          workEndMinutes: 8 * 60,
        ),
        12 * 60, // 12:00
      );
      expect(
        AttendanceShiftBounds.overnightCheckoutCutoffMinutes(
          workStartMinutes: 22 * 60,
          workEndMinutes: 6 * 60,
        ),
        10 * 60, // 10:00
      );
      expect(
        AttendanceShiftBounds.overnightCheckoutCutoffMinutes(
          workStartMinutes: 20 * 60,
          workEndMinutes: 0,
        ),
        4 * 60, // 04:00
      );
      expect(
        AttendanceShiftBounds.overnightCheckoutCutoffMinutes(
          workStartMinutes: 20 * 60,
          workEndMinutes: 2 * 60 + 30,
        ),
        6 * 60 + 30, // 06:30
      );
      expect(
        AttendanceShiftBounds.overnightCheckoutCutoffMinutes(
          workStartMinutes: 14 * 60,
          workEndMinutes: 10 * 60,
        ),
        12 * 60, // tight gap: 10:00 + 2h = 12:00
      );
    });

    test('overnightCheckInMinutes & overnightCheckOutMinutes normalize properly',
        () {
      // Pre-midnight check-in
      expect(
        AttendanceShiftBounds.overnightCheckInMinutes(
          checkIn: DateTime(2026, 12, 3, 20, 3),
          workStartMinutes: nightStartMinutes,
          workEndMinutes: nightEndMinutes,
        ),
        20 * 60 + 3,
      );
      // Post-midnight check-in (before 12:00 cutoff)
      expect(
        AttendanceShiftBounds.overnightCheckInMinutes(
          checkIn: DateTime(2026, 12, 4, 0, 30),
          workStartMinutes: nightStartMinutes,
          workEndMinutes: nightEndMinutes,
        ),
        1440 + 30,
      );
      // Early leave before midnight
      expect(
        AttendanceShiftBounds.overnightCheckOutMinutes(
          checkOut: DateTime(2026, 12, 3, 23, 0),
          checkIn: DateTime(2026, 12, 3, 20, 0),
          workStartMinutes: nightStartMinutes,
          workEndMinutes: nightEndMinutes,
        ),
        23 * 60,
      );
      // Early leave after midnight (02:00)
      expect(
        AttendanceShiftBounds.overnightCheckOutMinutes(
          checkOut: DateTime(2026, 12, 4, 2, 0),
          checkIn: DateTime(2026, 12, 3, 20, 0),
          workStartMinutes: nightStartMinutes,
          workEndMinutes: nightEndMinutes,
        ),
        1440 + 2 * 60,
      );
      // Early leave after midnight (07:29)
      expect(
        AttendanceShiftBounds.overnightCheckOutMinutes(
          checkOut: DateTime(2026, 12, 4, 7, 29),
          checkIn: DateTime(2026, 12, 3, 20, 0),
          workStartMinutes: nightStartMinutes,
          workEndMinutes: nightEndMinutes,
        ),
        1440 + 7 * 60 + 29,
      );
      // On-time / slightly past end (08:00, 08:11)
      expect(
        AttendanceShiftBounds.overnightCheckOutMinutes(
          checkOut: DateTime(2026, 12, 4, 8, 11),
          checkIn: DateTime(2026, 12, 3, 20, 0),
          workStartMinutes: nightStartMinutes,
          workEndMinutes: nightEndMinutes,
        ),
        1440 + 8 * 60 + 11,
      );
      // Long overtime past 12:00 cutoff (next day 13:00)
      expect(
        AttendanceShiftBounds.overnightCheckOutMinutes(
          checkOut: DateTime(2026, 12, 4, 13, 0),
          checkIn: DateTime(2026, 12, 3, 20, 0),
          workStartMinutes: nightStartMinutes,
          workEndMinutes: nightEndMinutes,
        ),
        1440 + 13 * 60,
      );
    });
  });

  group('2. AttendanceSyncService overnight pairing (20:00 -> 08:00)', () {
    late AppDatabase db;
    late StaffManagementDao staffDao;
    late AttendanceDeviceDao deviceDao;
    late AttendanceCalculationEngine engine;
    late AttendanceSyncService syncService;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      staffDao = db.staffManagementDao;
      deviceDao = db.attendanceDeviceDao;
      engine = AttendanceCalculationEngine(db, deviceDao, staffDao);
      syncService = AttendanceSyncService(deviceDao, staffDao, engine);

      final now = DateTime.now();
      for (final entry in const [
        ('default_work_start', '09:00'),
        ('default_work_end', '19:00'),
        ('default_work_days', 'sun,mon,tue,wed,thu,sat'),
        ('default_weekend', 'fri'),
        ('grace_period_minutes', '15'),
        ('overtime_threshold_hours', '12.0'),
        ('overtime_rate_multiplier', '1.5'),
        ('overtime_grace_minutes', '30'),
        ('late_penalty_per_hour', '1.5'),
      ]) {
        await db.into(db.attendanceSettings).insert(
              AttendanceSettingsCompanion.insert(
                settingKey: entry.$1,
                settingValue: entry.$2,
                createdAt: now,
                updatedAt: now,
              ),
              mode: InsertMode.insertOrReplace,
            );
      }
    });

    tearDown(() async {
      await db.close();
    });

    Future<int> setupNightWorker(String staffId, String extId) async {
      final now = DateTime.now();
      await staffDao.addStaff(
        StaffTableCompanion.insert(
          staffId: staffId,
          name: 'Night Worker',
          position: 'Operator',
          employmentType: 'weekly',
          basicSalary: 3600.0,
          hireDate: DateTime(2026, 1, 1),
          status: 'active',
          useDefaultSchedule: const Value(false),
          workScheduleStart: const Value('20:00'),
          workScheduleEnd: const Value('08:00'),
          workDays: const Value('sun,mon,tue,wed,thu,sat'),
          weekendDay: const Value('fri'),
          createdAt: now,
          updatedAt: now,
        ),
      );
      final deviceId = await deviceDao.addDevice(
        BiometricDevicesCompanion.insert(
          deviceCode: 'BIO-NIGHT',
          name: 'Night Gate',
          connectionType: 'tcp_ip',
          createdAt: now,
          updatedAt: now,
        ),
      );
      await deviceDao.addMapping(
        StaffBiometricMappingsCompanion.insert(
          staffId: staffId,
          deviceId: deviceId,
          externalUserId: extId,
          enrollmentStatus: 'enrolled',
          createdAt: now,
          updatedAt: now,
        ),
      );
      return deviceId;
    }

    Future<void> insertRaw(
      int deviceId,
      String extId,
      DateTime time,
      String hash,
    ) async {
      await deviceDao.addRawEvent(
        AttendanceRawEventsCompanion.insert(
          deviceId: deviceId,
          externalUserId: extId,
          eventTime: time,
          dedupHash: hash,
          status: 'pending',
          createdAt: DateTime.now(),
        ),
      );
    }

    test('multi-night consecutive punch sequence never inverts', () async {
      const staffId = 'EMP_NIGHT_01';
      const extId = '901';
      final deviceId = await setupNightWorker(staffId, extId);

      final punches = [
        DateTime(2026, 12, 3, 20, 3),
        DateTime(2026, 12, 4, 7, 52),
        DateTime(2026, 12, 4, 22, 19),
        DateTime(2026, 12, 5, 7, 57),
        DateTime(2026, 12, 5, 20, 14),
        DateTime(2026, 12, 6, 7, 57),
        DateTime(2026, 12, 6, 20, 20),
        DateTime(2026, 12, 7, 7, 29),
        DateTime(2026, 12, 8, 19, 56),
        DateTime(2026, 12, 9, 8, 11),
      ];
      for (var i = 0; i < punches.length; i++) {
        await insertRaw(deviceId, extId, punches[i], 'multi-$i');
      }

      final res = await syncService.processPendingEvents(deviceId);
      expect(res.matched, 10);
      expect(res.unmatched, 0);

      final rows = await staffDao.getAttendanceByStaff(staffId);
      rows.sort((a, b) => a.date.compareTo(b.date));
      expect(rows, hasLength(5));

      // Night 1: Dec 3 20:03 -> Dec 4 07:52
      expect(rows[0].date, DateTime(2026, 12, 3));
      expect(rows[0].checkInTime, DateTime(2026, 12, 3, 20, 3));
      expect(rows[0].checkOutTime, DateTime(2026, 12, 4, 7, 52));
      expect(rows[0].status, 'present');
      expect(rows[0].overtimeHours, 0.0);
      expect(rows[0].workingHours, closeTo(11 + 49 / 60.0, 0.01));

      // Night 2: Dec 4 22:19 -> Dec 5 07:57
      expect(rows[1].date, DateTime(2026, 12, 4));
      expect(rows[1].checkInTime, DateTime(2026, 12, 4, 22, 19));
      expect(rows[1].checkOutTime, DateTime(2026, 12, 5, 7, 57));
      expect(rows[1].status, 'late');
      expect(rows[1].overtimeHours, 0.0);
      expect(rows[1].workingHours, closeTo(9 + 38 / 60.0, 0.01));

      // Night 3: Dec 5 20:14 -> Dec 6 07:57 (within 15m grace)
      expect(rows[2].date, DateTime(2026, 12, 5));
      expect(rows[2].checkInTime, DateTime(2026, 12, 5, 20, 14));
      expect(rows[2].checkOutTime, DateTime(2026, 12, 6, 7, 57));
      expect(rows[2].status, 'present');
      expect(rows[2].overtimeHours, 0.0);

      // Night 4: Dec 6 20:20 -> Dec 7 07:29
      expect(rows[3].date, DateTime(2026, 12, 6));
      expect(rows[3].checkInTime, DateTime(2026, 12, 6, 20, 20));
      expect(rows[3].checkOutTime, DateTime(2026, 12, 7, 7, 29));
      expect(rows[3].status, 'late');
      expect(rows[3].overtimeHours, 0.0);

      // Night 5: Dec 8 19:56 -> Dec 9 08:11
      expect(rows[4].date, DateTime(2026, 12, 8));
      expect(rows[4].checkInTime, DateTime(2026, 12, 8, 19, 56));
      expect(rows[4].checkOutTime, DateTime(2026, 12, 9, 8, 11));
      expect(rows[4].status, 'present');
      expect(rows[4].overtimeHours, 0.0);
      expect(rows[4].workingHours, closeTo(12.25, 0.01));
    });

    test('incremental multi-batch sync pairs morning checkout to previous night without leakage',
        () async {
      const staffId = 'EMP_NIGHT_02';
      const extId = '902';
      final deviceId = await setupNightWorker(staffId, extId);

      // Batch 1: Dec 3 evening check-in
      await insertRaw(deviceId, extId, DateTime(2026, 12, 3, 20, 3), 'b1');
      await syncService.processPendingEvents(deviceId);

      // Batch 2: Dec 4 morning check-out + Dec 4 evening check-in
      await insertRaw(deviceId, extId, DateTime(2026, 12, 4, 7, 52), 'b2-out');
      await insertRaw(deviceId, extId, DateTime(2026, 12, 4, 22, 19), 'b2-in');
      await syncService.processPendingEvents(deviceId);

      // Batch 3: Dec 5 morning check-out
      await insertRaw(deviceId, extId, DateTime(2026, 12, 5, 7, 57), 'b3-out');
      await syncService.processPendingEvents(deviceId);

      final rows = await staffDao.getAttendanceByStaff(staffId);
      rows.sort((a, b) => a.date.compareTo(b.date));
      expect(rows, hasLength(2));

      expect(rows[0].date, DateTime(2026, 12, 3));
      expect(rows[0].checkInTime, DateTime(2026, 12, 3, 20, 3));
      expect(rows[0].checkOutTime, DateTime(2026, 12, 4, 7, 52));

      expect(rows[1].date, DateTime(2026, 12, 4));
      expect(rows[1].checkInTime, DateTime(2026, 12, 4, 22, 19));
      expect(rows[1].checkOutTime, DateTime(2026, 12, 5, 7, 57));
    });

    test('overnight overtime checkout (Dec 3 20:00 -> Dec 4 10:30 = 2.5h OT)',
        () async {
      const staffId = 'EMP_NIGHT_03';
      const extId = '903';
      final deviceId = await setupNightWorker(staffId, extId);

      await insertRaw(deviceId, extId, DateTime(2026, 12, 3, 20, 0), 'ot-in');
      await insertRaw(deviceId, extId, DateTime(2026, 12, 4, 10, 30), 'ot-out');
      await syncService.processPendingEvents(deviceId);

      final rows = await staffDao.getAttendanceByStaff(staffId);
      expect(rows, hasLength(1));
      expect(rows.first.date, DateTime(2026, 12, 3));
      expect(rows.first.checkInTime, DateTime(2026, 12, 3, 20, 0));
      expect(rows.first.checkOutTime, DateTime(2026, 12, 4, 10, 30));
      expect(rows.first.workingHours, closeTo(14.5, 0.01));
      expect(rows.first.overtimeHours, closeTo(2.5, 0.01));
      expect(rows.first.status, 'present');
    });

    test('pre-midnight early leave (Dec 3 20:00 -> Dec 3 23:00 = early_leave, 3.0h)',
        () async {
      const staffId = 'EMP_NIGHT_04';
      const extId = '904';
      final deviceId = await setupNightWorker(staffId, extId);

      await insertRaw(deviceId, extId, DateTime(2026, 12, 3, 20, 0), 'el-in');
      await insertRaw(deviceId, extId, DateTime(2026, 12, 3, 23, 0), 'el-out');
      await syncService.processPendingEvents(deviceId);

      final rows = await staffDao.getAttendanceByStaff(staffId);
      expect(rows, hasLength(1));
      expect(rows.first.date, DateTime(2026, 12, 3));
      expect(rows.first.status, 'early_leave');
      expect(rows.first.workingHours, closeTo(3.0, 0.01));
    });
  });

  group('3. AttendanceCalculationEngine overnight calculation', () {
    late AppDatabase db;
    late AttendanceCalculationEngine engine;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      engine = AttendanceCalculationEngine(
        db,
        db.attendanceDeviceDao,
        db.staffManagementDao,
      );
    });

    tearDown(() async => db.close());

    test('19:56 -> 08:11 is present with 0 late, 0 OT, 12.25h worked', () {
      final r = engine.calculateAttendance(
        checkInTime: DateTime(2026, 12, 8, 19, 56),
        checkOutTime: DateTime(2026, 12, 9, 8, 11),
        schedule: nightSchedule,
      );
      expect(r.status, 'present');
      expect(r.lateMinutes, 0);
      expect(r.overtimeHours, 0.0);
      expect(r.workingHours, closeTo(12.25, 0.001));
    });

    test('20:14 -> 08:00 is present within 15m grace', () {
      final r = engine.calculateAttendance(
        checkInTime: DateTime(2026, 12, 5, 20, 14),
        checkOutTime: DateTime(2026, 12, 6, 8, 0),
        schedule: nightSchedule,
      );
      expect(r.status, 'present');
      expect(r.lateMinutes, 0);
      expect(r.overtimeHours, 0.0);
    });

    test('22:19 -> 07:57 is late with 124 lateMinutes past graceEnd', () {
      final r = engine.calculateAttendance(
        checkInTime: DateTime(2026, 12, 4, 22, 19),
        checkOutTime: DateTime(2026, 12, 5, 7, 57),
        schedule: nightSchedule,
      );
      expect(r.status, 'late');
      expect(r.lateMinutes, 124); // 22:19 - 20:15
      expect(r.overtimeHours, 0.0);
    });

    test('post-midnight check-in Dec 4 00:30 -> 09:30 is late with 1.5h OT', () {
      final r = engine.calculateAttendance(
        checkInTime: DateTime(2026, 12, 4, 0, 30),
        checkOutTime: DateTime(2026, 12, 4, 9, 30),
        schedule: nightSchedule,
      );
      expect(r.status, 'late');
      expect(r.lateMinutes, 255); // (24:30) - (20:15) = 1470 - 1215 = 255
      expect(r.overtimeHours, closeTo(1.5, 0.001)); // 09:30 - 08:00
      expect(r.workingHours, closeTo(9.0, 0.001));
    });

    test('pre-midnight early leave Dec 3 20:00 -> Dec 3 23:00 is early_leave', () {
      final r = engine.calculateAttendance(
        checkInTime: DateTime(2026, 12, 3, 20, 0),
        checkOutTime: DateTime(2026, 12, 3, 23, 0),
        schedule: nightSchedule,
      );
      expect(r.status, 'early_leave');
      expect(r.workingHours, closeTo(3.0, 0.001));
    });
  });

  group('4. Deductions, Weekly Settlement & StaffManagementService summary', () {
    late AppDatabase db;
    late StaffManagementDao staffDao;
    late AttendanceReportService reportService;
    late StaffManagementService staffService;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      staffDao = db.staffManagementDao;
      reportService = AttendanceReportService(staffDao);
      staffService = StaffManagementService(staffDao, db);

      final now = DateTime.now();
      for (final entry in const [
        ('default_work_start', '09:00'),
        ('default_work_end', '19:00'),
        ('default_work_days', 'sun,mon,tue,wed,thu,sat'),
        ('default_weekend', 'fri'),
        ('grace_period_minutes', '15'),
        ('overtime_threshold_hours', '12.0'),
        ('overtime_rate_multiplier', '1.5'),
        ('overtime_grace_minutes', '30'),
        ('late_penalty_per_hour', '1.5'),
      ]) {
        await db.into(db.attendanceSettings).insert(
              AttendanceSettingsCompanion.insert(
                settingKey: entry.$1,
                settingValue: entry.$2,
                createdAt: now,
                updatedAt: now,
              ),
              mode: InsertMode.insertOrReplace,
            );
      }
    });

    tearDown(() async => db.close());

    Staff makeNightStaff() => Staff(
          id: 1,
          staffId: 'EMP_NIGHT_DED',
          name: 'Night Worker',
          position: 'Operator',
          employmentType: 'weekly',
          basicSalary: 3600.0,
          hourlyRate: 50.0,
          hireDate: DateTime(2026, 1, 1),
          status: 'active',
          isActive: true,
          useDefaultSchedule: false,
          workScheduleStart: '20:00',
          workScheduleEnd: '08:00',
          workDays: 'sun,mon,tue,wed,thu,sat',
          weekendDay: 'fri',
          createdAt: DateTime(2026, 1, 1),
          updatedAt: DateTime(2026, 1, 1),
        );

    Attendance makeRow({
      required DateTime date,
      String status = 'present',
      DateTime? ci,
      DateTime? co,
      int lateMinutes = 0,
    }) =>
        Attendance(
          id: date.day,
          staffId: 'EMP_NIGHT_DED',
          date: date,
          status: status,
          checkInTime: ci,
          checkOutTime: co,
          checkInLocation: null,
          checkOutLocation: null,
          workingHours: (ci != null && co != null)
              ? co.difference(ci).inMinutes / 60.0
              : null,
          overtimeHours: 0.0,
          excused: false,
          excusedHours: 0.0,
          permissionHours: 0.0,
          leaveType: null,
          notes: null,
          source: 'device',
          sourceDeviceId: null,
          rawEventId: null,
          overrideReason: null,
          lateMinutes: lateMinutes,
          approvedBy: null,
          approvedAt: null,
          createdAt: date,
          updatedAt: date,
        );

    test('on-time 19:56 -> 08:11 & grace 20:14 -> 08:00 yield 0 deductions', () {
      final staff = makeNightStaff();
      final r1 = makeRow(
        date: DateTime(2026, 12, 8),
        ci: DateTime(2026, 12, 8, 19, 56),
        co: DateTime(2026, 12, 9, 8, 11),
      );
      final r2 = makeRow(
        date: DateTime(2026, 12, 5),
        ci: DateTime(2026, 12, 5, 20, 14),
        co: DateTime(2026, 12, 6, 8, 0),
      );
      final d = computeAttendanceDeductions(
        records: [r1, r2],
        staff: staff,
        weeklyPeriod: true,
        workStartMinutes: nightStartMinutes,
        workEndMinutes: nightEndMinutes,
        graceMinutes: graceMinutes,
        lateMultiplier: 1.5,
        standardHoursPerDay: 12.0,
      );
      expect(d.totalLateMinutes, 0);
      expect(d.totalPermissionMinutes, 0);
      expect(d.total, 0.0);
    });

    test('late 22:19 -> 08:00 yields 139 late minutes and matching deduction', () {
      final staff = makeNightStaff();
      final r = makeRow(
        date: DateTime(2026, 12, 4),
        status: 'late',
        ci: DateTime(2026, 12, 4, 22, 19),
        co: DateTime(2026, 12, 5, 8, 0),
      );
      final d = computeAttendanceDeductions(
        records: [r],
        staff: staff,
        weeklyPeriod: true,
        workStartMinutes: nightStartMinutes,
        workEndMinutes: nightEndMinutes,
        graceMinutes: graceMinutes,
        lateMultiplier: 1.5,
        standardHoursPerDay: 12.0,
      );
      expect(d.totalLateMinutes, 139);
      expect(d.totalPermissionMinutes, 0);
      expect(d.lateDeduction, closeTo((139 / 60.0) * 50.0 * 1.5, 0.01));
    });

    test('post-midnight check-in 00:30 -> 08:00 yields 270 late minutes', () {
      final staff = makeNightStaff();
      final r = makeRow(
        date: DateTime(2026, 12, 3),
        status: 'late',
        ci: DateTime(2026, 12, 4, 0, 30),
        co: DateTime(2026, 12, 4, 8, 0),
      );
      final d = computeAttendanceDeductions(
        records: [r],
        staff: staff,
        weeklyPeriod: true,
        workStartMinutes: nightStartMinutes,
        workEndMinutes: nightEndMinutes,
        graceMinutes: graceMinutes,
        lateMultiplier: 1.5,
        standardHoursPerDay: 12.0,
      );
      expect(d.totalLateMinutes, 270);
      expect(d.totalPermissionMinutes, 0);
    });

    test('early leave after midnight (20:00 -> 02:00) is NOT exempted, deducts 360 min',
        () {
      final staff = makeNightStaff();
      final r = makeRow(
        date: DateTime(2026, 12, 3),
        ci: DateTime(2026, 12, 3, 20, 0),
        co: DateTime(2026, 12, 4, 2, 0),
      );
      expect(
        AttendanceDeductionRules.isPermissionRecord(
          r,
          workStartMinutes: nightStartMinutes,
          workEndMinutes: nightEndMinutes,
        ),
        isTrue,
      );
      final pm = AttendanceDeductionRules.permissionMinutesOf(
        r,
        workStartMinutes: nightStartMinutes,
        workEndMinutes: nightEndMinutes,
      );
      expect(pm, 360);
    });

    test('early leave before midnight (20:00 -> 23:00) deducts 540 min', () {
      final staff = makeNightStaff();
      final r = makeRow(
        date: DateTime(2026, 12, 3),
        status: 'early_leave',
        ci: DateTime(2026, 12, 3, 20, 0),
        co: DateTime(2026, 12, 3, 23, 0),
      );
      expect(
        AttendanceDeductionRules.isPermissionRecord(
          r,
          workStartMinutes: nightStartMinutes,
          workEndMinutes: nightEndMinutes,
        ),
        isTrue,
      );
      final d = computeAttendanceDeductions(
        records: [r],
        staff: staff,
        weeklyPeriod: true,
        workStartMinutes: nightStartMinutes,
        workEndMinutes: nightEndMinutes,
        graceMinutes: graceMinutes,
        lateMultiplier: 1.5,
        standardHoursPerDay: 12.0,
      );
      expect(d.totalPermissionMinutes, 540);
      expect(d.permissionDeduction, closeTo((540 / 60.0) * 50.0, 0.01));
    });

    test('long overtime past cutoff (20:00 -> next day 13:00) is NOT early leave',
        () {
      final r = makeRow(
        date: DateTime(2026, 12, 3),
        ci: DateTime(2026, 12, 3, 20, 0),
        co: DateTime(2026, 12, 4, 13, 0),
      );
      expect(
        AttendanceDeductionRules.isPermissionRecord(
          r,
          workStartMinutes: nightStartMinutes,
          workEndMinutes: nightEndMinutes,
        ),
        isFalse,
      );
      expect(
        AttendanceDeductionRules.permissionMinutesOf(
          r,
          workStartMinutes: nightStartMinutes,
          workEndMinutes: nightEndMinutes,
        ),
        0,
      );
    });

    test(
        'StaffManagementService.getAttendanceSummary & AttendanceReportService.generateWeeklySettlement agree on overnight shifts',
        () async {
      final now = DateTime.now();
      await staffDao.addStaff(
        StaffTableCompanion.insert(
          staffId: 'EMP_NIGHT_REP',
          name: 'Night Report',
          position: 'Operator',
          employmentType: 'weekly',
          basicSalary: 3600.0,
          hourlyRate: const Value(50.0),
          hireDate: DateTime(2026, 1, 1),
          status: 'active',
          useDefaultSchedule: const Value(false),
          workScheduleStart: const Value('20:00'),
          workScheduleEnd: const Value('08:00'),
          workDays: const Value('sun,mon,tue,wed,thu,sat'),
          weekendDay: const Value('fri'),
          createdAt: now,
          updatedAt: now,
        ),
      );
      // Night 1: on-time 19:56 -> 08:11
      await staffDao.addAttendance(
        AttendanceTableCompanion.insert(
          staffId: 'EMP_NIGHT_REP',
          date: DateTime(2026, 12, 5),
          status: 'present',
          checkInTime: Value(DateTime(2026, 12, 5, 19, 56)),
          checkOutTime: Value(DateTime(2026, 12, 6, 8, 11)),
          workingHours: const Value(12.25),
          createdAt: now,
          updatedAt: now,
        ),
      );
      // Night 2: post-midnight late 00:30 -> 08:00
      await staffDao.addAttendance(
        AttendanceTableCompanion.insert(
          staffId: 'EMP_NIGHT_REP',
          date: DateTime(2026, 12, 6),
          status: 'late',
          checkInTime: Value(DateTime(2026, 12, 7, 0, 30)),
          checkOutTime: Value(DateTime(2026, 12, 7, 8, 0)),
          workingHours: const Value(7.5),
          lateMinutes: const Value(270),
          createdAt: now,
          updatedAt: now,
        ),
      );

      final summary = await staffService.getAttendanceSummary(
        'EMP_NIGHT_REP',
        DateTime(2026, 12, 5),
        DateTime(2026, 12, 7),
      );
      expect(summary.presentDays, 2);
      expect(summary.lateDays, 1);
      expect(summary.totalLateMinutes, 255); // (24:30) - (20:15)

      final settlement = await reportService.generateWeeklySettlement(
        from: DateTime(2026, 12, 5),
        to: DateTime(2026, 12, 7),
        roundTo5: false,
      );
      expect(settlement.items, hasLength(1));
      final item = settlement.items.first;
      expect(item.workDays, 2);
      expect(item.lateHours, closeTo(4.5, 0.01)); // 270 / 60
      expect(item.deductions, closeTo((270 / 60.0) * 50.0 * 1.5, 0.01));
    });
  });
}
