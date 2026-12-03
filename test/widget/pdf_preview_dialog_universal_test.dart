import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pos_offline_desktop/core/database/app_database.dart';
import 'package:pos_offline_desktop/l10n/app_localizations.dart';
import 'package:pos_offline_desktop/ui/staff/services/staff_payroll_statement_generator.dart';
import 'package:pos_offline_desktop/ui/widgets/pdf_preview_dialog.dart';
import 'package:printing/printing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late pw.Font arabicFont;

  setUpAll(() {
    final fontBytes = File(
      'assets/fonts/NotoNaskhArabic-Regular.ttf',
    ).readAsBytesSync();
    arabicFont = pw.Font.ttf(fontBytes.buffer.asByteData());
  });

  Future<Uint8List> samplePdfBytes(PdfPageFormat format) async {
    final pdf = pw.Document();
    pdf.addPage(
      pw.Page(
        pageFormat: format,
        theme: pw.ThemeData.withFont(base: arabicFont, bold: arabicFont),
        build: (_) => pw.Center(
          child: pw.Text(
            'معاينة تقرير تجريبي',
            textDirection: pw.TextDirection.rtl,
          ),
        ),
      ),
    );
    return pdf.save();
  }

  test(
    'wired report and statement generators route through PdfPreviewDialog rather than direct Printing.layoutPdf',
    () {
      const guardedFiles = [
        'lib/ui/staff/services/staff_payroll_statement_generator.dart',
        'lib/ui/reports/widgets/customer_monthly_report_page.dart',
        'lib/ui/customer/services/enhanced_customer_statement_generator.dart',
        'lib/ui/supplier/services/supplier_statement_generator.dart',
        'lib/core/services/purchases_pdf_service.dart',
        'lib/core/services/price_list_print_service.dart',
        'lib/core/services/export_service.dart',
      ];
      for (final path in guardedFiles) {
        final content = File(path).readAsStringSync();
        expect(
          content,
          contains('PdfPreviewDialog.presentPdf'),
          reason: '$path should route PDF output to PdfPreviewDialog.presentPdf',
        );
        expect(
          content.contains('Printing.layoutPdf'),
          isFalse,
          reason: '$path should not bypass PdfPreviewDialog via Printing.layoutPdf',
        );
      }
    },
  );

  testWidgets(
    'PdfPreviewDialog.presentPdf opens in-app preview with explicit BuildContext',
    (tester) async {
      late BuildContext hostContext;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ar'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) {
                hostContext = context;
                return const Center(child: Text('Host'));
              },
            ),
          ),
        ),
      );

      final future = PdfPreviewDialog.presentPdf(
        context: hostContext,
        title: 'تقرير مبيعات تجريبي',
        fileName: 'sample_report.pdf',
        buildPdf: samplePdfBytes,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byType(PdfPreviewDialog), findsOneWidget);
      expect(find.byType(PdfPreview), findsOneWidget);
      expect(find.text('تقرير مبيعات تجريبي'), findsOneWidget);
      expect(find.text('حفظ PDF'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.close));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await future;
      expect(find.byType(PdfPreviewDialog), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'PdfPreviewDialog.presentPdf opens via registered navigatorKey when context is omitted',
    (tester) async {
      final navKey = GlobalKey<NavigatorState>();
      PdfPreviewDialog.registerNavigatorKey(navKey);
      addTearDown(() => PdfPreviewDialog.unregisterNavigatorKey(navKey));

      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navKey,
          locale: const Locale('ar'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: Center(child: Text('RouterHost'))),
        ),
      );

      final future = PdfPreviewDialog.presentPdf(
        title: 'كشف حساب مورد تجريبي',
        fileName: 'supplier_test.pdf',
        buildPdf: samplePdfBytes,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byType(PdfPreviewDialog), findsOneWidget);
      expect(find.text('كشف حساب مورد تجريبي'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.close));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await future;
      expect(find.byType(PdfPreviewDialog), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'StaffPayrollStatementGenerator opens in-app PdfPreviewDialog cleanly',
    (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      final now = DateTime(2026, 11, 1);
      final staff = Staff(
        id: 1,
        staffId: 'ST-301',
        name: 'موظف رواتب تجريبي',
        position: 'محاسب',
        employmentType: 'full_time',
        basicSalary: 5000,
        hireDate: now,
        status: 'active',
        createdAt: now,
        updatedAt: now,
        isActive: true,
        useDefaultSchedule: true,
      );
      final payroll = Payroll(
        id: 1,
        staffId: 'ST-301',
        payrollPeriod: '2026-11',
        periodStart: now,
        periodEnd: DateTime(2026, 11, 30),
        basicSalary: 5000,
        overtimeHours: 0,
        overtimePay: 200,
        allowances: 300,
        deductions: 100,
        advances: 0,
        taxes: 0,
        insurance: 0,
        otherDeductions: 0,
        netSalary: 5400,
        workingDays: 26,
        presentDays: 26,
        absentDays: 0,
        leaveDays: 0,
        status: 'paid',
        bonus: 0,
        commission: 0,
        incentives: 0,
        rewardsTotal: 0,
        penaltiesTotal: 0,
        lateDays: 0,
        lateDeduction: 0,
        lateHours: 0,
        permissionHours: 0,
        permissionDeduction: 0,
        createdAt: now,
        updatedAt: now,
      );

      late BuildContext hostContext;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ar'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) {
                hostContext = context;
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      final future = StaffPayrollStatementGenerator.generateAndPrintAll(
        context: hostContext,
        db: db,
        payrolls: [payroll],
        staffMap: {staff.staffId: staff},
        period: '2026-11',
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(PdfPreviewDialog), findsOneWidget);
      expect(find.text('كشف حساب كلي - 2026-11'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.close));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await future;
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'BUG-041: sanitizeFileName strips illegal filename chars and appends .pdf',
    () {
      expect(
        PdfPreviewDialog.sanitizeFileName('attendance_EMP/01:test*.pdf'),
        'attendance_EMP_01_test_.pdf',
      );
      expect(
        PdfPreviewDialog.sanitizeFileName('monthly_summary'),
        'monthly_summary.pdf',
      );
      expect(PdfPreviewDialog.sanitizeFileName('   '), 'report.pdf');
    },
  );

  testWidgets(
    'BUG-041: cancelling saveFile picker does not fall back to auto-saving',
    (tester) async {
      PdfPreviewDialog.saveFilePickerOverride =
          ({dialogTitle, fileName}) async => null;
      addTearDown(() {
        PdfPreviewDialog.saveFilePickerOverride = null;
      });

      late BuildContext hostContext;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                hostContext = context;
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      final future = PdfPreviewDialog.presentPdf(
        context: hostContext,
        title: 'تقرير اختبار الإلغاء',
        fileName: 'cancel_check',
        buildPdf: samplePdfBytes,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      await tester.tap(find.text('حفظ PDF'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.textContaining('تم حفظ الملف'), findsNothing);

      await tester.tap(find.byIcon(Icons.close));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await future;
      expect(tester.takeException(), isNull);
    },
  );
}
