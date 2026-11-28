import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pos_offline_desktop/core/config/app_flavor.dart';
import 'package:pos_offline_desktop/core/database/app_database.dart';
import 'package:pos_offline_desktop/core/provider/app_database_provider.dart';
import 'package:pos_offline_desktop/l10n/app_localizations.dart';
import 'package:pos_offline_desktop/ui/home/modern_home.dart';
import 'package:pos_offline_desktop/ui/staff/attendance_reports_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (MethodCall methodCall) async => '.',
      );

  late AppDatabase db;

  setUp(() async {
    AppFlavor.initialize(Flavor.base);
    db = AppDatabase(NativeDatabase.memory());

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    await db.staffManagementDao.addStaff(
      StaffTableCompanion.insert(
        staffId: 'ST-101',
        name: 'موظف أول',
        department: const Value('الإنتاج'),
        position: 'مشغل',
        employmentType: 'full_time',
        basicSalary: 5000,
        hireDate: today,
        status: 'active',
        createdAt: now,
        updatedAt: now,
      ),
    );
    await db.staffManagementDao.addStaff(
      StaffTableCompanion.insert(
        staffId: 'ST-102',
        name: 'موظف ثاني',
        department: const Value('الإدارة'),
        position: 'محاسب',
        employmentType: 'full_time',
        basicSalary: 6000,
        hireDate: today,
        status: 'active',
        createdAt: now,
        updatedAt: now,
      ),
    );

    await db.staffManagementDao.addAttendance(
      AttendanceTableCompanion.insert(
        staffId: 'ST-101',
        date: today,
        status: 'present',
        workingHours: const Value(8.0),
        checkInTime: Value(today.add(const Duration(hours: 9))),
        checkOutTime: Value(today.add(const Duration(hours: 17))),
        source: const Value('device'),
        createdAt: now,
        updatedAt: now,
      ),
    );
    await db.staffManagementDao.addAttendance(
      AttendanceTableCompanion.insert(
        staffId: 'ST-102',
        date: today,
        status: 'late',
        workingHours: const Value(7.5),
        lateMinutes: const Value(20),
        source: const Value('device'),
        createdAt: now,
        updatedAt: now,
      ),
    );
  });

  tearDown(() async {
    AppFlavor.initialize(Flavor.base);
    await db.close();
  });

  Widget wrap(Widget child, {ThemeMode themeMode = ThemeMode.dark}) {
    return ProviderScope(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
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

  testWidgets('renders general & individual attendance reports in Dark mode', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      wrap(const AttendanceReportsPage(), themeMode: ThemeMode.dark),
    );
    await tester.pumpAndSettle();

    expect(find.text('تقارير الحضور والانصراف'), findsOneWidget);
    expect(find.text('التقرير العام'), findsOneWidget);
    expect(find.text('تقرير موظف فردي'), findsOneWidget);
    expect(find.text('موظف أول'), findsWidgets);
    expect(find.text('موظف ثاني'), findsWidgets);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('تقرير موظف فردي'));
    await tester.pumpAndSettle();
    expect(find.text('التاريخ'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('renders cleanly in Light mode', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      wrap(const AttendanceReportsPage(), themeMode: ThemeMode.light),
    );
    await tester.pumpAndSettle();

    expect(find.text('تقارير الحضور والانصراف'), findsOneWidget);
    expect(find.text('موظف أول'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ModernHomeScreen renders 2 HR-only tabs under Flavor.hr', (
    tester,
  ) async {
    AppFlavor.initialize(Flavor.hr);
    expect(ModernHomeScreen.tabCount, 2);
    expect(ModernHomeScreen.staffTabIndex, 0);
    expect(ModernHomeScreen.reportsTabIndex, 1);

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ar'),
        home: Builder(
          builder: (context) {
            final l10n = AppLocalizations.of(context);
            final tabs = ModernHomeScreen.buildTabs(l10n);
            return DefaultTabController(
              length: tabs.length,
              child: Scaffold(appBar: AppBar(bottom: TabBar(tabs: tabs))),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    final renderedTabs = tester.widgetList<Tab>(find.byType(Tab)).toList();
    expect(renderedTabs.length, 2);
    expect(renderedTabs[0].text, 'الموظفين');
    expect(renderedTabs[1].text, 'تقارير الموظفين');
  });
}
