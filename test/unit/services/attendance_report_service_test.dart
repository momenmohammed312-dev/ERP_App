import 'dart:convert';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pos_offline_desktop/core/database/app_database.dart';
import 'package:pos_offline_desktop/services/attendance/attendance_report_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (MethodCall methodCall) async {
          return '.';
        },
      );

  late AppDatabase database;
  late AttendanceReportService service;

  final from = DateTime(2026, 3, 2);
  final to = DateTime(2026, 3, 6);

  Future<void> addStaff(
    String staffId,
    String name,
    String department,
    String position, {
    String status = 'active',
    bool isActive = true,
  }) {
    final now = DateTime(2026, 3, 1);
    return database.staffManagementDao.addStaff(
      StaffTableCompanion.insert(
        staffId: staffId,
        name: name,
        department: Value(department),
        position: position,
        employmentType: 'full_time',
        basicSalary: 1000.0,
        hireDate: now,
        status: status,
        createdAt: now,
        updatedAt: now,
        isActive: Value(isActive),
      ),
    );
  }

  Future<void> addAttendance({
    required String staffId,
    required DateTime date,
    required String status,
    double? workingHours,
    bool excused = false,
    double excusedHours = 0.0,
    int lateMinutes = 0,
    double overtimeHours = 0.0,
    double permissionHours = 0.0,
    DateTime? checkInTime,
    DateTime? checkOutTime,
    String? source,
    String? notes,
    String? leaveType,
  }) {
    final now = DateTime(2026, 3, 1);
    return database.staffManagementDao.addAttendance(
      AttendanceTableCompanion.insert(
        staffId: staffId,
        date: date,
        status: status,
        workingHours: Value(workingHours),
        excused: Value(excused),
        excusedHours: Value(excusedHours),
        lateMinutes: Value(lateMinutes),
        overtimeHours: Value(overtimeHours),
        permissionHours: Value(permissionHours),
        checkInTime: Value(checkInTime),
        checkOutTime: Value(checkOutTime),
        source: Value(source),
        notes: Value(notes),
        leaveType: Value(leaveType),
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  Map<String, num> totals(List<EmployeeAttendanceSummary> rows) {
    num sum(num Function(EmployeeAttendanceSummary) pick) =>
        rows.fold<num>(0, (value, row) => value + pick(row));
    return {
      'presentDays': sum((r) => r.presentDays),
      'lateDays': sum((r) => r.lateDays),
      'absentDays': sum((r) => r.absentDays),
      'leaveDays': sum((r) => r.leaveDays),
      'excusedDays': sum((r) => r.excusedDays),
      'totalWorkingHours': sum((r) => r.totalWorkingHours),
      'totalOvertimeHours': sum((r) => r.totalOvertimeHours),
      'totalLateMinutes': sum((r) => r.totalLateMinutes),
    };
  }

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory());
    service = AttendanceReportService(database.staffManagementDao);

    await addStaff('ST-1', 'Staff One', 'Production', 'Operator');
    await addStaff('ST-2', 'Staff Two', 'Production', 'Packer');
    await addStaff('ST-3', 'Staff Three', 'Admin', 'Clerk');
    await addStaff(
      'ST-4',
      'Staff Four',
      'Admin',
      'Clerk',
      status: 'terminated',
      isActive: false,
    );
    await addStaff(
      'ST-5',
      'Staff Five',
      'Admin',
      'Clerk',
      status: 'deleted',
      isActive: false,
    );

    await addAttendance(
      staffId: 'ST-1',
      date: DateTime(2026, 3, 2),
      status: 'present',
      workingHours: 8.0,
      checkInTime: DateTime(2026, 3, 2, 9),
      checkOutTime: DateTime(2026, 3, 2, 17),
      source: 'device',
    );
    await addAttendance(
      staffId: 'ST-1',
      date: DateTime(2026, 3, 3),
      status: 'late',
      workingHours: 7.5,
      lateMinutes: 15,
      source: 'device',
    );
    await addAttendance(
      staffId: 'ST-1',
      date: DateTime(2026, 3, 4),
      status: 'excused_late',
      workingHours: 6.0,
      lateMinutes: 10,
      overtimeHours: 1.25,
      excused: true,
      excusedHours: 2.0,
      permissionHours: 0.5,
      notes: 'Synthetic permission',
      source: 'manual',
    );
    await addAttendance(
      staffId: 'ST-1',
      date: DateTime(2026, 3, 5),
      status: 'leave',
      leaveType: 'annual',
    );
    await addAttendance(
      staffId: 'ST-1',
      date: DateTime(2026, 3, 6),
      status: 'absent',
    );

    await addAttendance(
      staffId: 'ST-2',
      date: DateTime(2026, 3, 2),
      status: 'present',
      workingHours: 8.0,
    );
    await addAttendance(
      staffId: 'ST-2',
      date: DateTime(2026, 3, 3),
      status: 'absent',
    );
    await addAttendance(
      staffId: 'ST-2',
      date: DateTime(2026, 3, 4),
      status: 'present',
      workingHours: 8.5,
      overtimeHours: 2.0,
      lateMinutes: 5,
    );

    await addAttendance(
      staffId: 'ST-3',
      date: DateTime(2026, 3, 2),
      status: 'excused',
      excused: true,
      excusedHours: 8.0,
    );
    await addAttendance(
      staffId: 'ST-3',
      date: DateTime(2026, 3, 3),
      status: 'half_day',
      workingHours: 4.0,
    );
    await addAttendance(
      staffId: 'ST-3',
      date: DateTime(2026, 3, 4),
      status: 'leave',
    );

    await addAttendance(
      staffId: 'ST-4',
      date: DateTime(2026, 3, 2),
      status: 'absent',
    );
  });

  tearDown(() async {
    await database.close();
  });

  test('employee report classifies present, late, overtime, excused, leave and absent days', () async {
    final report = await service.generateEmployeeReport(
      staffId: 'ST-1',
      from: from,
      to: to,
    );

    expect(report, isNotNull);
    expect(report!.employee['staffId'], 'ST-1');
    expect(report.employee['name'], 'Staff One');
    expect(report.fromDate, '2026-03-02');
    expect(report.toDate, '2026-03-06');
    expect(report.entries.map((e) => e.date), [
      '2026-03-02',
      '2026-03-03',
      '2026-03-04',
      '2026-03-05',
      '2026-03-06',
    ]);

    final present = report.entries[0];
    expect(present.status, 'present');
    expect(present.workingHours, 8.0);
    expect(
      present.checkInTime?.toIso8601String(),
      DateTime(2026, 3, 2, 9).toIso8601String(),
    );
    expect(present.source, 'device');

    final late = report.entries[1];
    expect(late.status, 'late');
    expect(late.lateMinutes, 15);

    final excused = report.entries[2];
    expect(excused.status, 'excused_late');
    expect(excused.excused, isTrue);
    expect(excused.excusedHours, 2.0);
    expect(excused.overtimeHours, 1.25);
    expect(excused.permissionHours, 0.5);
    expect(excused.notes, 'Synthetic permission');

    expect(report.entries[3].status, 'leave');
    expect(report.entries[4].status, 'absent');
    expect(report.entries[4].workingHours, 0.0);

    final summary = report.summary;
    expect(summary.totalDaysInRange, 5);
    expect(summary.recordedDays, 5);
    expect(summary.presentDays, 3);
    expect(summary.lateDays, 2);
    expect(summary.absentDays, 1);
    expect(summary.leaveDays, 1);
    expect(summary.excusedDays, 1);
    expect(summary.totalWorkingHours, 21.5);
    expect(summary.totalOvertimeHours, 1.25);
    expect(summary.totalLateMinutes, 25);
    expect(summary.totalExcusedHours, 2.0);
    expect(summary.totalPermissionHours, 0.5);
    expect(summary.attendanceRatePercent, 75.0);

    final halfDayReport = await service.generateEmployeeReport(
      staffId: 'ST-3',
      from: from,
      to: to,
    );
    expect(halfDayReport!.summary.presentDays, 2);
    expect(halfDayReport.summary.excusedDays, 1);
    expect(halfDayReport.summary.leaveDays, 1);
    expect(halfDayReport.summary.attendanceRatePercent, 100.0);

    expect(jsonEncode(report.toJson()), isNot(contains('NaN')));
  });

  test('unknown and deleted staff return null', () async {
    expect(
      await service.generateEmployeeReport(
        staffId: 'ST-99',
        from: from,
        to: to,
      ),
      isNull,
    );
    expect(
      await service.generateEmployeeReport(
        staffId: 'ST-5',
        from: from,
        to: to,
      ),
      isNull,
    );
  });

  test('general report totals exactly match the sum of individual reports', () async {
    final general = await service.generateGeneralReport(
      from: from,
      to: to,
      activeOnly: false,
    );
    expect(general.employees.length, 4);

    final individuals = <EmployeeAttendanceSummary>[];
    for (final staffId in ['ST-1', 'ST-2', 'ST-3', 'ST-4']) {
      final individual = await service.generateEmployeeReport(
        staffId: staffId,
        from: from,
        to: to,
      );
      expect(individual, isNotNull);
      individuals.add(individual!.summary);
      expect(
        general.employees.firstWhere((e) => e.staffId == staffId).toJson(),
        individual.summary.toJson(),
      );
    }

    final expected = totals(individuals);
    final actual = totals(general.employees);
    expect(actual, expected);

    expect(general.analytics.totalPresentDays, expected['presentDays']);
    expect(general.analytics.totalLateDays, expected['lateDays']);
    expect(general.analytics.totalAbsentDays, expected['absentDays']);
    expect(general.analytics.totalLeaveDays, expected['leaveDays']);
    expect(general.analytics.totalExcusedDays, expected['excusedDays']);
    expect(general.analytics.totalWorkingHours, expected['totalWorkingHours']);
    expect(general.analytics.totalOvertimeHours, expected['totalOvertimeHours']);
    expect(general.analytics.totalLateMinutes, expected['totalLateMinutes']);
    expect(general.analytics.totalRecordedDays, 12);
    expect(general.analytics.averageAttendanceRatePercent, 60.4);

    expect(jsonEncode(general.toJson()), contains('"employees"'));
  });

  test('department and status filters apply to summaries and analytics', () async {
    final production = await service.generateGeneralReport(
      from: from,
      to: to,
      department: 'Production',
    );
    expect(
      production.employees.map((e) => e.staffId).toList(),
      ['ST-1', 'ST-2'],
    );
    expect(production.analytics.totalActiveStaff, 2);
    expect(production.analytics.totalRecordedDays, 8);

    final late = await service.generateGeneralReport(
      from: from,
      to: to,
      statusFilter: 'late',
    );
    expect(late.statusFilter, 'late');
    expect(
      late.employees.firstWhere((e) => e.staffId == 'ST-1').recordedDays,
      2,
    );
    expect(late.employees.firstWhere((e) => e.staffId == 'ST-1').lateDays, 2);
    expect(
      late.employees.firstWhere((e) => e.staffId == 'ST-2').recordedDays,
      1,
    );
    expect(
      late.employees.firstWhere((e) => e.staffId == 'ST-3').recordedDays,
      0,
    );
    expect(late.analytics.totalLateDays, 3);
    expect(late.analytics.totalLateMinutes, 30);

    final excused = await service.generateGeneralReport(
      from: from,
      to: to,
      statusFilter: 'excused',
    );
    expect(
      excused.employees.firstWhere((e) => e.staffId == 'ST-1').excusedDays,
      1,
    );
    expect(
      excused.employees.firstWhere((e) => e.staffId == 'ST-3').excusedDays,
      1,
    );
    expect(excused.analytics.totalExcusedDays, 2);

    final absent = await service.generateGeneralReport(
      from: from,
      to: to,
      statusFilter: 'absent',
    );
    expect(absent.analytics.totalAbsentDays, 2);

    final unfiltered = await service.generateGeneralReport(
      from: from,
      to: to,
      department: 'all',
      statusFilter: 'all',
    );
    expect(unfiltered.departmentFilter, isNull);
    expect(unfiltered.statusFilter, isNull);
    expect(unfiltered.analytics.totalRecordedDays, 11);
  });

  test('empty date range reports zeros and never emits NaN or Infinity', () async {
    final emptyDay = DateTime(2026, 4, 1);
    final individual = await service.generateEmployeeReport(
      staffId: 'ST-1',
      from: emptyDay,
      to: emptyDay,
    );
    expect(individual!.entries, isEmpty);
    expect(individual.summary.recordedDays, 0);
    expect(individual.summary.totalWorkingHours, 0.0);
    expect(individual.summary.attendanceRatePercent, 0.0);

    final general = await service.generateGeneralReport(
      from: emptyDay,
      to: emptyDay,
    );
    expect(general.analytics.totalRecordedDays, 0);
    expect(general.analytics.averageAttendanceRatePercent, 0.0);
    for (final employee in general.employees) {
      expect(employee.attendanceRatePercent, 0.0);
      expect(employee.attendanceRatePercent.isNaN, isFalse);
    }

    final encoded = jsonEncode(general.toJson());
    expect(encoded, isNot(contains('NaN')));
    expect(encoded, isNot(contains('Infinity')));
  });

  test('reversed date ranges throw ArgumentError', () async {
    await expectLater(
      service.generateEmployeeReport(staffId: 'ST-1', from: to, to: from),
      throwsA(isA<ArgumentError>()),
    );
    await expectLater(
      service.generateGeneralReport(from: to, to: from),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('analytics rankings order correctly and exclude zero late or absent staff', () async {
    final general = await service.generateGeneralReport(from: from, to: to);
    final analytics = general.analytics;

    expect(
      analytics.topCompliantEmployees.map((e) => e.staffId).toList(),
      ['ST-3', 'ST-1', 'ST-2'],
    );
    expect(analytics.topCompliantEmployees.first.value, 100.0);
    expect(analytics.mostLateEmployees.map((e) => e.staffId).toList(), [
      'ST-1',
      'ST-2',
    ]);
    expect(analytics.mostLateEmployees.map((e) => e.value).toList(), [
      25.0,
      5.0,
    ]);
    expect(analytics.mostAbsentEmployees.map((e) => e.staffId).toList(), [
      'ST-1',
      'ST-2',
    ]);
    expect(analytics.mostAbsentEmployees.map((e) => e.value).toList(), [1.0, 1.0]);
    expect(analytics.mostLateEmployees.any((e) => e.staffId == 'ST-3'), isFalse);
    expect(
      analytics.mostAbsentEmployees.any((e) => e.staffId == 'ST-3'),
      isFalse,
    );
    expect(analytics.totalActiveStaff, 3);
  });

  test('listEmployeesForApi paginates, filters departments and serializes today report', () async {
    final page1 = await service.listEmployeesForApi(page: 1, limit: 2);
    expect(page1.total, 3);
    expect(page1.totalPages, 2);
    expect(page1.page, 1);
    expect(page1.limit, 2);
    expect(page1.items.length, 2);
    expect(page1.items.map((e) => e['staffId']).toList(), ['ST-1', 'ST-2']);
    expect(
      page1.items.first.keys.toSet(),
      {
        'staffId',
        'name',
        'department',
        'position',
        'employmentType',
        'status',
        'isActive',
      },
    );

    final page2 = await service.listEmployeesForApi(page: 2, limit: 2);
    expect(page2.items.map((e) => e['staffId']).toList(), ['ST-3']);

    final clamped = await service.listEmployeesForApi(page: 0, limit: 999);
    expect(clamped.page, 1);
    expect(clamped.limit, 200);
    expect(clamped.totalPages, 1);

    final admins = await service.listEmployeesForApi(
      status: 'all',
      department: 'Admin',
    );
    expect(admins.total, 2);
    expect(admins.items.map((e) => e['staffId']).toList(), ['ST-3', 'ST-4']);

    expect(await service.listDepartments(), ['Admin', 'Production']);

    final today = await service.generateTodayReport(department: 'Production');
    expect(today.fromDate, today.toDate);
    final encoded = jsonEncode(today.toJson());
    expect(encoded, contains('"analytics"'));
    expect(encoded, isNot(contains('NaN')));
  });
}
