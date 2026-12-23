import 'dart:math';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsService {
  static const _appThemeModeKey = 'app_theme_mode';
  static const _appLocaleKey = 'app_locale';
  static const List<String> supportedLanguageCodes = ['ar', 'en'];
  static const _printLanguageKey = 'print_language';
  /// Supported values: `'auto'` (follow app UI language), `'ar'`, `'en'`.
  static const List<String> supportedPrintLanguages = ['auto', 'ar', 'en'];
  static const _defaultInvoiceTypeKey = 'default_invoice_type';
  static const _thermalPrinterKey = 'thermal_printer_name';
  static const _a4PrinterKey = 'a4_printer_name';
  static const _lastUsernameKey = 'last_logged_in_username';
  static const _rememberMeKey = 'auth_remember_me';
  static const _rememberedUserJsonKey = 'auth_remembered_user_json';

  static Future<ThemeMode> getAppThemeMode() async {
    final prefs = await SharedPreferences.getInstance();
    final v = prefs.getString(_appThemeModeKey) ?? 'dark';
    switch (v) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
      default:
        return ThemeMode.dark;
    }
  }

  static Future<void> setAppThemeMode(ThemeMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _appThemeModeKey,
      mode == ThemeMode.light ? 'light' : 'dark',
    );
  }

  static Future<Locale> getAppLocale() async {
    final prefs = await SharedPreferences.getInstance();
    final code = prefs.getString(_appLocaleKey) ?? 'ar';
    if (supportedLanguageCodes.contains(code)) {
      return Locale(code);
    }
    return const Locale('ar');
  }

  static Future<void> setAppLocale(Locale locale) async {
    final prefs = await SharedPreferences.getInstance();
    final code = supportedLanguageCodes.contains(locale.languageCode)
        ? locale.languageCode
        : 'ar';
    await prefs.setString(_appLocaleKey, code);
  }

  static Future<String> getPrintLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getString(_printLanguageKey) ?? 'auto';
    return supportedPrintLanguages.contains(value) ? value : 'auto';
  }

  static Future<void> setPrintLanguage(String value) async {
    final prefs = await SharedPreferences.getInstance();
    final normalized =
        supportedPrintLanguages.contains(value) ? value : 'auto';
    await prefs.setString(_printLanguageKey, normalized);
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Auth & Remember Me
  // ─────────────────────────────────────────────────────────────────────────
  static Future<String?> getLastUsername() async {
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getString(_lastUsernameKey);
    if (value == null || value.trim().isEmpty) return null;
    return value.trim();
  }

  static Future<void> setLastUsername(String? username) async {
    final prefs = await SharedPreferences.getInstance();
    if (username == null || username.trim().isEmpty) {
      await prefs.remove(_lastUsernameKey);
    } else {
      await prefs.setString(_lastUsernameKey, username.trim());
    }
  }

  static Future<bool> getRememberMe() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_rememberMeKey) ?? false;
  }

  static Future<void> setRememberMe(bool remember) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_rememberMeKey, remember);
  }

  static Future<String?> getRememberedUserJson() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_rememberedUserJsonKey);
  }

  static Future<void> setRememberedUserJson(String? json) async {
    final prefs = await SharedPreferences.getInstance();
    if (json == null || json.isEmpty) {
      await prefs.remove(_rememberedUserJsonKey);
    } else {
      await prefs.setString(_rememberedUserJsonKey, json);
    }
  }

  static Future<void> setDefaultInvoiceType(String type) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_defaultInvoiceTypeKey, type);
  }

  static Future<String> getDefaultInvoiceType() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_defaultInvoiceTypeKey) ?? 'cash';
  }

  // Printer settings
  static Future<void> setThermalPrinter(String? name) async {
    final prefs = await SharedPreferences.getInstance();
    if (name == null) {
      await prefs.remove(_thermalPrinterKey);
    } else {
      await prefs.setString(_thermalPrinterKey, name);
    }
  }

  static Future<String?> getThermalPrinter() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_thermalPrinterKey);
  }

  static Future<void> setA4Printer(String? name) async {
    final prefs = await SharedPreferences.getInstance();
    if (name == null) {
      await prefs.remove(_a4PrinterKey);
    } else {
      await prefs.setString(_a4PrinterKey, name);
    }
  }

  static Future<String?> getA4Printer() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_a4PrinterKey);
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Business / Store Info
  // ─────────────────────────────────────────────────────────────────────────
  static const _businessNameKey = 'business_name';
  static const _businessPhoneKey = 'business_phone';
  static const _businessAddressKey = 'business_address';
  static const _businessLogoKey = 'business_logo_path';
  static const _taxNumberKey = 'business_tax_number';
  static const _receiptFooterKey = 'receipt_footer_msg';
  static const _businessPageUrlKey = 'business_page_url';
  static const _labelShowQrKey = 'label_show_qr';
  static const _labelShowPriceKey = 'label_show_price';
  static const _currencyKey = 'currency_symbol';
  static const _isFirstRunKey = 'is_first_run_complete';

  static Future<String> getBusinessName() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_businessNameKey) ?? 'المحل التجاري';
  }

  static Future<void> setBusinessName(String name) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_businessNameKey, name);
  }

  static Future<String> getBusinessPhone() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_businessPhoneKey) ?? '';
  }

  static Future<void> setBusinessPhone(String phone) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_businessPhoneKey, phone);
  }

  static Future<String> getBusinessAddress() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_businessAddressKey) ?? '';
  }

  static Future<void> setBusinessAddress(String address) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_businessAddressKey, address);
  }

  static Future<String> getTaxNumber() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_taxNumberKey) ?? '';
  }

  static Future<void> setTaxNumber(String tax) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_taxNumberKey, tax);
  }

  static Future<String> getReceiptFooter() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_receiptFooterKey) ?? 'شكراً لزيارتكم';
  }

  static Future<void> setReceiptFooter(String footer) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_receiptFooterKey, footer);
  }

  /// لينك صفحة المحل (فيسبوك/موقع) — يُطبع كـ QR code على ملصقات الباركود.
  /// فارغ = لا يوجد لينك (الـ QR يختفي تلقائيًا).
  static Future<String> getBusinessPageUrl() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_businessPageUrlKey) ?? '';
  }

  static Future<void> setBusinessPageUrl(String url) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_businessPageUrlKey, url.trim());
  }

  /// تفضيل إظهار رمز QR في شاشة طباعة الملصقات.
  static Future<bool?> getLabelShowQr() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_labelShowQrKey);
  }

  static Future<void> setLabelShowQr(bool show) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_labelShowQrKey, show);
  }

  /// تفضيل إظهار السعر في شاشة طباعة الملصقات (الافتراضي: true).
  static Future<bool> getLabelShowPrice() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_labelShowPriceKey) ?? true;
  }

  static Future<void> setLabelShowPrice(bool show) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_labelShowPriceKey, show);
  }

  static Future<Map<String, String>> getBusinessInfo() async {
    return {
      'name': await getBusinessName(),
      'phone': await getBusinessPhone(),
      'address': await getBusinessAddress(),
      'taxNumber': await getTaxNumber(),
      'footer': await getReceiptFooter(),
      'pageUrl': await getBusinessPageUrl(),
    };
  }

  static Future<String?> getBusinessLogoPath() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_businessLogoKey);
  }

  static Future<void> setBusinessLogoPath(String? path) async {
    final prefs = await SharedPreferences.getInstance();
    if (path == null) {
      await prefs.remove(_businessLogoKey);
    } else {
      await prefs.setString(_businessLogoKey, path);
    }
  }

  static Future<String> getCurrencySymbol() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_currencyKey) ?? 'ج.م';
  }

  static Future<void> setCurrencySymbol(String symbol) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_currencyKey, symbol);
  }

  static Future<bool> isFirstRunComplete() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_isFirstRunKey) ?? false;
  }

  static Future<void> markFirstRunComplete() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_isFirstRunKey, true);
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Label (ملصق باركود) dimensions
  // ─────────────────────────────────────────────────────────────────────────
  static const _labelWidthKey = 'label_width_mm';
  static const _labelHeightKey = 'label_height_mm';

  static Future<double> getLabelWidthMm() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getDouble(_labelWidthKey) ?? 50.0;
  }

  static Future<void> setLabelWidthMm(double mm) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_labelWidthKey, mm);
  }

  static Future<double> getLabelHeightMm() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getDouble(_labelHeightKey) ?? 30.0;
  }

  static Future<void> setLabelHeightMm(double mm) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_labelHeightKey, mm);
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Multi-Device Sync
  // ─────────────────────────────────────────────────────────────────────────
  static const _deviceLocationIdKey = 'device_location_id';
  static const _lastSyncedAtKey = 'last_synced_at';

  /// Identifies this device (e.g. فرع، محل، مخزن) for row-level sync scoping.
  static Future<String> getDeviceLocationId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_deviceLocationIdKey) ?? '';
  }

  static Future<void> setDeviceLocationId(String value) async {
    final prefs = await SharedPreferences.getInstance();
    if (value.trim().isEmpty) {
      await prefs.remove(_deviceLocationIdKey);
    } else {
      await prefs.setString(_deviceLocationIdKey, value.trim());
    }
  }

  static Future<DateTime?> getLastSyncedAt() async {
    final prefs = await SharedPreferences.getInstance();
    final v = prefs.getString(_lastSyncedAtKey);
    if (v == null) return null;
    return DateTime.tryParse(v);
  }

  static Future<void> setLastSyncedAt(DateTime value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lastSyncedAtKey, value.toIso8601String());
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Cloud Folder Sync (Google Drive / OneDrive / Local / Network folder)
  // ─────────────────────────────────────────────────────────────────────────
  static const _cloudSyncFolderPathKey = 'cloud_sync_folder_path';
  static const _cloudFolderSyncEnabledKey = 'cloud_folder_sync_enabled';

  /// Returns the configured folder path for cloud-syncing backups (e.g. Google Drive folder).
  static Future<String?> getCloudSyncFolderPath() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_cloudSyncFolderPathKey);
  }

  /// Sets or clears the configured cloud sync folder path.
  static Future<void> setCloudSyncFolderPath(String? path) async {
    final prefs = await SharedPreferences.getInstance();
    if (path == null || path.trim().isEmpty) {
      await prefs.remove(_cloudSyncFolderPathKey);
    } else {
      await prefs.setString(_cloudSyncFolderPathKey, path.trim());
    }
  }

  /// Whether automatic mirroring to the cloud sync folder is enabled (default true).
  static Future<bool> isCloudFolderSyncEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_cloudFolderSyncEnabledKey) ?? true;
  }

  /// Sets whether automatic mirroring to the cloud sync folder is enabled.
  static Future<void> setCloudFolderSyncEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_cloudFolderSyncEnabledKey, enabled);
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Smart Analytics & AI Advisor (المستشار والتحليل الذكي)
  // ─────────────────────────────────────────────────────────────────────────
  static const _smartAnalyticsEnabledKey = 'smart_analytics_enabled';
  static const _smartAnalyticsGeminiApiKey = 'smart_analytics_gemini_api_key';

  /// Whether Smart Analytics & Predictive Alerts are enabled (default true).
  static Future<bool> isSmartAnalyticsEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_smartAnalyticsEnabledKey) ?? true;
  }

  /// Sets whether Smart Analytics & Predictive Alerts are enabled.
  static Future<void> setSmartAnalyticsEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_smartAnalyticsEnabledKey, enabled);
  }

  /// Optional free Gemini API Key for executive brief generation.
  static Future<String?> getGeminiApiKey() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_smartAnalyticsGeminiApiKey);
  }

  /// Sets or clears the optional Gemini API key.
  static Future<void> setGeminiApiKey(String? key) async {
    final prefs = await SharedPreferences.getInstance();
    if (key == null || key.trim().isEmpty) {
      await prefs.remove(_smartAnalyticsGeminiApiKey);
    } else {
      await prefs.setString(_smartAnalyticsGeminiApiKey, key.trim());
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Local HR REST API & Snapshot Cache
  // ─────────────────────────────────────────────────────────────────────────
  static const _localHrApiEnabledKey = 'local_hr_api_enabled';
  static const _localHrApiPortKey = 'local_hr_api_port';
  static const _localHrApiKeyKey = 'local_hr_api_key';
  static const _localHrApiAllowLanKey = 'local_hr_api_allow_lan';
  static const _localHrApiAllowSalaryExportKey =
      'local_hr_api_allow_salary_export';
  static const _localHrSnapshotDirKey = 'local_hr_snapshot_dir';

  static Future<bool> isLocalHrApiEnabled({bool defaultValue = false}) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_localHrApiEnabledKey) ?? defaultValue;
  }

  static Future<void> setLocalHrApiEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_localHrApiEnabledKey, enabled);
  }

  static Future<int> getLocalHrApiPort() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_localHrApiPortKey) ?? 47821;
  }

  static Future<void> setLocalHrApiPort(int port) async {
    final prefs = await SharedPreferences.getInstance();
    final safePort = port < 1024 ? 1024 : (port > 65535 ? 65535 : port);
    await prefs.setInt(_localHrApiPortKey, safePort);
  }

  /// Whether the local HR API is allowed to bind on the LAN (0.0.0.0).
  /// Defaults to false so the server listens on loopback only.
  static Future<bool> isLocalHrApiAllowLan({bool defaultValue = false}) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_localHrApiAllowLanKey) ?? defaultValue;
  }

  static Future<void> setLocalHrApiAllowLan(bool allow) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_localHrApiAllowLanKey, allow);
  }

  /// Whether salary, advances, and weekly-settlement endpoints are exported
  /// over the Local HR API.
  static Future<bool> isLocalHrApiAllowSalaryExport({
    bool defaultValue = false,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_localHrApiAllowSalaryExportKey) ?? defaultValue;
  }

  static Future<void> setLocalHrApiAllowSalaryExport(bool allow) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_localHrApiAllowSalaryExportKey, allow);
  }

  static Future<String> getOrCreateLocalHrApiKey() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString(_localHrApiKeyKey);
    if (stored != null && stored.trim().isNotEmpty) return stored.trim();
    final key = _generateLocalHrApiKey();
    await prefs.setString(_localHrApiKeyKey, key);
    return key;
  }

  static Future<String> regenerateLocalHrApiKey() async {
    final prefs = await SharedPreferences.getInstance();
    final key = _generateLocalHrApiKey();
    await prefs.setString(_localHrApiKeyKey, key);
    return key;
  }

  static String _generateLocalHrApiKey() {
    final random = Random.secure();
    return List<int>.generate(32, (_) => random.nextInt(256))
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join();
  }

  static Future<String?> getLocalHrSnapshotDir() async {
    final prefs = await SharedPreferences.getInstance();
    final dir = prefs.getString(_localHrSnapshotDirKey);
    if (dir == null || dir.trim().isEmpty) return null;
    return dir.trim();
  }

  static Future<void> setLocalHrSnapshotDir(String? dir) async {
    final prefs = await SharedPreferences.getInstance();
    if (dir == null || dir.trim().isEmpty) {
      await prefs.remove(_localHrSnapshotDirKey);
    } else {
      await prefs.setString(_localHrSnapshotDirKey, dir.trim());
    }
  }
}
