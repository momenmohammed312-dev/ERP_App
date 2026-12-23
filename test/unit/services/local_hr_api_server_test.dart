import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pos_offline_desktop/core/database/app_database.dart';
import 'package:pos_offline_desktop/services/attendance/attendance_report_service.dart';
import 'package:pos_offline_desktop/services/attendance/local_hr_api_server.dart';

class _ApiResult {
  const _ApiResult(this.statusCode, this.headers, this.json);

  final int statusCode;
  final HttpHeaders headers;
  final Map<String, dynamic> json;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (MethodCall methodCall) async => '.',
      );

  const apiKey = 'synthetic-test-key-0123456789abcdef';

  late AppDatabase database;
  late AttendanceReportService service;
  late LocalHrApiServer server;
  late HttpClient client;
  late int port;
  Directory? snapshotDir;

  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final monthStart = DateTime(now.year, now.month, 1);

  String dateText(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  Future<void> addStaff(
    String staffId,
    String name,
    String department,
    String position,
  ) {
    final createdAt = DateTime(2026, 3, 1);
    return database.staffManagementDao.addStaff(
      StaffTableCompanion.insert(
        staffId: staffId,
        name: name,
        department: Value(department),
        position: position,
        employmentType: 'full_time',
        basicSalary: 1000.0,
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
    double? workingHours,
  }) {
    final createdAt = DateTime(2026, 3, 1);
    return database.staffManagementDao.addAttendance(
      AttendanceTableCompanion.insert(
        staffId: staffId,
        date: date,
        status: status,
        workingHours: Value(workingHours),
        createdAt: createdAt,
        updatedAt: createdAt,
      ),
    );
  }

  Future<_ApiResult> request(
    String path, {
    String method = 'GET',
    String? apiKeyHeader,
    String? bearerToken,
    int? portOverride,
  }) async {
    final uri = Uri.parse('http://127.0.0.1:${portOverride ?? port}$path');
    final outgoing = await client.openUrl(method, uri);
    if (apiKeyHeader != null) {
      outgoing.headers.set('X-API-Key', apiKeyHeader);
    }
    if (bearerToken != null) {
      outgoing.headers.set('Authorization', 'Bearer $bearerToken');
    }
    if (method != 'GET') outgoing.contentLength = 0;

    final incoming = await outgoing.close();
    final body = await utf8.decoder.bind(incoming).join();
    return _ApiResult(
      incoming.statusCode,
      incoming.headers,
      body.isEmpty ? <String, dynamic>{} : jsonDecode(body) as Map<String, dynamic>,
    );
  }

  void expectApiError(
    _ApiResult result,
    int statusCode,
    String code,
  ) {
    expect(result.statusCode, statusCode);
    final error = result.json['error'] as Map<String, dynamic>;
    expect(error['code'], code);
    expect(error['message'], isA<String>());
  }

  setUp(() async {
    HttpOverrides.global = null;
    database = AppDatabase(NativeDatabase.memory());
    service = AttendanceReportService(database.staffManagementDao);

    await addStaff('SYN-001', 'Test Employee One', 'Operations', 'Operator');
    await addStaff('SYN-002', 'Test Employee Two', 'Operations', 'Packer');
    await addAttendance(
      staffId: 'SYN-001',
      date: today,
      status: 'present',
      workingHours: 8.0,
    );
    await addAttendance(staffId: 'SYN-002', date: today, status: 'absent');

    client = HttpClient();
    server = LocalHrApiServer(service);
    port = await server.start(port: 0, apiKey: apiKey);
  });

  tearDown(() async {
    client.close();
    await server.stop();
    if (snapshotDir != null && await snapshotDir!.exists()) {
      await snapshotDir!.delete(recursive: true);
      snapshotDir = null;
    }
    await database.close();
  });

  test('health endpoint verifies DB readiness and reports snapshot timestamp without auth',
      () async {
    snapshotDir = await Directory.systemTemp.createTemp('madar_hr_health_');
    await server.writeSnapshots(snapshotDir!);

    final result = await request('/api/v1/health');

    expect(result.statusCode, 200);
    expect(result.json['status'], 'ok');
    expect(result.json['service'], 'madar-hr-api');
    expect(result.json['version'], '1.0.0');
    expect(result.json['database'], 'ok');
    expect(result.json['lastSnapshotAt'], isA<String>());
    expect(result.json['lastSnapshotError'], isNull);
    expect(result.json['timestamp'], isA<String>());
    expect(result.json.containsKey(apiKey), isFalse);
    expect(
      result.headers.value('content-type'),
      contains('application/json'),
    );
    expect(result.headers.value('cache-control'), 'no-store');
    expect(result.headers.value('x-content-type-options'), 'nosniff');
  });

  test('health endpoint returns 503 degraded when database connection fails',
      () async {
    await database.close();

    final result = await request('/api/v1/health');

    expect(result.statusCode, 503);
    expect(result.json['status'], 'degraded');
    expect(result.json['database'], 'error');
  });

  test('employees endpoint requires auth and supports both key headers',
      () async {
    expectApiError(
      await request('/api/v1/employees'),
      401,
      'UNAUTHORIZED',
    );

    final byHeader = await request(
      '/api/v1/employees?page=1&limit=1',
      apiKeyHeader: apiKey,
    );
    expect(byHeader.statusCode, 200);
    expect(byHeader.json['data'], isA<List<dynamic>>());
    expect((byHeader.json['data'] as List<dynamic>).length, 1);
    final meta = byHeader.json['meta'] as Map<String, dynamic>;
    expect(meta['page'], 1);
    expect(meta['limit'], 1);
    expect(meta['total'], 2);
    expect(meta['totalPages'], 2);

    final byBearer = await request(
      '/api/v1/employees',
      bearerToken: apiKey,
    );
    expect(byBearer.statusCode, 200);
    expect((byBearer.json['data'] as List<dynamic>).length, 2);
  });

  test('non-GET methods are rejected with Allow header', () async {
    final result = await request(
      '/api/v1/employees',
      method: 'POST',
      apiKeyHeader: apiKey,
    );

    expectApiError(result, 405, 'METHOD_NOT_ALLOWED');
    expect(result.headers.value('allow'), 'GET');
  });

  test('unknown endpoints return 404', () async {
    final result = await request(
      '/api/v1/does-not-exist',
      apiKeyHeader: apiKey,
    );

    expectApiError(result, 404, 'NOT_FOUND');
    expect(result.json['error']['message'], 'Endpoint not found.');
  });

  test('today report includes analytics and employee rows', () async {
    final result = await request(
      '/api/v1/attendance/reports/today',
      apiKeyHeader: apiKey,
    );

    expect(result.statusCode, 200);
    final data = result.json['data'] as Map<String, dynamic>;
    expect(data['analytics'], isA<Map<String, dynamic>>());
    expect(data['employees'], isA<List<dynamic>>());
    expect((data['employees'] as List<dynamic>).length, 2);
    expect(data['analytics']['totalPresentDays'], 1);
    expect(data['analytics']['totalAbsentDays'], 1);
  });

  test('general report validates dates strictly', () async {
    final from = dateText(monthStart);
    final to = dateText(today);

    final valid = await request(
      '/api/v1/attendance/reports/general?from=$from&to=$to',
      apiKeyHeader: apiKey,
    );
    expect(valid.statusCode, 200);
    final data = valid.json['data'] as Map<String, dynamic>;
    expect(data['fromDate'], from);
    expect(data['toDate'], to);
    expect(data['employees'], isA<List<dynamic>>());

    expectApiError(
      await request(
        '/api/v1/attendance/reports/general?from=$from',
        apiKeyHeader: apiKey,
      ),
      400,
      'BAD_REQUEST',
    );
    expectApiError(
      await request(
        '/api/v1/attendance/reports/general?from=2026-02-30&to=$to',
        apiKeyHeader: apiKey,
      ),
      400,
      'BAD_REQUEST',
    );
    expectApiError(
      await request(
        '/api/v1/attendance/reports/general?from=$to&to=$from',
        apiKeyHeader: apiKey,
      ),
      400,
      'BAD_REQUEST',
    );
  });

  test('employee report returns 200 for known staff and 404 otherwise',
      () async {
    final from = dateText(monthStart);
    final to = dateText(today);

    final valid = await request(
      '/api/v1/attendance/reports/employee/SYN-001?from=$from&to=$to',
      apiKeyHeader: apiKey,
    );
    expect(valid.statusCode, 200);
    final data = valid.json['data'] as Map<String, dynamic>;
    final summary = data['summary'] as Map<String, dynamic>;
    expect(summary['staffId'], 'SYN-001');
    expect(data['entries'], isA<List<dynamic>>());

    expectApiError(
      await request(
        '/api/v1/attendance/reports/employee/SYN-999?from=$from&to=$to',
        apiKeyHeader: apiKey,
      ),
      404,
      'NOT_FOUND',
    );
    expectApiError(
      await request(
        '/api/v1/attendance/reports/employee/SYN-001?from=bad-date&to=$to',
        apiKeyHeader: apiKey,
      ),
      400,
      'BAD_REQUEST',
    );
  });

  test('apiKeyProvider changes take effect immediately', () async {
    var currentKey = 'provider-key-one';
    final dynamicServer = LocalHrApiServer(
      service,
      apiKeyProvider: () async => currentKey,
    );
    final dynamicPort = await dynamicServer.start(
      port: 0,
      apiKey: 'stale-static-key',
    );

    try {
      expectApiError(
        await request(
          '/api/v1/employees',
          apiKeyHeader: 'stale-static-key',
          portOverride: dynamicPort,
        ),
        401,
        'UNAUTHORIZED',
      );
      expect(
        (await request(
          '/api/v1/employees',
          apiKeyHeader: currentKey,
          portOverride: dynamicPort,
        )).statusCode,
        200,
      );

      currentKey = 'provider-key-two';
      expectApiError(
        await request(
          '/api/v1/employees',
          apiKeyHeader: 'provider-key-one',
          portOverride: dynamicPort,
        ),
        401,
        'UNAUTHORIZED',
      );
      expect(
        (await request(
          '/api/v1/employees',
          apiKeyHeader: currentKey,
          portOverride: dynamicPort,
        )).statusCode,
        200,
      );
    } finally {
      await dynamicServer.stop();
    }
  });

  test('writeSnapshots writes four valid JSON files', () async {
    snapshotDir = await Directory.systemTemp.createTemp(
      'madar-local-hr-api-test-',
    );

    await server.writeSnapshots(snapshotDir!);

    expect(server.isRunning, isTrue);
    expect(server.boundPort, port);
    expect(server.startedAt, isNotNull);
    expect(server.lastSnapshotAt, isNotNull);
    expect(server.lastSnapshotError, isNull);

    const names = [
      'employees.json',
      'today.json',
      'current_month_general.json',
      'meta.json',
    ];
    final decoded = <String, Map<String, dynamic>>{};
    for (final name in names) {
      final file = File('${snapshotDir!.path}${Platform.pathSeparator}$name');
      expect(file.existsSync(), isTrue, reason: '$name was not written');
      decoded[name] = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      expect(
        File('${file.path}.tmp').existsSync(),
        isFalse,
        reason: '$name.tmp was not renamed',
      );
    }

    final employees = decoded['employees.json']!['data'] as List<dynamic>;
    expect(employees.length, 2);
    final meta = decoded['meta.json']!;
    expect(meta['schemaVersion'], '1.0.0');
    expect(meta['employeeCount'], 2);
    expect(meta['todayPresent'], 1);
    expect(meta['todayAbsent'], 1);

    final todayReport = decoded['today.json']!;
    final todayAnalytics = todayReport['analytics'] as Map<String, dynamic>;
    expect(todayAnalytics['totalPresentDays'], 1);
    expect(todayAnalytics['totalAbsentDays'], 1);

    await snapshotDir!.delete(recursive: true);
    snapshotDir = null;
  });
}
