import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pos_offline_desktop/core/database/app_database.dart';
import 'package:pos_offline_desktop/services/attendance/attendance_report_service.dart';
import 'package:pos_offline_desktop/services/attendance/local_hr_api_server.dart';

class _ApiResult {
  const _ApiResult(this.statusCode, this.json);

  final int statusCode;
  final Map<String, dynamic> json;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const apiKey = 'weekly-settlement-test-key-0123456789';

  late AppDatabase database;
  late AttendanceReportService service;
  late HttpClient client;

  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final yesterday = today.subtract(const Duration(days: 1));
  final from = today.subtract(const Duration(days: 6));

  String dateText(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  Future<void> addStaff(
    String staffId,
    String name,
    String department, {
    String employmentType = 'full_time',
    double basicSalary = 3000.0,
  }) {
    final createdAt = DateTime(2026, 1, 1);
    return database.staffManagementDao.addStaff(
      StaffTableCompanion.insert(
        staffId: staffId,
        name: name,
        department: Value(department),
        position: 'Operator',
        employmentType: employmentType,
        basicSalary: basicSalary,
        hireDate: createdAt,
        status: 'active',
        createdAt: createdAt,
        updatedAt: createdAt,
        isActive: const Value(true),
      ),
    );
  }

  Future<void> addAttendance({
    required String staffId,
    required DateTime date,
    required String status,
    int lateMinutes = 0,
    double overtimeHours = 0,
    double? workingHours,
    DateTime? checkInTime,
  }) {
    final createdAt = DateTime(2026, 1, 1);
    return database.staffManagementDao.addAttendance(
      AttendanceTableCompanion.insert(
        staffId: staffId,
        date: date,
        status: status,
        checkInTime: Value(checkInTime),
        workingHours: Value(workingHours),
        lateMinutes: Value(lateMinutes),
        overtimeHours: Value(overtimeHours),
        createdAt: createdAt,
        updatedAt: createdAt,
      ),
    );
  }

  Future<void> addRewardPenalty({
    required String staffId,
    required String type,
    required String category,
    required double amount,
  }) {
    final createdAt = DateTime(2026, 1, 1);
    return database.into(database.rewardsPenalties).insert(
      RewardsPenaltiesCompanion.insert(
        staffId: staffId,
        type: type,
        category: category,
        title: 'Synthetic $type',
        amount: Value(amount),
        incidentDate: today,
        issuedBy: 'TEST',
        status: 'active',
        effectiveDate: today,
        createdAt: createdAt,
        updatedAt: createdAt,
      ),
    );
  }

  Future<void> addAdvance({
    required String staffId,
    required double amount,
    required String status,
  }) {
    final createdAt = DateTime(2026, 1, 1);
    return database.staffManagementDao.addAdvance(
      StaffAdvancesCompanion.insert(
        staffId: staffId,
        amount: amount,
        requestDate: today,
        status: status,
        createdAt: createdAt,
        updatedAt: createdAt,
      ),
    );
  }

  Future<_ApiResult> request(
    String path, {
    required int port,
    String? apiKeyHeader,
  }) async {
    final uri = Uri.parse('http://127.0.0.1:$port$path');
    final outgoing = await client.getUrl(uri);
    if (apiKeyHeader != null) {
      outgoing.headers.set('X-API-Key', apiKeyHeader);
    }
    final incoming = await outgoing.close();
    final body = await utf8.decoder.bind(incoming).join();
    return _ApiResult(
      incoming.statusCode,
      body.isEmpty ? <String, dynamic>{} : jsonDecode(body) as Map<String, dynamic>,
    );
  }

  Future<_ApiResult> postRequest(
    String path,
    Object body, {
    required int port,
    String? apiKeyHeader,
  }) async {
    final uri = Uri.parse('http://127.0.0.1:$port$path');
    final outgoing = await client.postUrl(uri);
    outgoing.headers.contentType = ContentType.json;
    if (apiKeyHeader != null) {
      outgoing.headers.set('X-API-Key', apiKeyHeader);
    }
    outgoing.write(jsonEncode(body));
    final incoming = await outgoing.close();
    final raw = await utf8.decoder.bind(incoming).join();
    return _ApiResult(
      incoming.statusCode,
      raw.isEmpty ? <String, dynamic>{} : jsonDecode(raw) as Map<String, dynamic>,
    );
  }

  Future<_ApiResult> deleteRequest(
    String path, {
    required int port,
    String? apiKeyHeader,
  }) async {
    final uri = Uri.parse('http://127.0.0.1:$port$path');
    final outgoing = await client.deleteUrl(uri);
    if (apiKeyHeader != null) {
      outgoing.headers.set('X-API-Key', apiKeyHeader);
    }
    final incoming = await outgoing.close();
    final raw = await utf8.decoder.bind(incoming).join();
    return _ApiResult(
      incoming.statusCode,
      raw.isEmpty ? <String, dynamic>{} : jsonDecode(raw) as Map<String, dynamic>,
    );
  }

  setUp(() async {
    HttpOverrides.global = null;
    database = AppDatabase(NativeDatabase.memory());
    service = AttendanceReportService(database.staffManagementDao);

    await addStaff('SYN-WS1', 'Synthetic Employee', 'Operations');
    await addAttendance(
      staffId: 'SYN-WS1',
      date: today,
      status: 'present',
      lateMinutes: 90,
      overtimeHours: 2.0,
      workingHours: 8.0,
    );
    await addAttendance(staffId: 'SYN-WS1', date: yesterday, status: 'absent');

    await addRewardPenalty(
      staffId: 'SYN-WS1',
      type: 'reward',
      category: 'performance',
      amount: 100.0,
    );
    await addRewardPenalty(
      staffId: 'SYN-WS1',
      type: 'penalty',
      category: 'attendance',
      amount: 20.0,
    );
    await addRewardPenalty(
      staffId: 'SYN-WS1',
      type: 'reward',
      category: 'allowance',
      amount: 50.0,
    );
    await addAdvance(
      staffId: 'SYN-WS1',
      amount: 200.0,
      status: 'approved',
    );

    client = HttpClient();
  });

  tearDown(() async {
    client.close();
    await database.close();
  });

  test('weekly settlement returns 403 when salary export is disabled', () async {
    final server = LocalHrApiServer(service, allowSalaryApiExport: false);
    final port = await server.start(port: 0, apiKey: apiKey);
    try {
      final result = await request(
        '/api/v1/attendance/reports/weekly-settlement'
        '?from=${dateText(from)}&to=${dateText(today)}',
        port: port,
        apiKeyHeader: apiKey,
      );

      expect(result.statusCode, 403);
      final error = result.json['error'] as Map<String, dynamic>;
      expect(error['code'], 'SALARY_ACCESS_DENIED');
    } finally {
      await server.stop();
    }
  });

  test('weekly settlement returns the 7 columns and applies roundTo5', () async {
    final server = LocalHrApiServer(service, allowSalaryApiExport: true);
    final port = await server.start(port: 0, apiKey: apiKey);
    try {
      final rounded = await request(
        '/api/v1/attendance/reports/weekly-settlement'
        '?from=${dateText(from)}&to=${dateText(today)}'
        '&department=Operations&roundTo5=true',
        port: port,
        apiKeyHeader: apiKey,
      );

      expect(rounded.statusCode, 200);
      final data = rounded.json['data'] as Map<String, dynamic>;
      expect(data['fromDate'], dateText(from));
      expect(data['toDate'], dateText(today));
      expect(data['roundTo5'], isTrue);
      expect(data['items'], isA<List<dynamic>>());
      final items = data['items'] as List<dynamic>;
      expect(items.length, 1);
      final item = items.single as Map<String, dynamic>;

      for (final key in const [
        'staffId',
        'name',
        'department',
        'employmentType',
        'basicSalary',
        'workDays',
        'lateHours',
        'deductions',
        'additions',
        'loans',
        'netPayable',
      ]) {
        expect(item.containsKey(key), isTrue, reason: 'missing $key');
      }

      expect(item['staffId'], 'SYN-WS1');
      expect(item['workDays'], 1);
      expect((item['lateHours'] as num).toDouble(), closeTo(1.5, 0.001));
      expect((item['deductions'] as num).toDouble(), closeTo(120.0, 0.001));
      expect((item['additions'] as num).toDouble(), closeTo(187.5, 0.001));
      expect((item['loans'] as num).toDouble(), closeTo(200.0, 0.001));
      expect((item['netPayable'] as num).toDouble(), closeTo(2870.0, 0.001));
      expect(
        (data['totalNetPayable'] as num).toDouble(),
        closeTo(2870.0, 0.001),
      );

      final raw = await request(
        '/api/v1/attendance/reports/weekly-settlement'
        '?from=${dateText(from)}&to=${dateText(today)}'
        '&department=Operations&roundTo5=false',
        port: port,
        apiKeyHeader: apiKey,
      );
      expect(raw.statusCode, 200);
      final rawData = raw.json['data'] as Map<String, dynamic>;
      expect(rawData['roundTo5'], isFalse);
      final rawItems = rawData['items'] as List<dynamic>;
      final rawItem = rawItems.single as Map<String, dynamic>;
      expect(
        (rawItem['netPayable'] as num).toDouble(),
        closeTo(2867.5, 0.001),
      );
    } finally {
      await server.stop();
    }
  });

  test('server starts and stops cleanly with LAN access on and off', () async {
    final loopbackServer = LocalHrApiServer(
      service,
      allowLanAccess: false,
    );
    final loopbackPort = await loopbackServer.start(port: 0, apiKey: apiKey);
    expect(loopbackServer.isRunning, isTrue);
    expect(loopbackServer.boundPort, loopbackPort);
    await loopbackServer.stop();
    expect(loopbackServer.isRunning, isFalse);

    final lanServer = LocalHrApiServer(service, allowLanAccess: true);
    final lanPort = await lanServer.start(port: 0, apiKey: apiKey);
    expect(lanServer.isRunning, isTrue);
    expect(lanServer.allowLanAccess, isTrue);

    final health = await request('/api/v1/health', port: lanPort);
    expect(health.statusCode, 200);

    await lanServer.stop();
    expect(lanServer.isRunning, isFalse);
  });

  test('updateAllowSalaryApiExport toggles weekly settlement access dynamically', () async {
    final server = LocalHrApiServer(service, allowSalaryApiExport: false);
    final port = await server.start(port: 0, apiKey: apiKey);
    try {
      final denied = await request(
        '/api/v1/attendance/reports/weekly-settlement'
        '?from=${dateText(from)}&to=${dateText(today)}',
        port: port,
        apiKeyHeader: apiKey,
      );
      expect(denied.statusCode, 403);

      server.updateAllowSalaryApiExport(true);
      final allowed = await request(
        '/api/v1/attendance/reports/weekly-settlement'
        '?from=${dateText(from)}&to=${dateText(today)}',
        port: port,
        apiKeyHeader: apiKey,
      );
      expect(allowed.statusCode, 200);
    } finally {
      await server.stop();
    }
  });

  test('weekly employees receive 0 when workDays is 0 and prorated 6-day wage otherwise', () async {
    await addStaff(
      'SYN-W0',
      'Weekly Zero',
      'WeeklyDept',
      employmentType: 'weekly',
      basicSalary: 1000.0,
    );
    await addStaff(
      'SYN-W1',
      'Weekly One Day',
      'WeeklyDept',
      employmentType: 'weekly',
      basicSalary: 1000.0,
    );
    await addAttendance(staffId: 'SYN-W0', date: yesterday, status: 'absent');
    await addAttendance(staffId: 'SYN-W1', date: today, status: 'present');
    await addAttendance(staffId: 'SYN-W1', date: yesterday, status: 'absent');

    final server = LocalHrApiServer(service, allowSalaryApiExport: true);
    final port = await server.start(port: 0, apiKey: apiKey);
    try {
      final result = await request(
        '/api/v1/attendance/reports/weekly-settlement'
        '?from=${dateText(from)}&to=${dateText(today)}'
        '&department=WeeklyDept&roundTo5=false',
        port: port,
        apiKeyHeader: apiKey,
      );
      expect(result.statusCode, 200);
      final items = (result.json['data'] as Map<String, dynamic>)['items'] as List<dynamic>;
      final w0 = items.cast<Map<String, dynamic>>().firstWhere((e) => e['staffId'] == 'SYN-W0');
      final w1 = items.cast<Map<String, dynamic>>().firstWhere((e) => e['staffId'] == 'SYN-W1');

      expect(w0['workDays'], 0);
      expect((w0['netPayable'] as num).toDouble(), 0.0);

      expect(w1['workDays'], 1);
      expect((w1['deductions'] as num).toDouble(), 0.0);
      expect((w1['netPayable'] as num).toDouble(), closeTo(1000.0 / 6.0, 0.01));
    } finally {
      await server.stop();
    }
  });

  test('POST /api/v1/staff/advances creates an advance and enforces guards', () async {
    final disabledServer = LocalHrApiServer(service, allowSalaryApiExport: false);
    final disabledPort = await disabledServer.start(port: 0, apiKey: apiKey);
    try {
      final denied = await postRequest(
        '/api/v1/staff/advances',
        {'staffId': 'SYN-WS1', 'amount': 150.0},
        port: disabledPort,
        apiKeyHeader: apiKey,
      );
      expect(denied.statusCode, 403);
    } finally {
      await disabledServer.stop();
    }

    final server = LocalHrApiServer(service, allowSalaryApiExport: true);
    final port = await server.start(port: 0, apiKey: apiKey);
    try {
      final missing = await postRequest(
        '/api/v1/staff/advances',
        {'staffId': 'UNKNOWN', 'amount': 150.0},
        port: port,
        apiKeyHeader: apiKey,
      );
      expect(missing.statusCode, 404);

      final created = await postRequest(
        '/api/v1/staff/advances',
        {
          'staffId': 'SYN-WS1',
          'amount': 250.0,
          'requestDate': dateText(today),
          'notes': 'Advance from mohasseb',
        },
        port: port,
        apiKeyHeader: apiKey,
      );
      expect(created.statusCode, 201);
      final data = created.json['data'] as Map<String, dynamic>;
      expect(data['staffId'], 'SYN-WS1');
      expect((data['amount'] as num).toDouble(), 250.0);
      expect(data['status'], 'approved');

      final advances = await database.staffManagementDao.getAdvancesByStaff('SYN-WS1');
      expect(advances.any((a) => a.amount == 250.0 && a.reason == 'Advance from mohasseb'), isTrue);
    } finally {
      await server.stop();
    }
  });

  test('computes lateHours and totalLateMinutes from checkInTime when stored lateMinutes is 0', () async {
    await addStaff(
      'SYN-LATE',
      'Late Employee',
      'LateDept',
      employmentType: 'weekly',
      basicSalary: 1200.0,
    );
    await addAttendance(
      staffId: 'SYN-LATE',
      date: today,
      status: 'late',
      lateMinutes: 0,
      checkInTime: DateTime(today.year, today.month, today.day, 10, 0),
    );

    final server = LocalHrApiServer(service, allowSalaryApiExport: true);
    final port = await server.start(port: 0, apiKey: apiKey);
    try {
      final generalRes = await request(
        '/api/v1/attendance/reports/general'
        '?from=${dateText(today)}&to=${dateText(today)}&department=LateDept',
        port: port,
        apiKeyHeader: apiKey,
      );
      expect(generalRes.statusCode, 200);
      final generalEmp = ((generalRes.json['data'] as Map<String, dynamic>)['employees'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .single;
      expect(generalEmp['totalLateMinutes'], 60);

      final empRes = await request(
        '/api/v1/attendance/reports/employee/SYN-LATE'
        '?from=${dateText(today)}&to=${dateText(today)}',
        port: port,
        apiKeyHeader: apiKey,
      );
      expect(empRes.statusCode, 200);
      final empData = empRes.json['data'] as Map<String, dynamic>;
      expect((empData['summary'] as Map<String, dynamic>)['totalLateMinutes'], 60);
      final entry = (empData['entries'] as List<dynamic>).single as Map<String, dynamic>;
      expect(entry['lateMinutes'], 60);

      final settleRes = await request(
        '/api/v1/attendance/reports/weekly-settlement'
        '?from=${dateText(today)}&to=${dateText(today)}&department=LateDept',
        port: port,
        apiKeyHeader: apiKey,
      );
      expect(settleRes.statusCode, 200);
      final item = ((settleRes.json['data'] as Map<String, dynamic>)['items'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .single;
      expect((item['lateHours'] as num).toDouble(), closeTo(1.0, 0.001));
      expect((item['deductions'] as num).toDouble(), greaterThan(0.0));
    } finally {
      await server.stop();
    }
  });

  test('DELETE /api/v1/staff/advances/:id soft-deletes advance and updates settlement', () async {
    final disabledServer = LocalHrApiServer(service, allowSalaryApiExport: false);
    final disabledPort = await disabledServer.start(port: 0, apiKey: apiKey);
    try {
      final denied = await deleteRequest(
        '/api/v1/staff/advances/1',
        port: disabledPort,
        apiKeyHeader: apiKey,
      );
      expect(denied.statusCode, 403);
    } finally {
      await disabledServer.stop();
    }

    final server = LocalHrApiServer(service, allowSalaryApiExport: true);
    final port = await server.start(port: 0, apiKey: apiKey);
    try {
      final created = await postRequest(
        '/api/v1/staff/advances',
        {
          'staffId': 'SYN-WS1',
          'amount': 150.0,
          'requestDate': dateText(today),
          'reason': 'Temporary test advance',
        },
        port: port,
        apiKeyHeader: apiKey,
      );
      expect(created.statusCode, 201);
      final advanceId = (created.json['data'] as Map<String, dynamic>)['id'] as int;
      expect(advanceId, greaterThan(0));

      final missing = await deleteRequest(
        '/api/v1/staff/advances/999999',
        port: port,
        apiKeyHeader: apiKey,
      );
      expect(missing.statusCode, 404);

      final deleted = await deleteRequest(
        '/api/v1/staff/advances/$advanceId',
        port: port,
        apiKeyHeader: apiKey,
      );
      expect(deleted.statusCode, 200);
      expect((deleted.json['data'] as Map<String, dynamic>)['deleted'], isTrue);

      final remaining = await database.staffManagementDao.getAdvancesByStaff('SYN-WS1');
      expect(remaining.any((a) => a.id == advanceId), isFalse);

      final settleAfter = await request(
        '/api/v1/attendance/reports/weekly-settlement'
        '?from=${dateText(from)}&to=${dateText(today)}&department=Operations&roundTo5=false',
        port: port,
        apiKeyHeader: apiKey,
      );
      expect(settleAfter.statusCode, 200);
      final item = ((settleAfter.json['data'] as Map<String, dynamic>)['items'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .single;
      expect((item['loans'] as num).toDouble(), closeTo(200.0, 0.001));
    } finally {
      await server.stop();
    }
  });
}
