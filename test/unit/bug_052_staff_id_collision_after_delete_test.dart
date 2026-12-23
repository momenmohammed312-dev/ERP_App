import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:excel/excel.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pos_offline_desktop/core/database/app_database.dart';
import 'package:pos_offline_desktop/core/database/dao/attendance_device_dao.dart';
import 'package:pos_offline_desktop/core/database/dao/staff_management_dao.dart';
import 'package:pos_offline_desktop/core/models/user_model.dart';
import 'package:pos_offline_desktop/core/services/staff_excel_import_service.dart';
import 'package:pos_offline_desktop/services/attendance/attendance_calculation_engine.dart';
import 'package:pos_offline_desktop/services/attendance/attendance_source.dart';
import 'package:pos_offline_desktop/services/attendance/attendance_sync_service.dart';
import 'package:pos_offline_desktop/services/staff_management_service.dart';

import '../helpers/license_grant.dart';

class _FakeAttendanceSource extends AttendanceSource {
  final List<RawAttendanceEvent> events;

  _FakeAttendanceSource(this.events) : super(deviceIdentifier: 'fake-zk');

  @override
  AttendanceSourceStatus get status => AttendanceSourceStatus.connected;

  @override
  Future<bool> connect() async => true;

  @override
  Future<void> disconnect() async {}

  @override
  Future<List<RawAttendanceEvent>> fetchEvents({DateTime? since}) async =>
      List.of(events);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (MethodCall methodCall) async => '.',
      );

  late AppDatabase db;
  late StaffManagementDao staffDao;
  late AttendanceDeviceDao deviceDao;
  late StaffManagementService staffService;
  late User adminUser;
  late Directory tempDir;

  setUp(() async {
    grantLicensedModules();
    db = AppDatabase(NativeDatabase.memory());
    staffDao = StaffManagementDao(db);
    deviceDao = AttendanceDeviceDao(db);
    staffService = StaffManagementService(staffDao, db);
    tempDir = await Directory.systemTemp.createTemp('bug_052_staff_id_');
    adminUser = User(
      id: 1,
      username: 'test_admin',
      passwordHash: 'dummy',
      fullName: 'مدير تجريبي',
      role: UserRole.admin,
      customPermissions: const [
        Permission.createEmployee,
        Permission.deleteEmployee,
        Permission.viewEmployees,
      ],
      createdAt: DateTime(2026, 1, 1),
    );
  });

  tearDown(() async {
    await db.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
    revokeLicensedModules();
  });

  Future<void> seedStaff({
    required String staffId,
    required String name,
    String status = 'active',
    bool isActive = true,
  }) async {
    final now = DateTime(2026, 1, 1);
    await staffDao.addStaff(
      StaffTableCompanion.insert(
        staffId: staffId,
        name: name,
        position: 'فني',
        employmentType: 'full_time',
        basicSalary: 3000.0,
        hireDate: now,
        status: status,
        isActive: Value(isActive),
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  Future<int> seedDevice() async {
    final now = DateTime(2026, 1, 1);
    return deviceDao.addDevice(
      BiometricDevicesCompanion.insert(
        deviceCode: 'DEV-TEST-01',
        name: 'جهاز اختبار',
        connectionType: 'tcp_ip',
        ipAddress: const Value('192.168.1.201'),
        port: const Value(4370),
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  Future<String> writeExcel(List<List<dynamic>> rows) async {
    final excel = Excel.createExcel();
    final sheet = excel['Sheet1'];
    for (var r = 0; r < rows.length; r++) {
      for (var c = 0; c < rows[r].length; c++) {
        final value = rows[r][c];
        final cell = sheet.cell(
          CellIndex.indexByColumnRow(columnIndex: c, rowIndex: r),
        );
        if (value is String) {
          cell.value = TextCellValue(value);
        } else if (value is int) {
          cell.value = IntCellValue(value);
        } else if (value is double) {
          cell.value = DoubleCellValue(value);
        } else if (value != null) {
          cell.value = TextCellValue(value.toString());
        }
      }
    }
    final file = File('${tempDir.path}/staff.xlsx');
    await file.writeAsBytes(excel.encode()!, flush: true);
    return file.path;
  }

  group('BUG-052 — staff_id UNIQUE collision after soft-delete', () {
    test(
      '1. generateNextStaffId skips trailing soft-deleted rows and honors extraReserved',
      () async {
        await seedStaff(staffId: 'STAFF0001', name: 'موظف أول');
        await seedStaff(
          staffId: 'STAFF0002',
          name: 'موظف محذوف 2',
          status: 'deleted',
          isActive: false,
        );
        await seedStaff(
          staffId: 'STAFF0003',
          name: 'موظف محذوف 3',
          status: 'deleted',
          isActive: false,
        );

        expect(await staffDao.generateNextStaffId(), equals('STAFF0004'));
        expect(
          await staffDao.generateNextStaffId(extraReserved: {'STAFF0004'}),
          equals('STAFF0005'),
        );
      },
    );

    test(
      '2. StaffManagementService.addNewStaff succeeds after soft-deleting highest-ID staff',
      () async {
        await seedStaff(staffId: 'STAFF0001', name: 'موظف تجريبي 1');
        await seedStaff(staffId: 'STAFF0002', name: 'موظف تجريبي 2');

        await staffService.deleteStaff(adminUser, 'STAFF0002');

        final newId = await staffService.addNewStaff(
          adminUser,
          name: 'موظف تجريبي جديد',
          position: 'مشرف',
          employmentType: 'full_time',
          basicSalary: 4000,
        );

        expect(newId, equals('STAFF0003'));
        final activeList = await staffDao.getAllStaff();
        expect(activeList.map((s) => s.staffId), containsAll(['STAFF0001', 'STAFF0003']));
        expect(activeList.map((s) => s.staffId), isNot(contains('STAFF0002')));
      },
    );

    test(
      '3. AttendanceSyncService.syncDevice auto-creates new biometric staff without colliding with deleted IDs',
      () async {
        await seedStaff(staffId: 'STAFF0001', name: 'موظف تجريبي 1');
        await seedStaff(
          staffId: 'STAFF0002',
          name: 'موظف محذوف 2',
          status: 'deleted',
          isActive: false,
        );
        await seedStaff(
          staffId: 'STAFF0003',
          name: 'موظف محذوف 3',
          status: 'deleted',
          isActive: false,
        );

        final deviceId = await seedDevice();
        final device = (await deviceDao.getDeviceById(deviceId))!;
        final punchTime = DateTime(2026, 12, 17, 9, 5);
        final engine = AttendanceCalculationEngine(db, deviceDao, staffDao);
        final syncService = AttendanceSyncService(
          deviceDao,
          staffDao,
          engine,
          sourceFactory: (_) => _FakeAttendanceSource([
            RawAttendanceEvent(
              externalUserId: '72',
              eventTime: punchTime,
              eventType: 'check_in',
              rawPayload: '{"userId":"72","verifyType":1}',
            ),
          ]),
        );

        final result = await syncService.syncDevice(device);

        expect(result.error, isNull);
        expect(result.matched, equals(1));

        final created = await staffDao.getStaffById('STAFF0004');
        expect(created, isNotNull);
        expect(created!.status, equals('active'));
        expect(created.name, equals('موظف 72'));

        final mapping = await deviceDao.getMappingByExternalId(deviceId, '72');
        expect(mapping, isNotNull);
        expect(mapping!.staffId, equals('STAFF0004'));
      },
    );

    test(
      '4. AttendanceSyncService.processPendingEvents recovers previously errored punch after upgrade',
      () async {
        await seedStaff(staffId: 'STAFF0001', name: 'موظف تجريبي 1');
        await seedStaff(
          staffId: 'STAFF0002',
          name: 'موظف محذوف 2',
          status: 'deleted',
          isActive: false,
        );

        final deviceId = await seedDevice();
        final punchTime = DateTime(2026, 12, 17, 11, 32, 47);
        await deviceDao.addRawEvent(
          AttendanceRawEventsCompanion.insert(
            deviceId: deviceId,
            externalUserId: '72',
            eventTime: punchTime,
            eventType: const Value('check_in'),
            rawPayload: const Value('{"userId":"72","verifyType":1}'),
            dedupHash: 'bug052_errored_event_hash',
            status: 'error',
            errorMessage: const Value('UNIQUE constraint failed: staff_table.staff_id'),
            createdAt: punchTime,
          ),
        );

        final engine = AttendanceCalculationEngine(db, deviceDao, staffDao);
        final syncService = AttendanceSyncService(deviceDao, staffDao, engine);
        final res = await syncService.processPendingEvents(deviceId);

        expect(res.matched, equals(1));
        final created = await staffDao.getStaffById('STAFF0003');
        expect(created, isNotNull);
        expect(created!.name, equals('موظف 72'));
      },
    );

    test(
      '5. StaffExcelImportService skips deleted STAFFxxxx IDs and rejects explicit deleted staffId',
      () async {
        await seedStaff(staffId: 'STAFF0001', name: 'موظف تجريبي 1');
        await seedStaff(
          staffId: 'STAFF0002',
          name: 'موظف محذوف 2',
          status: 'deleted',
          isActive: false,
        );

        final deviceId = await seedDevice();
        final excelService = StaffExcelImportService(db);

        // Case A: auto-generated staffId skips deleted STAFF0002 -> assigns STAFF0003
        final autoPath = await writeExcel([
          ['name', 'position', 'basicSalary', 'externalId'],
          ['موظف إكسل جديد', 'عامل', 2500, '80'],
        ]);
        final autoPreview = await excelService.preview(
          autoPath,
          deviceId: deviceId,
        );
        expect(autoPreview.validCount, equals(1));
        final autoImport = await excelService.import(
          autoPreview,
          deviceId: deviceId,
        );
        expect(autoImport.addedStaff, equals(1));
        expect(autoImport.addedStaffIds, equals(['STAFF0003']));

        // Case B: explicit staffId matching soft-deleted row is rejected cleanly
        final dupPath = await writeExcel([
          ['staffId', 'name', 'position', 'basicSalary', 'externalId'],
          ['STAFF0002', 'موظف بكود محذوف', 'عامل', 2500, '81'],
        ]);
        final dupPreview = await excelService.preview(
          dupPath,
          deviceId: deviceId,
        );
        expect(dupPreview.invalidCount, equals(1));
        expect(
          dupPreview.rows.single.errors.join(' '),
          contains('موجود مسبقاً'),
        );
      },
    );
  });
}
