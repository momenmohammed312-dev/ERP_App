import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:excel/excel.dart' as xl;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pos_offline_desktop/core/database/app_database.dart';
import 'package:pos_offline_desktop/core/models/user_model.dart';
import 'package:pos_offline_desktop/core/services/validation/permission_validator.dart';
import 'package:pos_offline_desktop/services/attendance/attendance_report_service.dart';
import 'package:pos_offline_desktop/services/attendance/local_hr_api_server.dart';
import 'package:pos_offline_desktop/services/staff/staff_report_export_builder.dart';
import 'package:pos_offline_desktop/services/staff/staff_reports_center_service.dart';

class _ApiResult {
  const _ApiResult(this.statusCode, this.json);

  final int statusCode;
  final Map<String, dynamic> json;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (MethodCall methodCall) async => '.',
      );

  late AppDatabase db;
  late StaffReportsCenterService service;
  late AttendanceReportService attendanceService;

  final from = DateTime(2026, 3, 1);
  final to = DateTime(2026, 3, 31);

  User buildUser(UserRole role) => User(
    id: 1,
    username: 'test_${role.name}',
    passwordHash: 'hash',
    fullName: 'Test User',
    role: role,
    createdAt: DateTime(2026, 1, 1),
  );

  Future<void> addSetting(String key, String value) async {
    final now = DateTime(2026, 3, 1);
    await db.into(db.attendanceSettings).insert(
      AttendanceSettingsCompanion.insert(
        settingKey: key,
        settingValue: value,
        createdAt: now,
        updatedAt: now,
      ),
      mode: InsertMode.insertOrReplace,
    );
  }

  Future<void> seedSampleData() async {
    final now = DateTime(2026, 3, 1);
    await db.staffManagementDao.addStaff(
      StaffTableCompanion.insert(
        staffId: 'ST-101',
        name: 'موظف اختبار 1',
        department: const Value('الإنتاج'),
        position: 'مشغل',
        employmentType: 'full_time',
        basicSalary: 5000.0,
        hireDate: now,
        status: 'active',
        createdAt: now,
        updatedAt: now,
        isActive: const Value(true),
      ),
    );
    await db.staffManagementDao.addStaff(
      StaffTableCompanion.insert(
        staffId: 'ST-102',
        name: 'موظف اختبار 2',
        department: const Value('الإدارة'),
        position: 'محاسب',
        employmentType: 'full_time',
        basicSalary: 6000.0,
        hireDate: now,
        status: 'active',
        createdAt: now,
        updatedAt: now,
        isActive: const Value(true),
        useDefaultSchedule: const Value(false),
        workScheduleStart: const Value('08:00'),
        workScheduleEnd: const Value('15:30'),
      ),
    );
    await db.staffManagementDao.addStaff(
      StaffTableCompanion.insert(
        staffId: 'ST-103',
        name: 'موظف اختبار 3',
        department: const Value('المبيعات'),
        position: 'منسق',
        employmentType: 'full_time',
        basicSalary: 4000.0,
        hireDate: now,
        status: 'terminated',
        createdAt: now,
        updatedAt: now,
        isActive: const Value(false),
      ),
    );

    // Attendance records
    await db.staffManagementDao.addAttendance(
      AttendanceTableCompanion.insert(
        staffId: 'ST-101',
        date: DateTime(2026, 3, 2),
        status: 'present',
        workingHours: const Value(8.0),
        overtimeHours: const Value(2.0),
        checkInTime: Value(DateTime(2026, 3, 2, 9, 0)),
        checkOutTime: Value(DateTime(2026, 3, 2, 19, 0)),
        createdAt: now,
        updatedAt: now,
      ),
    );
    // Early departure on ST-101 (left at 12:30, rest break 13:00-14:00, shift ends 17:00)
    // Gross early = 270 mins (12:30 -> 17:00); rest overlap = 60 mins => Net early = 210 mins.
    await db.staffManagementDao.addAttendance(
      AttendanceTableCompanion.insert(
        staffId: 'ST-101',
        date: DateTime(2026, 3, 3),
        status: 'excused',
        excused: const Value(true),
        permissionHours: const Value(3.5),
        excusedHours: const Value(3.5),
        workingHours: const Value(3.5),
        checkInTime: Value(DateTime(2026, 3, 3, 9, 0)),
        checkOutTime: Value(DateTime(2026, 3, 3, 12, 30)),
        approvedBy: const Value('admin'),
        createdAt: now,
        updatedAt: now,
      ),
    );
    // Missing checkout on ST-101 (has checkInTime, no checkOutTime)
    await db.staffManagementDao.addAttendance(
      AttendanceTableCompanion.insert(
        staffId: 'ST-101',
        date: DateTime(2026, 3, 4),
        status: 'present',
        checkInTime: Value(DateTime(2026, 3, 4, 9, 0)),
        createdAt: now,
        updatedAt: now,
      ),
    );
    // Absent day on ST-101 (should NOT count as missing checkout!)
    await db.staffManagementDao.addAttendance(
      AttendanceTableCompanion.insert(
        staffId: 'ST-101',
        date: DateTime(2026, 3, 5),
        status: 'absent',
        createdAt: now,
        updatedAt: now,
      ),
    );

    // ST-102: custom shift ends 15:30; checked out at 15:00 => 30 mins early, plus late excuse
    await db.staffManagementDao.addAttendance(
      AttendanceTableCompanion.insert(
        staffId: 'ST-102',
        date: DateTime(2026, 3, 2),
        status: 'excused_late',
        excused: const Value(true),
        lateMinutes: const Value(30),
        workingHours: const Value(6.5),
        checkInTime: Value(DateTime(2026, 3, 2, 8, 30)),
        checkOutTime: Value(DateTime(2026, 3, 2, 15, 0)),
        approvedBy: const Value('manager'),
        createdAt: now,
        updatedAt: now,
      ),
    );
    // Full day excuse on ST-102
    await db.staffManagementDao.addAttendance(
      AttendanceTableCompanion.insert(
        staffId: 'ST-102',
        date: DateTime(2026, 3, 3),
        status: 'excused',
        excused: const Value(true),
        createdAt: now,
        updatedAt: now,
      ),
    );

    // Payroll rows (including one cancelled that must be excluded)
    await db.staffManagementDao.addPayroll(
      PayrollTableCompanion.insert(
        staffId: 'ST-101',
        payrollPeriod: '2026-03',
        periodStart: DateTime(2026, 3, 1),
        periodEnd: DateTime(2026, 3, 31),
        basicSalary: 5000.0,
        allowances: const Value(500.0),
        overtimePay: const Value(300.0),
        rewardsTotal: const Value(200.0),
        advances: const Value(400.0),
        lateDeduction: const Value(50.0),
        permissionDeduction: const Value(100.0),
        penaltiesTotal: const Value(25.0),
        taxes: const Value(100.0),
        insurance: const Value(50.0),
        otherDeductions: const Value(0.0),
        deductions: const Value(725.0),
        netSalary: 5275.0,
        status: 'paid',
        paymentDate: Value(DateTime(2026, 3, 31)),
        paymentMethod: const Value('cash'),
        createdAt: now,
        updatedAt: now,
      ),
    );
    await db.staffManagementDao.addPayroll(
      PayrollTableCompanion.insert(
        staffId: 'ST-102',
        payrollPeriod: '2026-03',
        periodStart: DateTime(2026, 3, 1),
        periodEnd: DateTime(2026, 3, 31),
        basicSalary: 6000.0,
        allowances: const Value(400.0),
        overtimePay: const Value(0.0),
        rewardsTotal: const Value(0.0),
        advances: const Value(500.0),
        deductions: const Value(500.0),
        netSalary: 5900.0,
        status: 'approved',
        createdAt: now,
        updatedAt: now,
      ),
    );
    await db.staffManagementDao.addPayroll(
      PayrollTableCompanion.insert(
        staffId: 'ST-101',
        payrollPeriod: '2026-03-CANC',
        periodStart: DateTime(2026, 3, 1),
        periodEnd: DateTime(2026, 3, 31),
        basicSalary: 9999.0,
        netSalary: 9999.0,
        status: 'cancelled',
        createdAt: now,
        updatedAt: now,
      ),
    );

    // Advances: approved with installment, pending, and rejected
    await db.staffManagementDao.addAdvance(
      StaffAdvancesCompanion.insert(
        staffId: 'ST-101',
        amount: 1500.0,
        paidAmount: const Value(500.0),
        requestDate: DateTime(2026, 3, 4),
        paymentDate: Value(DateTime(2026, 3, 5)),
        status: 'paid',
        installmentMonths: const Value(3),
        monthlyDeduction: const Value(500.0),
        deductOnPeriod: const Value('2026-03'),
        reason: const Value('ظرف عائلي'),
        createdAt: now,
        updatedAt: now,
      ),
    );
    await db.staffManagementDao.addAdvance(
      StaffAdvancesCompanion.insert(
        staffId: 'ST-102',
        amount: 800.0,
        requestDate: DateTime(2026, 3, 10),
        status: 'pending',
        createdAt: now,
        updatedAt: now,
      ),
    );
    await db.staffManagementDao.addAdvance(
      StaffAdvancesCompanion.insert(
        staffId: 'ST-102',
        amount: 300.0,
        requestDate: DateTime(2026, 3, 12),
        status: 'rejected',
        createdAt: now,
        updatedAt: now,
      ),
    );

    // Vacations
    await db.staffManagementDao.addVacation(
      VacationsCompanion.insert(
        staffId: 'ST-101',
        vacationType: 'annual',
        startDate: DateTime(2026, 3, 20),
        endDate: DateTime(2026, 3, 21),
        totalDays: 2,
        status: 'approved',
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  setUp(() async {
    HttpOverrides.global = null;
    db = AppDatabase(NativeDatabase.memory());
    attendanceService = AttendanceReportService(db.staffManagementDao);
    service = StaffReportsCenterService(
      db,
      attendanceReportService: attendanceService,
    );
    await addSetting('default_work_start', '09:00');
    await addSetting('default_work_end', '17:00');
    await addSetting('rest_break_enabled', 'true');
    await addSetting('rest_break_start', '13:00');
    await addSetting('rest_break_end', '14:00');
    await seedSampleData();
  });

  tearDown(() async {
    await db.close();
  });

  test('payroll report aggregates stored slips accurately and excludes cancelled rows', () async {
    final access = StaffReportAccess.fromUser(buildUser(UserRole.admin));
    final allBundle = await service.generateReport(
      type: StaffReportType.payroll,
      filter: StaffReportFilter(from: from, to: to),
      access: access,
    );
    final payroll = allBundle.payrollReport!;
    expect(payroll.slips.length, 2);
    expect(payroll.totals.basicSalary, 11000.0);
    expect(payroll.totals.allowances, 900.0);
    expect(payroll.totals.overtimePay, 300.0);
    expect(payroll.totals.rewardsAndBonuses, 200.0);
    expect(payroll.totals.advances, 900.0);
    expect(payroll.totals.totalDeductions, 1225.0);
    expect(payroll.totals.netSalary, 11175.0);
    expect(payroll.totals.paidNetTotal, 5275.0);
    expect(payroll.totals.unpaidNetTotal, 5900.0);

    final s101 = await service.generateReport(
      type: StaffReportType.payroll,
      filter: StaffReportFilter(
        from: from,
        to: to,
        scope: StaffReportScope.singleEmployee,
        staffId: 'ST-101',
      ),
      access: access,
    );
    final s102 = await service.generateReport(
      type: StaffReportType.payroll,
      filter: StaffReportFilter(
        from: from,
        to: to,
        scope: StaffReportScope.singleEmployee,
        staffId: 'ST-102',
      ),
      access: access,
    );
    expect(
      s101.payrollReport!.totals.netSalary + s102.payrollReport!.totals.netSalary,
      payroll.totals.netSalary,
    );
  });

  test('RBAC blocks payroll report and redacts salaries from comprehensive report for unauthorized roles', () async {
    final cashierAccess = StaffReportAccess.fromUser(buildUser(UserRole.cashier));
    final viewerAccess = StaffReportAccess.fromUser(buildUser(UserRole.viewer));
    final nullAccess = StaffReportAccess.fromUser(null);
    final managerAccess = StaffReportAccess.fromUser(buildUser(UserRole.manager));

    expect(cashierAccess.canViewSalaries, isFalse);
    expect(viewerAccess.canViewSalaries, isFalse);
    expect(nullAccess.canViewSalaries, isFalse);
    expect(managerAccess.canViewSalaries, isTrue);

    await expectLater(
      () => service.generateReport(
        type: StaffReportType.payroll,
        filter: StaffReportFilter(from: from, to: to),
        access: cashierAccess,
      ),
      throwsA(isA<PermissionException>()),
    );

    final restrictedComp = await service.generateReport(
      type: StaffReportType.comprehensive,
      filter: StaffReportFilter(from: from, to: to),
      access: cashierAccess,
    );
    expect(restrictedComp.salaryRestricted, isTrue);
    expect(restrictedComp.comprehensiveReport!.payroll, isNull);
    expect(restrictedComp.comprehensiveReport!.rows.first.netSalary, isNull);
    expect(restrictedComp.comprehensiveReport!.totals.containsKey('netSalary'), isFalse);

    final restrictedDossier = await service.generateReport(
      type: StaffReportType.comprehensive,
      filter: StaffReportFilter(
        from: from,
        to: to,
        scope: StaffReportScope.singleEmployee,
        staffId: 'ST-101',
      ),
      access: cashierAccess,
    );
    expect(restrictedDossier.employeeDossier!.payroll, isNull);
    expect(restrictedDossier.employeeDossier!.employee.containsKey('basicSalary'), isFalse);
    expect(
      restrictedDossier.employeeDossier!.timeline.any((e) => e.category == 'payroll'),
      isFalse,
    );
  });

  test('attendance report matches AttendanceReportService parity and filters correctly', () async {
    final access = const StaffReportAccess(canViewSalaries: true);
    final ssot = await attendanceService.generateGeneralReport(from: from, to: to);
    final centerActive = await service.generateReport(
      type: StaffReportType.attendance,
      filter: StaffReportFilter(
        from: from,
        to: to,
        employeeStatus: 'active',
      ),
      access: access,
    );

    expect(centerActive.attendanceReport!.employees.length, ssot.employees.length);
    expect(
      centerActive.attendanceReport!.analytics.totalWorkingHours,
      ssot.analytics.totalWorkingHours,
    );
    expect(
      centerActive.attendanceReport!.analytics.totalPresentDays,
      ssot.analytics.totalPresentDays,
    );

    final byPosition = await service.generateReport(
      type: StaffReportType.comprehensive,
      filter: StaffReportFilter(
        from: from,
        to: to,
        position: 'محاسب',
      ),
      access: access,
    );
    expect(byPosition.comprehensiveReport!.rows.length, 1);
    expect(byPosition.comprehensiveReport!.rows.first.staffId, 'ST-102');

    final bySearch = await service.generateReport(
      type: StaffReportType.comprehensive,
      filter: StaffReportFilter(
        from: from,
        to: to,
        searchQuery: 'ST-103',
      ),
      access: access,
    );
    expect(bySearch.comprehensiveReport!.rows.length, 1);
    expect(bySearch.comprehensiveReport!.rows.first.status, 'terminated');
  });

  test('departure report computes early minutes with rest-break subtraction, custom schedule, and missing checkouts', () async {
    final access = const StaffReportAccess(canViewSalaries: false);
    final report = await service.generateReport(
      type: StaffReportType.departure,
      filter: StaffReportFilter(from: from, to: to),
      access: access,
      includeEntries: true,
    );
    final dep = report.departureReport!;
    final st101 = dep.employees.firstWhere((e) => e.staffId == 'ST-101');
    final st102 = dep.employees.firstWhere((e) => e.staffId == 'ST-102');

    expect(st101.recordedCheckoutDays, 2);
    expect(st101.missingCheckoutDays, 1); // absent day excluded!
    expect(st101.earlyDepartureDays, 1);
    expect(st101.totalEarlyDepartureMinutes, 210); // 270 - 60 rest overlap
    expect(st101.totalActualWorkingHours, 11.5);

    expect(st102.recordedCheckoutDays, 1);
    expect(st102.earlyDepartureDays, 1);
    expect(st102.totalEarlyDepartureMinutes, 30); // vs 15:30 custom end
  });

  test('advances and permissions reports compute accounting parity and classification accurately', () async {
    final access = const StaffReportAccess(canViewSalaries: true);
    final advBundle = await service.generateReport(
      type: StaffReportType.advances,
      filter: StaffReportFilter(from: from, to: to),
      access: access,
    );
    final adv = advBundle.advancesReport!;
    expect(adv.totals.disbursedTotal, 1500.0);
    expect(adv.totals.repaidTotal, 500.0);
    expect(adv.totals.remainingTotal, 1000.0);
    expect(adv.totals.pendingTotal, 800.0);
    expect(adv.totals.rejectedCount, 1);
    expect(adv.totals.activeInstallmentsCount, 1);
    expect(adv.totals.disbursedTotal, adv.totals.repaidTotal + adv.totals.remainingTotal);

    final permBundle = await service.generateReport(
      type: StaffReportType.permissions,
      filter: StaffReportFilter(from: from, to: to),
      access: access,
    );
    final perm = permBundle.permissionsReport!;
    expect(perm.totals.totalCount, 3);
    expect(perm.totals.partialCount, 1);
    expect(perm.totals.lateExcuseCount, 1);
    expect(perm.totals.fullDayCount, 1);
    expect(perm.totals.approvedCount, 2);
  });

  test('single-employee comprehensive dossier builds timeline and empty date range yields safe zeros', () async {
    final access = const StaffReportAccess(canViewSalaries: true);
    final dossierBundle = await service.generateReport(
      type: StaffReportType.comprehensive,
      filter: StaffReportFilter(
        from: from,
        to: to,
        scope: StaffReportScope.singleEmployee,
        staffId: 'ST-101',
      ),
      access: access,
    );
    final dossier = dossierBundle.employeeDossier!;
    expect(dossier.vacationSummary.approvedDays, 2);
    expect(dossier.timeline.isNotEmpty, isTrue);
    expect(dossier.timeline.any((e) => e.category == 'payroll'), isTrue);
    expect(dossier.timeline.any((e) => e.category == 'advance'), isTrue);
    expect(dossier.timeline.any((e) => e.category == 'vacation'), isTrue);

    final emptyBundle = await service.generateReport(
      type: StaffReportType.comprehensive,
      filter: StaffReportFilter(
        from: DateTime(2025, 1, 1),
        to: DateTime(2025, 1, 10),
      ),
      access: access,
    );
    expect(emptyBundle.comprehensiveReport!.totals['presentDays'], 0);
    expect(emptyBundle.comprehensiveReport!.totals['netSalary'], 0.0);
  });

  test('export builder maintains 100% parity across dataset, CSV, Excel, and PDF and redacts restricted salaries', () async {
    final fontData = File('assets/fonts/NotoNaskhArabic-Regular.ttf').readAsBytesSync();
    final font = pw.Font.ttf(fontData.buffer.asByteData());

    final payrollBundle = await service.generateReport(
      type: StaffReportType.payroll,
      filter: StaffReportFilter(from: from, to: to),
      access: const StaffReportAccess(canViewSalaries: true),
    );
    final dataset = StaffReportExportBuilder.buildDataset(payrollBundle);
    final csv = StaffReportExportBuilder.buildCsvString(dataset);
    final csvLines = csv.trim().split('\n');
    final totalsLine = csvLines.firstWhere((line) => line.startsWith('الإجمالي,'));
    expect(totalsLine, contains('11175'));
    expect(dataset.totalsRow, contains('11175'));

    final excelBytes = StaffReportExportBuilder.buildExcelBytes(dataset);
    final decoded = xl.Excel.decodeBytes(excelBytes);
    final sheet = decoded.tables.values.first;
    final flatCells = sheet.rows
        .expand((row) => row)
        .map((cell) => cell?.value?.toString() ?? '')
        .toList();
    expect(flatCells.any((c) => c.startsWith('11175')), isTrue);

    final pdfBytes = await StaffReportExportBuilder.buildPdfBytes(
      dataset,
      fontOverride: font,
    );
    expect(pdfBytes.length, greaterThan(500));
    expect(utf8.decode(pdfBytes.sublist(0, 4), allowMalformed: true), '%PDF');

    // Restricted comprehensive export must not leak salary columns
    final restrictedBundle = await service.generateReport(
      type: StaffReportType.comprehensive,
      filter: StaffReportFilter(from: from, to: to),
      access: const StaffReportAccess(canViewSalaries: false),
    );
    final restrictedDataset = StaffReportExportBuilder.buildDataset(restrictedBundle);
    expect(restrictedDataset.headers, isNot(contains('صافي الراتب')));
    expect(StaffReportExportBuilder.buildCsvString(restrictedDataset), isNot(contains('5275')));
  });

  group('LocalHrApiServer FEAT-041 endpoints', () {
    late LocalHrApiServer restrictedServer;
    late LocalHrApiServer salaryServer;
    late HttpClient client;
    late int restrictedPort;
    late int salaryPort;
    const apiKey = 'synthetic-api-key-0123456789';

    Future<_ApiResult> get(int port, String path, {bool withAuth = true}) async {
      final request = await client.getUrl(Uri.parse('http://127.0.0.1:$port$path'));
      if (withAuth) request.headers.set('X-API-Key', apiKey);
      final response = await request.close();
      final body = await utf8.decoder.bind(response).join();
      return _ApiResult(response.statusCode, jsonDecode(body) as Map<String, dynamic>);
    }

    setUp(() async {
      client = HttpClient();
      restrictedServer = LocalHrApiServer(
        attendanceService,
        staffReportsService: service,
        allowSalaryApiExport: false,
      );
      restrictedPort = await restrictedServer.start(port: 0, apiKey: apiKey);

      salaryServer = LocalHrApiServer(
        attendanceService,
        staffReportsService: service,
        allowSalaryApiExport: true,
      );
      salaryPort = await salaryServer.start(port: 0, apiKey: apiKey);
    });

    tearDown(() async {
      client.close(force: true);
      await restrictedServer.stop();
      await salaryServer.stop();
    });

    test('enforces auth, blocks salaries with 403 when disabled, and returns read-only JSON', () async {
      final unauth = await get(
        restrictedPort,
        '/api/v1/staff/reports/summary?from=2026-03-01&to=2026-03-31',
        withAuth: false,
      );
      expect(unauth.statusCode, 401);

      final payrollDenied = await get(
        restrictedPort,
        '/api/v1/staff/reports/summary?from=2026-03-01&to=2026-03-31&type=payroll',
      );
      expect(payrollDenied.statusCode, 403);
      expect(payrollDenied.json['error']['code'], 'SALARY_ACCESS_DENIED');

      final compIncludeSalariesDenied = await get(
        restrictedPort,
        '/api/v1/staff/reports/summary?from=2026-03-01&to=2026-03-31&type=comprehensive&include_salaries=true',
      );
      expect(compIncludeSalariesDenied.statusCode, 403);

      final compSafe = await get(
        restrictedPort,
        '/api/v1/staff/reports/summary?from=2026-03-01&to=2026-03-31&type=comprehensive',
      );
      expect(compSafe.statusCode, 200);
      expect(compSafe.json['data']['salaryRestricted'], isTrue);
      expect(compSafe.json['data']['comprehensiveReport']['payroll'], isNull);

      final unknownEmployee = await get(
        salaryPort,
        '/api/v1/staff/reports/employee/NO-SUCH-ID?from=2026-03-01&to=2026-03-31',
      );
      expect(unknownEmployee.statusCode, 404);

      final employeePayroll = await get(
        salaryPort,
        '/api/v1/staff/reports/employee/ST-101?from=2026-03-01&to=2026-03-31&type=payroll',
      );
      expect(employeePayroll.statusCode, 200);
      expect(employeePayroll.json['data']['payrollReport']['totals']['netSalary'], 5275.0);
    });
  });

  test('rewards & penalties reports aggregate active records, exclude cancelled, update timeline & export CSV/Excel/PDF', () async {
    await attendanceService.createRewardFromApi(
      staffId: 'ST-101',
      title: 'مكافأة إنتاج ممتاز',
      amount: 350.0,
      effectiveDate: DateTime(2026, 3, 12),
      category: 'bonus',
      type: 'reward',
      notes: 'تحقيق الهدف الأسبوعي',
      issuedBy: 'manager',
    );
    final cancelledReward = await attendanceService.createRewardFromApi(
      staffId: 'ST-101',
      title: 'مكافأة ملغاة',
      amount: 999.0,
      effectiveDate: DateTime(2026, 3, 14),
      category: 'bonus',
      type: 'reward',
      issuedBy: 'manager',
    );
    await attendanceService.deleteRewardFromApi(cancelledReward!['id'] as int);

    await attendanceService.createRewardFromApi(
      staffId: 'ST-102',
      title: 'تلف قطعة أثناء التشغيل',
      amount: 180.0,
      effectiveDate: DateTime(2026, 3, 15),
      category: 'damage',
      type: 'penalty',
      notes: 'خصم إتلاف',
      issuedBy: 'supervisor',
    );

    final rewardsBundle = await service.generateReport(
      type: StaffReportType.rewards,
      filter: StaffReportFilter(from: from, to: to),
      access: const StaffReportAccess(canViewSalaries: true),
      includeEntries: true,
    );
    expect(rewardsBundle.rewardsReport, isNotNull);
    expect(rewardsBundle.rewardsReport!.totals.entriesCount, 1);
    expect(rewardsBundle.rewardsReport!.totals.employeesCount, 1);
    expect(rewardsBundle.rewardsReport!.totals.totalAmount, 350.0);
    expect(rewardsBundle.rewardsReport!.entries.single.issuedBy, 'manager');
    expect(rewardsBundle.rewardsReport!.entries.single.categoryLabel, 'مكافأة / إضافي');

    final rewardsDataset = StaffReportExportBuilder.buildDataset(rewardsBundle);
    expect(rewardsDataset.title, 'تقرير المكافآت والإضافي');
    expect(rewardsDataset.dossierSections.single.rows.length, 1);
    expect(StaffReportExportBuilder.buildCsvString(rewardsDataset), contains('مكافأة إنتاج ممتاز'));
    final excel = xl.Excel.decodeBytes(StaffReportExportBuilder.buildExcelBytes(rewardsDataset));
    expect(excel.sheets.keys, contains('تفاصيل المكافآت والإضافي'));
    final pdfBytes = await StaffReportExportBuilder.buildPdfBytes(rewardsDataset);
    expect(pdfBytes.length, greaterThan(400));

    final penaltiesBundle = await service.generateReport(
      type: StaffReportType.penalties,
      filter: StaffReportFilter(from: from, to: to),
      access: const StaffReportAccess(canViewSalaries: true),
      includeEntries: true,
    );
    expect(penaltiesBundle.penaltiesReport, isNotNull);
    expect(penaltiesBundle.penaltiesReport!.totals.entriesCount, 1);
    expect(penaltiesBundle.penaltiesReport!.totals.totalAmount, 180.0);
    expect(penaltiesBundle.penaltiesReport!.entries.single.categoryLabel, 'تلف / كسر');

    final dossierBundle = await service.generateReport(
      type: StaffReportType.comprehensive,
      filter: StaffReportFilter(
        from: from,
        to: to,
        scope: StaffReportScope.singleEmployee,
        staffId: 'ST-101',
      ),
      access: const StaffReportAccess(canViewSalaries: true),
      includeEntries: true,
    );
    final dossier = dossierBundle.employeeDossier!;
    expect(dossier.rewards!.totals.totalAmount, 350.0);
    expect(dossier.timeline.any((e) => e.category == 'reward' && e.title == 'مكافأة إنتاج ممتاز'), isTrue);
    expect(dossier.timeline.any((e) => e.title == 'مكافأة ملغاة'), isFalse);
  });
}
