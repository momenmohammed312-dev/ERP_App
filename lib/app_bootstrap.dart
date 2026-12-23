// ignore: depend_on_referenced_packages
import 'package:flutter/foundation.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'dart:async';
import 'dart:io' as io;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:window_manager/window_manager.dart';

import 'package:pos_offline_desktop/core/config/app_flavor.dart';
import 'package:pos_offline_desktop/core/config/app_features.dart';
import 'package:pos_offline_desktop/config/license_config.dart';
import 'package:pos_offline_desktop/core/services/settings_service.dart';
import 'package:pos_offline_desktop/core/provider/app_database_provider.dart';
import 'package:pos_offline_desktop/core/provider/license_provider.dart';
import 'package:pos_offline_desktop/core/router/go_router.dart';
import 'package:pos_offline_desktop/core/config/theme.dart';
import 'package:pos_offline_desktop/core/theme/madar_colors.dart';
import 'package:pos_offline_desktop/core/provider/theme_provider.dart';
import 'package:pos_offline_desktop/core/provider/locale_provider.dart';
import 'package:pos_offline_desktop/core/platform/platform_utils.dart';
import 'package:pos_offline_desktop/core/utils/logger.dart';
import 'package:pos_offline_desktop/l10n/app_localizations.dart';

import 'package:pos_offline_desktop/services/notification_service.dart';
import 'package:pos_offline_desktop/services/security_service.dart';
import 'package:pos_offline_desktop/services/user_session_service.dart';
import 'package:pos_offline_desktop/services/integrity_checker.dart';
import 'package:pos_offline_desktop/services/enhanced_backup_service.dart';
import 'package:pos_offline_desktop/services/secure_license_storage.dart';
import 'package:pos_offline_desktop/services/license_entitlement.dart';
import 'package:pos_offline_desktop/services/online_license_service.dart';
import 'package:pos_offline_desktop/core/services/periodic_license_validator.dart';
import 'package:pos_offline_desktop/services/attendance/attendance_report_service.dart';
import 'package:pos_offline_desktop/services/attendance/attendance_sync_service.dart';
import 'package:pos_offline_desktop/services/attendance/local_hr_api_server.dart';
import 'package:pos_offline_desktop/services/staff/staff_reports_center_service.dart';

import 'package:pos_offline_desktop/screens/license/activation_screen.dart';
import 'package:pos_offline_desktop/screens/license/activation_success_screen.dart';
import 'package:pos_offline_desktop/screens/license/license_misconfiguration_screen.dart';
import 'package:pos_offline_desktop/screens/license/license_info_screen.dart';

/// Starts biometric attendance auto-sync at app startup for flavors with the
/// staff module. Keeps `attendanceSyncServiceProvider` alive (so DB invalidation
/// after restore re-arms the 2-minute timer) and triggers an immediate non-blocking
/// catch-up sync on launch unless [waitForInitialSync] is true.
Future<void> initializeAttendanceAutoSync(
  ProviderContainer container, {
  bool waitForInitialSync = false,
}) async {
  if (kIsWeb || !AppFeatures.hasStaffModule) return;

  late AttendanceSyncService syncService;
  container.listen<AttendanceSyncService>(
    attendanceSyncServiceProvider,
    (previous, next) {
      syncService = next;
    },
    fireImmediately: true,
  );

  final initialSync = syncService
      .syncAllDevices(triggeredBy: 'app_start')
      .catchError((Object error, StackTrace stack) {
        AppLogger.e('Initial attendance auto-sync failed', error, stack);
        return const SyncResult(
          fetched: 0,
          matched: 0,
          unmatched: 0,
          duplicate: 0,
        );
      });

  if (waitForInitialSync) {
    await initialSync;
  } else {
    unawaited(initialSync);
  }
}

/// Shared startup for all flavors. [flavor] wins over `--dart-define=FLAVOR=…`.
Future<void> bootstrapApp({Flavor? flavor}) async {
  WidgetsFlutterBinding.ensureInitialized();

  // A throw during startup happens before runApp, so without these handlers
  // the app dies on a blank screen with nothing in the log the user can see.
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    AppLogger.e('FlutterError', details.exception, details.stack);
  };

  PlatformDispatcher.instance.onError = (error, stack) {
    AppLogger.e('Uncaught platform error', error, stack);
    return true;
  };

  AppFlavor.initialize(flavor ?? AppFlavor.fromEnvironment());

  // A2: Ensure production release builds show a clear error screen if running with default secret keys.
  if (kReleaseMode && LicenseConfig.secretKey == 'CHANGE_ME') {
    AppLogger.e('Refusing to run release build with insecure default CHANGE_ME key');
    runApp(const LicenseMisconfigurationApp());
    return;
  }

  // Each startup service is isolated: one failure must not stop the app from
  // reaching runApp, and must leave a trace instead of failing silently.
  Future<void> guard(String label, Future<void> Function() action) async {
    try {
      await action();
    } catch (error, stack) {
      AppLogger.e('Startup step failed: $label', error, stack);
    }
  }

  await guard('SecurityService.initialize', SecurityService.initialize);
  await guard('SecureLicenseStorage.init', SecureLicenseStorage.init);

  // FEAT-016 — a release build compiled without --dart-define=LICENSE_PUBLIC_KEY
  // carries an EMPTY verification key, so LicenseManager._parseLease() rejects
  // every signed license and the customer sees "no license" with no cause. That
  // failure mode is invisible, so surface it once, loudly, at startup.
  if (LicenseConfig.publicKey.isEmpty &&
      (!LicenseConfig.isFreeVersion || LicenseConfig.isTimeLimitedTrial)) {
    debugPrint(
      '╔══════════════════════════════════════════════════════════════╗\n'
      '║ MADAR: LICENSE_PUBLIC_KEY is missing from this build.        ║\n'
      '║ Every signed license will be REJECTED and the customer will  ║\n'
      '║ see "no license". Rebuild with:                             ║\n'
      '║   --dart-define=LICENSE_PUBLIC_KEY="-----BEGIN PUBLIC KEY-----\\n'
      '║   MIIB...\\n-----END PUBLIC KEY-----"                      ║\n'
      '╚══════════════════════════════════════════════════════════════╝',
    );
  }

  final container = ProviderContainer();
  final db = container.read(appDatabaseProvider);

  await guard('createDefaultAdmin', () async {
    UserSessionService.init(db);
    await db.userDao.createDefaultAdmin();
  });

  // Run periodic online heartbeat non-blocking so dead networks never stall cold start
  unawaited(
    guard(
      'PeriodicLicenseValidator',
      PeriodicLicenseValidator.validateWithPeriodicCheck,
    ),
  );
  PeriodicLicenseValidator.startHeartbeatTimer();

  await guard('sessionCleanup', () async {
    UserSessionService.startSessionCleanup();
  });
  await guard('IntegrityChecker', () async {
    IntegrityChecker.startPeriodicCheck(db);
  });
  await guard('EnhancedBackupService', () async {
    EnhancedBackupService().init(db);
  });
  await guard('EnhancedAutoBackupService', () async {
    EnhancedAutoBackupService.start();
  });

  if (!kIsWeb &&
      (io.Platform.isWindows ||
          io.Platform.isMacOS ||
          io.Platform.isLinux)) {
    await guard('LocalHrApiServer', () async {
      final enabled = await SettingsService.isLocalHrApiEnabled(
        defaultValue: AppFeatures.isHrOnly,
      );
      if (!enabled ||
          !(AppFeatures.isHrOnly ||
              LicenseEntitlement.instance.grants('api_access'))) {
        return;
      }
      final port = await SettingsService.getLocalHrApiPort();
      final apiKey = await SettingsService.getOrCreateLocalHrApiKey();
      final allowLanAccess = await SettingsService.isLocalHrApiAllowLan();
      final allowSalaryApiExport =
          await SettingsService.isLocalHrApiAllowSalaryExport(
            defaultValue: AppFeatures.isHrOnly,
          );
      final server = LocalHrApiServer(
        AttendanceReportService(db.staffManagementDao),
        apiKeyProvider: SettingsService.getOrCreateLocalHrApiKey,
        staffReportsService: StaffReportsCenterService(db),
        allowSalaryApiExport: allowSalaryApiExport,
        allowLanAccess: allowLanAccess,
      );
      await server.start(port: port, apiKey: apiKey);
      final snapshotDir = await SettingsService.getLocalHrSnapshotDir();
      if (snapshotDir != null && snapshotDir.isNotEmpty) {
        await server.writeSnapshots(io.Directory(snapshotDir));
      }
    });
  }

  await guard(
    'AttendanceAutoSync',
    () => initializeAttendanceAutoSync(container),
  );

  // Multi-device sync (local-first → Supabase): initialize the client once and
  // start the background outbox flush. Guarded so a missing/placeholder
  // SUPABASE_URL never blocks app startup.
  try {
    final syncService = container.read(syncServiceProvider);
    await syncService.initialize();
    syncService.startPeriodicSync();
  } catch (e) {
    debugPrint('Sync service init error (continuing offline): $e');
  }

  await guard(
    'NotificationService',
    () => NotificationService().initialize(db),
  );

  if (!kIsWeb && io.Platform.isWindows) {
    try {
      await windowManager.ensureInitialized();
      const windowOptions = WindowOptions(
        size: Size(1280, 800),
        center: true,
        backgroundColor: Colors.transparent,
        skipTaskbar: false,
        titleBarStyle: TitleBarStyle.normal,
      );
      windowManager.waitUntilReadyToShow(windowOptions, () async {
        await windowManager.setTitle(AppFlavor.appTitle);
        await windowManager.show();
        await windowManager.focus();
      });
    } catch (e) {
      debugPrint('Window manager initialization error: $e');
    }
  }

  runApp(
    UncontrolledProviderScope(container: container, child: const PosApp()),
  );
}

class PosApp extends ConsumerStatefulWidget {
  const PosApp({super.key});

  /// Build light theme with compact density and scaled text on mobile platforms.
  static ThemeData getLightTheme({Locale locale = const Locale('ar')}) {
    final base = AppTheme.getLightTheme(locale: locale);
    final textTheme = PlatformUtils.isMobile
        ? Typography.material2021().englishLike.merge(base.textTheme)
        : base.textTheme;
    final fontFamily = AppTheme.fontFamilyFor(locale);
    final fontFallback = AppTheme.fontFamilyFallbackFor(locale);

    return base.copyWith(
      visualDensity: PlatformUtils.isMobile
          ? VisualDensity.compact
          : VisualDensity.standard,
      textTheme: textTheme.apply(
        fontSizeFactor: PlatformUtils.isMobile ? 0.85 : 1.0,
        fontFamily: fontFamily,
        fontFamilyFallback: fontFallback,
        bodyColor: MadarColors.lightTextPrimary,
        displayColor: MadarColors.lightTextPrimary,
      ),
    );
  }

  /// Build dark theme with compact density and scaled text on mobile platforms.
  static ThemeData getDarkTheme({Locale locale = const Locale('ar')}) {
    final base = AppTheme.getDarkTheme(locale: locale);
    final textTheme = PlatformUtils.isMobile
        ? Typography.material2021().englishLike.merge(base.textTheme)
        : base.textTheme;
    final fontFamily = AppTheme.fontFamilyFor(locale);
    final fontFallback = AppTheme.fontFamilyFallbackFor(locale);

    return base.copyWith(
      visualDensity: PlatformUtils.isMobile
          ? VisualDensity.compact
          : VisualDensity.standard,
      textTheme: textTheme.apply(
        fontSizeFactor: PlatformUtils.isMobile ? 0.85 : 1.0,
        fontFamily: fontFamily,
        fontFamilyFallback: fontFallback,
        bodyColor: Colors.white,
        displayColor: Colors.white,
      ),
    );
  }

  @override
  ConsumerState<PosApp> createState() => _PosAppState();
}

class _PosAppState extends ConsumerState<PosApp> with WidgetsBindingObserver {
  Timer? _licenseRecheckTimer;
  StreamSubscription<OnlineLicenseResult>? _onlineLicenseSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (!LicenseConfig.isPermanentFreeVersion) {
      _licenseRecheckTimer = Timer.periodic(
        const Duration(seconds: 5),
        (_) => _onLicenseTimerTick(),
      );
      _onlineLicenseSub = OnlineLicenseService().onLicenseStateChanged.listen(
        _onOnlineLicenseStateChanged,
      );
    }
  }

  @override
  void dispose() {
    _licenseRecheckTimer?.cancel();
    _onlineLicenseSub?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _onOnlineLicenseStateChanged(OnlineLicenseResult result) {
    if (!mounted) return;
    ref.invalidate(currentLicenseProvider);
    ref.invalidate(licenseStateProvider);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        !LicenseConfig.isPermanentFreeVersion) {
      _recheckLicense();
    }
  }

  void _onLicenseTimerTick() {
    if (!mounted || LicenseConfig.isPermanentFreeVersion) return;
    final current = ref.read(currentLicenseProvider).valueOrNull;
    // Check expiry in memory (zero disk I/O while active). Re-read disk only
    // once expired or during minute-based QA trials so countdown stays live.
    if (current == null ||
        current.isExpired ||
        LicenseConfig.freeTrialMinutes > 0) {
      ref.invalidate(currentLicenseProvider);
    }
  }

  void _recheckLicense() {
    if (!mounted) return;
    ref.invalidate(currentLicenseProvider);
  }

  @override
  Widget build(BuildContext context) {
    final licenseState = ref.watch(licenseStateProvider);
    final themeMode = ref.watch(themeModeProvider);
    final locale = ref.watch(localeProvider);

    final isLicenseValid = licenseState.when(
      data: (valid) => valid,
      loading: () => false,
      error: (_, _) => false,
    );

    return MaterialApp.router(
      title: AppFlavor.appTitle,
      debugShowCheckedModeBanner: false,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: PosApp.getLightTheme(locale: locale),
      darkTheme: PosApp.getDarkTheme(locale: locale),
      themeMode: themeMode,
      themeAnimationDuration: Duration.zero,
      supportedLocales: const [Locale('ar'), Locale('en')],
      locale: locale,
      routerConfig: isLicenseValid
          ? ref.watch(routerProvider)
          : _createActivationRouter(),
    );
  }

  GoRouter _createActivationRouter() {
    return GoRouter(
      initialLocation: '/activation',
      routes: [
        GoRoute(
          path: '/activation',
          builder: (context, state) => const ActivationScreen(),
        ),
        GoRoute(
          path: '/activation-success',
          builder: (context, state) => const ActivationSuccessScreen(),
        ),
        GoRoute(
          path: '/license-info',
          builder: (context, state) => const LicenseInfoScreen(),
        ),
      ],
    );
  }
}
