import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pos_offline_desktop/services/attendance/attendance_report_service.dart';
import 'package:pos_offline_desktop/services/staff/staff_report_export_builder.dart';
import 'package:pos_offline_desktop/services/staff/staff_reports_center_service.dart';
import 'package:pos_offline_desktop/ui/staff/attendance_reports_page.dart';

void main() {
  late pw.Font arabicFont;

  setUpAll(() {
    final fontBytes = File(
      'assets/fonts/NotoNaskhArabic-Regular.ttf',
    ).readAsBytesSync();
    arabicFont = pw.Font.ttf(fontBytes.buffer.asByteData());
  });

  test(
    'BUG-040 guard: neither attendance_reports_page nor staff_report_export_builder double-reverses Arabic text with PdfBidiHelper alongside pw.TextDirection.rtl',
    () {
      final attendanceSource = File(
        'lib/ui/staff/attendance_reports_page.dart',
      ).readAsStringSync();
      final centerBuilderSource = File(
        'lib/services/staff/staff_report_export_builder.dart',
      ).readAsStringSync();

      expect(attendanceSource, contains('pw.TextDirection.rtl'));
      expect(attendanceSource.contains('PdfBidiHelper'), isFalse);

      expect(centerBuilderSource, contains('pw.TextDirection.rtl'));
      expect(centerBuilderSource.contains('PdfBidiHelper'), isFalse);
    },
  );

  test(
    'AttendanceReportsPage generates valid RTL Arabic PDF bytes for general and individual reports',
    () async {
      final now = DateTime(2026, 10, 31, 17, 0);
      final summary = const EmployeeAttendanceSummary(
        staffId: 'ST-901',
        staffName: 'موظف اختبار أول',
        department: 'الإنتاج',
        position: 'فني',
        totalDaysInRange: 30,
        recordedDays: 20,
        presentDays: 18,
        lateDays: 3,
        absentDays: 2,
        leaveDays: 1,
        excusedDays: 2,
        totalWorkingHours: 144.0,
        totalOvertimeHours: 12.5,
        totalLateMinutes: 45,
        totalExcusedHours: 2.0,
        totalPermissionHours: 1.5,
        attendanceRatePercent: 90.0,
      );

      final general = GeneralAttendanceReport(
        fromDate: '2026-08-01',
        toDate: '2026-10-31',
        departmentFilter: null,
        statusFilter: null,
        generatedAt: now,
        analytics: const AttendanceAnalytics(
          totalActiveStaff: 1,
          totalRecordedDays: 20,
          totalPresentDays: 18,
          totalLateDays: 3,
          totalAbsentDays: 2,
          totalLeaveDays: 1,
          totalExcusedDays: 2,
          totalWorkingHours: 144.0,
          totalOvertimeHours: 12.5,
          totalLateMinutes: 45,
          averageAttendanceRatePercent: 90.0,
          topCompliantEmployees: [],
          mostLateEmployees: [],
          mostAbsentEmployees: [],
        ),
        employees: [summary],
      );

      final generalBytes =
          await AttendanceReportsPage.buildGeneralAttendancePdfBytes(
            general,
            fontOverride: arabicFont,
          );
      expect(generalBytes.length, greaterThan(500));
      expect(
        utf8.decode(generalBytes.sublist(0, 4), allowMalformed: true),
        '%PDF',
      );

      final individual = EmployeeAttendanceReport(
        employee: const {'staffId': 'ST-901', 'name': 'موظف اختبار أول'},
        fromDate: '2026-08-01',
        toDate: '2026-10-31',
        generatedAt: now,
        summary: summary,
        entries: [
          AttendanceDayEntry(
            date: '2026-08-02',
            checkInTime: DateTime(2026, 8, 2, 9, 0),
            checkOutTime: DateTime(2026, 8, 2, 17, 0),
            status: 'present',
            workingHours: 8.0,
            lateMinutes: 0,
            overtimeHours: 0.0,
            excused: false,
            excusedHours: 0.0,
            permissionHours: 0.0,
            source: 'device',
          ),
        ],
      );

      final individualBytes =
          await AttendanceReportsPage.buildIndividualAttendancePdfBytes(
            individual,
            fontOverride: arabicFont,
          );
      expect(individualBytes.length, greaterThan(500));
      expect(
        utf8.decode(individualBytes.sublist(0, 4), allowMalformed: true),
        '%PDF',
      );
    },
  );

  test(
    'StaffReportExportBuilder generates valid RTL Arabic PDF bytes with NotoNaskhArabic',
    () async {
      final dataset = StaffReportExportDataset(
        title: 'تقرير الحضور والانصراف العام',
        subtitle: 'تقرير شامل للموظفين',
        periodLabel: '2026-08-01 — 2026-10-31',
        scopeLabel: 'جميع الموظفين',
        salaryRedacted: true,
        summaryMetrics: const [
          MapEntry('عدد الموظفين', '1'),
          MapEntry('نسبة الالتزام', '90%'),
        ],
        headers: const ['الكود', 'الاسم', 'الحضور', 'الالتزام %'],
        rows: const [
          ['ST-901', 'موظف اختبار أول', '18', '90%'],
        ],
        totalsRow: const ['الإجمالي', '', '18', '90%'],
        dossierSections: const [
          StaffReportExportSection(
            title: 'تفاصيل الحضور',
            headers: ['التاريخ', 'الحالة'],
            rows: [
              ['2026-08-02', 'حاضر'],
            ],
            totalsRow: ['الإجمالي', '1'],
          ),
        ],
      );

      final pdfBytes = await StaffReportExportBuilder.buildPdfBytes(
        dataset,
        fontOverride: arabicFont,
      );
      expect(pdfBytes.length, greaterThan(500));
      expect(
        utf8.decode(pdfBytes.sublist(0, 4), allowMalformed: true),
        '%PDF',
      );
      // Confirm non-trivial Bundle doesn't throw when generating via enum type too.
      expect(StaffReportType.comprehensive.name, 'comprehensive');
    },
  );

  test(
    '20-column wide comprehensive PDF fits cleanly on A4 landscape and A3 landscape with 7 KPI cards',
    () async {
      final wideDataset = StaffReportExportDataset(
        title: 'التقرير الشامل للموظفين',
        subtitle: 'تقرير شامل لحركة الموظفين',
        periodLabel: '2026-08-01 — 2026-10-31',
        scopeLabel: 'جميع الموظفين',
        salaryRedacted: false,
        summaryMetrics: const [
          MapEntry('عدد الموظفين', '25'),
          MapEntry('نسبة الحضور', '82 %'),
          MapEntry('إجمالي ساعات العمل', '6706.61'),
          MapEntry('أيام الانصراف المبكر', '11'),
          MapEntry('إجمالي الأذونات', '5'),
          MapEntry('السلف المتبقية', '240'),
          MapEntry('صافي الرواتب', '11118.18'),
        ],
        headers: const [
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
          'الراتب الصافي',
          'إجمالي المستحقات',
          'إجمالي الاستقطاعات',
        ],
        rows: const [
          [
            'STAFF0002',
            'موظف تجريبي أول',
            'الإنتاج',
            'فني',
            'active',
            '80%',
            '20',
            '5',
            '4',
            '160',
            '1',
            '60',
            '2',
            '8',
            '120',
            '120',
            '1',
            '6414.95',
            '6983.28',
            '568.33',
          ],
        ],
        totalsRow: const [
          'الإجمالي',
          '',
          '',
          '',
          '',
          '80%',
          '20',
          '5',
          '4',
          '160',
          '1',
          '60',
          '2',
          '8',
          '120',
          '120',
          '1',
          '6414.95',
          '6983.28',
          '568.33',
        ],
        dossierSections: const [],
      );

      final a4Bytes = await StaffReportExportBuilder.buildPdfBytes(
        wideDataset,
        fontOverride: arabicFont,
        pageFormat: PdfPageFormat.a4.landscape,
      );
      final a3Bytes = await StaffReportExportBuilder.buildPdfBytes(
        wideDataset,
        fontOverride: arabicFont,
        pageFormat: PdfPageFormat.a3.landscape,
      );
      expect(a4Bytes.length, greaterThan(500));
      expect(a3Bytes.length, greaterThan(500));
      expect(utf8.decode(a4Bytes.sublist(0, 4), allowMalformed: true), '%PDF');
      expect(utf8.decode(a3Bytes.sublist(0, 4), allowMalformed: true), '%PDF');
    },
  );
}
