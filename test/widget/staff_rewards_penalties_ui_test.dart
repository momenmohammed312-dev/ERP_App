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
import 'package:pos_offline_desktop/ui/staff/rewards_penalties_page.dart';
import 'package:pos_offline_desktop/ui/staff/staff_details_page.dart';
import 'package:pos_offline_desktop/ui/staff/staff_reports_center_page.dart';
import 'package:pos_offline_desktop/ui/staff/widgets/reward_penalty_dialog.dart';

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
  late Staff staff1;

  User buildAdmin() => User(
    id: 1,
    username: 'admin_test',
    passwordHash: 'hash',
    fullName: 'Admin Tester',
    role: UserRole.admin,
    createdAt: DateTime(2026, 1, 1),
  );

  setUp(() async {
    AppFlavor.initialize(Flavor.base);
    db = AppDatabase(NativeDatabase.memory());

    final now = DateTime.now();
    final monthStart = DateTime(now.year, now.month, 1);

    await db.staffManagementDao.addStaff(
      StaffTableCompanion.insert(
        staffId: 'ST-301',
        name: 'سعيد حسن اختبار',
        department: const Value('التطريز'),
        position: 'فني',
        employmentType: 'weekly',
        basicSalary: 3000,
        hireDate: monthStart,
        status: 'active',
        createdAt: now,
        updatedAt: now,
      ),
    );
    staff1 = (await db.staffManagementDao.getStaffById('ST-301'))!;
  });

  tearDown(() async {
    AppFlavor.initialize(Flavor.base);
    await db.close();
  });

  Widget wrap(Widget child, {ThemeMode themeMode = ThemeMode.light}) {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        authProvider.overrideWith(
          (ref) => _TestAuthNotifier(
            ref.read(secureStorageProvider),
            db,
            buildAdmin(),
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

  testWidgets('RewardsPenaltiesPage supports adding reward, adding penalty, filtering, and soft-cancel', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(wrap(RewardsPenaltiesPage(staff: staff1)));
    await tester.pumpAndSettle();

    expect(find.text('لا توجد مكافآت أو خصومات مسجلة'), findsOneWidget);

    // Add reward via dialog
    await tester.tap(find.text('إضافة مكافأة'));
    await tester.pumpAndSettle();
    expect(find.byType(RewardPenaltyDialog), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'البيان / السبب'),
      'مكافأة إنتاج',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'المبلغ (ج.م)'),
      '250',
    );
    await tester.tap(find.text('حفظ المكافأة'));
    await tester.pumpAndSettle();

    expect(find.text('مكافأة إنتاج'), findsOneWidget);
    expect(find.text('الكل (1)'), findsOneWidget);
    expect(find.text('المكافآت (1)'), findsOneWidget);

    // Add penalty via dialog
    await tester.tap(find.text('إضافة خصم'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'البيان / السبب'),
      'كسر ماكينة',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'المبلغ (ج.م)'),
      '100',
    );
    await tester.tap(find.text('حفظ الخصم'));
    await tester.pumpAndSettle();

    expect(find.text('كسر ماكينة'), findsOneWidget);
    expect(find.text('الكل (2)'), findsOneWidget);
    expect(find.text('الخصومات (1)'), findsOneWidget);

    // Filter to penalties only
    await tester.tap(find.text('الخصومات (1)'));
    await tester.pumpAndSettle();
    expect(find.text('كسر ماكينة'), findsOneWidget);
    expect(find.text('مكافأة إنتاج'), findsNothing);

    // Soft-cancel penalty
    await tester.tap(find.text('حذف').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'حذف'));
    await tester.pumpAndSettle();

    expect(find.text('الخصومات (0)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('StaffDetailsPage renders 7 tabs cleanly in Dark mode including المكافآت والخصومات', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      wrap(
        StaffDetailsPage(staff: staff1, initialTabIndex: 4),
        themeMode: ThemeMode.dark,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('المكافآت والخصومات'), findsOneWidget);
    expect(find.text('إجمالي المكافآت'), findsOneWidget);
    expect(find.text('إجمالي الخصومات'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('StaffReportsCenterPage displays detailed rewards & penalties tables and supports delete', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 950);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final today = DateTime.now();
    await db.staffManagementDao.addRewardPenalty(
      RewardsPenaltiesCompanion.insert(
        staffId: 'ST-301',
        type: 'reward',
        category: 'bonus',
        title: 'حافز وردية',
        amount: const Value(400),
        incidentDate: today,
        issuedBy: 'admin_test',
        status: 'active',
        effectiveDate: today,
        createdAt: today,
        updatedAt: today,
      ),
    );
    await db.staffManagementDao.addRewardPenalty(
      RewardsPenaltiesCompanion.insert(
        staffId: 'ST-301',
        type: 'penalty',
        category: 'damage',
        title: 'تلف قماش',
        amount: const Value(75),
        incidentDate: today,
        issuedBy: 'admin_test',
        status: 'active',
        effectiveDate: today,
        createdAt: today,
        updatedAt: today,
      ),
    );

    await tester.pumpWidget(
      wrap(const StaffReportsCenterPage(canViewSalariesOverride: true)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ChoiceChip, 'المكافآت والإضافي'));
    await tester.pumpAndSettle();
    expect(find.text('تفاصيل المكافآت والإضافي'), findsOneWidget);
    expect(find.text('حافز وردية'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'الخصومات والجزاءات'));
    await tester.pumpAndSettle();
    expect(find.text('تفاصيل الخصومات والجزاءات'), findsOneWidget);
    expect(find.text('تلف قماش'), findsOneWidget);

    // Delete penalty entry from detailed table
    final deleteIcon = find.byTooltip('حذف').first;
    await tester.ensureVisible(deleteIcon);
    await tester.pumpAndSettle();
    await tester.tap(deleteIcon);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'حذف'));
    await tester.pumpAndSettle();

    expect(find.text('تلف قماش'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
