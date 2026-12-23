import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'attendance_report_service.dart';
import '../staff/staff_reports_center_service.dart';

class LocalHrApiServer {
  LocalHrApiServer(
    this._reportService, {
    Future<String> Function()? apiKeyProvider,
    StaffReportsCenterService? staffReportsService,
    this.allowSalaryApiExport = false,
    this.allowLanAccess = false,
  })  : _apiKeyProvider = apiKeyProvider,
        _staffReportsService = staffReportsService;

  static LocalHrApiServer? activeInstance;

  final AttendanceReportService _reportService;
  final Future<String> Function()? _apiKeyProvider;
  final StaffReportsCenterService? _staffReportsService;
  bool allowSalaryApiExport;

  /// When true the server binds to `0.0.0.0` (reachable from the LAN) instead
  /// of `127.0.0.1`. `X-API-Key` enforcement stays mandatory either way.
  bool allowLanAccess;

  HttpServer? _server;
  String _apiKey = '';
  DateTime? _startedAt;
  DateTime? _lastSnapshotAt;
  String? _lastSnapshotError;
  Future<void> _snapshotWrite = Future.value();

  bool get isRunning => _server != null;

  int? get boundPort => _server?.port;

  DateTime? get startedAt => _startedAt;

  DateTime? get lastSnapshotAt => _lastSnapshotAt;

  String? get lastSnapshotError => _lastSnapshotError;

  Future<int> start({
    int port = 47821,
    required String apiKey,
  }) async {
    if (port < 0 || port > 65535) {
      throw ArgumentError.value(port, 'port', 'must be between 0 and 65535');
    }

    final existing = _server;
    if (existing != null) {
      updateApiKey(apiKey);
      return existing.port;
    }

    final server = await HttpServer.bind(
      allowLanAccess ? InternetAddress.anyIPv4 : InternetAddress.loopbackIPv4,
      port,
    );
    _server = server;
    _startedAt = DateTime.now();
    activeInstance = this;
    updateApiKey(apiKey);
    server.listen(
      _handleRequest,
      onError: (Object error, StackTrace stackTrace) {
        _lastSnapshotError = 'HTTP server error: $error';
      },
    );
    return server.port;
  }

  Future<void> stop() async {
    final server = _server;
    if (server == null) return;
    _server = null;
    _startedAt = null;
    if (identical(activeInstance, this)) activeInstance = null;
    await server.close(force: true);
  }

  void updateApiKey(String apiKey) {
    _apiKey = apiKey.trim();
  }

  /// Updates the bind scope for the next [start]. A running server must be
  /// stopped and restarted to actually change the interface it listens on.
  void updateAllowLanAccess(bool value) {
    allowLanAccess = value;
  }

  void updateAllowSalaryApiExport(bool value) {
    allowSalaryApiExport = value;
  }

  Future<void> writeSnapshots(Directory outputDir) {
    final next = _snapshotWrite.then((_) => _writeSnapshots(outputDir));
    _snapshotWrite = next.catchError((Object _) {});
    return next;
  }

  Future<void> _writeSnapshots(Directory outputDir) async {
    try {
      await outputDir.create(recursive: true);
      final generatedAt = DateTime.now().toIso8601String();

      final employees = <Map<String, dynamic>>[];
      var page = 1;
      while (true) {
        final result = await _reportService.listEmployeesForApi(
          status: 'active',
          page: page,
          limit: 200,
        );
        employees.addAll(result.items);
        if (result.items.isEmpty || page >= result.totalPages) break;
        page++;
      }

      final today = await _reportService.generateTodayReport();
      final now = DateTime.now();
      final monthStart = DateTime(now.year, now.month, 1);
      final currentMonth = await _reportService.generateGeneralReport(
        from: monthStart,
        to: now,
      );

      final files = <String, Object>{
        'employees.json': {
          'generatedAt': generatedAt,
          'data': employees,
        },
        'today.json': today.toJson(),
        'current_month_general.json': currentMonth.toJson(),
        'meta.json': {
          'schemaVersion': '1.0.0',
          'generatedAt': generatedAt,
          'employeeCount': employees.length,
          'todayPresent': today.analytics.totalPresentDays,
          'todayAbsent': today.analytics.totalAbsentDays,
        },
      };

      for (final entry in files.entries) {
        final target = File(_filePath(outputDir, entry.key));
        final temporary = File('${target.path}.tmp');
        await temporary.writeAsString(jsonEncode(entry.value));
        if (await target.exists()) await target.delete();
        await temporary.rename(target.path);
      }

      _lastSnapshotAt = DateTime.now();
      _lastSnapshotError = null;
    } catch (error) {
      _lastSnapshotError = error.toString();
      for (final name in const [
        'employees.json',
        'today.json',
        'current_month_general.json',
        'meta.json',
      ]) {
        final temporary = File(_filePath(outputDir, '$name.tmp'));
        if (await temporary.exists()) await temporary.delete();
      }
      rethrow;
    }
  }

  String _filePath(Directory directory, String name) {
    final separator = Platform.pathSeparator;
    final base = directory.path.endsWith(separator)
        ? directory.path
        : '${directory.path}$separator';
    return '$base$name';
  }

  Future<void> _handleRequest(HttpRequest request) async {
    late final _ApiResponse response;
    try {
      response = await _dispatch(request);
    } catch (_) {
      response = _ApiResponse.internalError();
    }
    try {
      await _send(request, response);
    } catch (_) {}
  }

  Future<_ApiResponse> _dispatch(HttpRequest request) async {
    final path = request.uri.path;
    final query = request.uri.queryParameters;

    if (request.method != 'GET' &&
        request.method != 'POST' &&
        request.method != 'DELETE') {
      return _ApiResponse(
        405,
        {
          'error': {
            'code': 'METHOD_NOT_ALLOWED',
            'message': 'Only GET, POST, and DELETE requests are supported.',
          },
        },
        const {'Allow': 'GET, POST, DELETE'},
      );
    }

    if (request.method == 'GET' && path == '/api/v1/health') {
      var dbHealthy = true;
      try {
        // Lightweight DB probe so monitoring detects locked/closed SQLite files.
        await _reportService.listEmployeesForApi(limit: 1);
      } catch (_) {
        dbHealthy = false;
      }
      return _ApiResponse(
        dbHealthy ? 200 : 503,
        {
          'status': dbHealthy ? 'ok' : 'degraded',
          'service': 'madar-hr-api',
          'version': '1.0.0',
          'database': dbHealthy ? 'ok' : 'error',
          'lastSnapshotAt': _lastSnapshotAt?.toIso8601String(),
          'lastSnapshotError': _lastSnapshotError,
          'timestamp': DateTime.now().toIso8601String(),
        },
      );
    }

    if (path.startsWith('/api/v1/')) {
      if (!await _isAuthorized(request)) {
        return _ApiResponse(
          401,
          {
            'error': {
              'code': 'UNAUTHORIZED',
              'message': 'Valid API key required.',
            },
          },
        );
      }
    }

    if (request.method == 'POST') {
      if (path == '/api/v1/staff/advances') {
        if (!allowSalaryApiExport) {
          return _salaryAccessDenied();
        }
        return _handleCreateAdvance(request);
      }
      if (path == '/api/v1/staff/rewards') {
        if (!allowSalaryApiExport) {
          return _salaryAccessDenied();
        }
        return _handleCreateReward(request);
      }
      return _ApiResponse(
        405,
        {
          'error': {
            'code': 'METHOD_NOT_ALLOWED',
            'message': 'Only GET requests are supported for this endpoint.',
          },
        },
        const {'Allow': 'GET'},
      );
    }

    if (request.method == 'DELETE') {
      final segs = request.uri.pathSegments;
      if (segs.length == 5 &&
          segs[0] == 'api' &&
          segs[1] == 'v1' &&
          segs[2] == 'staff' &&
          (segs[3] == 'advances' || segs[3] == 'rewards') &&
          segs[4].isNotEmpty) {
        if (!allowSalaryApiExport) {
          return _salaryAccessDenied();
        }
        final isReward = segs[3] == 'rewards';
        final recordId = int.tryParse(segs[4]);
        if (recordId == null || recordId <= 0) {
          return _badRequest(
            isReward
                ? 'Valid numeric reward id is required.'
                : 'Valid numeric advance id is required.',
          );
        }
        final deleted = isReward
            ? await _reportService.deleteRewardFromApi(recordId)
            : await _reportService.deleteAdvanceFromApi(recordId);
        if (!deleted) {
          return _notFound(
            isReward
                ? 'Reward "$recordId" was not found.'
                : 'Advance "$recordId" was not found.',
          );
        }
        return _ApiResponse(200, {
          'data': {'id': recordId, 'deleted': true},
        });
      }
      return _ApiResponse(
        405,
        {
          'error': {
            'code': 'METHOD_NOT_ALLOWED',
            'message':
                'DELETE is only supported for /api/v1/staff/advances/:id and /api/v1/staff/rewards/:id.',
          },
        },
        const {'Allow': 'GET'},
      );
    }

    if (path == '/api/v1/employees') {
      final result = await _reportService.listEmployeesForApi(
        status: query['status'] ?? 'active',
        department: query['department'],
        page: int.tryParse(query['page'] ?? '1') ?? 1,
        limit: int.tryParse(query['limit'] ?? '50') ?? 50,
      );
      return _ApiResponse(200, {
        'data': result.items,
        'meta': {
          'page': result.page,
          'limit': result.limit,
          'total': result.total,
          'totalPages': result.totalPages,
        },
      });
    }

    if (path == '/api/v1/attendance/reports/today') {
      final report = await _reportService.generateTodayReport(
        department: query['department'],
      );
      return _ApiResponse(200, {'data': report.toJson()});
    }

    if (path == '/api/v1/attendance/reports/general') {
      final from = _parseIsoDate(query['from']);
      final to = _parseIsoDate(query['to']);
      if (from == null || to == null) {
        return _badRequest(
          'Valid from and to dates in YYYY-MM-DD format are required.',
        );
      }
      if (from.isAfter(to)) {
        return _badRequest('from date must not be after to date.');
      }
      final report = await _reportService.generateGeneralReport(
        from: from,
        to: to,
        department: query['department'],
        statusFilter: query['status'],
      );
      return _ApiResponse(200, {'data': report.toJson()});
    }

    if (path == '/api/v1/attendance/reports/weekly-settlement') {
      if (!allowSalaryApiExport) {
        return _salaryAccessDenied();
      }
      final now = DateTime.now();
      final from = query.containsKey('from') && query['from']!.isNotEmpty
          ? _parseIsoDate(query['from'])
          : _startOfWeek(now);
      final to = query.containsKey('to') && query['to']!.isNotEmpty
          ? _parseIsoDate(query['to'])
          : DateTime(now.year, now.month, now.day);
      if (from == null || to == null) {
        return _badRequest(
          'Valid from and to dates in YYYY-MM-DD format are required.',
        );
      }
      if (from.isAfter(to)) {
        return _badRequest('from date must not be after to date.');
      }
      final roundText = query['roundTo5']?.trim().toLowerCase();
      final roundTo5 = roundText != 'false' && roundText != '0';
      final report = await _reportService.generateWeeklySettlement(
        from: from,
        to: to,
        department: query['department'],
        roundTo5: roundTo5,
      );
      return _ApiResponse(200, {'data': report.toJson()});
    }

    if (path == '/api/v1/staff/rewards') {
      if (!allowSalaryApiExport) {
        return _salaryAccessDenied();
      }
      final now = DateTime.now();
      final from = query.containsKey('from') && query['from']!.isNotEmpty
          ? _parseIsoDate(query['from'])
          : DateTime(now.year, now.month, 1);
      final to = query.containsKey('to') && query['to']!.isNotEmpty
          ? _parseIsoDate(query['to'])
          : DateTime(now.year, now.month, now.day);
      if (from == null || to == null) {
        return _badRequest(
          'Valid from and to dates in YYYY-MM-DD format are required.',
        );
      }
      if (from.isAfter(to)) {
        return _badRequest('from date must not be after to date.');
      }
      final result = await _reportService.listRewardsForApi(
        from: from,
        to: to,
        staffId: query['staffId'],
        type: query['type'],
      );
      return _ApiResponse(200, {'data': result});
    }

    if (path == '/api/v1/staff/reports/summary') {
      final service = _staffReportsService;
      if (service == null) {
        return _notFound('Staff reports are not available.');
      }
      final parsed = _parseStaffReportQuery(query, requireStaffId: false);
      if (parsed.error != null) return _badRequest(parsed.error!);
      if ((parsed.type == StaffReportType.payroll || parsed.includeSalaries) &&
          !allowSalaryApiExport) {
        return _salaryAccessDenied();
      }
      final bundle = await service.generateReport(
        type: parsed.type!,
        filter: parsed.filter!,
        access: _staffReportAccess(parsed.includeSalaries, parsed.type!),
        includeEntries: parsed.includeEntries,
      );
      return _ApiResponse(200, {'data': bundle.toJson()});
    }

    final segments = request.uri.pathSegments;
    if (segments.length == 6 &&
        segments[0] == 'api' &&
        segments[1] == 'v1' &&
        segments[2] == 'staff' &&
        segments[3] == 'reports' &&
        segments[4] == 'employee' &&
        segments[5].isNotEmpty) {
      final service = _staffReportsService;
      if (service == null) {
        return _notFound('Staff reports are not available.');
      }
      final parsed = _parseStaffReportQuery(
        query,
        requireStaffId: false,
        forcedStaffId: Uri.decodeComponent(segments[5]),
      );
      if (parsed.error != null) return _badRequest(parsed.error!);
      if ((parsed.type == StaffReportType.payroll || parsed.includeSalaries) &&
          !allowSalaryApiExport) {
        return _salaryAccessDenied();
      }
      final bundle = await service.generateReportForEmployee(
        type: parsed.type!,
        filter: parsed.filter!,
        access: _staffReportAccess(parsed.includeSalaries, parsed.type!),
        includeEntries: true,
      );
      if (bundle == null) return _notFound('Employee not found.');
      return _ApiResponse(200, {'data': bundle.toJson()});
    }
    if (segments.length == 6 &&
        segments[0] == 'api' &&
        segments[1] == 'v1' &&
        segments[2] == 'attendance' &&
        segments[3] == 'reports' &&
        segments[4] == 'employee' &&
        segments[5].isNotEmpty) {
      final now = DateTime.now();
      final from = query.containsKey('from') && query['from']!.isNotEmpty
          ? _parseIsoDate(query['from'])
          : DateTime(now.year, now.month, 1);
      final to = query.containsKey('to') && query['to']!.isNotEmpty
          ? _parseIsoDate(query['to'])
          : DateTime(now.year, now.month, now.day);
      if (from == null || to == null) {
        return _badRequest(
          'Valid from and to dates in YYYY-MM-DD format are required.',
        );
      }
      if (from.isAfter(to)) {
        return _badRequest('from date must not be after to date.');
      }
      final report = await _reportService.generateEmployeeReport(
        staffId: segments[5],
        from: from,
        to: to,
      );
      if (report == null) return _notFound('Employee not found.');
      return _ApiResponse(200, {'data': report.toJson()});
    }

    return _notFound('Endpoint not found.');
  }

  Future<bool> _isAuthorized(HttpRequest request) async {
    final expected = await _currentApiKey();
    if (expected.isEmpty) return false;

    final supplied = <String>[];
    final headerKey = request.headers.value('x-api-key');
    if (headerKey != null && headerKey.trim().isNotEmpty) {
      supplied.add(headerKey.trim());
    }
    final authorization = request.headers.value('authorization');
    if (authorization != null) {
      final parts = authorization.split(' ');
      if (parts.length == 2 &&
          parts[0].toLowerCase() == 'bearer' &&
          parts[1].trim().isNotEmpty) {
        supplied.add(parts[1].trim());
      }
    }
    if (supplied.isEmpty) return false;

    var matched = 0;
    for (final candidate in supplied) {
      if (_constantTimeEquals(candidate, expected)) matched = 1;
    }
    return matched == 1;
  }

  Future<String> _currentApiKey() async {
    final provider = _apiKeyProvider;
    if (provider != null) {
      try {
        final provided = await provider();
        if (provided.trim().isNotEmpty) return provided.trim();
      } catch (_) {}
    }
    return _apiKey;
  }

  bool _constantTimeEquals(String a, String b) {
    final maxLength = a.length > b.length ? a.length : b.length;
    var difference = a.length ^ b.length;
    for (var index = 0; index < maxLength; index++) {
      final left = index < a.length ? a.codeUnitAt(index) : 0;
      final right = index < b.length ? b.codeUnitAt(index) : 0;
      difference |= left ^ right;
    }
    return difference == 0;
  }

  StaffReportAccess _staffReportAccess(
    bool includeSalaries,
    StaffReportType type,
  ) => StaffReportAccess(
    canViewSalaries:
        allowSalaryApiExport &&
        (includeSalaries || type == StaffReportType.payroll),
    canExport: true,
  );

  _ApiResponse _salaryAccessDenied() => _ApiResponse(
        403,
        {
          'error': {
            'code': 'SALARY_ACCESS_DENIED',
            'message': 'Salary export is not enabled for this API instance.',
          },
        },
      );

  _StaffReportQuery _parseStaffReportQuery(
    Map<String, String> query, {
    required bool requireStaffId,
    String? forcedStaffId,
  }) {
    final now = DateTime.now();
    final from = query.containsKey('from') && query['from']!.isNotEmpty
        ? _parseIsoDate(query['from'])
        : DateTime(now.year, now.month, 1);
    final to = query.containsKey('to') && query['to']!.isNotEmpty
        ? _parseIsoDate(query['to'])
        : DateTime(now.year, now.month, now.day);
    if (from == null || to == null) {
      return _StaffReportQuery(
        error: 'Valid from and to dates in YYYY-MM-DD format are required.',
      );
    }
    if (from.isAfter(to)) {
      return _StaffReportQuery(error: 'from date must not be after to date.');
    }

    final typeText = (query['type'] ?? 'comprehensive').trim().toLowerCase();
    StaffReportType? type;
    for (final candidate in StaffReportType.values) {
      if (candidate.name == typeText) {
        type = candidate;
        break;
      }
    }
    if (type == null) {
      return _StaffReportQuery(
        error:
            'Invalid report type. Expected one of: '
            '${StaffReportType.values.map((item) => item.name).join(', ')}.',
      );
    }

    final staffId =
        forcedStaffId ??
        (query['staffId'] == null || query['staffId']!.trim().isEmpty
            ? null
            : query['staffId']!.trim());
    if (requireStaffId && staffId == null) {
      return _StaffReportQuery(error: 'staffId is required.');
    }

    final scope =
        staffId != null ? StaffReportScope.singleEmployee : StaffReportScope.allEmployees;
    final sortAscending = (query['sortDirection'] ?? 'asc').toLowerCase() != 'desc';
    return _StaffReportQuery(
      type: type,
      filter: StaffReportFilter(
        from: from,
        to: to,
        scope: scope,
        staffId: staffId,
        department: query['department'],
        position: query['position'],
        employeeStatus: query['status'],
        searchQuery: query['search'],
        sortBy: query['sortBy'],
        sortAscending: sortAscending,
      ),
      includeEntries:
          query['includeEntries'] == 'true' || query['includeEntries'] == '1',
      includeSalaries:
          query['include_salaries'] == 'true' ||
          query['include_salaries'] == '1',
    );
  }

  DateTime _startOfWeek(DateTime value) {
    final day = DateTime(value.year, value.month, value.day);
    // DateTime.weekday: Monday = 1 ... Sunday = 7. Start the week on Sunday.
    final daysSinceSunday = day.weekday % 7;
    return day.subtract(Duration(days: daysSinceSunday));
  }

  DateTime? _parseIsoDate(String? value) {
    if (value == null) return null;
    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(value);
    if (match == null) return null;
    final year = int.tryParse(match.group(1)!);
    final month = int.tryParse(match.group(2)!);
    final day = int.tryParse(match.group(3)!);
    if (year == null || month == null || day == null) return null;
    try {
      final date = DateTime(year, month, day);
      if (date.year == year && date.month == month && date.day == day) {
        return date;
      }
    } catch (_) {}
    return null;
  }

  _ApiResponse _badRequest(String message) => _ApiResponse(
        400,
        {
          'error': {
            'code': 'BAD_REQUEST',
            'message': message,
          },
        },
      );

  _ApiResponse _notFound(String message) => _ApiResponse(
        404,
        {
          'error': {
            'code': 'NOT_FOUND',
            'message': message,
          },
        },
      );

  Future<(Map<String, dynamic>?, _ApiResponse?)> _readJsonBody(
    HttpRequest request,
  ) async {
    final chunks = <int>[];
    var totalBytes = 0;
    await for (final chunk in request) {
      totalBytes += chunk.length;
      if (totalBytes > 65536) {
        return (null, _badRequest('Request body is too large.'));
      }
      chunks.addAll(chunk);
    }
    String rawBody;
    try {
      rawBody = utf8.decode(chunks, allowMalformed: false).trim();
    } catch (_) {
      return (null, _badRequest('Request body must be valid UTF-8 JSON.'));
    }
    if (rawBody.isEmpty) {
      return (null, _badRequest('JSON request body is required.'));
    }
    Object? decoded;
    try {
      decoded = jsonDecode(rawBody);
    } catch (_) {
      return (null, _badRequest('Invalid JSON body.'));
    }
    if (decoded is! Map<String, dynamic>) {
      return (null, _badRequest('JSON object body is required.'));
    }
    return (decoded, null);
  }

  Future<_ApiResponse> _handleCreateAdvance(HttpRequest request) async {
    final (decoded, errorResponse) = await _readJsonBody(request);
    if (errorResponse != null) return errorResponse;
    final body = decoded!;

    final staffId = (body['staffId'] as String?)?.trim() ?? '';
    if (staffId.isEmpty) {
      return _badRequest('staffId is required.');
    }
    final rawAmount = body['amount'];
    final amount = rawAmount is num ? rawAmount.toDouble() : null;
    if (amount == null || !amount.isFinite || amount <= 0) {
      return _badRequest('amount must be a positive number.');
    }

    DateTime? requestDate;
    final rawDate = body['requestDate'] as String?;
    if (rawDate != null && rawDate.trim().isNotEmpty) {
      requestDate = _parseIsoDate(rawDate.trim());
      if (requestDate == null) {
        return _badRequest('requestDate must be in YYYY-MM-DD format.');
      }
    }

    final rawStatus =
        ((body['status'] as String?)?.trim() ?? 'approved').toLowerCase();
    const allowedStatuses = <String>{'pending', 'approved', 'paid'};
    if (!allowedStatuses.contains(rawStatus)) {
      return _badRequest(
        'status must be one of: pending, approved, paid.',
      );
    }

    final notes = (body['reason'] ?? body['notes']) as String?;
    final created = await _reportService.createAdvanceFromApi(
      staffId: staffId,
      amount: amount,
      requestDate: requestDate,
      status: rawStatus,
      notes: notes,
    );
    if (created == null) {
      return _notFound('Staff member "$staffId" was not found.');
    }
    return _ApiResponse(201, {'data': created});
  }

  Future<_ApiResponse> _handleCreateReward(HttpRequest request) async {
    final (decoded, errorResponse) = await _readJsonBody(request);
    if (errorResponse != null) return errorResponse;
    final body = decoded!;

    final staffId = (body['staffId'] as String?)?.trim() ?? '';
    if (staffId.isEmpty) {
      return _badRequest('staffId is required.');
    }
    final title = (body['title'] as String?)?.trim() ?? '';
    if (title.isEmpty || title.length > 150) {
      return _badRequest(
        'title is required and must be at most 150 characters.',
      );
    }
    final rawAmount = body['amount'];
    final amount = rawAmount is num ? rawAmount.toDouble() : null;
    if (amount == null || !amount.isFinite || amount <= 0) {
      return _badRequest('amount must be a positive number.');
    }

    DateTime? effectiveDate;
    final rawDate = (body['effectiveDate'] ?? body['date']) as String?;
    if (rawDate != null && rawDate.trim().isNotEmpty) {
      effectiveDate = _parseIsoDate(rawDate.trim());
      if (effectiveDate == null) {
        return _badRequest('effectiveDate must be in YYYY-MM-DD format.');
      }
    }

    final rawType = ((body['type'] as String?)?.trim() ?? 'reward')
        .toLowerCase();
    if (rawType != 'reward' && rawType != 'penalty') {
      return _badRequest('type must be reward or penalty.');
    }

    final rawCategory =
        ((body['category'] as String?)?.trim() ?? 'bonus').toLowerCase();
    const allowedCategories = <String>{
      'bonus',
      'allowance',
      'performance',
      'attendance',
      'penalty',
      'damage',
      'behavior',
    };
    if (!allowedCategories.contains(rawCategory)) {
      return _badRequest(
        'category must be one of: bonus, allowance, performance, attendance, penalty, damage, behavior.',
      );
    }

    final notes = (body['notes'] ?? body['reason']) as String?;
    final created = await _reportService.createRewardFromApi(
      staffId: staffId,
      title: title,
      amount: amount,
      effectiveDate: effectiveDate,
      category: rawCategory,
      type: rawType,
      notes: notes,
    );
    if (created == null) {
      return _notFound('Staff member "$staffId" was not found.');
    }
    return _ApiResponse(201, {'data': created});
  }

  Future<void> _send(HttpRequest request, _ApiResponse response) async {
    final outgoing = request.response..statusCode = response.statusCode;
    outgoing.headers.contentType = ContentType(
      'application',
      'json',
      charset: 'utf-8',
    );
    outgoing.headers.set('Cache-Control', 'no-store');
    outgoing.headers.set('X-Content-Type-Options', 'nosniff');
    response.headers.forEach(outgoing.headers.set);
    outgoing.write(jsonEncode(response.body));
    await outgoing.close();
  }
}

class _StaffReportQuery {
  const _StaffReportQuery({
    this.type,
    this.filter,
    this.includeEntries = false,
    this.includeSalaries = false,
    this.error,
  });

  final StaffReportType? type;
  final StaffReportFilter? filter;
  final bool includeEntries;
  final bool includeSalaries;
  final String? error;
}

class _ApiResponse {
  const _ApiResponse(
    this.statusCode,
    this.body, [
    this.headers = const <String, String>{},
  ]);

  factory _ApiResponse.internalError() => const _ApiResponse(
        500,
        {
          'error': {
            'code': 'INTERNAL_ERROR',
            'message': 'Internal server error.',
          },
        },
      );

  final int statusCode;
  final Object body;
  final Map<String, String> headers;
}
