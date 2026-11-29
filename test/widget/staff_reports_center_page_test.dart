import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pos_offline_desktop/core/config/app_flavor.dart';
import 'package:pos_offline_desktop/core/database/app_database.dart';
import 'package:pos_offline_desktop/core/models/user_model.dart';
import 'package:pos_offline_desktop/core/provider/app_database_provider.dart';
import 'package:pos_offline_desktop/core/provider/auth_provider.dart';
import 'package:pos_offline_desktop/l10n/app_localizations.dart';
import 'package:pos_offline_desktop/ui/staff/staff_reports_center_page.dart';
import 'package:pos_offline_desktop/ui/staff/widgets/staff_pdf_preview_dialog.dart';
import 'package:printing/printing.dart';

class _TestAuthNotifier extends AuthNotifier {
  _TestAuthNotifier(super.storage, super.db, User initialUser) {
    state = initialUser;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (MethodCall methodCall) async => '.',
      );

  late AppDatabase db;

  User buildUser(UserRole role) => User(
    id: 1,
    username: 'test_${role.name}',
    passwordHash: 'hash',
    fullName: 'Test User',
    role: role,
    createdAt: DateTime(2026, 1, 1),
  );

  setUp(() async {
    AppFlavor.initialize(Flavor.base);
    db = AppDatabase(NativeDatabase.memory());

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final monthStart = DateTime(now.year, now.month, 1);

    await db.staffManagementDao.addStaff(
      StaffTableCompanion.insert(
        staffId: 'ST-201',
        name: 'موظف تجريبي 1',
        department: const Value('الإنتاج'),
        position: 'مشغل',
        employmentType: 'full_time',
        basicSalary: 5000,
        hireDate: monthStart,
        status: 'active',
        createdAt: now,
        updatedAt: now,
      ),
    );
    await db.staffManagementDao.addStaff(
      StaffTableCompanion.insert(
        staffId: 'ST-202',
        name: 'موظف تجريبي 2',
        department: const Value('الإدارة'),
        position: 'محاسب',
        employmentType: 'full_time',
        basicSalary: 6500,
        hireDate: monthStart,
        status: 'active',
        createdAt: now,
        updatedAt: now,
      ),
    );

    await db.staffManagementDao.addAttendance(
      AttendanceTableCompanion.insert(
        staffId: 'ST-201',
        date: today,
        status: 'present',
        workingHours: const Value(8.0),
        checkInTime: Value(today.add(const Duration(hours: 9))),
        checkOutTime: Value(today.add(const Duration(hours: 17))),
        createdAt: now,
        updatedAt: now,
      ),
    );
    await db.staffManagementDao.addAttendance(
      AttendanceTableCompanion.insert(
        staffId: 'ST-202',
        date: today,
        status: 'excused_late',
        excused: const Value(true),
        lateMinutes: const Value(15),
        workingHours: const Value(7.5),
        approvedBy: const Value('manager'),
        createdAt: now,
        updatedAt: now,
      ),
    );

    await db.staffManagementDao.addPayroll(
      PayrollTableCompanion.insert(
        staffId: 'ST-201',
        payrollPeriod: '${now.year}-${now.month.toString().padLeft(2, '0')}',
        periodStart: monthStart,
        periodEnd: today,
        basicSalary: 5000,
        allowances: const Value(300),
        deductions: const Value(100),
        netSalary: 5200,
        status: 'paid',
        createdAt: now,
        updatedAt: now,
      ),
    );

    await db.staffManagementDao.addAdvance(
      StaffAdvancesCompanion.insert(
        staffId: 'ST-201',
        amount: 600,
        paidAmount: const Value(200),
        requestDate: today,
        status: 'approved',
        createdAt: now,
        updatedAt: now,
      ),
    );
  });

  tearDown(() async {
    AppFlavor.initialize(Flavor.base);
    await db.close();
  });

  Widget wrap(
    Widget child, {
    ThemeMode themeMode = ThemeMode.dark,
    UserRole role = UserRole.admin,
  }) {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        authProvider.overrideWith(
          (ref) => _TestAuthNotifier(
            ref.read(secureStorageProvider),
            db,
            buildUser(role),
          ),
        ),
      ],
      child: MaterialApp(
        theme: ThemeData.light(useMaterial3: true),
        darkTheme: ThemeData.dark(useMaterial3: true),
        themeMode: themeMode,
        locale: const Locale('ar'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: child,
      ),
    );
  }

  testWidgets('renders comprehensive center in Dark mode and switches all report types cleanly', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 950);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      wrap(
        const StaffReportsCenterPage(canViewSalariesOverride: true),
        themeMode: ThemeMode.dark,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('مركز تقارير الموظفين'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'التقرير الشامل'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'الرواتب'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'الحضور'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'الانصراف'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'السلف'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'الأذونات'), findsOneWidget);
    expect(find.text('موظف تجريبي 1'), findsWidgets);
    expect(find.text('موظف تجريبي 2'), findsWidgets);
    expect(tester.takeException(), isNull);

    for (final chip in ['الرواتب', 'الحضور', 'الانصراف', 'السلف', 'الأذونات']) {
      await tester.tap(find.widgetWithText(ChoiceChip, chip));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('renders cleanly in Light mode and opens Single Employee comprehensive dossier', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 950);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      wrap(
        const StaffReportsCenterPage(canViewSalariesOverride: true),
        themeMode: ThemeMode.light,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('موظف محدد'));
    await tester.pumpAndSettle();

    expect(find.text('الخط الزمني للحركات'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('enforces RBAC salary protection when authenticated user is cashier', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 950);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      wrap(
        const StaffReportsCenterPage(),
        role: UserRole.cashier,
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('تم إخفاء بيانات الرواتب لعدم توفر صلاحية عرض الرواتب'),
      findsOneWidget,
    );
    expect(find.text('5200'), findsNothing);

    await tester.tap(find.widgetWithText(ChoiceChip, 'الرواتب'));
    await tester.pumpAndSettle();

    expect(
      find.text('لا تملك صلاحية عرض بيانات الرواتب والاستقطاعات'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('displays clear empty state when search matches no employees', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 950);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      wrap(const StaffReportsCenterPage(canViewSalariesOverride: true)),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'غير-موجود-xyz');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(find.text('لا توجد بيانات مطابقة للفلاتر المحددة'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('opens in-app StaffPdfPreviewDialog when tapping preview/PDF button', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 950);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      wrap(const StaffReportsCenterPage(canViewSalariesOverride: true)),
    );
    await tester.pumpAndSettle();

    expect(find.text('معاينة / PDF'), findsOneWidget);
    await tester.tap(find.text('معاينة / PDF'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byType(StaffPdfPreviewDialog), findsOneWidget);
    expect(find.byType(PdfPreview), findsOneWidget);
    expect(find.text('حفظ PDF'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(StaffPdfPreviewDialog), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
