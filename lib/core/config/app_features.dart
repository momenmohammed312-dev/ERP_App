import 'package:pos_offline_desktop/core/config/app_flavor.dart';

/// Compile-time feature flags derived from the active [Flavor].
class AppFeatures {
  AppFeatures._();

  static Flavor get flavor =>
      AppFlavor.isInitialized ? AppFlavor.current : AppFlavor.fromEnvironment();

  /// Flag to enable all features for complete testing/demo across all modules.
  static bool? enableAllFeaturesOverride;
  static bool get enableAllFeatures =>
      enableAllFeaturesOverride ??
      (flavor == Flavor.all ||
          const bool.fromEnvironment(
            'ENABLE_ALL_FEATURES',
            defaultValue: false,
          ));

  /// Standalone HR & Biometric Attendance flavor (no POS, inventory, sales, or manufacturing).
  static bool get isHrOnly => flavor == Flavor.hr && !enableAllFeatures;

  /// POS, invoices, products, customers, and cashier screens.
  static bool get hasSalesAndPos => enableAllFeatures || !isHrOnly;

  /// Product variants (الألوان والمقاسات والأصناف المتعددة).
  /// مفعلة في التطبيق الأساسي والتجارة العامة ونكهة الملابس والنسخة الشاملة، ومعطلة فقط في سوق الخضار ونكهة الموارد البشرية.
  static bool? hasProductVariantsOverride;
  static bool get hasProductVariants =>
      hasProductVariantsOverride ??
      (enableAllFeatures || (flavor != Flavor.vegetable && !isHrOnly));

  static bool get hasShipmentTracking =>
      enableAllFeatures || flavor == Flavor.vegetable;

  static bool get hasEmptyContainerTracking =>
      enableAllFeatures || flavor == Flavor.vegetable;

  static bool get hasCommissionPricing =>
      enableAllFeatures || flavor == Flavor.vegetable;

  /// Vegetable flavor day-close settlement view (net cash, variance,
  /// settlement entry) inside CloseDayDialog.
  static bool get hasDaySettlement =>
      enableAllFeatures || flavor == Flavor.vegetable;

  /// Staff module (employees tab + launcher). Active in base, hr, and all builds.
  static bool get hasStaffModule =>
      enableAllFeatures || flavor == Flavor.base || flavor == Flavor.hr;

  /// Damaged-goods module (launcher button). Active in base and all builds.
  static bool get hasDamagedModule =>
      enableAllFeatures || flavor == Flavor.base;

  /// Custody module (العهد المالية). Hidden in clothing and hr flavors.
  static bool get hasCustodyModule =>
      enableAllFeatures || (flavor != Flavor.clothing && !isHrOnly);

  /// Suppliers module (الموردين). Available across flavors except hr-only.
  static bool get hasSuppliersModule => enableAllFeatures || !isHrOnly;

  /// Manufacturing (BOM, production orders, scrap). Hidden in clothing and hr —
  /// clothing only needs invoices, purchases and reports; hr only needs staff & attendance.
  static bool get hasManufacturing =>
      enableAllFeatures || (flavor != Flavor.clothing && !isHrOnly);

  /// Smart Analytics & Predictive Engine (المستشار والتحليل الذكي)
  /// + Smart Notifications (الإشعارات الذكية).
  ///
  /// Release gate: `--dart-define=ENABLE_SMART_ANALYTICS=false` hides the
  /// whole smart surface (notification bell, smart-alerts banner, floating
  /// toast and the analytics report tile) from the customer build.
  /// An explicit `false` WINS over [enableAllFeatures] so a release can
  /// never leak the feature by accident.
  static bool? hasSmartAnalyticsOverride;
  static bool get hasSmartAnalytics {
    final override = hasSmartAnalyticsOverride;
    if (override != null) return override;
    const enabledByEnv = bool.fromEnvironment(
      'ENABLE_SMART_ANALYTICS',
      defaultValue: true,
    );
    return enabledByEnv;
  }
}
