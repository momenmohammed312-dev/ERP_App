import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pos_offline_desktop/core/database/app_database.dart';
import 'package:pos_offline_desktop/core/services/staff_excel_import_service.dart';

void main() {
  late AppDatabase db;
  late Directory tempDir;
  late int deviceId;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    tempDir = await Directory.systemTemp.createTemp('staff_excel_import_');
    deviceId = await db.attendanceDeviceDao.addDevice(
      BiometricDevicesCompanion.insert(
        deviceCode: 'DEV-001',
        name: 'Test Device',
        connectionType: 'tcp_ip',
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 1, 1),
      ),
    );
  });

  tearDown(() async {
    await db.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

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
        } else if (value == null) {
          cell.value = null;
        } else {
          cell.value = TextCellValue(value.toString());
        }
      }
    }
    final file = File('${tempDir.path}/staff.xlsx');
    final bytes = excel.encode()!;
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  Future<void> seedStaffWithMapping({
    required String staffId,
    required String name,
    required String externalUserId,
    String position = 'Operator',
    double basicSalary = 5000,
    String department = 'Dept A',
    String employmentType = 'full_time',
  }) async {
    final now = DateTime(2026, 1, 1);
    await db.staffManagementDao.addStaff(StaffTableCompanion.insert(
      staffId: staffId,
      name: name,
      position: position,
      employmentType: employmentType,
      basicSalary: basicSalary,
      hireDate: DateTime(2025, 1, 1),
      status: 'active',
      department: Value(department),
      createdAt: now,
      updatedAt: now,
    ));
    await db.attendanceDeviceDao.addMapping(StaffBiometricMappingsCompanion.insert(
      staffId: staffId,
      deviceId: deviceId,
      externalUserId: externalUserId,
      enrollmentStatus: 'enrolled',
      enrolledAt: Value(now),
      createdAt: now,
      updatedAt: now,
    ));
  }

  test('duplicate externalUserId with whitespace is blocked when updateExistingLinked is false', () async {
    await seedStaffWithMapping(
      staffId: 'ST001',
      name: 'Test Employee Existing',
      externalUserId: '7',
    );

    final path = await writeExcel([
      ['name', 'position', 'basicSalary', 'externalId'],
      ['Test Employee New', 'Cashier', 4000, ' 7 '],
    ]);

    final service = StaffExcelImportService(db);
    final preview = await service.preview(
      path,
      deviceId: deviceId,
      updateExistingLinked: false,
    );

    expect(preview.validCount, 0);
    expect(preview.invalidCount, 1);
    expect(preview.rows.single.isValid, isFalse);
    expect(preview.rows.single.errors.join(' '), contains('رقم البصمة موجود مسبقاً'));

    final result = await service.import(
      preview,
      deviceId: deviceId,
      updateExistingLinked: false,
    );

    expect(result.addedStaff, 0);
    expect(result.addedMappings, 0);
    expect(result.updatedStaff, 0);
    final staff = await db.staffManagementDao.getAllStaff();
    expect(staff.length, 1);
    final mappings = await db.attendanceDeviceDao.getMappingsForDevice(deviceId);
    expect(mappings.length, 1);
  });

  test('duplicate normalized name is detected in preview', () async {
    await seedStaffWithMapping(
      staffId: 'ST010',
      name: 'Test Employee One',
      externalUserId: '10',
    );

    final path = await writeExcel([
      ['name', 'position', 'basicSalary', 'externalId'],
      ['  Test   Employee   One  ', 'Cashier', 4000, '11'],
    ]);

    final service = StaffExcelImportService(db);
    final preview = await service.preview(
      path,
      deviceId: deviceId,
      updateExistingLinked: false,
    );

    expect(preview.validCount, 0);
    expect(preview.rows.single.errors.join(' '), contains('اسم الموظف موجود مسبقاً'));
  });

  test('updateExistingLinked updates linked staff without creating duplicates', () async {
    await seedStaffWithMapping(
      staffId: 'ST020',
      name: 'Test Employee Old',
      externalUserId: '20',
      position: 'Old Position',
      basicSalary: 3000,
      department: 'Old Dept',
      employmentType: 'part_time',
    );

    final path = await writeExcel([
      ['name', 'position', 'basicSalary', 'externalId', 'department', 'employmentType'],
      ['Test Employee Updated', 'New Position', 6500, ' 20 ', 'New Dept', 'full_time'],
    ]);

    final service = StaffExcelImportService(db);
    final preview = await service.preview(
      path,
      deviceId: deviceId,
      updateExistingLinked: true,
    );

    expect(preview.validCount, 1);
    expect(preview.rows.single.willUpdateExistingStaff, isTrue);
    expect(preview.rows.single.existingLinkedStaffId, 'ST020');

    final result = await service.import(
      preview,
      deviceId: deviceId,
      updateExistingLinked: true,
    );

    expect(result.errors, isEmpty);
    expect(result.addedStaff, 0);
    expect(result.addedMappings, 0);
    expect(result.updatedStaff, 1);
    expect(result.updatedStaffIds, contains('ST020'));

    final staffRows = await db.staffManagementDao.getAllStaff();
    expect(staffRows.length, 1);
    final updated = staffRows.single;
    expect(updated.staffId, 'ST020');
    expect(updated.name, 'Test Employee Updated');
    expect(updated.position, 'New Position');
    expect(updated.basicSalary, 6500);
    expect(updated.department, 'New Dept');
    expect(updated.employmentType, 'full_time');

    final mappings = await db.attendanceDeviceDao.getMappingsForDevice(deviceId);
    expect(mappings.length, 1);
    expect(mappings.single.externalUserId, '20');
    expect(mappings.single.staffId, 'ST020');
  });
}
