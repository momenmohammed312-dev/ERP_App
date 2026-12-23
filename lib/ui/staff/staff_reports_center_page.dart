import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';

import 'package:pos_offline_desktop/core/database/app_database.dart';
import 'package:pos_offline_desktop/core/provider/app_database_provider.dart';
import 'package:pos_offline_desktop/core/provider/auth_provider.dart';
import 'package:pos_offline_desktop/core/theme/madar_colors.dart';
import 'package:pos_offline_desktop/services/attendance/attendance_report_service.dart';
import 'package:pos_offline_desktop/services/staff/staff_report_export_builder.dart';
import 'package:pos_offline_desktop/services/staff/staff_reports_center_service.dart';
import 'package:pos_offline_desktop/ui/staff/attendance_reports_page.dart';
import 'package:pos_offline_desktop/ui/staff/widgets/reward_penalty_dialog.dart';
import 'package:pos_offline_desktop/ui/staff/widgets/staff_pdf_preview_dialog.dart';

class StaffReportsCenterPage extends ConsumerStatefulWidget {
  const StaffReportsCenterPage({
    super.key,
    this.initialStaffId,
    this.initialReportType = StaffReportType.comprehensive,
    this.canViewSalariesOverride,
  });

  final String? initialStaffId;
  final StaffReportType initialReportType;
  final bool? canViewSalariesOverride;

  @override
  ConsumerState<StaffReportsCenterPage> createState() =>
      _StaffReportsCenterPageState();
}

class _StaffReportsCenterPageState extends ConsumerState<StaffReportsCenterPage> {
  static const _presetLabels = <String>[
    'اليوم',
    'هذا الأسبوع',
    'هذا الشهر',
    'الشهر الماضي',
    'فترة مخصصة',
  ];

  late StaffReportsCenterService _service;
  late StaffReportScope _scope;
  late StaffReportType _selectedType;
  late DateTimeRange _range;
  int _presetIndex = 2;

  StaffReportFilterOptions? _filterOptions;
  StaffReportBundle? _bundle;
  String? _selectedStaffId;
  String? _department;
  String? _position;
  String? _employeeStatus;
  String _searchQuery = '';
  String? _sortBy;
  bool _sortAscending = true;
  bool _loading = true;
  bool _exporting = false;
  String? _error;

  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _scope = widget.initialStaffId != null
        ? StaffReportScope.singleEmployee
        : StaffReportScope.allEmployees;
    _selectedType = widget.initialReportType;
    _selectedStaffId = widget.initialStaffId;
    _range = _rangeForPreset(_presetIndex);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final db = ref.read(appDatabaseProvider);
    _service = StaffReportsCenterService(db);
    if (_loading && _filterOptions == null && _error == null) {
      _loadInitial();
    }
  }

  StaffReportAccess _resolveAccess() {
    final override = widget.canViewSalariesOverride;
    if (override != null) {
      return StaffReportAccess(canViewSalaries: override, canExport: true);
    }
    final user = ref.read(authProvider);
    return StaffReportAccess.fromUser(user);
  }

  DateTimeRange _rangeForPreset(int index) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    switch (index) {
      case 0:
        return DateTimeRange(start: today, end: today);
      case 1:
        final start = today.subtract(Duration(days: today.weekday - 1));
        return DateTimeRange(start: start, end: today);
      case 2:
        return DateTimeRange(start: DateTime(now.year, now.month, 1), end: today);
      case 3:
        final firstThisMonth = DateTime(now.year, now.month, 1);
        final lastPrev = firstThisMonth.subtract(const Duration(days: 1));
        final firstPrev = DateTime(lastPrev.year, lastPrev.month, 1);
        return DateTimeRange(start: firstPrev, end: lastPrev);
      case 4:
      default:
        return _range;
    }
  }

  Future<void> _loadInitial() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final options = await _service.getFilterOptions();
      if (!mounted) return;
      _filterOptions = options;
      if (_scope == StaffReportScope.singleEmployee) {
        _selectedStaffId ??= options.employees.isNotEmpty
            ? options.employees.first.staffId
            : null;
      }
      await _loadReport();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _loadReport() async {
    if (!mounted) return;
    final access = _resolveAccess();
    if (_selectedType == StaffReportType.payroll && !access.canViewSalaries) {
      setState(() {
        _bundle = null;
        _loading = false;
        _error = null;
      });
      return;
    }
    if (_scope == StaffReportScope.singleEmployee &&
        (_selectedStaffId == null || _selectedStaffId!.isEmpty)) {
      setState(() {
        _bundle = null;
        _loading = false;
        _error = null;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final filter = StaffReportFilter(
        from: _range.start,
        to: _range.end,
        scope: _scope,
        staffId: _scope == StaffReportScope.singleEmployee ? _selectedStaffId : null,
        department: _department,
        position: _position,
        employeeStatus: _employeeStatus,
        searchQuery: _searchQuery.trim().isEmpty ? null : _searchQuery.trim(),
        sortBy: _sortBy,
        sortAscending: _sortAscending,
      );
      final bundle = await _service.generateReport(
        type: _selectedType,
        filter: filter,
        access: access,
        includeEntries: true,
      );
      if (!mounted) return;
      setState(() {
        _bundle = bundle;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _selectPreset(int index) async {
    if (index == 4) {
      final picked = await showDateRangePicker(
        context: context,
        firstDate: DateTime(DateTime.now().year - 5),
        lastDate: DateTime(DateTime.now().year + 1),
        initialDateRange: _range,
      );
      if (picked == null || !mounted) return;
      setState(() {
        _presetIndex = 4;
        _range = DateTimeRange(
          start: DateTime(picked.start.year, picked.start.month, picked.start.day),
          end: DateTime(picked.end.year, picked.end.month, picked.end.day),
        );
      });
    } else {
      setState(() {
        _presetIndex = index;
        _range = _rangeForPreset(index);
      });
    }
    await _loadReport();
  }

  Future<String> _saveBytes(Uint8List bytes, String fileName, List<String> ext) async {
    String? outputPath;
    try {
      outputPath = await FilePicker.platform.saveFile(
        dialogTitle: 'تصدير التقرير',
        fileName: fileName,
        type: FileType.custom,
        allowedExtensions: ext,
      );
    } catch (_) {}
    outputPath ??= p.join((await getApplicationDocumentsDirectory()).path, fileName);
    final file = File(outputPath);
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  Future<void> _exportPdf() async {
    final bundle = _bundle;
    final access = _resolveAccess();
    if (bundle == null || _exporting) return;
    if (_selectedType == StaffReportType.payroll && !access.canViewSalaries) return;
    setState(() => _exporting = true);
    try {
      final dataset = StaffReportExportBuilder.buildDataset(bundle);
      final stamp = _fmtDate(DateTime.now());
      await StaffPdfPreviewDialog.show(
        context,
        title: dataset.title,
        fileName: 'staff_report_$stamp.pdf',
        initialPageFormat: PdfPageFormat.a4.landscape,
        buildPdf: (format) => StaffReportExportBuilder.buildPdfBytes(
          dataset,
          pageFormat: format,
        ),
      );
    } catch (e) {
      _showSnack('فشل فتح معاينة PDF: $e', isError: true);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _exportExcel() async {
    final bundle = _bundle;
    final access = _resolveAccess();
    if (bundle == null || _exporting) return;
    if (_selectedType == StaffReportType.payroll && !access.canViewSalaries) return;
    setState(() => _exporting = true);
    try {
      final dataset = StaffReportExportBuilder.buildDataset(bundle);
      final bytes = StaffReportExportBuilder.buildExcelBytes(dataset);
      final stamp = _fmtDate(DateTime.now());
      final name = 'staff_report_$stamp.xlsx';
      final savedPath = await _saveBytes(bytes, name, const ['xlsx']);
      _showSnack('تم تصدير الملف: $savedPath');
    } catch (e) {
      _showSnack('فشل تصدير Excel: $e', isError: true);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _exportCsv() async {
    final bundle = _bundle;
    final access = _resolveAccess();
    if (bundle == null || _exporting) return;
    if (_selectedType == StaffReportType.payroll && !access.canViewSalaries) return;
    setState(() => _exporting = true);
    try {
      final dataset = StaffReportExportBuilder.buildDataset(bundle);
      final bytes = StaffReportExportBuilder.buildCsvBytes(dataset);
      final stamp = _fmtDate(DateTime.now());
      final name = 'staff_report_$stamp.csv';
      final savedPath = await _saveBytes(bytes, name, const ['csv']);
      _showSnack('تم تصدير الملف: $savedPath');
    } catch (e) {
      _showSnack('فشل تصدير CSV: $e', isError: true);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? MadarColors.error : MadarColors.success,
      ),
    );
  }

  void _openEmployeeDossier(String staffId) {
    setState(() {
      _scope = StaffReportScope.singleEmployee;
      _selectedStaffId = staffId;
      _selectedType = StaffReportType.comprehensive;
    });
    _loadReport();
  }

  String _fmtDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final access = _resolveAccess();
    final payrollBlocked =
        _selectedType == StaffReportType.payroll && !access.canViewSalaries;
    final exportDisabled = _loading || _exporting || _bundle == null || payrollBlocked;

    return Scaffold(
      backgroundColor: context.bgCanvas,
      appBar: AppBar(
        backgroundColor: context.bgCard,
        foregroundColor: context.textPrimary,
        elevation: 0,
        title: Row(
          children: [
            Icon(Icons.assessment_outlined, color: context.primaryColor),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'مركز تقارير الموظفين',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _loadReport,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _buildHeaderActions(exportDisabled),
            const SizedBox(height: 12),
            _buildScopeSelector(),
            const SizedBox(height: 12),
            _buildTypeChips(access),
            const SizedBox(height: 12),
            _buildFilterPanel(),
            const SizedBox(height: 12),
            if (payrollBlocked)
              _buildRbacDenied()
            else ...[
              _buildKpiStrip(access),
              const SizedBox(height: 12),
              _buildMainContent(access),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _openAddRewardPenalty(String initialType) async {
    final db = ref.read(appDatabaseProvider);
    final user = ref.read(authProvider);
    final allStaff = await db.staffManagementDao.getAllStaff();
    if (!mounted) return;
    Staff? preselected;
    if (_scope == StaffReportScope.singleEmployee && _selectedStaffId != null) {
      for (final s in allStaff) {
        if (s.staffId == _selectedStaffId) {
          preselected = s;
          break;
        }
      }
    }
    final saved = await RewardPenaltyDialog.show(
      context,
      db: db,
      staffList: allStaff,
      initialStaff: preselected,
      initialType: initialType,
      issuedBy: user?.username ?? 'ui',
    );
    if (saved && mounted) {
      _showSnack(
        initialType == 'penalty'
            ? 'تم تسجيل الخصم / الجزاء بنجاح'
            : 'تم تسجيل المكافأة / الإضافي بنجاح',
      );
      await _loadReport();
    }
  }

  Future<void> _deleteRewardPenaltyEntry(RewardPenaltyReportEntry entry) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تأكيد الحذف'),
        content: Text(
          'هل تريد إلغاء السجل "${entry.title}" للموظف ${entry.staffName}؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('تراجع'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: MadarColors.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final db = ref.read(appDatabaseProvider);
    final ok = await AttendanceReportService(
      db.staffManagementDao,
    ).deleteRewardFromApi(entry.id);
    if (!mounted) return;
    if (ok) {
      _showSnack('تم إلغاء السجل بنجاح');
      await _loadReport();
    } else {
      _showSnack('تعذر إلغاء السجل', isError: true);
    }
  }

  Widget _buildHeaderActions(bool exportDisabled) {
    final btnStyle = OutlinedButton.styleFrom(
      foregroundColor: context.textPrimary,
      side: BorderSide(color: context.borderColor),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    );
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        OutlinedButton.icon(
          onPressed: exportDisabled ? null : _exportPdf,
          icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
          label: const Text('معاينة / PDF'),
          style: btnStyle,
        ),
        OutlinedButton.icon(
          onPressed: exportDisabled ? null : _exportExcel,
          icon: const Icon(Icons.table_view_outlined, size: 18),
          label: const Text('Excel'),
          style: btnStyle,
        ),
        OutlinedButton.icon(
          onPressed: exportDisabled ? null : _exportCsv,
          icon: const Icon(Icons.download_outlined, size: 18),
          label: const Text('CSV'),
          style: btnStyle,
        ),
        OutlinedButton.icon(
          onPressed: () => _openAddRewardPenalty('reward'),
          icon: const Icon(
            Icons.add_circle_outline,
            size: 18,
            color: MadarColors.success,
          ),
          label: const Text('إضافة مكافأة'),
          style: OutlinedButton.styleFrom(
            foregroundColor: MadarColors.success,
            side: BorderSide(color: MadarColors.success.withValues(alpha: 0.45)),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          ),
        ),
        OutlinedButton.icon(
          onPressed: () => _openAddRewardPenalty('penalty'),
          icon: const Icon(
            Icons.remove_circle_outline,
            size: 18,
            color: MadarColors.error,
          ),
          label: const Text('إضافة خصم'),
          style: OutlinedButton.styleFrom(
            foregroundColor: MadarColors.error,
            side: BorderSide(color: MadarColors.error.withValues(alpha: 0.45)),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          ),
        ),
        OutlinedButton.icon(
          onPressed: () => showDialog<void>(
            context: context,
            builder: (_) => const LocalHrApiSettingsDialog(),
          ),
          icon: const Icon(Icons.api_outlined, size: 18),
          label: const Text('إعدادات الـ API المحلي'),
          style: btnStyle,
        ),
        OutlinedButton.icon(
          onPressed: _loading ? null : _loadReport,
          icon: const Icon(Icons.refresh, size: 18),
          label: const Text('تحديث'),
          style: btnStyle,
        ),
      ],
    );
  }

  Widget _buildScopeSelector() {
    return Card(
      color: context.bgCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: context.borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('نطاق التقرير', style: TextStyle(color: context.textSecondary, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('كل الموظفين'),
                  selected: _scope == StaffReportScope.allEmployees,
                  onSelected: (_) {
                    setState(() => _scope = StaffReportScope.allEmployees);
                    _loadReport();
                  },
                ),
                ChoiceChip(
                  label: const Text('موظف محدد'),
                  selected: _scope == StaffReportScope.singleEmployee,
                  onSelected: (_) {
                    final firstId = _filterOptions?.employees.isNotEmpty == true
                        ? _filterOptions!.employees.first.staffId
                        : null;
                    setState(() {
                      _scope = StaffReportScope.singleEmployee;
                      _selectedStaffId ??= firstId;
                    });
                    _loadReport();
                  },
                ),
              ],
            ),
            if (_scope == StaffReportScope.singleEmployee) ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                key: ValueKey<String?>('staff_$_selectedStaffId'),
                initialValue: _selectedStaffId,
                isExpanded: true,
                decoration: _inputDecoration('الموظف'),
                items: [
                  for (final e in _filterOptions?.employees ?? const <StaffReportEmployeeRef>[])
                    DropdownMenuItem<String>(
                      value: e.staffId,
                      child: Text('${e.name} (${e.staffId})', overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (value) {
                  setState(() => _selectedStaffId = value);
                  _loadReport();
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTypeChips(StaffReportAccess access) {
    Widget chip(String label, StaffReportType type, {bool locked = false}) {
      final selected = _selectedType == type;
      return ChoiceChip(
        label: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label),
            if (locked) ...[
              const SizedBox(width: 4),
              Icon(Icons.lock_outline, size: 14, color: selected ? context.primaryColor : context.textMuted),
            ],
          ],
        ),
        selected: selected,
        onSelected: (_) {
          setState(() => _selectedType = type);
          _loadReport();
        },
        selectedColor: context.primaryContainer,
        backgroundColor: context.bgSurface,
        labelStyle: TextStyle(color: selected ? context.primaryColor : context.textSecondary),
        side: BorderSide(color: context.borderColor),
      );
    }

    return Card(
      color: context.bgCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: context.borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            chip('التقرير الشامل', StaffReportType.comprehensive),
            chip('الرواتب', StaffReportType.payroll, locked: !access.canViewSalaries),
            chip('الحضور', StaffReportType.attendance),
            chip('الانصراف', StaffReportType.departure),
            chip('السلف', StaffReportType.advances),
            chip('الأذونات', StaffReportType.permissions),
            chip('المكافآت والإضافي', StaffReportType.rewards),
            chip('الخصومات والجزاءات', StaffReportType.penalties),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterPanel() {
    final options = _filterOptions;
    final depts = options?.departments ?? const <String>[];
    final positions = options?.positions ?? const <String>[];
    return Card(
      color: context.bgCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: context.borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < _presetLabels.length; i++)
                  ChoiceChip(
                    label: Text(_presetLabels[i]),
                    selected: _presetIndex == i,
                    onSelected: (_) => _selectPreset(i),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: context.bgSurface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: context.borderColor),
              ),
              child: Text(
                '${_fmtDate(_range.start)} → ${_fmtDate(_range.end)}',
                style: TextStyle(color: context.textSecondary, fontSize: 12),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                SizedBox(
                  width: 220,
                  child: DropdownButtonFormField<String?>(
                    key: ValueKey<String?>('dept_$_department'),
                    initialValue: _department,
                    isExpanded: true,
                    decoration: _inputDecoration('القسم'),
                    items: [
                      const DropdownMenuItem<String?>(value: null, child: Text('الكل')),
                      for (final d in depts)
                        DropdownMenuItem<String?>(value: d, child: Text(d)),
                    ],
                    onChanged: (v) {
                      setState(() => _department = v);
                      _loadReport();
                    },
                  ),
                ),
                SizedBox(
                  width: 220,
                  child: DropdownButtonFormField<String?>(
                    key: ValueKey<String?>('pos_$_position'),
                    initialValue: _position,
                    isExpanded: true,
                    decoration: _inputDecoration('الوظيفة'),
                    items: [
                      const DropdownMenuItem<String?>(value: null, child: Text('الكل')),
                      for (final p in positions)
                        DropdownMenuItem<String?>(value: p, child: Text(p)),
                    ],
                    onChanged: (v) {
                      setState(() => _position = v);
                      _loadReport();
                    },
                  ),
                ),
                SizedBox(
                  width: 220,
                  child: DropdownButtonFormField<String?>(
                    key: ValueKey<String?>('status_$_employeeStatus'),
                    initialValue: _employeeStatus,
                    isExpanded: true,
                    decoration: _inputDecoration('حالة الموظف'),
                    items: const [
                      DropdownMenuItem<String?>(value: null, child: Text('الكل')),
                      DropdownMenuItem<String?>(value: 'active', child: Text('نشط')),
                      DropdownMenuItem<String?>(value: 'on_leave', child: Text('في إجازة')),
                      DropdownMenuItem<String?>(value: 'terminated', child: Text('منتهي الخدمة')),
                    ],
                    onChanged: (v) {
                      setState(() => _employeeStatus = v);
                      _loadReport();
                    },
                  ),
                ),
                SizedBox(
                  width: 320,
                  child: TextField(
                    controller: _searchController,
                    decoration: _inputDecoration('بحث بالاسم أو الكود أو القسم أو الوظيفة...').copyWith(
                      suffixIcon: _searchQuery.isEmpty
                          ? const Icon(Icons.search)
                          : IconButton(
                              icon: const Icon(Icons.clear),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _searchQuery = '');
                                _loadReport();
                              },
                            ),
                    ),
                    onSubmitted: (v) {
                      setState(() => _searchQuery = v);
                      _loadReport();
                    },
                    onChanged: (v) => setState(() => _searchQuery = v),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String label) => InputDecoration(
        labelText: label,
        isDense: true,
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

  Widget _buildRbacDenied() {
    return Card(
      color: context.bgCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: context.borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.lock_outline, size: 48, color: MadarColors.warning),
              const SizedBox(height: 12),
              Text(
                'لا تملك صلاحية عرض بيانات الرواتب والاستقطاعات',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: context.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildKpiStrip(StaffReportAccess access) {
    final bundle = _bundle;
    if (bundle == null) return const SizedBox.shrink();
    final dataset = StaffReportExportBuilder.buildDataset(bundle);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (bundle.salaryRestricted && !access.canViewSalaries)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: MadarColors.info.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: MadarColors.info.withValues(alpha: 0.3)),
            ),
            child: Text(
              'تم إخفاء بيانات الرواتب لعدم توفر صلاحية عرض الرواتب',
              style: TextStyle(color: context.textSecondary, fontSize: 12),
            ),
          ),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final metric in dataset.summaryMetrics)
              Container(
                constraints: const BoxConstraints(minWidth: 150, maxWidth: 240),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: context.bgCard,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: context.borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(metric.key, style: TextStyle(color: context.textSecondary, fontSize: 12)),
                    const SizedBox(height: 6),
                    Text(
                      metric.value,
                      style: TextStyle(
                        color: context.primaryColor,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildMainContent(StaffReportAccess access) {
    if (_loading) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 48),
        child: Center(child: CircularProgressIndicator(color: context.primaryColor)),
      );
    }
    if (_error != null) {
      return Card(
        color: context.bgCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: context.borderColor),
        ),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Icon(Icons.error_outline, color: MadarColors.error, size: 36),
              const SizedBox(height: 8),
              Text('تعذر تحميل التقرير', style: TextStyle(color: context.textPrimary, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: context.textSecondary, fontSize: 12)),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: _loadReport,
                icon: const Icon(Icons.refresh),
                label: const Text('إعادة المحاولة'),
              ),
            ],
          ),
        ),
      );
    }

    final bundle = _bundle;
    if (bundle == null) return _buildEmptyState();
    final dataset = StaffReportExportBuilder.buildDataset(bundle);

    if (_scope == StaffReportScope.singleEmployee &&
        _selectedType == StaffReportType.comprehensive) {
      final dossier = bundle.employeeDossier;
      if (dossier == null || dataset.dossierSections.isEmpty) return _buildEmptyState();
      return _buildDossier(dossier, dataset);
    }

    if (dataset.rows.isEmpty) return _buildEmptyState();

    final mainTable = _scope == StaffReportScope.singleEmployee
        ? _buildSingleReportTable(dataset, showTitle: true)
        : _buildAllEmployeesTable(dataset);

    if (_selectedType == StaffReportType.rewards &&
        bundle.rewardsReport != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          mainTable,
          const SizedBox(height: 12),
          _buildRewardsPenaltiesEntriesCard(
            'تفاصيل المكافآت والإضافي',
            bundle.rewardsReport!,
          ),
        ],
      );
    }
    if (_selectedType == StaffReportType.penalties &&
        bundle.penaltiesReport != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          mainTable,
          const SizedBox(height: 12),
          _buildRewardsPenaltiesEntriesCard(
            'تفاصيل الخصومات والجزاءات',
            bundle.penaltiesReport!,
          ),
        ],
      );
    }
    if (_selectedType == StaffReportType.advances &&
        dataset.dossierSections.isNotEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          mainTable,
          const SizedBox(height: 12),
          for (final section in dataset.dossierSections) ...[
            _buildDossierSection(section, bundle.salaryRestricted),
            const SizedBox(height: 10),
          ],
        ],
      );
    }
    return mainTable;
  }

  Widget _buildRewardsPenaltiesEntriesCard(
    String title,
    RewardsPenaltiesReport report,
  ) {
    final isPenalty = report.kind == 'penalty';
    final color = isPenalty ? MadarColors.error : MadarColors.success;
    return Card(
      color: context.bgCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: context.borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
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
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowColor: WidgetStatePropertyAll(context.bgSurface),
                columns: const [
                  DataColumn(label: Text('التاريخ')),
                  DataColumn(label: Text('الكود')),
                  DataColumn(label: Text('الاسم')),
                  DataColumn(label: Text('التصنيف')),
                  DataColumn(label: Text('البيان / السبب')),
                  DataColumn(label: Text('المبلغ')),
                  DataColumn(label: Text('بواسطة')),
                  DataColumn(label: Text('ملاحظات')),
                  DataColumn(label: Text('إجراء')),
                ],
                rows: [
                  for (final entry in report.entries)
                    DataRow(
                      cells: [
                        DataCell(Text(entry.effectiveDate)),
                        DataCell(Text(entry.staffId)),
                        DataCell(Text(entry.staffName)),
                        DataCell(Text(entry.categoryLabel)),
                        DataCell(Text(entry.title)),
                        DataCell(
                          Text(
                            entry.amount.toStringAsFixed(2),
                            style: TextStyle(
                              color: color,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        DataCell(Text(entry.issuedBy)),
                        DataCell(Text(entry.notes ?? '')),
                        DataCell(
                          IconButton(
                            tooltip: 'حذف',
                            icon: const Icon(
                              Icons.delete_outline,
                              color: MadarColors.error,
                              size: 18,
                            ),
                            onPressed: () => _deleteRewardPenaltyEntry(entry),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Card(
      color: context.bgCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: context.borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.inbox_outlined, size: 40, color: context.textMuted),
              const SizedBox(height: 8),
              Text(
                'لا توجد بيانات مطابقة للفلاتر المحددة',
                textAlign: TextAlign.center,
                style: TextStyle(color: context.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAllEmployeesTable(StaffReportExportDataset dataset) {
    final headers = dataset.headers;
    final rows = dataset.rows;
    final totals = dataset.totalsRow;
    return Card(
      color: context.bgCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: context.borderColor),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          showCheckboxColumn: false,
          headingRowColor: WidgetStatePropertyAll(context.bgSurface),
          columns: [
            for (var i = 0; i < headers.length; i++)
              DataColumn(
                label: Text(headers[i], style: TextStyle(color: context.textSecondary, fontWeight: FontWeight.w600)),
                onSort: (columnIndex, ascending) => _onSort(columnIndex, ascending, headers),
              ),
          ],
          sortColumnIndex: _resolvedSortColumn(headers),
          sortAscending: _sortAscending,
          rows: [
            for (final row in rows)
              DataRow(
                onSelectChanged: (_) {
                  final staffId = row.isNotEmpty ? row[0] : null;
                  if (staffId != null && staffId.isNotEmpty) _openEmployeeDossier(staffId);
                },
                cells: [
                  for (var i = 0; i < headers.length; i++)
                    DataCell(Text(i < row.length ? row[i] : '', style: TextStyle(color: context.textPrimary))),
                ],
              ),
            DataRow(
              color: WidgetStatePropertyAll(context.primaryContainer.withValues(alpha: 0.35)),
              cells: [
                for (var i = 0; i < headers.length; i++)
                  DataCell(Text(
                    i < totals.length ? totals[i] : '',
                    style: TextStyle(color: context.textPrimary, fontWeight: FontWeight.bold),
                  )),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _onSort(int columnIndex, bool ascending, List<String> headers) {
    final key = _sortKeyForHeader(headers[columnIndex]);
    setState(() {
      _sortBy = key;
      _sortAscending = ascending;
    });
    _loadReport();
  }

  String? _sortKeyForHeader(String header) {
    if (header.contains('الكود')) return 'staffId';
    if (header.contains('الاسم')) return 'name';
    if (header.contains('القسم')) return 'department';
    if (header.contains('الوظيفة')) return 'position';
    if (header.contains('الحالة')) return 'status';
    return _sortBy;
  }

  int? _resolvedSortColumn(List<String> headers) {
    final key = _sortBy;
    if (key == null) return null;
    final map = {
      'staffId': 'الكود',
      'name': 'الاسم',
      'department': 'القسم',
      'position': 'الوظيفة',
      'status': 'الحالة',
    };
    final label = map[key];
    if (label == null) return null;
    final idx = headers.indexWhere((h) => h.contains(label));
    return idx >= 0 ? idx : null;
  }

  Widget _buildSingleReportTable(StaffReportExportDataset dataset, {bool showTitle = false}) {
    return Card(
      color: context.bgCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: context.borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (showTitle)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(dataset.title, style: TextStyle(color: context.textPrimary, fontWeight: FontWeight.bold)),
              ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowColor: WidgetStatePropertyAll(context.bgSurface),
                columns: [
                  for (final h in dataset.headers)
                    DataColumn(label: Text(h, style: TextStyle(color: context.textSecondary, fontWeight: FontWeight.w600))),
                ],
                rows: [
                  for (final row in dataset.rows)
                    DataRow(cells: [
                      for (var i = 0; i < dataset.headers.length; i++)
                        DataCell(Text(i < row.length ? row[i] : '', style: TextStyle(color: context.textPrimary))),
                    ]),
                  DataRow(
                    color: WidgetStatePropertyAll(context.primaryContainer.withValues(alpha: 0.35)),
                    cells: [
                      for (var i = 0; i < dataset.headers.length; i++)
                        DataCell(Text(
                          i < dataset.totalsRow.length ? dataset.totalsRow[i] : '',
                          style: TextStyle(color: context.textPrimary, fontWeight: FontWeight.bold),
                        )),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDossier(EmployeeComprehensiveDossier dossier, StaffReportExportDataset dataset) {
    final emp = dossier.employee;
    final showSalary = !dossier.salaryRestricted;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          color: context.bgCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: context.borderColor),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Wrap(
              spacing: 16,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: context.primaryContainer,
                  child: Icon(Icons.person, color: context.primaryColor),
                ),
                _infoTile('الاسم', emp['name']?.toString() ?? ''),
                _infoTile('الكود', emp['staffId']?.toString() ?? ''),
                _infoTile('القسم', emp['department']?.toString() ?? '-'),
                _infoTile('الوظيفة', emp['position']?.toString() ?? '-'),
                _infoTile('الحالة', emp['status']?.toString() ?? '-'),
                if (showSalary && emp['basicSalary'] != null)
                  _infoTile('الراتب الأساسي', emp['basicSalary'].toString()),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        for (final section in dataset.dossierSections) ...[
          _buildDossierSection(section, dossier.salaryRestricted),
          const SizedBox(height: 10),
        ],
        _buildTimeline(dossier.timeline),
      ],
    );
  }

  Widget _infoTile(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: TextStyle(color: context.textMuted, fontSize: 11)),
        const SizedBox(height: 2),
        Text(value, style: TextStyle(color: context.textPrimary, fontWeight: FontWeight.w600)),
      ],
    );
  }

  Widget _buildDossierSection(StaffReportExportSection section, bool salaryRestricted) {
    final isPayroll = section.title.contains('الراتب');
    if (isPayroll && salaryRestricted) {
      return Card(
        color: context.bgCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: MadarColors.warning.withValues(alpha: 0.4)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(Icons.lock_outline, color: MadarColors.warning),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'تم إخفاء بيانات الرواتب لعدم توفر صلاحية عرض الرواتب',
                  style: TextStyle(color: context.textSecondary),
                ),
              ),
            ],
          ),
        ),
      );
    }
    return Card(
      color: context.bgCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: context.borderColor),
      ),
      child: ExpansionTile(
        initiallyExpanded: true,
        tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        title: Text(section.title, style: TextStyle(color: context.textPrimary, fontWeight: FontWeight.w600)),
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowColor: WidgetStatePropertyAll(context.bgSurface),
              columns: [
                for (final h in section.headers)
                  DataColumn(label: Text(h, style: TextStyle(color: context.textSecondary, fontWeight: FontWeight.w600))),
              ],
              rows: [
                for (final row in section.rows)
                  DataRow(cells: [
                    for (var i = 0; i < section.headers.length; i++)
                      DataCell(Text(i < row.length ? row[i] : '', style: TextStyle(color: context.textPrimary))),
                  ]),
                if (section.totalsRow != null)
                  DataRow(
                    color: WidgetStatePropertyAll(context.primaryContainer.withValues(alpha: 0.35)),
                    cells: [
                      for (var i = 0; i < section.headers.length; i++)
                        DataCell(Text(
                          i < section.totalsRow!.length ? section.totalsRow![i] : '',
                          style: TextStyle(color: context.textPrimary, fontWeight: FontWeight.bold),
                        )),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Color _categoryColor(String category) {
    switch (category) {
      case 'attendance':
        return MadarColors.info;
      case 'departure':
        return MadarColors.warning;
      case 'permission':
        return const Color(0xFF8B5CF6);
      case 'advance':
        return MadarColors.error;
      case 'payroll':
        return MadarColors.success;
      case 'vacation':
        return const Color(0xFF0EA5E9);
      case 'reward':
        return MadarColors.success;
      case 'penalty':
        return MadarColors.error;
      default:
        return context.primaryColor;
    }
  }

  String _categoryLabel(String category) {
    switch (category) {
      case 'attendance':
        return 'حضور';
      case 'departure':
        return 'انصراف';
      case 'permission':
        return 'إذن';
      case 'advance':
        return 'سلفة';
      case 'payroll':
        return 'راتب';
      case 'vacation':
        return 'إجازة';
      case 'reward':
        return 'مكافأة / إضافي';
      case 'penalty':
        return 'خصم / جزاء';
      default:
        return category;
    }
  }

  Widget _buildTimeline(List<StaffMovementEvent> timeline) {
    return Card(
      color: context.bgCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: context.borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('الخط الزمني للحركات', style: TextStyle(color: context.textPrimary, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            if (timeline.isEmpty)
              Text('لا توجد حركات في الفترة المحددة', style: TextStyle(color: context.textSecondary))
            else
              for (final event in timeline)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        margin: const EdgeInsets.only(top: 6, left: 8),
                        decoration: BoxDecoration(color: _categoryColor(event.category), shape: BoxShape.circle),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: _categoryColor(event.category).withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    _categoryLabel(event.category),
                                    style: TextStyle(color: _categoryColor(event.category), fontSize: 11, fontWeight: FontWeight.w600),
                                  ),
                                ),
                                Text(
                                  _fmtDate(event.timestamp),
                                  style: TextStyle(color: context.textMuted, fontSize: 11),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(event.title, style: TextStyle(color: context.textPrimary, fontWeight: FontWeight.w600)),
                            Text(event.subtitle, style: TextStyle(color: context.textSecondary, fontSize: 12)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
