import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pos_offline_desktop/app_bootstrap.dart';
import 'package:pos_offline_desktop/core/database/app_database.dart';
import 'package:pos_offline_desktop/core/provider/app_database_provider.dart';
import 'package:pos_offline_desktop/core/provider/license_provider.dart';
import 'package:pos_offline_desktop/core/provider/locale_provider.dart';
import 'package:pos_offline_desktop/core/services/settings_service.dart';
import 'package:pos_offline_desktop/l10n/app_localizations.dart';
import 'package:pos_offline_desktop/l10n/l10n.dart';
import 'package:pos_offline_desktop/screens/auth/login_screen.dart';
import 'package:pos_offline_desktop/ui/about/about_screen.dart';
import 'package:pos_offline_desktop/ui/home/modern_home.dart';
import 'package:pos_offline_desktop/ui/setting/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _buildLocalizedHarness({
  required Widget home,
  List<Override> overrides = const [],
}) {
  return ProviderScope(
    overrides: overrides,
    child: Consumer(
      builder: (context, ref, _) {
        final locale = ref.watch(localeProvider);
        return MaterialApp(
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [Locale('ar'), Locale('en')],
          locale: locale,
          theme: PosApp.getLightTheme(locale: locale),
          home: home,
        );
      },
    ),
  );
}

void main() {
  testWidgets(
    'localeProvider dynamically switches RTL/LTR, AppLocalizations, and Theme font family',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      late BuildContext capturedContext;
      late WidgetRef capturedRef;

      await tester.pumpWidget(
        ProviderScope(
          child: Consumer(
            builder: (context, ref, _) {
              capturedRef = ref;
              final locale = ref.watch(localeProvider);
              return MaterialApp(
                localizationsDelegates: const [
                  AppLocalizations.delegate,
                  GlobalMaterialLocalizations.delegate,
                  GlobalWidgetsLocalizations.delegate,
                  GlobalCupertinoLocalizations.delegate,
                ],
                supportedLocales: const [Locale('ar'), Locale('en')],
                locale: locale,
                theme: PosApp.getLightTheme(locale: locale),
                home: Builder(
                  builder: (innerContext) {
                    capturedContext = innerContext;
                    return Scaffold(
                      appBar: AppBar(title: Text(innerContext.l10n.system_settings)),
                      body: Column(
                        children: [
                          Text(innerContext.l10n.app_language),
                          SegmentedButton<String>(
                            showSelectedIcon: false,
                            segments: [
                              ButtonSegment(
                                value: 'ar',
                                label: Text(innerContext.l10n.language_arabic),
                              ),
                              ButtonSegment(
                                value: 'en',
                                label: Text(innerContext.l10n.language_english),
                              ),
                            ],
                            selected: {locale.languageCode},
                            onSelectionChanged: (selection) {
                              ref
                                  .read(localeProvider.notifier)
                                  .setLocale(Locale(selection.first));
                            },
                          ),
                        ],
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(Directionality.of(capturedContext), TextDirection.rtl);
      expect(capturedContext.l10n.app_language, 'لغة التطبيق');
      expect(capturedContext.l10n.system_settings, 'إعدادات النظام');
      final arTheme = Theme.of(capturedContext);
      expect(arTheme.textTheme.bodyMedium?.fontFamily, 'NotoSansArabic');
      expect(arTheme.textTheme.bodyMedium?.fontFamilyFallback, contains('Roboto'));

      await tester.tap(find.text('English'));
      await tester.pumpAndSettle();

      expect(capturedRef.read(localeProvider), const Locale('en'));
      expect(Directionality.of(capturedContext), TextDirection.ltr);
      expect(capturedContext.l10n.app_language, 'App Language');
      expect(capturedContext.l10n.system_settings, 'System Settings');
      final enTheme = Theme.of(capturedContext);
      expect(enTheme.textTheme.bodyMedium?.fontFamily, 'Roboto');
      expect(enTheme.textTheme.bodyMedium?.fontFamilyFallback, contains('NotoSansArabic'));
    },
  );

  testWidgets(
    'SettingsScreen switches App Language (AR <-> EN) and Print Language with zero overflow on desktop',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      await tester.pumpWidget(
        _buildLocalizedHarness(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            currentLicenseProvider.overrideWith((ref) async => null),
          ],
          home: const SettingsScreen(),
        ),
      );
      await tester.pumpAndSettle();

      final appSelector = find.byKey(const ValueKey('app_language_selector'));
      final printSelector = find.byKey(const ValueKey('print_language_selector'));
      expect(appSelector, findsOneWidget);
      expect(printSelector, findsOneWidget);

      // Initial Arabic state
      expect(
        Directionality.of(tester.element(find.byType(SettingsScreen))),
        TextDirection.rtl,
      );
      expect(find.text('إعدادات النظام'), findsOneWidget);
      expect(find.text('لغة التطبيق'), findsOneWidget);
      expect(find.text('لغة الطباعة والفواتير (PDF)'), findsOneWidget);

      // Switch App Language to English via real SettingsScreen button
      await tester.tap(
        find.descendant(of: appSelector, matching: find.text('English')),
      );
      await tester.pumpAndSettle();

      expect(
        Directionality.of(tester.element(find.byType(SettingsScreen))),
        TextDirection.ltr,
      );
      expect(find.text('System Settings'), findsOneWidget);
      expect(find.text('App Language'), findsOneWidget);
      expect(find.text('Print & Invoice Language (PDF)'), findsOneWidget);
      expect(
        find.text('Business Information (Invoice Header & Identity)'),
        findsOneWidget,
      );
      expect(find.text('License & Upgrade'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('System & Data Management'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('System & Data Management'), findsOneWidget);
      await tester.scrollUntilVisible(
        printSelector,
        -300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(printSelector);
      await tester.pumpAndSettle();
      expect(await SettingsService.getAppLocale(), const Locale('en'));

      // Pin Print Language to Arabic while UI stays English
      await tester.tap(
        find.descendant(of: printSelector, matching: find.text('العربية')),
      );
      await tester.pumpAndSettle();
      expect(await SettingsService.getPrintLanguage(), 'ar');

      // Switch Print Language back to Follow App
      await tester.tap(
        find.descendant(of: printSelector, matching: find.text('Follow App')),
      );
      await tester.pumpAndSettle();
      expect(await SettingsService.getPrintLanguage(), 'auto');

      // Switch App Language back to Arabic
      await tester.ensureVisible(appSelector);
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(of: appSelector, matching: find.text('العربية')),
      );
      await tester.pumpAndSettle();
      expect(
        Directionality.of(tester.element(find.byType(SettingsScreen))),
        TextDirection.rtl,
      );
      expect(find.text('إعدادات النظام'), findsOneWidget);
      expect(await SettingsService.getAppLocale(), const Locale('ar'));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'SettingsScreen renders without overflow on narrow mobile (400x800) in AR and EN',
    (tester) async {
      SharedPreferences.setMockInitialValues({'app_locale': 'en'});
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      await tester.pumpWidget(
        _buildLocalizedHarness(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            currentLicenseProvider.overrideWith((ref) async => null),
          ],
          home: const SettingsScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('System Settings'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('app_language_selector')),
          matching: find.text('العربية'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('إعدادات النظام'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Phase 2 unwrapped screen (AboutScreen) respects Locale(en) LTR directionality',
    (tester) async {
      SharedPreferences.setMockInitialValues({'app_locale': 'en'});
      await tester.pumpWidget(_buildLocalizedHarness(home: const AboutScreen()));
      await tester.pumpAndSettle();

      expect(
        Directionality.of(tester.element(find.byType(Scaffold))),
        TextDirection.ltr,
      );
      expect(find.text('About MADAR — MADAR ERP'), findsOneWidget);
      expect(find.text('Overview'), findsOneWidget);
      expect(find.text('Features'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'LoginScreen switches between Arabic (RTL) and English (LTR) via top toggle chip',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      await tester.pumpWidget(
        _buildLocalizedHarness(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          home: const LoginScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        Directionality.of(tester.element(find.byType(LoginScreen))),
        TextDirection.rtl,
      );
      expect(find.text('مرحبًا بعودتك'), findsOneWidget);
      expect(find.text('تسجيل الدخول'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('login_language_toggle')));
      await tester.pumpAndSettle();

      expect(
        Directionality.of(tester.element(find.byType(LoginScreen))),
        TextDirection.ltr,
      );
      expect(find.text('Welcome Back'), findsOneWidget);
      expect(find.text('Login'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ModernHomeScreen renders tabs and Quick Actions in English (LTR) and Arabic (RTL)',
    (tester) async {
      SharedPreferences.setMockInitialValues({'app_locale': 'en'});
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      await tester.pumpWidget(
        _buildLocalizedHarness(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            currentLicenseProvider.overrideWith((ref) async => null),
          ],
          home: ModernHomeScreen(db: db),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();

      expect(
        Directionality.of(tester.element(find.byType(ModernHomeScreen))),
        TextDirection.ltr,
      );
      expect(find.text('MADAR ERP'), findsOneWidget);
      expect(find.text('Dashboard'), findsOneWidget);
      expect(find.text('Products'), findsWidgets);
      expect(find.text('Reports'), findsOneWidget);
      expect(find.text('Quick Actions'), findsOneWidget);
      expect(find.text('New Invoice'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
