import 'dart:io' show Directory, File;
import 'dart:typed_data';

import 'package:excel/excel.dart' as xl;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData, rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:pos_offline_desktop/core/config/app_features.dart';
import 'package:pos_offline_desktop/core/provider/app_database_provider.dart';
import 'package:pos_offline_desktop/core/services/settings_service.dart';
import 'package:pos_offline_desktop/core/theme/madar_colors.dart';
import 'package:pos_offline_desktop/services/attendance/attendance_report_service.dart';
import 'package:pos_offline_desktop/services/attendance/local_hr_api_server.dart';
import 'package:pos_offline_desktop/services/staff/staff_reports_center_service.dart';
import 'package:pos_offline_desktop/ui/staff/widgets/staff_pdf_preview_dialog.dart';

const _presets = <String>['اليوم', 'هذا الأسبوع', 'هذا الشهر', 'فترة مخصصة'];

/// Selectable columns for General Attendance PDF & Excel exports.
enum GeneralExportColumn {
  staffId('الكود', 1.4),
  staffName('الاسم', 2.2),
  department('القسم', 1.4),
  presentDays('الحضور', 1.0),
  absentDays('الغياب', 1.0),
  lateDays('التأخير', 1.0),
  lateMinutes('دقائق التأخير', 1.0),
  leaveDays('الإجازة', 1.0),
  excusedDays('الإذن', 1.0),
  workingHours('ساعات العمل', 1.0),
  overtimeHours('الإضافي', 1.0),
  attendanceRate('الالتزام %', 1.0);

  const GeneralExportColumn(this.label, this.pdfFlex);
  final String label;
  final double pdfFlex;

  static List<GeneralExportColumn> get defaultPdfColumns =>
      values.where((c) => c != GeneralExportColumn.lateMinutes).toList();

  String pdfCell(EmployeeAttendanceSummary e) {
    switch (this) {
      case GeneralExportColumn.staffId:
        return e.staffId;
      case GeneralExportColumn.staffName:
        return e.staffName;
      case GeneralExportColumn.department:
        return e.department ?? '-';
      case GeneralExportColumn.presentDays:
        return '${e.presentDays}';
      case GeneralExportColumn.absentDays:
        return '${e.absentDays}';
      case GeneralExportColumn.lateDays:
        return '${e.lateDays}/${e.totalLateMinutes}';
      case GeneralExportColumn.lateMinutes:
        return '${e.totalLateMinutes}';
      case GeneralExportColumn.leaveDays:
        return '${e.leaveDays}';
      case GeneralExportColumn.excusedDays:
        return '${e.excusedDays}';
      case GeneralExportColumn.workingHours:
        return e.totalWorkingHours.toStringAsFixed(1);
      case GeneralExportColumn.overtimeHours:
        return e.totalOvertimeHours.toStringAsFixed(1);
      case GeneralExportColumn.attendanceRate:
        return '${e.attendanceRatePercent.toStringAsFixed(1)}%';
    }
  }

  Object excelCell(EmployeeAttendanceSummary e) {
    switch (this) {
      case GeneralExportColumn.staffId:
        return e.staffId;
      case GeneralExportColumn.staffName:
        return e.staffName;
      case GeneralExportColumn.department:
        return e.department ?? '';
      case GeneralExportColumn.presentDays:
        return e.presentDays;
      case GeneralExportColumn.absentDays:
        return e.absentDays;
      case GeneralExportColumn.lateDays:
        return e.lateDays;
      case GeneralExportColumn.lateMinutes:
        return e.totalLateMinutes;
      case GeneralExportColumn.leaveDays:
        return e.leaveDays;
      case GeneralExportColumn.excusedDays:
        return e.excusedDays;
      case GeneralExportColumn.workingHours:
        return e.totalWorkingHours;
      case GeneralExportColumn.overtimeHours:
        return e.totalOvertimeHours;
      case GeneralExportColumn.attendanceRate:
        return e.attendanceRatePercent;
    }
  }
}
const _statusFilters = <String>[
  'الكل',
  'present',
  'late',
  'absent',
  'leave',
  'excused',
];
const _apiEndpoints = <String>[
  '/api/v1/health',
  '/api/v1/employees',
  '/api/v1/attendance/reports/today',
  '/api/v1/attendance/reports/general',
  '/api/v1/attendance/reports/weekly-settlement',
  '/api/v1/attendance/reports/employee/{staffId}',
];

class AttendanceReportsPage extends ConsumerStatefulWidget {
  const AttendanceReportsPage({super.key});

  static Future<({pw.Font base, pw.Font bold})> _loadPdfFonts({
    pw.Font? fontOverride,
  }) async {
    if (fontOverride != null) {
      return (base: fontOverride, bold: fontOverride);
    }
    pw.Font? loaded;
    try {
      final data = await rootBundle.load(
        'assets/fonts/NotoNaskhArabic-Regular.ttf',
      );
      if (data.lengthInBytes > 100) loaded = pw.Font.ttf(data);
    } catch (_) {}
    final fallback = pw.Font.helvetica();
    return (base: loaded ?? fallback, bold: loaded ?? fallback);
  }

  static String _formatPdfTime(DateTime? value) {
    if (value == null) return '-';
    return '${value.hour.toString().padLeft(2, '0')}:'
        '${value.minute.toString().padLeft(2, '0')}';
  }

  /// Generates RTL Arabic PDF bytes for the general attendance report.
  /// Leaves Arabic text in logical order because `pw.TextDirection.rtl`
  /// already invokes the `pdf` package's Arabic shaping + BiDi pass.
  static Future<Uint8List> buildGeneralAttendancePdfBytes(
    GeneralAttendanceReport report, {
    pw.Font? fontOverride,
    PdfPageFormat? pageFormat,
    List<GeneralExportColumn>? selectedColumns,
  }) async {
    final fonts = await _loadPdfFonts(fontOverride: fontOverride);
    final document = pw.Document();
    final columns = (selectedColumns == null || selectedColumns.isEmpty)
        ? GeneralExportColumn.defaultPdfColumns
        : selectedColumns;
    final reversedCols = columns.reversed.toList();
    final reversedHeaders = reversedCols.map((c) => c.label).toList();
    final rows = report.employees
        .map(
          (employee) => reversedCols.map((c) => c.pdfCell(employee)).toList(),
        )
        .toList();
    final columnWidths = <int, pw.TableColumnWidth>{
      for (var i = 0; i < reversedCols.length; i++)
        i: pw.FlexColumnWidth(reversedCols[i].pdfFlex),
    };

    document.addPage(
      pw.MultiPage(
        pageFormat: pageFormat ?? PdfPageFormat.a4.landscape,
        textDirection: pw.TextDirection.rtl,
        theme: pw.ThemeData.withFont(base: fonts.base, bold: fonts.bold),
        margin: const pw.EdgeInsets.all(16),
        build: (context) => [
          pw.Center(
            child: pw.Text(
              'تقرير الحضور والانصراف العام',
              textDirection: pw.TextDirection.rtl,
              style: pw.TextStyle(font: fonts.bold, fontSize: 16),
            ),
          ),
          pw.SizedBox(height: 6),
          pw.Text(
            'من ${report.fromDate} إلى ${report.toDate}',
            textDirection: pw.TextDirection.rtl,
            style: pw.TextStyle(font: fonts.base, fontSize: 10),
          ),
          pw.SizedBox(height: 10),
          pw.TableHelper.fromTextArray(
            headers: reversedHeaders,
            data: rows,
            border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
            tableWidth: pw.TableWidth.max,
            columnWidths: columnWidths,
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
            headerStyle: pw.TextStyle(font: fonts.bold, fontSize: 7.5),
            cellStyle: pw.TextStyle(font: fonts.base, fontSize: 7.5),
            cellPadding: const pw.EdgeInsets.symmetric(
              horizontal: 3,
              vertical: 2,
            ),
            headerDirection: pw.TextDirection.rtl,
            tableDirection: pw.TextDirection.rtl,
            headerAlignment: pw.Alignment.center,
            cellAlignment: pw.Alignment.center,
          ),
        ],
      ),
    );
    return document.save();
  }

  /// Generates RTL Arabic PDF bytes for an individual employee attendance report.
  static Future<Uint8List> buildIndividualAttendancePdfBytes(
    EmployeeAttendanceReport report, {
    pw.Font? fontOverride,
    PdfPageFormat? pageFormat,
  }) async {
    final fonts = await _loadPdfFonts(fontOverride: fontOverride);
    final summary = report.summary;
    final document = pw.Document();
    const logicalHeaders = <String>[
      'التاريخ',
      'الحضور',
      'الانصراف',
      'الحالة',
      'ساعات العمل',
      'التأخير (د)',
      'الإضافي (س)',
      'الإذن (س)',
      'المصدر',
      'ملاحظات',
    ];
    final reversedHeaders = logicalHeaders.reversed.toList();
    final rows = report.entries
        .map(
          (entry) => <String>[
            entry.date,
            _formatPdfTime(entry.checkInTime),
            _formatPdfTime(entry.checkOutTime),
            entry.status,
            entry.workingHours.toStringAsFixed(1),
            '${entry.lateMinutes}',
            entry.overtimeHours.toStringAsFixed(1),
            entry.permissionHours.toStringAsFixed(1),
            entry.source ?? '-',
            entry.notes ?? '-',
          ].reversed.toList(),
        )
        .toList();
    final columnWidths = <int, pw.TableColumnWidth>{
      for (var i = 0; i < reversedHeaders.length; i++)
        i: pw.FlexColumnWidth(
          reversedHeaders[i] == 'ملاحظات'
              ? 1.8
              : (reversedHeaders[i] == 'التاريخ' ? 1.3 : 1.0),
        ),
    };

    document.addPage(
      pw.MultiPage(
        pageFormat: pageFormat ?? PdfPageFormat.a4.landscape,
        textDirection: pw.TextDirection.rtl,
        theme: pw.ThemeData.withFont(base: fonts.base, bold: fonts.bold),
        margin: const pw.EdgeInsets.all(16),
        build: (context) => [
          pw.Center(
            child: pw.Text(
              'تقرير حضور موظف: ${summary.staffName} (${summary.staffId})',
              textDirection: pw.TextDirection.rtl,
              style: pw.TextStyle(font: fonts.bold, fontSize: 15),
            ),
          ),
          pw.SizedBox(height: 6),
          pw.Text(
            'من ${report.fromDate} إلى ${report.toDate} — '
            'الحضور ${summary.presentDays} / الغياب ${summary.absentDays} / '
            'التأخير ${summary.lateDays} / الالتزام '
            '${summary.attendanceRatePercent.toStringAsFixed(1)}%',
            textDirection: pw.TextDirection.rtl,
            style: pw.TextStyle(font: fonts.base, fontSize: 10),
          ),
          pw.SizedBox(height: 10),
          pw.TableHelper.fromTextArray(
            headers: reversedHeaders,
            data: rows,
            border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
            tableWidth: pw.TableWidth.max,
            columnWidths: columnWidths,
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
            headerStyle: pw.TextStyle(font: fonts.bold, fontSize: 8),
            cellStyle: pw.TextStyle(font: fonts.base, fontSize: 8),
            cellPadding: const pw.EdgeInsets.symmetric(
              horizontal: 3,
              vertical: 2,
            ),
            headerDirection: pw.TextDirection.rtl,
            tableDirection: pw.TextDirection.rtl,
            headerAlignment: pw.Alignment.center,
            cellAlignment: pw.Alignment.center,
          ),
        ],
      ),
    );
    return document.save();
  }

  @override
  ConsumerState<AttendanceReportsPage> createState() =>
      _AttendanceReportsPageState();
}

class _AttendanceReportsPageState extends ConsumerState<AttendanceReportsPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late final AttendanceReportService _service;

  bool _loading = true;
  bool _individualLoading = false;
  String? _error;
  int _presetIndex = 0;
  DateTimeRange? _customRange;
  String _department = 'الكل';
  String _statusFilter = 'الكل';
  List<String> _departments = const <String>[];
  List<Map<String, dynamic>> _employees = const <Map<String, dynamic>>[];
  String? _selectedStaffId;
  GeneralAttendanceReport? _general;
  EmployeeAttendanceReport? _individual;
  final Set<GeneralExportColumn> _selectedExportColumns =
      GeneralExportColumn.values.toSet();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _service = AttendanceReportService(
      ref.read(appDatabaseProvider).staffManagementDao,
    );
    _loadAll();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  DateTimeRange _currentRange() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    switch (_presetIndex) {
      case 1:
        final start = today.subtract(Duration(days: now.weekday - 1));
        return DateTimeRange(start: start, end: today);
      case 2:
        return DateTimeRange(start: DateTime(now.year, now.month, 1), end: today);
      case 3:
        final range = _customRange;
        if (range != null) {
          return range.start.isAfter(range.end)
              ? DateTimeRange(start: range.end, end: range.start)
              : range;
        }
        return DateTimeRange(start: today, end: today);
      default:
        return DateTimeRange(start: today, end: today);
    }
  }

  Future<void> _loadAll() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final range = _currentRange();
      final results = await Future.wait<Object>([
        _service.generateGeneralReport(
          from: range.start,
          to: range.end,
          department: _department == 'الكل' ? null : _department,
          statusFilter: _statusFilter == 'الكل' ? null : _statusFilter,
        ),
        _service.listDepartments(),
        _service.listEmployeesForApi(status: 'all', limit: 200),
      ]);
      if (!mounted) return;
      final employeeItems =
          (results[2] as ({
                List<Map<String, dynamic>> items,
                int total,
                int page,
                int limit,
                int totalPages,
              }))
              .items;
      setState(() {
        _general = results[0] as GeneralAttendanceReport;
        _departments = results[1] as List<String>;
        _employees = employeeItems;
        _selectedStaffId ??= employeeItems.isEmpty
            ? null
            : employeeItems.first['staffId'] as String?;
      });
      await _loadIndividual();
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadIndividual() async {
    final staffId = _selectedStaffId;
    if (staffId == null) {
      if (mounted) setState(() => _individual = null);
      return;
    }
    if (!mounted) return;
    setState(() => _individualLoading = true);
    try {
      final range = _currentRange();
      final report = await _service.generateEmployeeReport(
        staffId: staffId,
        from: range.start,
        to: range.end,
      );
      if (mounted) setState(() => _individual = report);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _individualLoading = false);
    }
  }

  Future<void> _selectPreset(int index) async {
    if (index == 3) {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final picked = await showDateRangePicker(
        context: context,
        firstDate: DateTime(now.year - 2),
        lastDate: DateTime(now.year + 1),
        initialDateRange: _customRange ?? _currentRange(),
      );
      if (picked == null || !mounted) return;
      setState(() {
        _presetIndex = 3;
        _customRange = picked;
      });
    } else {
      setState(() => _presetIndex = index);
    }
    await _loadAll();
  }

  void _openEmployeeReport(String staffId) {
    setState(() => _selectedStaffId = staffId);
    _tabController.animateTo(1);
    _loadIndividual();
  }

  void _showMessage(String message) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: context.bgCanvas,
        appBar: AppBar(
          backgroundColor: context.bgCard,
          foregroundColor: context.textPrimary,
          surfaceTintColor: context.bgCard,
          elevation: 0,
          title: const Text('تقارير الحضور والانصراف'),
          actions: [
            TextButton.icon(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => const LocalHrApiSettingsDialog(),
              ),
              icon: const Icon(Icons.api_rounded),
              label: const Text('إعدادات الـ API المحلي'),
              style: TextButton.styleFrom(foregroundColor: context.primaryColor),
            ),
          ],
          bottom: TabBar(
            controller: _tabController,
            labelColor: context.primaryColor,
            unselectedLabelColor: context.textSecondary,
            indicatorColor: context.primaryColor,
            dividerColor: context.borderColor,
            tabs: const [
              Tab(text: 'التقرير العام'),
              Tab(text: 'تقرير موظف فردي'),
            ],
          ),
        ),
        body: TabBarView(
          controller: _tabController,
          children: [_buildGeneralTab(), _buildIndividualTab()],
        ),
      ),
    );
  }

  Widget _buildGeneralTab() {
    if (_loading) {
      return Center(child: CircularProgressIndicator(color: context.primaryColor));
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            'تعذر تحميل التقرير: $_error',
            textAlign: TextAlign.center,
            style: TextStyle(color: context.textPrimary),
          ),
        ),
      );
    }
    final report = _general;
    if (report == null) {
      return Center(
        child: Text('لا توجد بيانات', style: TextStyle(color: context.textSecondary)),
      );
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildFilterPanel(includeDepartmentAndStatus: true),
          const SizedBox(height: 12),
          _buildExportButtons(
            onPdf: _exportGeneralPdf,
            onExcel: _exportGeneralExcel,
            onCustomizeColumns: _openExportColumnsDialog,
          ),
          const SizedBox(height: 12),
          _buildSectionTitle('تحليلات الحضور والالتزام'),
          const SizedBox(height: 8),
          _buildGeneralKpis(report.analytics),
          const SizedBox(height: 12),
          _buildHighlights(report.analytics),
          const SizedBox(height: 12),
          _buildSectionTitle('ملخص الموظفين'),
          const SizedBox(height: 8),
          _buildEmployeesTable(report.employees),
        ],
      ),
    );
  }

  Widget _buildIndividualTab() {
    if (_individualLoading && _individual == null) {
      return Center(child: CircularProgressIndicator(color: context.primaryColor));
    }
    final employees = _employees;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildFilterPanel(includeDepartmentAndStatus: false),
          const SizedBox(height: 12),
          _buildExportButtons(
            onPdf: _exportIndividualPdf,
            onExcel: _exportIndividualExcel,
          ),
          const SizedBox(height: 12),
          _buildSectionTitle('ملخص الموظف'),
          const SizedBox(height: 8),
          _buildIndividualKpis(_individual?.summary),
          const SizedBox(height: 12),
          _buildSectionTitle('سجل الحضور اليومي'),
          const SizedBox(height: 8),
          _buildEntriesTable(_individual?.entries ?? const <AttendanceDayEntry>[]),
        ],
      ),
    );
  }

  Widget _buildFilterPanel({required bool includeDepartmentAndStatus}) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.bgCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var index = 0; index < _presets.length; index++)
                ChoiceChip(
                  label: Text(_presets[index]),
                  selected: _presetIndex == index,
                  onSelected: (_) => _selectPreset(index),
                  backgroundColor: context.bgSurface,
                  selectedColor: context.primaryContainer,
                  labelStyle: TextStyle(
                    color: _presetIndex == index
                        ? context.primaryColor
                        : context.textSecondary,
                  ),
                  side: BorderSide(color: context.borderColor),
                ),
            ],
          ),
          if (includeDepartmentAndStatus) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 220,
                  child: DropdownButtonFormField<String>(
                    initialValue: _departmentValue(),
                    decoration: _inputDecoration('القسم'),
                    items: [
                      for (final department in <String>['الكل', ..._departments])
                        DropdownMenuItem(value: department, child: Text(department)),
                    ],
                    onChanged: (value) {
                      setState(() => _department = value ?? 'الكل');
                      _loadAll();
                    },
                  ),
                ),
                SizedBox(
                  width: 220,
                  child: DropdownButtonFormField<String>(
                    initialValue: _statusValue(),
                    decoration: _inputDecoration('الحالة'),
                    items: [
                      for (final status in _statusFilters)
                        DropdownMenuItem(value: status, child: Text(status)),
                    ],
                    onChanged: (value) {
                      setState(() => _statusFilter = value ?? 'الكل');
                      _loadAll();
                    },
                  ),
                ),
                Text(
                  'الفترة: ${_formatRange(_currentRange())}',
                  style: TextStyle(color: context.textSecondary, fontSize: 12),
                ),
              ],
            ),
          ] else ...[
            const SizedBox(height: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: DropdownButtonFormField<String>(
                initialValue: _selectedStaffId,
                isExpanded: true,
                decoration: _inputDecoration('الموظف'),
                items: [
                  for (final employee in _employees)
                    DropdownMenuItem<String>(
                      value: employee['staffId'] as String,
                      child: Text(
                        '${employee['name'] ?? ''} (${employee['staffId'] ?? ''})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (value) {
                  setState(() => _selectedStaffId = value);
                  _loadIndividual();
                },
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'الفترة: ${_formatRange(_currentRange())}',
              style: TextStyle(color: context.textSecondary, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }

  InputDecoration _inputDecoration(String label) => InputDecoration(
    labelText: label,
    filled: true,
    fillColor: context.bgSurface,
    labelStyle: TextStyle(color: context.textSecondary),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: context.borderColor),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: context.borderColor),
    ),
  );

  String _departmentValue() =>
      <String>['الكل', ..._departments].contains(_department)
          ? _department
          : 'الكل';

  String _statusValue() =>
      _statusFilters.contains(_statusFilter) ? _statusFilter : 'الكل';

  String _formatRange(DateTimeRange range) {
    String format(DateTime value) =>
        '${value.year.toString().padLeft(4, '0')}-'
        '${value.month.toString().padLeft(2, '0')}-'
        '${value.day.toString().padLeft(2, '0')}';
    return '${format(range.start)} — ${format(range.end)}';
  }

  Widget _buildExportButtons({
    required Future<void> Function() onPdf,
    required Future<void> Function() onExcel,
    VoidCallback? onCustomizeColumns,
  }) {
    final style = ElevatedButton.styleFrom(
      backgroundColor: context.primaryContainer,
      foregroundColor: context.primaryColor,
      side: BorderSide(color: context.borderColor),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    );
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        ElevatedButton.icon(
          onPressed: onPdf,
          icon: const Icon(Icons.picture_as_pdf_outlined),
          label: const Text('تصدير PDF'),
          style: style,
        ),
        ElevatedButton.icon(
          onPressed: onExcel,
          icon: const Icon(Icons.grid_on_outlined),
          label: const Text('تصدير Excel'),
          style: style,
        ),
        if (onCustomizeColumns != null)
          ElevatedButton.icon(
            onPressed: onCustomizeColumns,
            icon: const Icon(Icons.view_column_outlined),
            label: Text(
              'تخصيص الأعمدة (${_selectedExportColumns.length}/${GeneralExportColumn.values.length})',
            ),
            style: style,
          ),
      ],
    );
  }

  Widget _buildSectionTitle(String title) => Text(
    title,
    style: TextStyle(
      color: context.textPrimary,
      fontSize: 15,
      fontWeight: FontWeight.bold,
    ),
  );

  Widget _buildGeneralKpis(AttendanceAnalytics analytics) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        _kpiCard('الموظفون النشطون', '${analytics.totalActiveStaff}'),
        _kpiCard('إجمالي أيام الحضور', '${analytics.totalPresentDays}'),
        _kpiCard('إجمالي أيام الغياب', '${analytics.totalAbsentDays}'),
        _kpiCard(
          'أيام التأخير',
          '${analytics.totalLateDays} (${analytics.totalLateMinutes} د)',
        ),
        _kpiCard(
          'إجمالي ساعات العمل',
          analytics.totalWorkingHours.toStringAsFixed(1),
        ),
        _kpiCard(
          'ساعات العمل الإضافي',
          analytics.totalOvertimeHours.toStringAsFixed(1),
        ),
        _kpiCard(
          'متوسط نسبة الحضور',
          '${analytics.averageAttendanceRatePercent.toStringAsFixed(1)}%',
        ),
      ],
    );
  }

  Widget _buildIndividualKpis(EmployeeAttendanceSummary? summary) {
    if (summary == null) {
      return Text(
        'اختر موظفاً لعرض ملخصه',
        style: TextStyle(color: context.textSecondary),
      );
    }
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        _kpiCard('الحضور', '${summary.presentDays}'),
        _kpiCard('التأخير', '${summary.lateDays}'),
        _kpiCard('الغياب', '${summary.absentDays}'),
        _kpiCard('الإجازات', '${summary.leaveDays}'),
        _kpiCard('الإذن', '${summary.excusedDays}'),
        _kpiCard('ساعات العمل', summary.totalWorkingHours.toStringAsFixed(1)),
        _kpiCard('الإضافي', summary.totalOvertimeHours.toStringAsFixed(1)),
        _kpiCard('دقائق التأخير', '${summary.totalLateMinutes}'),
        _kpiCard(
          'نسبة الالتزام',
          '${summary.attendanceRatePercent.toStringAsFixed(1)}%',
        ),
      ],
    );
  }

  Widget _kpiCard(String label, String value) => Container(
    constraints: const BoxConstraints(minWidth: 150, maxWidth: 230),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: context.bgCard,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: context.borderColor),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(color: context.textSecondary, fontSize: 12)),
        const SizedBox(height: 6),
        Text(
          value,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: context.primaryColor,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    ),
  );

  Widget _buildHighlights(AttendanceAnalytics analytics) {
    final cards = <Widget>[];
    if (analytics.topCompliantEmployees.isNotEmpty) {
      cards.add(
        _rankingCard(
          'أكثر الموظفين التزاماً',
          analytics.topCompliantEmployees,
          '%',
        ),
      );
    }
    if (analytics.mostLateEmployees.isNotEmpty) {
      cards.add(
        _rankingCard('الأكثر تأخيراً', analytics.mostLateEmployees, ' د'),
      );
    }
    if (analytics.mostAbsentEmployees.isNotEmpty) {
      cards.add(
        _rankingCard('الأكثر غياباً', analytics.mostAbsentEmployees, ' يوم'),
      );
    }
    if (cards.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: cards,
    );
  }

  Widget _rankingCard(
    String title,
    List<AttendanceRankingItem> items,
    String unit,
  ) => Container(
    width: 300,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: context.bgCard,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: context.borderColor),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            color: context.textPrimary,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 6),
        ...items.take(3).map(
          (item) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Text(
              '${item.staffName} — ${item.value.toStringAsFixed(1)}$unit',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: context.textSecondary, fontSize: 12),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _buildEmployeesTable(List<EmployeeAttendanceSummary> employees) {
    return Container(
      decoration: BoxDecoration(
        color: context.bgCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.borderColor),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          showCheckboxColumn: false,
          headingRowColor: WidgetStateProperty.all(context.bgSurface),
          headingTextStyle: TextStyle(
            color: context.textSecondary,
            fontWeight: FontWeight.bold,
            fontSize: 12,
          ),
          dataTextStyle: TextStyle(color: context.textPrimary, fontSize: 12),
          columnSpacing: 12,
          columns: const [
            DataColumn(label: Text('الكود')),
            DataColumn(label: Text('الاسم')),
            DataColumn(label: Text('القسم')),
            DataColumn(label: Text('الحضور')),
            DataColumn(label: Text('الغياب')),
            DataColumn(label: Text('التأخير')),
            DataColumn(label: Text('الإجازة')),
            DataColumn(label: Text('الإذن')),
            DataColumn(label: Text('ساعات العمل')),
            DataColumn(label: Text('الإضافي')),
            DataColumn(label: Text('نسبة الالتزام %')),
          ],
          rows: [
            for (final employee in employees)
              DataRow(
                onSelectChanged: (_) => _openEmployeeReport(employee.staffId),
                cells: [
                  DataCell(Text(employee.staffId)),
                  DataCell(Text(employee.staffName)),
                  DataCell(Text(employee.department ?? '-')),
                  DataCell(Text('${employee.presentDays}')),
                  DataCell(Text('${employee.absentDays}')),
                  DataCell(
                    Text('${employee.lateDays} يوم / ${employee.totalLateMinutes} د'),
                  ),
                  DataCell(Text('${employee.leaveDays}')),
                  DataCell(Text('${employee.excusedDays}')),
                  DataCell(Text(employee.totalWorkingHours.toStringAsFixed(1))),
                  DataCell(Text(employee.totalOvertimeHours.toStringAsFixed(1))),
                  DataCell(
                    Text('${employee.attendanceRatePercent.toStringAsFixed(1)}%'),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildEntriesTable(List<AttendanceDayEntry> entries) {
    return Container(
      decoration: BoxDecoration(
        color: context.bgCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.borderColor),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowColor: WidgetStateProperty.all(context.bgSurface),
          headingTextStyle: TextStyle(
            color: context.textSecondary,
            fontWeight: FontWeight.bold,
            fontSize: 12,
          ),
          dataTextStyle: TextStyle(color: context.textPrimary, fontSize: 12),
          columnSpacing: 12,
          columns: const [
            DataColumn(label: Text('التاريخ')),
            DataColumn(label: Text('الحضور')),
            DataColumn(label: Text('الانصراف')),
            DataColumn(label: Text('الحالة')),
            DataColumn(label: Text('ساعات العمل')),
            DataColumn(label: Text('التأخير (د)')),
            DataColumn(label: Text('الإضافي (س)')),
            DataColumn(label: Text('الإذن (س)')),
            DataColumn(label: Text('المصدر')),
            DataColumn(label: Text('ملاحظات')),
          ],
          rows: [
            for (final entry in entries)
              DataRow(
                cells: [
                  DataCell(Text(entry.date)),
                  DataCell(Text(_formatTime(entry.checkInTime))),
                  DataCell(Text(_formatTime(entry.checkOutTime))),
                  DataCell(_statusChip(entry.status)),
                  DataCell(Text(entry.workingHours.toStringAsFixed(1))),
                  DataCell(Text('${entry.lateMinutes}')),
                  DataCell(Text(entry.overtimeHours.toStringAsFixed(1))),
                  DataCell(Text(entry.permissionHours.toStringAsFixed(1))),
                  DataCell(Text(entry.source ?? '-')),
                  DataCell(Text(entry.notes ?? '-')),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _statusChip(String status) {
    final color = _statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status,
        style: TextStyle(color: color, fontSize: 11),
      ),
    );
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'present':
        return MadarColors.success;
      case 'late':
      case 'excused_late':
        return MadarColors.warning;
      case 'absent':
        return MadarColors.error;
      case 'leave':
        return MadarColors.info;
      case 'excused':
        return context.primaryColor;
      default:
        return context.textSecondary;
    }
  }

  String _formatTime(DateTime? value) {
    if (value == null) return '-';
    return '${value.hour.toString().padLeft(2, '0')}:'
        '${value.minute.toString().padLeft(2, '0')}';
  }

  List<GeneralExportColumn> get _orderedSelectedExportColumns =>
      GeneralExportColumn.values
          .where(_selectedExportColumns.contains)
          .toList();

  Future<void> _openExportColumnsDialog() async {
    final draft = Set<GeneralExportColumn>.from(_selectedExportColumns);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            backgroundColor: context.bgCard,
            title: Text(
              'اختيار أعمدة التصدير (PDF / Excel)',
              style: TextStyle(color: context.textPrimary),
            ),
            content: SizedBox(
              width: 360,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final col in GeneralExportColumn.values)
                      CheckboxListTile(
                        dense: true,
                        value: draft.contains(col),
                        title: Text(
                          col.label,
                          style: TextStyle(color: context.textPrimary),
                        ),
                        onChanged: (checked) {
                          setDialogState(() {
                            if (checked == true) {
                              draft.add(col);
                            } else if (draft.length > 1) {
                              draft.remove(col);
                            }
                          });
                        },
                      ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => setDialogState(
                  () => draft.addAll(GeneralExportColumn.values),
                ),
                child: const Text('تحديد الكل'),
              ),
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('إلغاء'),
              ),
              ElevatedButton(
                onPressed: () {
                  setState(() {
                    _selectedExportColumns
                      ..clear()
                      ..addAll(draft);
                  });
                  Navigator.of(dialogContext).pop();
                },
                child: const Text('حفظ'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _exportGeneralPdf() async {
    final report = _general;
    if (report == null) return;
    final selected = _orderedSelectedExportColumns;
    try {
      await StaffPdfPreviewDialog.show(
        context,
        title: 'معاينة تقرير الحضور والانصراف العام',
        fileName: 'attendance_general_${_fileStamp()}.pdf',
        initialPageFormat: PdfPageFormat.a4.landscape,
        buildPdf: (format) =>
            AttendanceReportsPage.buildGeneralAttendancePdfBytes(
              report,
              pageFormat: format,
              selectedColumns: selected,
            ),
      );
    } catch (error) {
      _showMessage('تعذر معاينة PDF: $error');
    }
  }

  Future<void> _exportIndividualPdf() async {
    final report = _individual;
    if (report == null) return;
    try {
      await StaffPdfPreviewDialog.show(
        context,
        title: 'معاينة تقرير حضور: ${report.summary.staffName}',
        fileName:
            'attendance_${report.summary.staffId}_${_fileStamp()}.pdf',
        initialPageFormat: PdfPageFormat.a4.landscape,
        buildPdf: (format) =>
            AttendanceReportsPage.buildIndividualAttendancePdfBytes(
              report,
              pageFormat: format,
            ),
      );
    } catch (error) {
      _showMessage('تعذر معاينة PDF: $error');
    }
  }

  Future<void> _exportGeneralExcel() async {
    final report = _general;
    if (report == null) return;
    final columns = _orderedSelectedExportColumns;
    final excel = xl.Excel.createExcel();
    final sheet = excel['Sheet1'];
    for (var index = 0; index < columns.length; index++) {
      sheet
          .cell(xl.CellIndex.indexByColumnRow(columnIndex: index, rowIndex: 0))
          .value = xl.TextCellValue(columns[index].label);
    }
    for (var row = 0; row < report.employees.length; row++) {
      final employee = report.employees[row];
      for (var column = 0; column < columns.length; column++) {
        final value = columns[column].excelCell(employee);
        sheet
            .cell(
              xl.CellIndex.indexByColumnRow(
                columnIndex: column,
                rowIndex: row + 1,
              ),
            )
            .value = value is num
            ? xl.DoubleCellValue(value.toDouble())
            : xl.TextCellValue(value.toString());
      }
    }
    await _saveExcel(excel, 'attendance_general_${_fileStamp()}.xlsx');
  }

  Future<void> _exportIndividualExcel() async {
    final report = _individual;
    if (report == null) return;
    final excel = xl.Excel.createExcel();
    final sheet = excel['Sheet1'];
    final headers = [
      'التاريخ',
      'الحضور',
      'الانصراف',
      'الحالة',
      'ساعات العمل',
      'التأخير (د)',
      'الإضافي (س)',
      'الإذن (س)',
      'المصدر',
      'ملاحظات',
    ];
    for (var index = 0; index < headers.length; index++) {
      sheet
          .cell(xl.CellIndex.indexByColumnRow(columnIndex: index, rowIndex: 0))
          .value = xl.TextCellValue(headers[index]);
    }
    for (var row = 0; row < report.entries.length; row++) {
      final entry = report.entries[row];
      final values = <Object>[
        entry.date,
        _formatTime(entry.checkInTime),
        _formatTime(entry.checkOutTime),
        entry.status,
        entry.workingHours,
        entry.lateMinutes,
        entry.overtimeHours,
        entry.permissionHours,
        entry.source ?? '',
        entry.notes ?? '',
      ];
      for (var column = 0; column < values.length; column++) {
        final value = values[column];
        sheet
            .cell(
              xl.CellIndex.indexByColumnRow(
                columnIndex: column,
                rowIndex: row + 1,
              ),
            )
            .value = value is num
            ? xl.DoubleCellValue(value.toDouble())
            : xl.TextCellValue(value.toString());
      }
    }
    await _saveExcel(
      excel,
      'attendance_${report.summary.staffId}_${_fileStamp()}.xlsx',
    );
  }

  String _fileStamp() {
    final now = DateTime.now();
    return '${now.year.toString().padLeft(4, '0')}'
        '${now.month.toString().padLeft(2, '0')}'
        '${now.day.toString().padLeft(2, '0')}_'
        '${now.hour.toString().padLeft(2, '0')}'
        '${now.minute.toString().padLeft(2, '0')}'
        '${now.second.toString().padLeft(2, '0')}';
  }

  Future<void> _saveExcel(xl.Excel excel, String fileName) async {
    try {
      final bytes = excel.save();
      if (bytes == null) throw const FormatException('Excel export returned no data');
      String? outputPath;
      try {
        outputPath = await FilePicker.platform.saveFile(
          dialogTitle: 'حفظ تقرير الحضور',
          fileName: fileName,
          type: FileType.custom,
          allowedExtensions: ['xlsx'],
        );
      } catch (_) {}
      outputPath ??= path.join(
        (await getApplicationDocumentsDirectory()).path,
        fileName,
      );
      await File(outputPath).writeAsBytes(bytes);
      _showMessage('تم تصدير التقرير: $fileName');
    } catch (error) {
      _showMessage('تعذر تصدير Excel: $error');
    }
  }
}

class LocalHrApiSettingsDialog extends ConsumerStatefulWidget {
  const LocalHrApiSettingsDialog({super.key});

  @override
  ConsumerState<LocalHrApiSettingsDialog> createState() =>
      _LocalHrApiSettingsDialogState();
}

class _LocalHrApiSettingsDialogState
    extends ConsumerState<LocalHrApiSettingsDialog> {
  final TextEditingController _portController = TextEditingController(
    text: '47821',
  );
  bool _enabled = false;
  bool _allowLan = false;
  bool _allowSalaryExport = false;
  bool _showKey = false;
  bool _busy = false;
  String _apiKey = '';
  String? _snapshotDir;
  LocalHrApiServer? _server;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _portController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final results = await Future.wait<Object?>([
      SettingsService.isLocalHrApiEnabled(),
      SettingsService.getLocalHrApiPort(),
      SettingsService.getOrCreateLocalHrApiKey(),
      SettingsService.getLocalHrSnapshotDir(),
      SettingsService.isLocalHrApiAllowLan(),
      SettingsService.isLocalHrApiAllowSalaryExport(
        defaultValue: AppFeatures.isHrOnly,
      ),
    ]);
    if (!mounted) return;
    setState(() {
      _enabled = results[0] as bool;
      _portController.text = '${results[1] as int}';
      _apiKey = results[2] as String;
      _snapshotDir = results[3] as String?;
      _allowLan = results[4] as bool;
      _allowSalaryExport = results[5] as bool;
    });
  }

  LocalHrApiServer _serverInstance() {
    final active = LocalHrApiServer.activeInstance;
    if (active != null) return active;
    final db = ref.read(appDatabaseProvider);
    return _server ??= LocalHrApiServer(
      AttendanceReportService(db.staffManagementDao),
      apiKeyProvider: SettingsService.getOrCreateLocalHrApiKey,
      staffReportsService: StaffReportsCenterService(db),
      allowSalaryApiExport: _allowSalaryExport,
      allowLanAccess: _allowLan,
    );
  }

  void _showMessage(String message) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _toggleEnabled(bool value) async {
    setState(() => _busy = true);
    try {
      final port = int.tryParse(_portController.text.trim()) ?? 47821;
      await SettingsService.setLocalHrApiPort(port);
      await SettingsService.setLocalHrApiEnabled(value);
      if (value) {
        final key = await SettingsService.getOrCreateLocalHrApiKey();
        final server = _serverInstance()
          ..updateAllowLanAccess(_allowLan)
          ..updateAllowSalaryApiExport(_allowSalaryExport);
        await server.start(port: port, apiKey: key);
        if (!mounted) return;
        setState(() => _apiKey = key);
      } else {
        await (LocalHrApiServer.activeInstance ?? _server)?.stop();
      }
      if (mounted) setState(() => _enabled = value);
    } catch (error) {
      _showMessage('تعذر تغيير حالة الـ API: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleLan(bool value) async {
    setState(() => _busy = true);
    try {
      await SettingsService.setLocalHrApiAllowLan(value);
      final server = LocalHrApiServer.activeInstance ?? _server;
      final port = int.tryParse(_portController.text.trim()) ?? 47821;
      if (server != null && server.isRunning) {
        final key = await SettingsService.getOrCreateLocalHrApiKey();
        await server.stop();
        server.updateAllowLanAccess(value);
        await server.start(port: port, apiKey: key);
      } else {
        server?.updateAllowLanAccess(value);
      }
      if (mounted) setState(() => _allowLan = value);
    } catch (error) {
      _showMessage('تعذر تغيير إعداد الشبكة المحلية: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleSalaryExport(bool value) async {
    setState(() => _busy = true);
    try {
      await SettingsService.setLocalHrApiAllowSalaryExport(value);
      final server = LocalHrApiServer.activeInstance ?? _server;
      server?.updateAllowSalaryApiExport(value);
      if (mounted) setState(() => _allowSalaryExport = value);
    } catch (error) {
      _showMessage('تعذر تغيير إعداد تصدير الرواتب: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _regenerateKey() async {
    setState(() => _busy = true);
    try {
      final newKey = await SettingsService.regenerateLocalHrApiKey();
      LocalHrApiServer.activeInstance?.updateApiKey(newKey);
      _server?.updateApiKey(newKey);
      if (mounted) setState(() => _apiKey = newKey);
      _showMessage('تم إعادة توليد مفتاح الـ API');
    } catch (error) {
      _showMessage('تعذر إعادة توليد المفتاح: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickSnapshotDir() async {
    try {
      final selected = await FilePicker.platform.getDirectoryPath(
        dialogTitle: 'اختيار مجلد Snapshot',
      );
      if (selected == null || !mounted) return;
      await SettingsService.setLocalHrSnapshotDir(selected);
      if (mounted) setState(() => _snapshotDir = selected);
    } catch (error) {
      _showMessage('تعذر اختيار المجلد: $error');
    }
  }

  Future<void> _exportSnapshot() async {
    setState(() => _busy = true);
    try {
      var directory = _snapshotDir;
      if (directory == null || directory.trim().isEmpty) {
        final selected = await FilePicker.platform.getDirectoryPath(
          dialogTitle: 'اختيار مجلد Snapshot',
        );
        if (selected == null) return;
        await SettingsService.setLocalHrSnapshotDir(selected);
        directory = selected;
        if (mounted) setState(() => _snapshotDir = selected);
      }
      await _serverInstance().writeSnapshots(Directory(directory));
      _showMessage('تم تصدير Snapshot بنجاح');
    } catch (error) {
      _showMessage('تعذر تصدير Snapshot: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final runningServer = LocalHrApiServer.activeInstance;
    final running = runningServer?.isRunning == true;
    final boundPort = runningServer?.boundPort;
    final lanActive = runningServer?.allowLanAccess ?? _allowLan;
    final host = lanActive ? '0.0.0.0' : '127.0.0.1';
    return Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        backgroundColor: context.bgCard,
        title: Text(
          'إعدادات الـ API المحلي',
          style: TextStyle(color: context.textPrimary),
        ),
        content: SizedBox(
          width: 600,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: running
                        ? MadarColors.success.withValues(alpha: 0.14)
                        : context.bgSurface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: context.borderColor),
                  ),
                  child: Text(
                    running
                        ? 'يعمل على http://$host:${boundPort ?? _portController.text}'
                        : 'متوقف',
                    textDirection: running ? TextDirection.ltr : TextDirection.rtl,
                    style: TextStyle(
                      color: running ? MadarColors.success : context.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  value: _enabled,
                  onChanged: _busy ? null : _toggleEnabled,
                  title: Text(
                    'تشغيل الـ API المحلي',
                    style: TextStyle(color: context.textPrimary),
                  ),
                  subtitle: Text(
                    'الاستماع على 127.0.0.1 فقط',
                    style: TextStyle(color: context.textSecondary, fontSize: 12),
                  ),
                ),
                SwitchListTile(
                  value: _allowLan,
                  onChanged: _busy ? null : _toggleLan,
                  title: Text(
                    'السماح بالاتصال من الشبكة المحلية (LAN)',
                    style: TextStyle(color: context.textPrimary),
                  ),
                  subtitle: Text(
                    'عند التفعيل يستمع على 0.0.0.0 مع إلزام مفتاح API',
                    style: TextStyle(color: context.textSecondary, fontSize: 12),
                  ),
                ),
                SwitchListTile(
                  value: _allowSalaryExport,
                  onChanged: _busy ? null : _toggleSalaryExport,
                  title: Text(
                    'السماح بتصدير الرواتب والسلف عبر الـ API',
                    style: TextStyle(color: context.textPrimary),
                  ),
                  subtitle: Text(
                    'يفعّل تقارير التسوية الأسبوعية والمرتبات والسلف (403 عند الإيقاف)',
                    style: TextStyle(color: context.textSecondary, fontSize: 12),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _portController,
                  enabled: !_busy,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'رقم المنفذ',
                    labelStyle: TextStyle(color: context.textSecondary),
                    filled: true,
                    fillColor: context.bgSurface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(color: context.borderColor),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'مفتاح الـ API',
                  style: TextStyle(color: context.textPrimary),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _showKey ? _apiKey : '••••••••',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textDirection: TextDirection.ltr,
                        style: TextStyle(
                          color: context.textPrimary,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: _showKey ? 'إخفاء' : 'إظهار',
                      icon: Icon(
                        _showKey ? Icons.visibility_off : Icons.visibility,
                      ),
                      color: context.primaryColor,
                      onPressed: () => setState(() => _showKey = !_showKey),
                    ),
                    IconButton(
                      tooltip: 'نسخ',
                      icon: const Icon(Icons.copy),
                      color: context.primaryColor,
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: _apiKey));
                        _showMessage('تم نسخ المفتاح');
                      },
                    ),
                  ],
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _busy ? null : _regenerateKey,
                    icon: const Icon(Icons.autorenew),
                    label: const Text('إعادة توليد المفتاح'),
                    style: TextButton.styleFrom(
                      foregroundColor: context.primaryColor,
                    ),
                  ),
                ),
                const Divider(),
                Text(
                  'مجلد Snapshot',
                  style: TextStyle(color: context.textPrimary),
                ),
                const SizedBox(height: 6),
                Text(
                  _snapshotDir ?? 'لم يتم اختيار مجلد',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textDirection: _snapshotDir == null
                      ? TextDirection.rtl
                      : TextDirection.ltr,
                  style: TextStyle(color: context.textSecondary, fontSize: 12),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _pickSnapshotDir,
                      icon: const Icon(Icons.folder_open),
                      label: const Text('اختيار مجلد Snapshot'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: context.primaryColor,
                        side: BorderSide(color: context.borderColor),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _exportSnapshot,
                      icon: const Icon(Icons.backup_outlined),
                      label: const Text('تصدير Snapshot الآن'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: context.primaryColor,
                        side: BorderSide(color: context.borderColor),
                      ),
                    ),
                  ],
                ),
                const Divider(),
                Text(
                  'نقاط الـ API المتاحة',
                  style: TextStyle(color: context.textPrimary),
                ),
                const SizedBox(height: 6),
                ..._apiEndpoints.map(
                  (endpoint) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Text(
                      endpoint,
                      textDirection: TextDirection.ltr,
                      style: TextStyle(
                        color: context.textSecondary,
                        fontSize: 11,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text('إغلاق', style: TextStyle(color: context.primaryColor)),
          ),
        ],
      ),
    );
  }
}
