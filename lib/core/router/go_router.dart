import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pos_offline_desktop/config/license_config.dart';
import 'package:pos_offline_desktop/core/models/user_model.dart';
import 'package:pos_offline_desktop/core/provider/app_database_provider.dart';
import 'package:pos_offline_desktop/core/provider/auth_provider.dart';
import 'package:pos_offline_desktop/core/provider/license_provider.dart';
import 'package:pos_offline_desktop/core/services/settings_service.dart';
import 'package:pos_offline_desktop/services/license_manager.dart';
import 'package:pos_offline_desktop/ui/home/modern_home.dart';
import 'package:pos_offline_desktop/screens/auth/login_screen.dart';
import 'package:pos_offline_desktop/screens/license/activation_screen.dart';
import 'package:pos_offline_desktop/ui/purchase/widgets/enhanced_purchase_invoice_page.dart';
import 'package:pos_offline_desktop/ui/backup/enhanced_backup_screen.dart';
import 'package:pos_offline_desktop/ui/admin/admin_dashboard_page.dart';
import 'package:pos_offline_desktop/ui/setup/first_run_setup_screen.dart';
import 'package:pos_offline_desktop/screens/splash_screen.dart';
import 'package:pos_offline_desktop/ui/product/damaged_items_screen.dart';
import 'package:pos_offline_desktop/screens/reports/returns_report_screen.dart';
import 'package:pos_offline_desktop/ui/about/about_screen.dart';
import 'package:pos_offline_desktop/ui/barneka/barneka_products_screen.dart';
import 'package:pos_offline_desktop/ui/shipments/shipments_screen.dart';
import 'package:pos_offline_desktop/ui/shipments/widgets/shipment_detail_screen.dart';
import 'package:pos_offline_desktop/ui/empty_barnika/empty_barnika_screen.dart';
import 'package:pos_offline_desktop/ui/day/day_management_screen.dart';
import 'package:pos_offline_desktop/ui/customer/customer_debt_list_screen.dart';
import 'package:pos_offline_desktop/ui/import/excel_import_screen.dart';
import 'package:pos_offline_desktop/ui/custody/custody_page.dart';
import 'package:pos_offline_desktop/ui/manufacturing/bom_list_screen.dart';
import 'package:pos_offline_desktop/ui/manufacturing/mo_detail_screen.dart';
import 'package:pos_offline_desktop/ui/manufacturing/mo_list_screen.dart';
import 'package:pos_offline_desktop/ui/manufacturing/customer_material_receipt_list_screen.dart';
import 'package:pos_offline_desktop/ui/manufacturing/routing_templates_screen.dart';
import 'package:pos_offline_desktop/services/license_entitlement.dart';
import 'package:pos_offline_desktop/ui/manufacturing/reports/manufacturing_reports_screen.dart';
import 'package:pos_offline_desktop/ui/widgets/pdf_preview_dialog.dart';

final firstRunCompleteProvider = FutureProvider<bool>((ref) async {
  return SettingsService.isFirstRunComplete();
});

/// BUG-023 — locations that exist only on the activation router.
///
/// After a successful import, `ActivationScreen` invalidates the license
/// providers and then navigates to `/activation-success`. When the provider
/// resolves to `true`, `AppBootstrap` swaps this router in while the current
/// location is still `/activation-success`, which has no route here and made
/// GoRouter throw `GoException: no routes for location`. Splash then resumes
/// the normal first-run/login flow.
@visibleForTesting
String? staleActivationLocation(String location) {
  if (location == '/activation-success' || location == '/license-info') {
    return '/splash';
  }
  return null;
}

/// Enforces license expiration on navigation and router refreshes once the
/// license snapshot has settled, while letting permanent-free builds, `/splash`,
/// and `/activation` pass through without redirect loops.
@visibleForTesting
String? licenseGateRedirect({
  required String location,
  required bool isPermanentFreeVersion,
  required bool isLicenseLoaded,
  required bool hasValidLicense,
}) {
  if (isPermanentFreeVersion) return null;
  if (location == '/splash' || location == '/activation') return null;
  if (!isLicenseLoaded) return null;
  if (!hasValidLicense) return '/activation';
  return null;
}

final routerProvider = Provider<GoRouter>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final user = ref.watch(authProvider);
  final firstRunAsync = ref.watch(firstRunCompleteProvider);
  final isFirstRunComplete = firstRunAsync.valueOrNull ?? true;

  final licenseRefreshNotifier = ValueNotifier<int>(0);
  ref.onDispose(licenseRefreshNotifier.dispose);
  ref.listen<AsyncValue<License?>>(currentLicenseProvider, (_, _) {
    licenseRefreshNotifier.value++;
  });

  final navKey = GlobalKey<NavigatorState>();
  PdfPreviewDialog.registerNavigatorKey(navKey);
  ref.onDispose(() => PdfPreviewDialog.unregisterNavigatorKey(navKey));

  // Paths that never need authentication
  const publicPaths = ['/login', '/setup', '/activation', '/splash'];

  return GoRouter(
    navigatorKey: navKey,
    initialLocation: '/splash',
    refreshListenable: licenseRefreshNotifier,
    redirect: (context, state) {
      final stale = staleActivationLocation(state.uri.path);
      if (stale != null) return stale;

      final location = state.matchedLocation;
      final licenseAsync = ref.read(currentLicenseProvider);
      final isLicenseLoaded = licenseAsync.hasValue || licenseAsync.hasError;
      final currentLicense = licenseAsync.valueOrNull;
      final hasValidLicense = currentLicense != null && currentLicense.isValid;
      final licenseRedirect = licenseGateRedirect(
        location: location,
        isPermanentFreeVersion: LicenseConfig.isPermanentFreeVersion,
        isLicenseLoaded: isLicenseLoaded,
        hasValidLicense: hasValidLicense,
      );
      if (licenseRedirect != null) return licenseRedirect;

      final isPublic = publicPaths.any((p) => location.startsWith(p));
      final isLoggedIn = user != null;

      // First-run check: redirect to /setup if not completed
      if (!isFirstRunComplete && !isPublic && location != '/setup') {
        return '/setup';
      }

      // Not logged in and trying to access a protected page → /login
      if (!isLoggedIn && !isPublic) return '/login';
      // Already logged in and navigating to /login → home
      if (isLoggedIn && location == '/login') return '/';

      // Permission guard: /admin requires manageUsers permission
      if (isLoggedIn &&
          location == '/admin' &&
          !user.hasPermission(Permission.manageUsers)) {
        return '/';
      }

      // BUG-018 — entitlement guard. The home screen marks a locked module with
      // a "(مغلق)" badge, but that badge is a child of the launcher button: it
      // paints over the button and does nothing about the route itself, so
      // `context.go('/manufacturing/orders')` — a bookmarked path, a restored
      // navigation stack, or any future deep link — opened the module in full.
      //
      // This is the check FEAT-015 AC9 calls "locked on direct navigation".
      // It is deliberately lenient while the entitlement snapshot is still
      // loading (see LicenseEntitlement.allowsNavigation): failing open here
      // would take a cashier out of the register on a transient read failure.
      // A customer without the entitlement is still stopped at the DAO.
      final gatedFeature = LicenseEntitlement.featureForRoute(location);
      if (gatedFeature != null && isLoggedIn) {
        if (!LicenseEntitlement.instance.allowsNavigation(location)) {
          return '/?denied=$gatedFeature';
        }
      }

      return null;
    },
    routes: [
      // Splash
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      // Auth
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      // License & Setup
      GoRoute(
        path: '/setup',
        builder: (context, state) => const FirstRunSetupScreen(),
      ),
      GoRoute(
        path: '/activation',
        builder: (context, state) => const ActivationScreen(),
      ),
      // Main Application
      GoRoute(
        path: '/',
        builder: (context, state) => ModernHomeScreen(db: db),
      ),
      // Feature Routes
      GoRoute(
        path: '/new-supply-invoice',
        builder: (context, state) => EnhancedPurchaseInvoicePage(db: db),
      ),
      GoRoute(
        path: '/backup',
        builder: (context, state) => EnhancedBackupScreen(),
      ),
      GoRoute(
        path: '/admin',
        builder: (context, state) => const AdminDashboardPage(),
      ),
      GoRoute(
        path: '/damaged-items',
        builder: (context, state) => DamagedItemsScreen(db: db),
      ),
      // ── Manufacturing (gated by AppFeatures.hasManufacturing in the UI) ──
      GoRoute(
        path: '/manufacturing/bom',
        builder: (context, state) => BomListScreen(db: db),
      ),
      GoRoute(
        path: '/manufacturing/orders',
        builder: (context, state) => MoListScreen(db: db),
      ),
      GoRoute(
        path: '/manufacturing/orders/:id',
        builder: (context, state) => MoDetailScreen(
          db: db,
          orderId: int.parse(state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/manufacturing/reports',
        builder: (context, state) => ManufacturingReportsScreen(db: db),
      ),
      GoRoute(
        path: '/manufacturing/receipts',
        builder: (context, state) => CustomerMaterialReceiptListScreen(db: db),
      ),
      GoRoute(
        path: '/manufacturing/routings',
        builder: (context, state) => RoutingTemplatesScreen(db: db),
      ),
      GoRoute(
        path: '/barneka',
        builder: (context, state) => BarnekaProductsScreen(db: db),
      ),
      GoRoute(
        path: '/returns-report',
        builder: (context, state) => ReturnsReportScreen(database: db),
      ),
      GoRoute(path: '/about', builder: (context, state) => const AboutScreen()),
      GoRoute(
        path: '/shipments',
        builder: (context, state) => ShipmentsScreen(db: db),
      ),
      GoRoute(
        path: '/empty-barnika',
        builder: (context, state) => EmptyBarnikaScreen(db: db),
      ),
      GoRoute(
        path: '/day-management',
        builder: (context, state) => DayManagementScreen(db: db),
      ),
      GoRoute(
        path: '/customer-debts',
        builder: (context, state) => CustomerDebtListScreen(db: db),
      ),
      GoRoute(
        path: '/excel-import',
        builder: (context, state) => ExcelImportScreen(db: db),
      ),
      GoRoute(
        path: '/custody',
        builder: (context, state) => CustodyPage(db: db),
      ),
      GoRoute(
        path: '/shipments/:id',
        builder: (context, state) {
          final id = int.tryParse(state.pathParameters['id'] ?? '') ?? 0;
          return ShipmentDetailScreen(db: db, shipmentId: id);
        },
      ),
    ],
  );
});
