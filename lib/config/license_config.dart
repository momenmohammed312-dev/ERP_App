import 'package:flutter/foundation.dart';

class LicenseConfig {
  static const String secretKey = String.fromEnvironment(
    'LICENSE_SECRET_KEY',
    defaultValue: 'CHANGE_ME',
  );

  /// Default test public key for local dev simulator matching test/fixtures/license/test_public.pem
  static const String _defaultDevPublicKey = '''-----BEGIN PUBLIC KEY-----
MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAmhLAjOaZWUbf0t2BLeHo
MYc6c+yr7wPlTMjIL68B+BbgAsxFUnwx4xecmVBvVvi1HT72S//I7fz1xRfu/hls
lk7mbDcksnrqsO8UP3YyGHcF9e4azTlgmjxr+AYlQE09ZzXy+1kJNp9mc3TU0FBN
7Ef9zA5OU1tvjKzF0HLa2lfRZkbnmfbjI19ihQ+xpUmVBSHDI6bFUIE3lKKOWp2u
m1HCMTcbuIPO8gGgKdidB7vQoQe67XQ23Parpb/7jEWgq26rMQiH4d4WUUTmjUvQ
8GO1rlxcTDz9MgGIj7xKcusr39V0f93nXesiaWtjeP49VQzdUcT51lEaJePM+aTD
8wIDAQAB
-----END PUBLIC KEY-----''';

  /// RSA PUBLIC key (PEM) used to verify the license leases signed by the
  /// server. Inject with: --dart-define=LICENSE_PUBLIC_KEY="-----BEGIN PUBLIC KEY-----\n...\n-----END PUBLIC KEY-----"
  /// Literal "\n" sequences are converted to real newlines.
  static const String _publicKeyRaw = String.fromEnvironment(
    'LICENSE_PUBLIC_KEY',
    defaultValue: kDebugMode ? _defaultDevPublicKey : '',
  );

  /// Test seam (null in production).
  @visibleForTesting
  static String? publicKeyOverride;

  static String get publicKey =>
      publicKeyOverride ?? normalizePem(_publicKeyRaw);

  /// Online licensing API URL (`--dart-define=LICENSE_API_URL=...`).
  static const String _licenseApiUrlRaw = String.fromEnvironment(
    'LICENSE_API_URL',
    defaultValue: '',
  );

  /// Optional publishable/anon key for Supabase Edge Function gateways
  /// (`--dart-define=LICENSE_API_ANON_KEY=...`). Safe to embed in clients.
  static const String _licenseApiAnonKeyRaw = String.fromEnvironment(
    'LICENSE_API_ANON_KEY',
    defaultValue: '',
  );

  @visibleForTesting
  static String? licenseApiUrlOverride;

  @visibleForTesting
  static String? licenseApiAnonKeyOverride;

  static String get licenseApiUrl =>
      licenseApiUrlOverride ?? _licenseApiUrlRaw;

  static String get licenseApiAnonKey =>
      licenseApiAnonKeyOverride ?? _licenseApiAnonKeyRaw;

  /// Converts literal \n sequences (as passed through --dart-define) to real newlines.
  static String normalizePem(String raw) => raw.replaceAll(r'\n', '\n');

  /// Throws if the release build still has the insecure default key.
  static void assertSecretKeyConfigured() {
    if (secretKey == 'CHANGE_ME') {
      throw StateError(
        "LICENSE_SECRET_KEY not injected via --dart-define. "
        "Refusing to run with insecure 'CHANGE_ME' default in release.",
      );
    }
  }

  static const bool _isFreeVersionEnv = bool.fromEnvironment(
    'FREE_VERSION',
    defaultValue: false,
  );

  static const int _freeTrialDaysEnv = int.fromEnvironment(
    'FREE_TRIAL_DAYS',
    defaultValue: 36500,
  );

  static const int _freeTrialMinutesEnv = int.fromEnvironment(
    'FREE_TRIAL_MINUTES',
    defaultValue: 0,
  );

  /// Any finite trial below 10 years is treated as a time-limited trial;
  /// the default 36500 days (100 years) represents a permanent free build.
  static const int permanentFreeThresholdDays = 3650;

  @visibleForTesting
  static bool? isFreeVersionOverride;

  @visibleForTesting
  static int? freeTrialDaysOverride;

  @visibleForTesting
  static int? freeTrialMinutesOverride;

  /// True for BOTH permanent-free builds and time-limited trial builds.
  /// Set via: --dart-define=FREE_VERSION=true
  static bool get isFreeVersion => isFreeVersionOverride ?? _isFreeVersionEnv;

  /// Configured trial/free duration in days (default 36500).
  /// Set via: `--dart-define=FREE_TRIAL_DAYS=<days>`
  static int get freeTrialDays => freeTrialDaysOverride ?? _freeTrialDaysEnv;

  /// Optional minute-based trial override for QA/debug builds (0 = use [freeTrialDays]).
  /// Set via: `--dart-define=FREE_TRIAL_MINUTES=<minutes>`
  static int get freeTrialMinutes =>
      freeTrialMinutesOverride ?? _freeTrialMinutesEnv;

  /// Effective trial/free duration (minutes override wins when > 0).
  static Duration get freeTrialDuration => freeTrialMinutes > 0
      ? Duration(minutes: freeTrialMinutes)
      : Duration(days: freeTrialDays);

  /// True ONLY for time-limited trial builds (e.g. FREE_VERSION=true + FREE_TRIAL_DAYS=7).
  static bool get isTimeLimitedTrial =>
      isFreeVersion &&
      (freeTrialMinutes > 0 || freeTrialDays < permanentFreeThresholdDays);

  /// True ONLY for permanent free builds (FREE_VERSION=true without finite FREE_TRIAL_DAYS).
  static bool get isPermanentFreeVersion =>
      isFreeVersion && !isTimeLimitedTrial;

  /// Trial license key shown when user taps "تجربة مجانية".
  /// Only used when isFreeVersion == false.
  static const String trialLicenseKey = String.fromEnvironment(
    'TRIAL_LICENSE_KEY',
    defaultValue:
        'r7Jpnj56A/w4MTvtuxRek4X+X4Y7mAxSGVp/KsyB81Qh/Je/8qOCrMeP5HzGrwMgpU7CC3T/VC5o0o+4pDzF1u/9hzpu7ehTBx/ZbRCCiVQBAMgQ0sAONhnYcvrXOSbH1qaKKQC4FQOJqjnDXF9okTsRLGhhLHljiu671eS/Vq4gTOo92b04ExAmAWEAeqLi1wHbHS8NOtldiPLOFMpn97ZmZ7Z1o89wOuYn8B2i0BEC8PNZ23iHUKJTrHXTBFFB7t4alZ2yxt+lBJgaqOPOXQB7kFMG7bmPBwgl+3LACNIV3jUdFDpvgFIkLIPJGbn6gE54oh0oW8Pjk6n0ddrh4lepfUszrKWhi+Qwno3qFizKWel8eW44ve0Z17u3dOj4j9dTOsZc8RzeCPOWxpnIAOsuP3kNatTBWQsgRwMSengx3n3HOkArfq+dtorI7j4a.4bd8438ef9a81c07bc4ccee67ccf30d9f145673393270e0f1123bb309c044de3',
  );

  // License duration types
  static const Map<String, Map<String, dynamic>> licenseDurations = {
    'monthly': {'name': 'شهري', 'days': 30, 'price_multiplier': 1.0},
    'yearly': {
      'name': 'سنوي',
      'days': 365,
      'price_multiplier': 10.0, // 10 months for 12 = 2 months free
    },
    'lifetime': {
      'name': 'مدى الحياة',
      'days': 36500, // 100 years
      'price_multiplier': 20.0, // 20x monthly for lifetime
    },
  };

  // License duration in days
  static const int defaultLicenseDays = 365;

  // Available features / modules that can be granted per license
  static const List<String> availableFeatures = [
    // 'pos' was used everywhere (FeatureGuard, isFeatureEnabledProvider's
    // coreFeatures, every plan bundle) but was missing from this canonical
    // list, so anything that filters entitlements against availableFeatures
    // silently stripped the POS itself.
    'pos', // Point of Sale (always available)
    'cash_sales', // Cash sales only
    'credit_sales', // Credit sales for customers
    'customers', // Customer Management
    'suppliers', // Supplier Management
    'purchases', // Purchase/Supply management
    'inventory', // Inventory Management
    'reports', // Basic Reports
    'advanced_reports', // Advanced Reports & Analytics
    'backup', // Backup & Restore
    'auto_backup', // Automatic backup
    'staff_management', // Staff management (Employees)
    'attendance', // Attendance system
    'payroll', // Payroll and salaries
    'custody', // Financial custody / العهد المالية
    'damaged_goods', // Damaged goods / الهوالك والتوالف
    'manufacturing', // Manufacturing, BOM, Work Orders / التصنيع
    'admin_dashboard', // Admin dashboard web
    'api_access', // API for integration
  ];

  // License types with 3 packages as per updated plan
  static const Map<String, Map<String, dynamic>> licenseTypes = {
    'basic': {
      'name': 'Basic',
      'name_arabic': 'أساسي',
      'max_users': 1,
      'features': ['cash_sales', 'inventory', 'reports', 'backup'],
      'price': 250,
      'description': 'فواتير نقدية فقط + مخزون بسيط',
      'description_arabic': 'فواتير نقدية فقط + مخزون بسيط',
      'ideal_for': 'محل صغير، خضروات، كشك',
      'ideal_for_arabic': 'محل صغير، خضروات، كشك',
    },
    'standard': {
      'name': 'Standard',
      'name_arabic': 'قياسي',
      'max_users': 3,
      'features': [
        'cash_sales',
        'credit_sales',
        'customers',
        'suppliers',
        'purchases',
        'inventory',
        'reports',
        'advanced_reports',
        'auto_backup',
      ],
      'price': 400,
      'description': 'عملاء + موردين + مشتريات + تقارير',
      'description_arabic': 'عملاء + موردين + مشتريات + تقارير',
      'ideal_for': 'محل متوسط، سوبر ماركت صغير',
      'ideal_for_arabic': 'محل متوسط، سوبر ماركت صغير',
    },
    'professional': {
      'name': 'Professional',
      'name_arabic': 'احترافي',
      'max_users': 5,
      'features': [
        'pos',
        'cash_sales',
        'credit_sales',
        'customers',
        'suppliers',
        'purchases',
        'inventory',
        // 'reports' was missing: core-features unlocking in
        // isFeatureEnabledProvider covers it by hard-coded name, but the
        // entitlement list used by _parseLease's fallback did not.
        'reports',
        'advanced_reports',
        // 'backup' was missing while 'auto_backup' was present.
        'backup',
        'auto_backup',
        'staff_management',
        'attendance',
        'payroll',
        // The add-on modules were missing, so a professional/yearly/lifetime
        // customer lost manufacturing, custody and damaged goods whenever
        // _parseLease had to fall back to the plan defaults.
        'manufacturing',
        'custody',
        'damaged_goods',
        'admin_dashboard',
        'api_access',
      ],
      'price': 600,
      'description': 'كل شيء + إدارة موظفين كاملة',
      'description_arabic': 'كل شيء + إدارة موظفين كاملة',
      'ideal_for': 'سوبر ماركت كبير، مطعم، محل به موظفين',
      'ideal_for_arabic': 'سوبر ماركت كبير، مطعم، محل به موظفين',
    },
  };

  // App version (kept aligned with pubspec.yaml)
  static const String appVersion = '2.3.0';
  static const String appName = 'Professional POS System';

  // Support contact
  static const String supportEmail = 'support@mo2-systems.com';
  static const String supportPhone = '+20 100 000 0000';
}

/// Canonical resolution of a `plan` value found in a license payload into a
/// [LicenseType] name (BUG-009).
///
/// License payloads are written by the admin dashboard and by the local
/// issuer, and their plan identifiers do NOT match `LicenseType`:
///
///   * `admin_dashboard/src/config/modules.js` → `trial · monthly · yearly ·
///     lifetime`
///   * `tools/simulator_db.json` → `standard · basic · professional · custom`
///
/// Resolving those with `LicenseType.values.firstWhere(...)` either THREW
/// (no `orElse`) or, worse, silently fell back to `basic` via
/// `orElse: () => LicenseType.basic`. The second case is what produced the
/// customer-facing bug: a customer on a `yearly` plan got `maxUsers == 1`,
/// so `UserSessionService.canAddUser()` / `canUserLogin()` blocked every
/// employee beyond the first.
///
/// This class returns the `LicenseType` NAME as a plain String because
/// `license_config.dart` is imported BY `license_manager.dart` — referencing
/// `LicenseType` here would create an import cycle.
class LicensePlans {
  LicensePlans._();

  /// Plan identifier → `LicenseType.name`.
  ///
  /// Duration-style plans are graded by breadth of access, not by price: a
  /// yearly or lifetime subscription is not a smaller product than monthly.
  static const Map<String, String> toLicenseTypeName = {
    // Canonical LicenseType names.
    'free': 'free',
    'trial': 'trial',
    'basic': 'basic',
    'standard': 'standard',
    'professional': 'professional',
    'enterprise': 'enterprise',
    // Duration-style plans used by the dashboard / local issuer.
    'monthly': 'standard',
    'yearly': 'professional',
    'lifetime': 'professional',
    'annual': 'professional',
    // Explicitly custom — treated as the full feature set.
    'custom': 'professional',
  };

  /// Used only when a payload carries no usable plan at all.
  static const String fallbackName = 'standard';

  /// Resolves a plan identifier to a `LicenseType.name`.
  ///
  /// Returns null when [plan] is unknown so the caller can log the bad value
  /// instead of silently downgrading a paying customer.
  static String? resolve(String? plan) {
    if (plan == null) return null;
    final key = plan.trim().toLowerCase();
    if (key.isEmpty) return null;
    return toLicenseTypeName[key];
  }

  /// Like [resolve] but never returns null — unknown plans degrade to
  /// [fallbackName] so a single bad row cannot lock a customer out.
  static String resolveOrFallback(String? plan) =>
      resolve(plan) ?? fallbackName;

  /// True when [plan] is not one of the known identifiers. Used by the issuer
  /// and the dashboard validation layer to reject typos at issuance time.
  static bool isUnknown(String? plan) => resolve(plan) == null;
}
