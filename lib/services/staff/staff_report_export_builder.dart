import 'dart:convert';

import 'package:excel/excel.dart' as xl;
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pos_offline_desktop/services/attendance/attendance_report_service.dart';
import 'package:pos_offline_desktop/services/staff/staff_reports_center_service.dart';

class StaffReportExportSection {
  const StaffReportExportSection({
    required this.title,
    required this.headers,
    required this.rows,
    this.totalsRow,
  });

  final String title;
  final List<String> headers;
  final List<List<String>> rows;
  final List<String>? totalsRow;
}

class StaffReportExportDataset {
  const StaffReportExportDataset({
    required this.title,
    required this.subtitle,
    required this.periodLabel,
    required this.scopeLabel,
    required this.salaryRedacted,
    required this.summaryMetrics,
    required this.headers,
    required this.rows,
    required this.totalsRow,
    required this.dossierSections,
  });

  final String title;
  final String subtitle;
  final String periodLabel;
  final String scopeLabel;
  final bool salaryRedacted;
  final List<MapEntry<String, String>> summaryMetrics;
  final List<String> headers;
  final List<List<String>> rows;
  final List<String> totalsRow;
  final List<StaffReportExportSection> dossierSections;
}

class StaffReportExportBuilder {
  static StaffReportExportDataset buildDataset(StaffReportBundle bundle) {
    final period = '${bundle.fromDate} — ${bundle.toDate}';
    final scope = _scopeLabel(bundle.scope);
    final redacted = bundle.salaryRestricted;
    final title = _titleFor(bundle.type);

    switch (bundle.type) {
      case StaffReportType.payroll:
        return _payrollDataset(bundle, title, period, scope, redacted);
      case StaffReportType.attendance:
        return _attendanceDataset(bundle, title, period, scope, redacted);
      case StaffReportType.departure:
        return _departureDataset(bundle, title, period, scope, redacted);
      case StaffReportType.advances:
        return _advancesDataset(bundle, title, period, scope, redacted);
      case StaffReportType.permissions:
        return _permissionsDataset(bundle, title, period, scope, redacted);
      case StaffReportType.rewards:
        return _rewardsPenaltiesDataset(
          report: bundle.rewardsReport,
          isPenalty: false,
          title: title,
          period: period,
          scope: scope,
          redacted: redacted,
        );
      case StaffReportType.penalties:
        return _rewardsPenaltiesDataset(
          report: bundle.penaltiesReport,
          isPenalty: true,
          title: title,
          period: period,
          scope: scope,
          redacted: redacted,
        );
      case StaffReportType.comprehensive:
        return _comprehensiveDataset(bundle, title, period, scope, redacted);
    }
  }

  static StaffReportExportDataset _comprehensiveDataset(
    StaffReportBundle bundle,
    String title,
    String period,
    String scope,
    bool redacted,
  ) {
    final dossier = bundle.employeeDossier;
    if (dossier != null) {
      final headers = _comprehensiveHeaders(redacted);
      final salary = redacted
          ? <String>[]
          : [
              _number(dossier.payroll?.totals.netSalary ?? 0),
              _number(dossier.payroll?.totals.grossEarnings ?? 0),
              _number(dossier.payroll?.totals.totalDeductions ?? 0),
            ];
      final row = <String>[
        dossier.employee['staffId']?.toString() ?? '',
        dossier.employee['name']?.toString() ?? '',
        dossier.employee['department']?.toString() ?? '',
        dossier.employee['position']?.toString() ?? '',
        dossier.employee['status']?.toString() ?? '',
        _number(dossier.attendance.summary.attendanceRatePercent),
        _number(dossier.attendance.summary.presentDays),
        _number(dossier.attendance.summary.absentDays),
        _number(dossier.attendance.summary.lateDays),
        _number(dossier.attendance.summary.totalWorkingHours),
        _number(dossier.departure.totals.earlyDepartureDays),
        _number(dossier.departure.totals.totalEarlyDepartureMinutes),
        _number(dossier.permissions.totals.totalCount),
        _number(dossier.permissions.totals.totalPermissionHours),
        _number(dossier.advances.totals.disbursedTotal),
        _number(dossier.advances.totals.remainingTotal),
        _number(dossier.vacationSummary.approvedDays),
        ...salary,
      ];
      final totals = <String>[
        'الإجمالي',
        '',
        '',
        '',
        '',
        row[5],
        row[6],
        row[7],
        row[8],
        row[9],
        row[10],
        row[11],
        row[12],
        row[13],
        row[14],
        row[15],
        row[16],
        ...salary,
      ];
      final metrics = <MapEntry<String, String>>[
        MapEntry('الموظف', dossier.employee['name']?.toString() ?? ''),
        MapEntry('نسبة الحضور', '${_number(dossier.attendance.summary.attendanceRatePercent)} %'),
        MapEntry('ساعات العمل', _number(dossier.attendance.summary.totalWorkingHours)),
        MapEntry('انصراف مبكر', _number(dossier.departure.totals.earlyDepartureDays)),
        MapEntry('الأذونات', _number(dossier.permissions.totals.totalCount)),
        MapEntry('السلف المتبقية', _number(dossier.advances.totals.remainingTotal)),
        if (!redacted)
          MapEntry('الراتب الصافي', _number(dossier.payroll?.totals.netSalary ?? 0)),
      ];
      return StaffReportExportDataset(
        title: title,
        subtitle: dossier.employee['name']?.toString() ?? '',
        periodLabel: period,
        scopeLabel: scope,
        salaryRedacted: redacted,
        summaryMetrics: metrics,
        headers: headers,
        rows: [row],
        totalsRow: totals,
        dossierSections: _dossierSections(dossier),
      );
    }

    final report = bundle.comprehensiveReport;
    if (report == null) {
      return _emptyDataset(title, period, scope, redacted);
    }
    final headers = _comprehensiveHeaders(redacted);
    final rows = <List<String>>[];
    for (final row in report.rows) {
      final salary = redacted
          ? <String>[]
          : [
              _number(row.netSalary ?? 0),
              _number(row.grossEarnings ?? 0),
              _number(row.totalDeductions ?? 0),
            ];
      rows.add([
        row.staffId,
        row.staffName,
        row.department ?? '',
        row.position,
        row.status,
        _number(row.attendanceRatePercent),
        _number(row.presentDays),
        _number(row.absentDays),
        _number(row.lateDays),
        _number(row.totalWorkingHours),
        _number(row.earlyDepartureDays),
        _number(row.totalEarlyDepartureMinutes),
        _number(row.permissionsCount),
        _number(row.totalPermissionHours),
        _number(row.advancesDisbursed),
        _number(row.advancesRemaining),
        _number(row.vacationsApprovedDays),
        ...salary,
      ]);
    }
    final t = report.totals;
    final totals = <String>[
      'الإجمالي',
      '',
      '',
      '',
      '',
      _number(t['averageAttendanceRatePercent']),
      _number(t['presentDays']),
      _number(t['absentDays']),
      _number(t['lateDays']),
      _number(t['totalWorkingHours']),
      _number(t['earlyDepartureDays']),
      _number(t['totalEarlyDepartureMinutes']),
      _number(t['permissionsCount']),
      _number(t['totalPermissionHours']),
      _number(t['advancesDisbursed']),
      _number(t['advancesRemaining']),
      _number(t['vacationsApprovedDays']),
      if (!redacted) ...[
        _number(t['netSalary']),
        _number(t['grossEarnings']),
        _number(t['totalDeductions']),
      ],
    ];
    final metrics = <MapEntry<String, String>>[
      MapEntry('عدد الموظفين', _number(t['employeesCount'])),
      MapEntry('نسبة الحضور', '${_number(t['averageAttendanceRatePercent'])} %'),
      MapEntry('إجمالي ساعات العمل', _number(t['totalWorkingHours'])),
      MapEntry('أيام الانصراف المبكر', _number(t['earlyDepartureDays'])),
      MapEntry('إجمالي الأذونات', _number(t['permissionsCount'])),
      MapEntry('السلف المتبقية', _number(t['advancesRemaining'])),
      if (!redacted) MapEntry('صافي الرواتب', _number(t['netSalary'])),
    ];
    return StaffReportExportDataset(
      title: title,
      subtitle: 'تقرير شامل لحركة الموظفين',
      periodLabel: period,
      scopeLabel: scope,
      salaryRedacted: redacted,
      summaryMetrics: metrics,
      headers: headers,
      rows: rows,
      totalsRow: totals,
      dossierSections: const [],
    );
  }

  static List<String> _comprehensiveHeaders(bool redacted) => [
    'الكود',
    'الاسم',
    'القسم',
    'الوظيفة',
    'الحالة',
    'نسبة الحضور %',
    'الحضور',
    'الغياب',
    'التأخير',
    'ساعات العمل',
    'انصراف مبكر',
    'دقائق الانصراف المبكر',
    'الأذونات',
    'ساعات الأذونات',
    'سلف مصروفة',
    'سلف متبقية',
    'إجازات معتمدة',
    if (!redacted) ...['الراتب الصافي', 'إجمالي المستحقات', 'إجمالي الاستقطاعات'],
  ];

  static StaffReportExportDataset _payrollDataset(
    StaffReportBundle bundle,
    String title,
    String period,
    String scope,
    bool redacted,
  ) {
    final report = bundle.payrollReport;
    if (report == null) return _emptyDataset(title, period, scope, redacted);
    final headers = [
      'الكود',
      'الاسم',
      'القسم',
      'الوظيفة',
      'عدد الكشوف',
      'الأساسي',
      'البدلات',
      'الإضافي',
      'المكافآت',
      'إجمالي المستحقات',
      'السلف',
      'خصم التأخير',
      'خصم الإذن',
      'الجزاءات',
      'الضرائب والتأمين',
      'أخرى',
      'إجمالي الاستقطاعات',
      'الصافي',
      'المدفوع',
      'غير المدفوع',
    ];
    final rows = <List<String>>[];
    for (final row in report.employees) {
      rows.add([
        row.staffId,
        row.staffName,
        row.department ?? '',
        row.position,
        _number(row.slipsCount),
        _number(row.basicSalary),
        _number(row.allowances),
        _number(row.overtimePay),
        _number(row.rewardsAndBonuses),
        _number(row.grossEarnings),
        _number(row.advances),
        _number(row.lateDeduction),
        _number(row.permissionDeduction),
        _number(row.penaltiesTotal),
        _number(row.taxesAndInsurance),
        _number(row.otherDeductions),
        _number(row.totalDeductions),
        _number(row.netSalary),
        _number(row.paidNetTotal),
        _number(row.unpaidNetTotal),
      ]);
    }
    final t = report.totals;
    final totals = [
      'الإجمالي',
      '',
      '',
      '',
      _number(t.slipsCount),
      _number(t.basicSalary),
      _number(t.allowances),
      _number(t.overtimePay),
      _number(t.rewardsAndBonuses),
      _number(t.grossEarnings),
      _number(t.advances),
      _number(t.lateDeduction),
      _number(t.permissionDeduction),
      _number(t.penaltiesTotal),
      _number(t.taxesAndInsurance),
      _number(t.otherDeductions),
      _number(t.totalDeductions),
      _number(t.netSalary),
      _number(t.paidNetTotal),
      _number(t.unpaidNetTotal),
    ];
    return StaffReportExportDataset(
      title: title,
      subtitle: 'كشوف الرواتب والاستقطاعات',
      periodLabel: period,
      scopeLabel: scope,
      salaryRedacted: redacted,
      summaryMetrics: [
        MapEntry('عدد الكشوف', _number(t.slipsCount)),
        MapEntry('إجمالي المستحقات', _number(t.grossEarnings)),
        MapEntry('إجمالي الاستقطاعات', _number(t.totalDeductions)),
        MapEntry('صافي الرواتب', _number(t.netSalary)),
        MapEntry('المدفوع', _number(t.paidNetTotal)),
        MapEntry('غير المدفوع', _number(t.unpaidNetTotal)),
      ],
      headers: headers,
      rows: rows,
      totalsRow: totals,
      dossierSections: [
        StaffReportExportSection(
          title: 'كشوف الرواتب التفصيلية',
          headers: [
            'الرقم',
            'الكود',
            'الاسم',
            'الفترة',
            'الأساسي',
            'المكافآت',
            'الاستقطاعات',
            'الصافي',
            'الحالة',
          ],
          rows: [
            for (final slip in report.slips)
              [
                _number(slip.id),
                slip.staffId,
                slip.staffName,
                slip.payrollPeriod,
                _number(slip.basicSalary),
                _number(slip.rewardsAndBonuses),
                _number(slip.totalDeductions),
                _number(slip.netSalary),
                slip.status,
              ],
          ],
        ),
      ],
    );
  }

  static StaffReportExportDataset _attendanceDataset(
    StaffReportBundle bundle,
    String title,
    String period,
    String scope,
    bool redacted,
  ) {
    final List<EmployeeAttendanceSummary> rowsData =
        bundle.employeeAttendanceReport?.summary != null
            ? [bundle.employeeAttendanceReport!.summary]
            : (bundle.attendanceReport?.employees ?? const []);
    final headers = [
      'الكود',
      'الاسم',
      'القسم',
      'الوظيفة',
      'أيام الفترة',
      'المسجلة',
      'الحضور',
      'التأخير',
      'الغياب',
      'الإجازات',
      'الأذونات',
      'ساعات العمل',
      'الإضافي',
      'دقائق التأخير',
      'ساعات الأذونات',
      'نسبة الحضور %',
    ];
    final rows = <List<String>>[];
    for (final row in rowsData) {
      rows.add([
        row.staffId,
        row.staffName,
        row.department ?? '',
        row.position,
        _number(row.totalDaysInRange),
        _number(row.recordedDays),
        _number(row.presentDays),
        _number(row.lateDays),
        _number(row.absentDays),
        _number(row.leaveDays),
        _number(row.excusedDays),
        _number(row.totalWorkingHours),
        _number(row.totalOvertimeHours),
        _number(row.totalLateMinutes),
        _number(row.totalExcusedHours + row.totalPermissionHours),
        _number(row.attendanceRatePercent),
      ]);
    }
    double sum(double Function(EmployeeAttendanceSummary) pick) =>
        _round2(rowsData.fold<double>(0, (value, row) => value + pick(row)));
    int count(int Function(EmployeeAttendanceSummary) pick) =>
        rowsData.fold<int>(0, (value, row) => value + pick(row));
    final totals = [
      'الإجمالي',
      '',
      '',
      '',
      _number(count((row) => row.totalDaysInRange)),
      _number(count((row) => row.recordedDays)),
      _number(count((row) => row.presentDays)),
      _number(count((row) => row.lateDays)),
      _number(count((row) => row.absentDays)),
      _number(count((row) => row.leaveDays)),
      _number(count((row) => row.excusedDays)),
      _number(sum((row) => row.totalWorkingHours)),
      _number(sum((row) => row.totalOvertimeHours)),
      _number(count((row) => row.totalLateMinutes)),
      _number(sum((row) => row.totalExcusedHours + row.totalPermissionHours)),
      _number(
        rowsData.isEmpty
            ? 0.0
            : _round2(
                rowsData.fold<double>(
                      0,
                      (value, row) => value + row.attendanceRatePercent,
                    ) /
                    rowsData.length,
              ),
      ),
    ];
    final sections = <StaffReportExportSection>[];
    final employeeReport = bundle.employeeAttendanceReport;
    if (employeeReport != null) {
      sections.add(
        StaffReportExportSection(
          title: 'سجل الحضور اليومي',
          headers: [
            'التاريخ',
            'الحضور',
            'الانصراف',
            'الحالة',
            'ساعات العمل',
            'التأخير',
            'الإضافي',
            'ساعات الإذن',
            'الملاحظات',
          ],
          rows: [
            for (final entry in employeeReport.entries)
              [
                entry.date,
                _time(entry.checkInTime),
                _time(entry.checkOutTime),
                entry.status,
                _number(entry.workingHours),
                _number(entry.lateMinutes),
                _number(entry.overtimeHours),
                _number(entry.excusedHours + entry.permissionHours),
                entry.notes ?? '',
              ],
          ],
        ),
      );
    }
    return StaffReportExportDataset(
      title: title,
      subtitle: 'ملخص الحضور والالتزام',
      periodLabel: period,
      scopeLabel: scope,
      salaryRedacted: redacted,
      summaryMetrics: [
        MapEntry('عدد الموظفين', _number(rowsData.length)),
        MapEntry('أيام الحضور', totals[6]),
        MapEntry('أيام الغياب', totals[8]),
        MapEntry('دقائق التأخير', totals[13]),
        MapEntry('ساعات العمل', totals[11]),
      ],
      headers: headers,
      rows: rows,
      totalsRow: totals,
      dossierSections: sections,
    );
  }

  static StaffReportExportDataset _departureDataset(
    StaffReportBundle bundle,
    String title,
    String period,
    String scope,
    bool redacted,
  ) {
    final report = bundle.departureReport;
    if (report == null) return _emptyDataset(title, period, scope, redacted);
    final headers = [
      'الكود',
      'الاسم',
      'القسم',
      'الوظيفة',
      'أيام الانصراف المسجل',
      'أيام بدون انصراف',
      'أيام انصراف مبكر',
      'دقائق الانصراف المبكر',
      'ساعات العمل الفعلية',
      'متوسط الساعات',
      'متوسط الانصراف',
      'أبكر انصراف',
    ];
    final rows = <List<String>>[];
    for (final row in report.employees) {
      rows.add([
        row.staffId,
        row.staffName,
        row.department ?? '',
        row.position,
        _number(row.recordedCheckoutDays),
        _number(row.missingCheckoutDays),
        _number(row.earlyDepartureDays),
        _number(row.totalEarlyDepartureMinutes),
        _number(row.totalActualWorkingHours),
        _number(row.averageWorkingHours),
        row.averageCheckOutTime ?? '',
        row.earliestCheckOutTime ?? '',
      ]);
    }
    final t = report.totals;
    final totals = [
      'الإجمالي',
      '',
      '',
      '',
      _number(t.recordedCheckoutDays),
      _number(t.missingCheckoutDays),
      _number(t.earlyDepartureDays),
      _number(t.totalEarlyDepartureMinutes),
      _number(t.totalActualWorkingHours),
      _number(t.averageWorkingHours),
      '',
      '',
    ];
    return StaffReportExportDataset(
      title: title,
      subtitle: 'تحليل الانصراف ومواعيد الخروج',
      periodLabel: period,
      scopeLabel: scope,
      salaryRedacted: redacted,
      summaryMetrics: [
        MapEntry('عدد الموظفين', _number(t.employeesCount)),
        MapEntry('أيام انصراف مبكر', _number(t.earlyDepartureDays)),
        MapEntry('دقائق الانصراف المبكر', _number(t.totalEarlyDepartureMinutes)),
        MapEntry('أيام بدون انصراف', _number(t.missingCheckoutDays)),
        MapEntry('ساعات العمل الفعلية', _number(t.totalActualWorkingHours)),
      ],
      headers: headers,
      rows: rows,
      totalsRow: totals,
      dossierSections: report.entries.isEmpty
          ? const []
          : [
              StaffReportExportSection(
                title: 'سجل الانصراف اليومي',
                headers: [
                  'التاريخ',
                  'الحضور',
                  'الانصراف',
                  'الجدول',
                  'الحالة',
                  'دقائق مبكر',
                  'ساعات فعلية',
                  'بدون انصراف',
                  'ملاحظات',
                ],
                rows: [
                  for (final entry in report.entries)
                    [
                      entry.date,
                      _time(entry.checkInTime),
                      _time(entry.checkOutTime),
                      entry.scheduledEnd,
                      entry.status,
                      _number(entry.earlyDepartureMinutes),
                      _number(entry.actualWorkingHours),
                      entry.missingCheckOut ? 'نعم' : 'لا',
                      entry.notes ?? '',
                    ],
                ],
              ),
            ],
    );
  }

  static StaffReportExportDataset _advancesDataset(
    StaffReportBundle bundle,
    String title,
    String period,
    String scope,
    bool redacted,
  ) {
    final report = bundle.advancesReport;
    if (report == null) return _emptyDataset(title, period, scope, redacted);
    final headers = [
      'الكود',
      'الاسم',
      'القسم',
      'الوظيفة',
      'عدد السلف',
      'المصروف',
      'قيد الانتظار',
      'مرفوضة',
      'المسدود',
      'المتبقي',
      'أقساط نشطة',
      'بدء الخصم',
    ];
    final rows = <List<String>>[];
    for (final row in report.employees) {
      rows.add([
        row.staffId,
        row.staffName,
        row.department ?? '',
        row.position,
        _number(row.advancesCount),
        _number(row.disbursedTotal),
        _number(row.pendingTotal),
        _number(row.rejectedCount),
        _number(row.repaidTotal),
        _number(row.remainingTotal),
        _number(row.activeInstallmentsCount),
        row.nextDeductionPeriod ?? '',
      ]);
    }
    final t = report.totals;
    final totals = [
      'الإجمالي',
      '',
      '',
      '',
      _number(t.advancesCount),
      _number(t.disbursedTotal),
      _number(t.pendingTotal),
      _number(t.rejectedCount),
      _number(t.repaidTotal),
      _number(t.remainingTotal),
      _number(t.activeInstallmentsCount),
      '',
    ];
    return StaffReportExportDataset(
      title: title,
      subtitle: 'السلف وأقساط الخصم',
      periodLabel: period,
      scopeLabel: scope,
      salaryRedacted: redacted,
      summaryMetrics: [
        MapEntry('عدد السلف', _number(t.advancesCount)),
        MapEntry('المصروف', _number(t.disbursedTotal)),
        MapEntry('قيد الانتظار', _number(t.pendingTotal)),
        MapEntry('المسدود', _number(t.repaidTotal)),
        MapEntry('المتبقي', _number(t.remainingTotal)),
        MapEntry('أقساط نشطة', _number(t.activeInstallmentsCount)),
      ],
      headers: headers,
      rows: rows,
      totalsRow: totals,
      dossierSections: [
        StaffReportExportSection(
          title: 'تفاصيل السلف',
          headers: [
            'الرقم',
            'الكود',
            'الاسم',
            'المبلغ',
            'المسدود',
            'المتبقي',
            'الحالة',
            'تاريخ الطلب',
            'تاريخ الصرف',
            'الجدول',
            'السبب',
          ],
          rows: [
            for (final entry in report.entries)
              [
                _number(entry.id),
                entry.staffId,
                entry.staffName,
                _number(entry.amount),
                _number(entry.paidAmount),
                _number(entry.remainingAmount),
                entry.status,
                entry.requestDate,
                entry.paymentDate ?? '',
                entry.scheduleSummary,
                entry.reason ?? '',
              ],
          ],
        ),
      ],
    );
  }

  static StaffReportExportDataset _permissionsDataset(
    StaffReportBundle bundle,
    String title,
    String period,
    String scope,
    bool redacted,
  ) {
    final report = bundle.permissionsReport;
    if (report == null) return _emptyDataset(title, period, scope, redacted);
    final headers = [
      'الكود',
      'الاسم',
      'القسم',
      'الوظيفة',
      'عدد الأذونات',
      'إذن يوم كامل',
      'إذن جزئي',
      'إذن تأخير',
      'ساعات الأذونات',
      'ساعات معفية',
      'معتمدة',
    ];
    final rows = <List<String>>[];
    for (final row in report.employees) {
      rows.add([
        row.staffId,
        row.staffName,
        row.department ?? '',
        row.position,
        _number(row.totalCount),
        _number(row.fullDayCount),
        _number(row.partialCount),
        _number(row.lateExcuseCount),
        _number(row.totalPermissionHours),
        _number(row.totalExcusedHours),
        _number(row.approvedCount),
      ]);
    }
    final t = report.totals;
    final totals = [
      'الإجمالي',
      '',
      '',
      '',
      _number(t.totalCount),
      _number(t.fullDayCount),
      _number(t.partialCount),
      _number(t.lateExcuseCount),
      _number(t.totalPermissionHours),
      _number(t.totalExcusedHours),
      _number(t.approvedCount),
    ];
    return StaffReportExportDataset(
      title: title,
      subtitle: 'الأذونات والإجازات اليومية',
      periodLabel: period,
      scopeLabel: scope,
      salaryRedacted: redacted,
      summaryMetrics: [
        MapEntry('عدد الأذونات', _number(t.totalCount)),
        MapEntry('إذن يوم كامل', _number(t.fullDayCount)),
        MapEntry('إذن جزئي', _number(t.partialCount)),
        MapEntry('إذن تأخير', _number(t.lateExcuseCount)),
        MapEntry('ساعات الأذونات', _number(t.totalPermissionHours)),
        MapEntry('معتمدة', _number(t.approvedCount)),
      ],
      headers: headers,
      rows: rows,
      totalsRow: totals,
      dossierSections: [
        StaffReportExportSection(
          title: 'سجل الأذونات',
          headers: [
            'التاريخ',
            'الكود',
            'الاسم',
            'النوع',
            'الساعات',
            'الحالة',
            'اعتماد',
            'معتمد بواسطة',
            'ملاحظات',
          ],
          rows: [
            for (final entry in report.entries)
              [
                entry.date,
                entry.staffId,
                entry.staffName,
                entry.permissionTypeLabel,
                _number(entry.durationHours),
                entry.status,
                entry.approvalStatus,
                entry.approvedBy ?? '',
                entry.notes ?? '',
              ],
          ],
        ),
      ],
    );
  }

  static StaffReportExportDataset _rewardsPenaltiesDataset({
    required RewardsPenaltiesReport? report,
    required bool isPenalty,
    required String title,
    required String period,
    required String scope,
    required bool redacted,
  }) {
    if (report == null) return _emptyDataset(title, period, scope, redacted);
    final headers = [
      'الكود',
      'الاسم',
      'القسم',
      'الوظيفة',
      'عدد السجلات',
      'الإجمالي',
      'آخر تاريخ',
    ];
    final rows = <List<String>>[];
    for (final row in report.employees) {
      rows.add([
        row.staffId,
        row.staffName,
        row.department ?? '',
        row.position,
        _number(row.count),
        _number(row.totalAmount),
        row.latestDate ?? '',
      ]);
    }
    final t = report.totals;
    final totals = [
      'الإجمالي',
      '',
      '',
      '',
      _number(t.entriesCount),
      _number(t.totalAmount),
      '',
    ];
    final sectionTitle = isPenalty
        ? 'تفاصيل الخصومات والجزاءات'
        : 'تفاصيل المكافآت والإضافي';
    return StaffReportExportDataset(
      title: title,
      subtitle: isPenalty
          ? 'تقرير الخصومات والجزاءات اليدوية'
          : 'تقرير المكافآت والإضافي اليدوي',
      periodLabel: period,
      scopeLabel: scope,
      salaryRedacted: redacted,
      summaryMetrics: [
        MapEntry('عدد السجلات', _number(t.entriesCount)),
        MapEntry('عدد الموظفين', _number(t.employeesCount)),
        MapEntry('الإجمالي', _number(t.totalAmount)),
      ],
      headers: headers,
      rows: rows,
      totalsRow: totals,
      dossierSections: [
        StaffReportExportSection(
          title: sectionTitle,
          headers: [
            'الرقم',
            'التاريخ',
            'الكود',
            'الاسم',
            'التصنيف',
            'البيان / السبب',
            'المبلغ',
            'بواسطة',
            'ملاحظات',
          ],
          rows: [
            for (final entry in report.entries)
              [
                _number(entry.id),
                entry.effectiveDate,
                entry.staffId,
                entry.staffName,
                entry.categoryLabel,
                entry.title,
                _number(entry.amount),
                entry.issuedBy,
                entry.notes ?? '',
              ],
          ],
          totalsRow: [
            'الإجمالي',
            '',
            '',
            '',
            '',
            '${t.entriesCount} سجل',
            _number(t.totalAmount),
            '',
            '',
          ],
        ),
      ],
    );
  }

  static List<StaffReportExportSection> _dossierSections(
    EmployeeComprehensiveDossier dossier,
  ) {
    final sections = <StaffReportExportSection>[];
    final summary = dossier.attendance.summary;
    sections.add(
      StaffReportExportSection(
        title: 'الحضور',
        headers: [
          'أيام الفترة',
          'المسجلة',
          'الحضور',
          'التأخير',
          'الغياب',
          'الإجازات',
          'الأذونات',
          'ساعات العمل',
          'الإضافي',
          'دقائق التأخير',
          'النسبة %',
        ],
        rows: [
          [
            _number(summary.totalDaysInRange),
            _number(summary.recordedDays),
            _number(summary.presentDays),
            _number(summary.lateDays),
            _number(summary.absentDays),
            _number(summary.leaveDays),
            _number(summary.excusedDays),
            _number(summary.totalWorkingHours),
            _number(summary.totalOvertimeHours),
            _number(summary.totalLateMinutes),
            _number(summary.attendanceRatePercent),
          ],
        ],
      ),
    );
    sections.add(
      StaffReportExportSection(
        title: 'سجل الحضور اليومي',
        headers: [
          'التاريخ',
          'الحضور',
          'الانصراف',
          'الحالة',
          'ساعات العمل',
          'التأخير',
          'الإضافي',
          'ساعات الإذن',
          'الملاحظات',
        ],
        rows: [
          for (final entry in dossier.attendance.entries)
            [
              entry.date,
              _time(entry.checkInTime),
              _time(entry.checkOutTime),
              entry.status,
              _number(entry.workingHours),
              _number(entry.lateMinutes),
              _number(entry.overtimeHours),
              _number(entry.excusedHours + entry.permissionHours),
              entry.notes ?? '',
            ],
        ],
      ),
    );
    sections.add(
      StaffReportExportSection(
        title: 'الانصراف',
        headers: [
          'التاريخ',
          'الانصراف',
          'الجدول',
          'الحالة',
          'دقائق مبكر',
          'ساعات فعلية',
          'بدون انصراف',
        ],
        rows: [
          for (final entry in dossier.departure.entries)
            [
              entry.date,
              _time(entry.checkOutTime),
              entry.scheduledEnd,
              entry.status,
              _number(entry.earlyDepartureMinutes),
              _number(entry.actualWorkingHours),
              entry.missingCheckOut ? 'نعم' : 'لا',
            ],
        ],
      ),
    );
    sections.add(
      StaffReportExportSection(
        title: 'الأذونات',
        headers: [
          'التاريخ',
          'النوع',
          'الساعات',
          'الحالة',
          'اعتماد',
          'ملاحظات',
        ],
        rows: [
          for (final entry in dossier.permissions.entries)
            [
              entry.date,
              entry.permissionTypeLabel,
              _number(entry.durationHours),
              entry.status,
              entry.approvalStatus,
              entry.notes ?? '',
            ],
        ],
      ),
    );
    sections.add(
      StaffReportExportSection(
        title: 'السلف',
        headers: [
          'التاريخ',
          'المبلغ',
          'المسدود',
          'المتبقي',
          'الحالة',
          'الجدول',
        ],
        rows: [
          for (final entry in dossier.advances.entries)
            [
              entry.requestDate,
              _number(entry.amount),
              _number(entry.paidAmount),
              _number(entry.remainingAmount),
              entry.status,
              entry.scheduleSummary,
            ],
        ],
      ),
    );
    if (!dossier.salaryRestricted && dossier.payroll != null) {
      sections.add(
        StaffReportExportSection(
          title: 'الراتب',
          headers: [
            'الفترة',
            'الأساسي',
            'المستحقات',
            'الاستقطاعات',
            'الصافي',
            'الحالة',
          ],
          rows: [
            for (final slip in dossier.payroll!.slips)
              [
                slip.payrollPeriod,
                _number(slip.basicSalary),
                _number(slip.grossEarnings),
                _number(slip.totalDeductions),
                _number(slip.netSalary),
                slip.status,
              ],
          ],
        ),
      );
    }
    if (dossier.rewards != null && dossier.rewards!.entries.isNotEmpty) {
      sections.add(
        StaffReportExportSection(
          title: 'المكافآت والإضافي',
          headers: [
            'التاريخ',
            'التصنيف',
            'البيان / السبب',
            'المبلغ',
            'بواسطة',
            'ملاحظات',
          ],
          rows: [
            for (final entry in dossier.rewards!.entries)
              [
                entry.effectiveDate,
                entry.categoryLabel,
                entry.title,
                _number(entry.amount),
                entry.issuedBy,
                entry.notes ?? '',
              ],
          ],
          totalsRow: [
            'الإجمالي',
            '',
            '${dossier.rewards!.entries.length} سجل',
            _number(dossier.rewards!.totals.totalAmount),
            '',
            '',
          ],
        ),
      );
    }
    if (dossier.penalties != null && dossier.penalties!.entries.isNotEmpty) {
      sections.add(
        StaffReportExportSection(
          title: 'الخصومات والجزاءات',
          headers: [
            'التاريخ',
            'التصنيف',
            'البيان / السبب',
            'المبلغ',
            'بواسطة',
            'ملاحظات',
          ],
          rows: [
            for (final entry in dossier.penalties!.entries)
              [
                entry.effectiveDate,
                entry.categoryLabel,
                entry.title,
                _number(entry.amount),
                entry.issuedBy,
                entry.notes ?? '',
              ],
          ],
          totalsRow: [
            'الإجمالي',
            '',
            '${dossier.penalties!.entries.length} سجل',
            _number(dossier.penalties!.totals.totalAmount),
            '',
            '',
          ],
        ),
      );
    }
    sections.add(
      StaffReportExportSection(
        title: 'الخط الزمني',
        headers: ['التاريخ', 'الفئة', 'الحدث', 'التفاصيل', 'القيمة', 'الحالة'],
        rows: [
          for (final event in dossier.timeline)
            [
              event.timestamp.toIso8601String(),
              event.category,
              event.title,
              event.subtitle,
              event.amountOrHours == null ? '' : _number(event.amountOrHours),
              event.status,
            ],
        ],
      ),
    );
    return sections;
  }

  static StaffReportExportDataset _emptyDataset(
    String title,
    String period,
    String scope,
    bool redacted,
  ) => StaffReportExportDataset(
    title: title,
    subtitle: 'لا توجد بيانات للفترة المحددة',
    periodLabel: period,
    scopeLabel: scope,
    salaryRedacted: redacted,
    summaryMetrics: const [MapEntry('عدد السجلات', '0')],
    headers: const ['البيان', 'القيمة'],
    rows: const [],
    totalsRow: const ['الإجمالي', '0'],
    dossierSections: const [],
  );

  static String buildCsvString(StaffReportExportDataset dataset) {
    final buffer = StringBuffer();
    void writeRow(List<String> cells) =>
        buffer.writeln(cells.map(_csvCell).join(','));
    writeRow(['تقرير الموظفين - ${dataset.title}']);
    writeRow([dataset.subtitle]);
    writeRow(['الفترة', dataset.periodLabel]);
    writeRow(['النطاق', dataset.scopeLabel]);
    writeRow(['الرواتب', dataset.salaryRedacted ? 'مخفية' : 'ظاهرة']);
    writeRow([]);
    writeRow(['ملخص المؤشرات', 'القيمة']);
    for (final metric in dataset.summaryMetrics) {
      writeRow([metric.key, metric.value]);
    }
    writeRow([]);
    writeRow(dataset.headers);
    for (final row in dataset.rows) {
      writeRow(row);
    }
    writeRow(dataset.totalsRow);
    for (final section in dataset.dossierSections) {
      writeRow([]);
      writeRow([section.title]);
      writeRow(section.headers);
      for (final row in section.rows) {
        writeRow(row);
      }
      if (section.totalsRow != null) writeRow(section.totalsRow!);
    }
    return buffer.toString();
  }

  static Uint8List buildCsvBytes(StaffReportExportDataset dataset) {
    final text = utf8.encode(buildCsvString(dataset));
    return Uint8List.fromList(<int>[0xEF, 0xBB, 0xBF, ...text]);
  }

  static Uint8List buildExcelBytes(StaffReportExportDataset dataset) {
    final excel = xl.Excel.createExcel();
    final defaultSheet = excel.getDefaultSheet();
    if (defaultSheet != null && defaultSheet.isNotEmpty) {
      excel.rename(defaultSheet, 'الملخص');
    }
    final sheet = excel['الملخص'];
    var rowIndex = 0;
    void writeRow(List<String> values) {
      for (var column = 0; column < values.length; column++) {
        sheet
            .cell(
              xl.CellIndex.indexByColumnRow(
                columnIndex: column,
                rowIndex: rowIndex,
              ),
            )
            .value = _numeric(values[column]) ?? xl.TextCellValue(values[column]);
      }
      rowIndex++;
    }

    writeRow([dataset.title]);
    writeRow([dataset.subtitle]);
    writeRow(['الفترة', dataset.periodLabel]);
    writeRow(['النطاق', dataset.scopeLabel]);
    writeRow(['الرواتب', dataset.salaryRedacted ? 'مخفية' : 'ظاهرة']);
    rowIndex++;
    writeRow(['ملخص المؤشرات', 'القيمة']);
    for (final metric in dataset.summaryMetrics) {
      writeRow([metric.key, metric.value]);
    }
    rowIndex++;
    writeRow(dataset.headers);
    for (final row in dataset.rows) {
      writeRow(row);
    }
    writeRow(dataset.totalsRow);

    final usedNames = <String>{'الملخص'};
    for (final section in dataset.dossierSections) {
      var name = section.title.replaceAll(RegExp(r'[\\/*?:\[\]]'), '');
      if (name.isEmpty) name = 'قسم';
      if (name.length > 31) name = name.substring(0, 31);
      var unique = name;
      var suffix = 2;
      while (usedNames.contains(unique)) {
        final tail = ' ($suffix)';
        unique = '${name.substring(0, (31 - tail.length).clamp(0, name.length))}$tail';
        suffix++;
      }
      usedNames.add(unique);
      final sectionSheet = excel[unique];
      var sectionRow = 0;
      void writeSectionRow(List<String> values) {
        for (var column = 0; column < values.length; column++) {
          sectionSheet
              .cell(
                xl.CellIndex.indexByColumnRow(
                  columnIndex: column,
                  rowIndex: sectionRow,
                ),
              )
              .value =
                  _numeric(values[column]) ?? xl.TextCellValue(values[column]);
        }
        sectionRow++;
      }
      writeSectionRow(section.headers);
      for (final row in section.rows) {
        writeSectionRow(row);
      }
      if (section.totalsRow != null) writeSectionRow(section.totalsRow!);
    }

    return Uint8List.fromList(excel.save()!);
  }

  static Future<Uint8List> buildPdfBytes(
    StaffReportExportDataset dataset, {
    pw.Font? fontOverride,
    PdfPageFormat? pageFormat,
  }) async {
    final font =
        fontOverride ??
        pw.Font.ttf(
          await rootBundle.load('assets/fonts/NotoNaskhArabic-Regular.ttf'),
        );
    final boldFont = font;
    final pdf = pw.Document();
    final effectiveFormat = pageFormat ?? PdfPageFormat.a4.landscape;

    Map<int, pw.TableColumnWidth> columnWidthsFor(List<String> cols) {
      return <int, pw.TableColumnWidth>{
        for (var i = 0; i < cols.length; i++)
          i: pw.FlexColumnWidth(_columnFlexForHeader(cols[i])),
      };
    }

    pw.Table buildTable(
      List<String> headers,
      List<List<String>> rows,
      List<String>? totalsRow, {
      bool summaryRow = false,
    }) {
      // Reverse columns visually so primary Arabic columns start on the right
      // edge while keeping string content in logical order for pw.TextDirection.rtl.
      final reversedHeaders = headers.reversed.toList();
      final data = rows.map((row) => row.reversed.toList()).toList();
      final hasTotalsRow = totalsRow != null && totalsRow.isNotEmpty;
      if (hasTotalsRow) {
        data.add(totalsRow.reversed.toList());
      }
      final colCount = reversedHeaders.length;
      final headerFontSize = colCount > 15
          ? 5.6
          : (colCount > 10 ? 6.8 : 8.0);
      final cellFontSize = colCount > 15
          ? 5.6
          : (colCount > 10 ? 6.5 : 7.5);
      final hPad = colCount > 15 ? 1.5 : (colCount > 10 ? 2.5 : 4.0);
      final vPad = colCount > 15 ? 2.0 : (colCount > 10 ? 2.0 : 3.0);
      final totalsRowNum = data.length;

      final table = pw.TableHelper.fromTextArray(
        headers: reversedHeaders,
        data: data,
        border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
        tableWidth: pw.TableWidth.max,
        columnWidths: columnWidthsFor(reversedHeaders),
        headerStyle: pw.TextStyle(
          font: boldFont,
          fontSize: headerFontSize,
          color: PdfColors.white,
        ),
        headerDecoration: const pw.BoxDecoration(color: PdfColors.teal700),
        cellStyle: pw.TextStyle(
          font: summaryRow ? boldFont : font,
          fontSize: cellFontSize,
        ),
        textStyleBuilder: hasTotalsRow
            ? (colIndex, cellData, rowNum) => rowNum == totalsRowNum
                ? pw.TextStyle(font: boldFont, fontSize: cellFontSize)
                : pw.TextStyle(
                    font: summaryRow ? boldFont : font,
                    fontSize: cellFontSize,
                  )
            : null,
        cellDecoration: hasTotalsRow
            ? (colIndex, cellData, rowNum) => rowNum == totalsRowNum
                ? const pw.BoxDecoration(color: PdfColors.teal50)
                : const pw.BoxDecoration()
            : null,
        headerDirection: pw.TextDirection.rtl,
        tableDirection: pw.TextDirection.rtl,
        cellAlignment: pw.Alignment.center,
        headerAlignment: pw.Alignment.center,
        cellPadding: pw.EdgeInsets.symmetric(horizontal: hPad, vertical: vPad),
      );
      return table;
    }

    List<pw.Widget> buildKpiRows(List<MapEntry<String, String>> metrics) {
      if (metrics.isEmpty) return const [];
      // Flip chunk items inside each Row so visual reading starts on the right.
      final rows = <pw.Widget>[];
      const perRow = 4;
      for (var i = 0; i < metrics.length; i += perRow) {
        final chunk = metrics.skip(i).take(perRow).toList();
        final children = <pw.Widget>[];
        for (var j = 0; j < perRow; j++) {
          if (j > 0) children.add(pw.SizedBox(width: 6));
          if (j < chunk.length) {
            final metric = chunk[j];
            children.add(
              pw.Expanded(
                child: pw.Container(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.grey100,
                    border: pw.Border.all(color: PdfColors.grey300),
                  ),
                  child: pw.Text(
                    '${metric.key}: ${metric.value}',
                    textDirection: pw.TextDirection.rtl,
                    textAlign: pw.TextAlign.center,
                    style: pw.TextStyle(font: font, fontSize: 8),
                  ),
                ),
              ),
            );
          } else {
            children.add(pw.Expanded(child: pw.SizedBox()));
          }
        }
        rows.add(
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 6),
            child: pw.Row(children: children.reversed.toList()),
          ),
        );
      }
      return rows;
    }

    final pageMargin = dataset.headers.length > 14 ? 14.0 : 20.0;

    pdf.addPage(
      pw.MultiPage(
        pageFormat: effectiveFormat,
        textDirection: pw.TextDirection.rtl,
        theme: pw.ThemeData.withFont(base: font, bold: boldFont),
        margin: pw.EdgeInsets.all(pageMargin),
        build: (context) => [
          pw.Header(
            level: 0,
            child: pw.Text(
              dataset.title,
              textDirection: pw.TextDirection.rtl,
              style: pw.TextStyle(font: boldFont, fontSize: 18),
            ),
          ),
          pw.Text(
            dataset.subtitle,
            textDirection: pw.TextDirection.rtl,
            style: pw.TextStyle(font: font, fontSize: 11),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            'الفترة: ${dataset.periodLabel}',
            textDirection: pw.TextDirection.rtl,
            style: pw.TextStyle(font: font, fontSize: 9),
          ),
          pw.Text(
            'النطاق: ${dataset.scopeLabel}',
            textDirection: pw.TextDirection.rtl,
            style: pw.TextStyle(font: font, fontSize: 9),
          ),
          if (dataset.salaryRedacted)
            pw.Text(
              'بيانات الرواتب مخفية',
              textDirection: pw.TextDirection.rtl,
              style: pw.TextStyle(
                font: boldFont,
                fontSize: 9,
                color: PdfColors.red700,
              ),
            ),
          pw.SizedBox(height: 8),
          ...buildKpiRows(dataset.summaryMetrics),
          pw.SizedBox(height: 6),
          buildTable(dataset.headers, dataset.rows, dataset.totalsRow),
          for (final section in dataset.dossierSections) ...[
            pw.SizedBox(height: 12),
            pw.Header(level: 1, text: section.title),
            buildTable(
              section.headers,
              section.rows,
              section.totalsRow,
              summaryRow: section.totalsRow != null,
            ),
          ],
        ],
      ),
    );
    return pdf.save();
  }

  static double _columnFlexForHeader(String header) {
    final trimmed = header.trim();
    if (trimmed == 'الاسم') return 2.2;
    if (trimmed == 'القسم' ||
        trimmed == 'الوظيفة' ||
        trimmed == 'جدول الخصم' ||
        trimmed == 'السبب' ||
        trimmed == 'ملاحظات' ||
        trimmed == 'التفاصيل' ||
        trimmed == 'الحدث') {
      return 1.5;
    }
    if (trimmed == 'الكود' ||
        trimmed == 'التاريخ' ||
        trimmed == 'الفترة' ||
        trimmed == 'الوقت' ||
        trimmed == 'الحالة') {
      return 1.25;
    }
    return 1.0;
  }

  static String _titleFor(StaffReportType type) => switch (type) {
    StaffReportType.comprehensive => 'التقرير الشامل للموظفين',
    StaffReportType.payroll => 'تقرير الرواتب',
    StaffReportType.attendance => 'تقرير الحضور',
    StaffReportType.departure => 'تقرير الانصراف',
    StaffReportType.advances => 'تقرير السلف',
    StaffReportType.permissions => 'تقرير الأذونات',
    StaffReportType.rewards => 'تقرير المكافآت والإضافي',
    StaffReportType.penalties => 'تقرير الخصومات والجزاءات',
  };

  static String _scopeLabel(StaffReportScope scope) => switch (scope) {
    StaffReportScope.allEmployees => 'جميع الموظفين',
    StaffReportScope.singleEmployee => 'موظف واحد',
  };

  static String _csvCell(String value) {
    final needsQuotes =
        value.contains(',') ||
        value.contains('"') ||
        value.contains('\n') ||
        value.contains('\r');
    final escaped = value.replaceAll('"', '""');
    return needsQuotes ? '"$escaped"' : escaped;
  }

  static xl.CellValue? _numeric(String raw) {
    final value = raw.trim();
    if (!RegExp(r'^-?\d+(\.\d+)?$').hasMatch(value)) return null;
    final parsed = double.tryParse(value);
    if (parsed == null || parsed.isNaN || parsed.isInfinite) return null;
    return xl.DoubleCellValue(parsed);
  }

  static String _time(DateTime? value) => value == null
      ? ''
      : '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';

  static String _number(Object? value) {
    if (value == null) return '0';
    final number = switch (value) {
      final num number => number,
      final String text => num.tryParse(text),
      _ => null,
    };
    if (number == null || number.isNaN || number.isInfinite) return '0';
    final rounded = (number.toDouble() * 100).round() / 100.0;
    return rounded == rounded.roundToDouble()
        ? rounded.round().toString()
        : rounded.toString();
  }

  static double _round2(double value) => (value * 100).round() / 100.0;
}
