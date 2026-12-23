import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:file_picker/file_picker.dart';
import 'package:pos_offline_desktop/l10n/l10n.dart';
import 'package:pos_offline_desktop/config/license_config.dart';
import 'package:pos_offline_desktop/core/config/app_features.dart';
import 'package:pos_offline_desktop/core/provider/license_provider.dart';
import 'package:pos_offline_desktop/core/services/settings_service.dart';
import 'package:pos_offline_desktop/screens/license/activation_screen.dart';
import 'package:pos_offline_desktop/screens/license/license_info_screen.dart';
import 'package:pos_offline_desktop/services/license_manager.dart';
import 'package:pos_offline_desktop/ui/user/user_management_page.dart';
import 'package:pos_offline_desktop/core/provider/app_database_provider.dart';
import 'package:pos_offline_desktop/core/services/auth_service.dart';
import 'package:pos_offline_desktop/core/provider/theme_provider.dart';
import 'package:pos_offline_desktop/core/provider/locale_provider.dart';
import 'package:pos_offline_desktop/core/provider/smart_advisor_provider.dart';
import 'package:pos_offline_desktop/core/theme/madar_colors.dart';
import 'package:pos_offline_desktop/widgets/brand/madar_contact_dialog.dart';
import '../backup/enhanced_backup_screen.dart';

// ignore_for_file: deprecated_member_use

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _darkModeEnabled = false;

  String? _logoPath;

  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _taxController = TextEditingController();
  final _footerController = TextEditingController();
  final _pageUrlController = TextEditingController();
  final _locationIdController = TextEditingController();
  bool _smartAnalyticsEnabled = true;
  final _geminiKeyController = TextEditingController();
  DateTime? _lastSyncedAt;
  DateTime? _lastPeriodicRunAtValue;
  int _pendingCount = 0;
  bool _syncing = false;
  late final ValueNotifier<DateTime?> _lastPeriodicRunAt;

  @override
  void initState() {
    super.initState();
    SettingsService.getAppThemeMode().then((mode) {
      if (mounted) setState(() => _darkModeEnabled = (mode == ThemeMode.dark));
    });
    SettingsService.isSmartAnalyticsEnabled().then((v) {
      if (mounted) setState(() => _smartAnalyticsEnabled = v);
    });
    SettingsService.getGeminiApiKey().then((k) {
      if (mounted && k != null) _geminiKeyController.text = k;
    });

    SettingsService.getBusinessInfo().then((info) {
      if (!mounted) return;
      setState(() {
        _nameController.text = info['name'] ?? '';
        _phoneController.text = info['phone'] ?? '';
        _addressController.text = info['address'] ?? '';
        _taxController.text = info['taxNumber'] ?? '';
        _footerController.text = info['footer'] ?? '';
        _pageUrlController.text = info['pageUrl'] ?? '';
      });
    });

    SettingsService.getBusinessLogoPath().then((path) {
      if (!mounted) return;
      setState(() => _logoPath = path);
    });

    _loadSyncState();

    // Live-update the "آخر مزامنة تلقائية" label whenever the periodic timer
    // fires, with no manual refresh or restart needed.
    _lastPeriodicRunAt = ref.read(syncServiceProvider).lastPeriodicRunAt;
    _lastPeriodicRunAt.addListener(_onPeriodicRun);
  }

  void _onPeriodicRun() {
    final last = ref.read(syncServiceProvider).lastPeriodicRunAt.value;
    if (!mounted) return;
    setState(() {
      _lastPeriodicRunAtValue = last;
    });
  }

  Future<void> _loadSyncState() async {
    final locationId = await SettingsService.getDeviceLocationId();
    final lastSynced = await SettingsService.getLastSyncedAt();
    final pending = await ref.read(syncServiceProvider).pendingCount();
    if (!mounted) return;
    setState(() {
      _locationIdController.text = locationId;
      _lastSyncedAt = lastSynced;
      _pendingCount = pending;
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _taxController.dispose();
    _footerController.dispose();
    _pageUrlController.dispose();
    _locationIdController.dispose();
    _lastPeriodicRunAt.removeListener(_onPeriodicRun);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isNarrow = MediaQuery.of(context).size.width < 600;
    final currentLocale = ref.watch(localeProvider);
    final currentPrintLanguage = ref.watch(printLanguageProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF0D1117) : MadarColors.lightBgApp;
    final cardBg = isDark ? const Color(0xFF161B22) : MadarColors.lightBgCard;
    final innerBg = isDark ? const Color(0xFF21262D) : MadarColors.lightBgSurface;
    final textColor = isDark ? const Color(0xFFE6EDF3) : MadarColors.lightTextPrimary;
    final subTextColor = isDark ? const Color(0xFF8B949E) : MadarColors.lightTextSecondary;
    final borderColor = isDark ? const Color(0xFF30363D) : MadarColors.lightBorder;
    final goldColor = isDark ? const Color(0xFFC9A84C) : MadarColors.lightPrimary;
    final blueColor = isDark ? const Color(0xFF58A6FF) : MadarColors.lightPrimary;
    final greenColor = const Color(0xFF2EA043);

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        title: Text(
          context.l10n.system_settings,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        backgroundColor: cardBg,
        foregroundColor: textColor,
        elevation: 0,
        shape: Border(bottom: BorderSide(color: borderColor)),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: ListView(
            padding: EdgeInsets.symmetric(horizontal: isNarrow ? 12 : 20, vertical: isNarrow ? 14 : 24),
            children: [
              // 1. التفضيلات والمظهر
              _buildSectionCard(
                cardBg: cardBg,
                borderColor: borderColor,
                title: context.l10n.appearance_and_preferences,
                icon: Icons.palette_outlined,
                iconColor: goldColor,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: innerBg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: borderColor),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.dark_mode_outlined, color: goldColor, size: 22),
                          const Gap(12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  context.l10n.dark_mode,
                                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: textColor),
                                ),
                                const Gap(2),
                                Text(
                                  context.l10n.dark_mode_subtitle,
                                  style: TextStyle(fontSize: 12, color: subTextColor),
                                ),
                              ],
                            ),
                          ),
                          Switch(
                            value: _darkModeEnabled,
                            activeColor: goldColor,
                            onChanged: (value) async {
                              setState(() {
                                _darkModeEnabled = value;
                              });
                              await ref
                                  .read(themeModeProvider.notifier)
                                  .toggleTheme(value);
                            },
                          ),
                        ],
                      ),
                    ),
                    const Gap(12),
                    _buildPreferenceSelectorRow(
                      isNarrow: isNarrow,
                      innerBg: innerBg,
                      borderColor: borderColor,
                      icon: Icons.language_rounded,
                      iconColor: blueColor,
                      title: context.l10n.app_language,
                      subtitle: context.l10n.app_language_subtitle,
                      textColor: textColor,
                      subTextColor: subTextColor,
                      selector: SegmentedButton<String>(
                        key: const ValueKey('app_language_selector'),
                        showSelectedIcon: false,
                        segments: [
                          ButtonSegment(
                            value: 'ar',
                            label: Text(context.l10n.language_arabic),
                          ),
                          ButtonSegment(
                            value: 'en',
                            label: Text(context.l10n.language_english),
                          ),
                        ],
                        selected: {currentLocale.languageCode},
                        onSelectionChanged: (selection) {
                          ref
                              .read(localeProvider.notifier)
                              .setLocale(Locale(selection.first));
                        },
                      ),
                    ),
                    const Gap(12),
                    _buildPreferenceSelectorRow(
                      isNarrow: isNarrow,
                      innerBg: innerBg,
                      borderColor: borderColor,
                      icon: Icons.print_outlined,
                      iconColor: greenColor,
                      title: context.l10n.print_language,
                      subtitle: context.l10n.print_language_subtitle,
                      textColor: textColor,
                      subTextColor: subTextColor,
                      selector: SegmentedButton<String>(
                        key: const ValueKey('print_language_selector'),
                        showSelectedIcon: false,
                        segments: [
                          ButtonSegment(
                            value: 'auto',
                            label: Text(context.l10n.print_language_auto),
                          ),
                          ButtonSegment(
                            value: 'ar',
                            label: Text(context.l10n.language_arabic),
                          ),
                          ButtonSegment(
                            value: 'en',
                            label: Text(context.l10n.language_english),
                          ),
                        ],
                        selected: {currentPrintLanguage},
                        onSelectionChanged: (selection) {
                          ref
                              .read(printLanguageProvider.notifier)
                              .setPrintLanguage(selection.first);
                        },
                      ),
                    ),
                  ],
                ),
              ),

              const Gap(20),

              // 1.5 الترخيص والترقية
              _buildLicenseSection(
                isNarrow: isNarrow,
                cardBg: cardBg,
                innerBg: innerBg,
                textColor: textColor,
                subTextColor: subTextColor,
                borderColor: borderColor,
                goldColor: goldColor,
                blueColor: blueColor,
                greenColor: greenColor,
              ),

              const Gap(20),

              // 2. معلومات النشاط التجاري
              _buildSectionCard(
                cardBg: cardBg,
                borderColor: borderColor,
                title: context.l10n.business_info_section_title,
                icon: Icons.storefront_rounded,
                iconColor: greenColor,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // قسم الشعار
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: innerBg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: borderColor),
                      ),
                      child: Row(
                        children: [
                          if (_logoPath != null) ...[
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.file(
                                File(_logoPath!),
                                width: 56,
                                height: 56,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => Container(
                                  width: 56,
                                  height: 56,
                                  color: borderColor,
                                  child: const Icon(Icons.broken_image, size: 28),
                                ),
                              ),
                            ),
                            const Gap(14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(context.l10n.current_store_logo, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: textColor)),
                                  const Gap(2),
                                  Text(context.l10n.logo_header_hint, style: TextStyle(fontSize: 11, color: subTextColor)),
                                ],
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: _pickLogo,
                              icon: const Icon(Icons.edit, size: 15),
                              label: Text(context.l10n.change),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: textColor,
                                side: BorderSide(color: borderColor),
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              ),
                            ),
                            const Gap(8),
                            IconButton(
                              onPressed: () async {
                                await SettingsService.setBusinessLogoPath(null);
                                setState(() => _logoPath = null);
                              },
                              icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 20),
                              tooltip: context.l10n.remove_logo,
                            ),
                          ] else ...[
                            Container(
                              width: 56,
                              height: 56,
                              decoration: BoxDecoration(
                                color: cardBg,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: borderColor, style: BorderStyle.solid),
                              ),
                              child: Icon(Icons.image_outlined, color: subTextColor, size: 28),
                            ),
                            const Gap(14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(context.l10n.no_store_logo_selected, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: textColor)),
                                  const Gap(2),
                                  Text(context.l10n.add_logo_hint, style: TextStyle(fontSize: 11, color: subTextColor)),
                                ],
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: _pickLogo,
                              icon: const Icon(Icons.add_photo_alternate_outlined, size: 16),
                              label: Text(context.l10n.add_logo),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: blueColor,
                                side: BorderSide(color: blueColor.withValues(alpha: 0.4)),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const Gap(16),

                    // حقول البيانات
                    if (isNarrow) ...[
                      _buildTextField(
                        controller: _nameController,
                        label: context.l10n.business_name_label,
                        icon: Icons.store,
                        textColor: textColor,
                        subTextColor: subTextColor,
                        innerBg: innerBg,
                        borderColor: borderColor,
                        focusColor: greenColor,
                      ),
                      const Gap(12),
                      _buildTextField(
                        controller: _phoneController,
                        label: context.l10n.phone_number,
                        icon: Icons.phone_outlined,
                        textColor: textColor,
                        subTextColor: subTextColor,
                        innerBg: innerBg,
                        borderColor: borderColor,
                        focusColor: greenColor,
                      ),
                      const Gap(12),
                      _buildTextField(
                        controller: _addressController,
                        label: context.l10n.address,
                        icon: Icons.location_on_outlined,
                        textColor: textColor,
                        subTextColor: subTextColor,
                        innerBg: innerBg,
                        borderColor: borderColor,
                        focusColor: greenColor,
                      ),
                      const Gap(12),
                      _buildTextField(
                        controller: _taxController,
                        label: context.l10n.tax_number_optional_label,
                        icon: Icons.receipt_long_outlined,
                        textColor: textColor,
                        subTextColor: subTextColor,
                        innerBg: innerBg,
                        borderColor: borderColor,
                        focusColor: greenColor,
                      ),
                    ] else ...[
                      Row(
                        children: [
                          Expanded(
                            child: _buildTextField(
                              controller: _nameController,
                              label: context.l10n.business_name_label,
                              icon: Icons.store,
                              textColor: textColor,
                              subTextColor: subTextColor,
                              innerBg: innerBg,
                              borderColor: borderColor,
                              focusColor: greenColor,
                            ),
                          ),
                          const Gap(12),
                          Expanded(
                            child: _buildTextField(
                              controller: _phoneController,
                              label: context.l10n.phone_number,
                              icon: Icons.phone_outlined,
                              textColor: textColor,
                              subTextColor: subTextColor,
                              innerBg: innerBg,
                              borderColor: borderColor,
                              focusColor: greenColor,
                            ),
                          ),
                        ],
                      ),
                      const Gap(12),
                      Row(
                        children: [
                          Expanded(
                            child: _buildTextField(
                              controller: _addressController,
                              label: context.l10n.address,
                              icon: Icons.location_on_outlined,
                              textColor: textColor,
                              subTextColor: subTextColor,
                              innerBg: innerBg,
                              borderColor: borderColor,
                              focusColor: greenColor,
                            ),
                          ),
                          const Gap(12),
                          Expanded(
                            child: _buildTextField(
                              controller: _taxController,
                              label: context.l10n.tax_number_optional_label,
                              icon: Icons.receipt_long_outlined,
                              textColor: textColor,
                              subTextColor: subTextColor,
                              innerBg: innerBg,
                              borderColor: borderColor,
                              focusColor: greenColor,
                            ),
                          ),
                        ],
                      ),
                    ],
                    const Gap(12),
                    _buildTextField(
                      controller: _footerController,
                      label: context.l10n.invoice_footer_label,
                      icon: Icons.notes_outlined,
                      textColor: textColor,
                      subTextColor: subTextColor,
                      innerBg: innerBg,
                      borderColor: borderColor,
                      focusColor: greenColor,
                    ),
                    const Gap(12),
                    _buildTextField(
                      controller: _pageUrlController,
                      label: context.l10n.store_page_qr_label,
                      hint: 'https://facebook.com/...',
                      icon: Icons.qr_code_2_rounded,
                      textColor: textColor,
                      subTextColor: subTextColor,
                      innerBg: innerBg,
                      borderColor: borderColor,
                      focusColor: greenColor,
                      textDirection: TextDirection.ltr,
                    ),
                    const Gap(16),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _saveBusinessInfo,
                        icon: const Icon(Icons.check_circle_outline, size: 18),
                        label: Text(context.l10n.save_business_info, style: const TextStyle(fontWeight: FontWeight.bold)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: greenColor,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          elevation: 0,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const Gap(20),

              // 4. المزامنة السحابية متعددة الأجهزة
              _buildSectionCard(
                cardBg: cardBg,
                borderColor: borderColor,
                title: context.l10n.cloud_sync_section_title,
                icon: Icons.sync_alt_rounded,
                iconColor: blueColor,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.l10n.cloud_sync_description,
                      style: TextStyle(color: subTextColor, fontSize: 13),
                    ),
                    const Gap(14),
                    if (isNarrow) ...[
                      _buildTextField(
                        controller: _locationIdController,
                        label: context.l10n.device_location_id_label,
                        hint: context.l10n.device_location_id_hint,
                        icon: Icons.devices_outlined,
                        textColor: textColor,
                        subTextColor: subTextColor,
                        innerBg: innerBg,
                        borderColor: borderColor,
                        focusColor: blueColor,
                      ),
                      const Gap(10),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _saveLocationId,
                          icon: const Icon(Icons.save_outlined, size: 16),
                          label: Text(context.l10n.save_id),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: textColor,
                            side: BorderSide(color: borderColor),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                        ),
                      ),
                    ] else ...[
                      Row(
                        children: [
                          Expanded(
                            child: _buildTextField(
                              controller: _locationIdController,
                              label: context.l10n.device_location_id_label,
                              hint: context.l10n.device_location_id_hint,
                              icon: Icons.devices_outlined,
                              textColor: textColor,
                              subTextColor: subTextColor,
                              innerBg: innerBg,
                              borderColor: borderColor,
                              focusColor: blueColor,
                            ),
                          ),
                          const Gap(10),
                          OutlinedButton.icon(
                            onPressed: _saveLocationId,
                            icon: const Icon(Icons.save_outlined, size: 16),
                            label: Text(context.l10n.save_id),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: textColor,
                              side: BorderSide(color: borderColor),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const Gap(14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: innerBg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: borderColor),
                      ),
                      child: Builder(
                        builder: (context) {
                          final lastSyncedText = _lastSyncedAt != null
                              ? context.l10n.last_sync_label(
                                  '${_lastSyncedAt!.toLocal()}',
                                )
                              : context.l10n.not_synced_yet;
                          final lastPeriodicRunText =
                              _lastPeriodicRunAtValue != null
                              ? context.l10n.last_auto_sync_label(
                                  '${_lastPeriodicRunAtValue!.toLocal()}',
                                )
                              : context.l10n.not_run_yet;
                          final syncStatusLine = context.l10n.sync_status_line(
                            lastPeriodicRunText,
                            _pendingCount,
                          );
                          final syncButton = ElevatedButton.icon(
                            onPressed: _syncing ? null : _syncNow,
                            icon: _syncing
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.sync, size: 16),
                            label: Text(
                              _syncing
                                  ? context.l10n.syncing_now
                                  : context.l10n.sync_now,
                              style: const TextStyle(fontSize: 12),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: blueColor,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              elevation: 0,
                            ),
                          );
                          if (isNarrow) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  lastSyncedText,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: textColor,
                                  ),
                                ),
                                const Gap(3),
                                Text(
                                  syncStatusLine,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: subTextColor,
                                  ),
                                ),
                                const Gap(10),
                                syncButton,
                              ],
                            );
                          }
                          return Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      lastSyncedText,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: textColor,
                                      ),
                                    ),
                                    const Gap(3),
                                    Text(
                                      syncStatusLine,
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: subTextColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              syncButton,
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),

              const Gap(20),

              // 5. إدارة المستخدمين والنظام
              _buildSectionCard(
                cardBg: cardBg,
                borderColor: borderColor,
                title: context.l10n.system_data_management_title,
                icon: Icons.admin_panel_settings_outlined,
                iconColor: goldColor,
                child: Column(
                  children: [
                    _buildSettingsTile(
                      icon: Icons.people_outline,
                      iconColor: blueColor,
                      title: context.l10n.users_and_permissions_title,
                      subtitle: context.l10n.users_and_permissions_subtitle,
                      textColor: textColor,
                      subTextColor: subTextColor,
                      borderColor: borderColor,
                      onTap: () {
                        final db = ref.read(appDatabaseProvider);
                        final authService = ref.read(authServiceProvider);
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => UserManagementPage(database: db, authService: authService)),
                        );
                      },
                    ),
                    const Gap(10),
                    _buildSettingsTile(
                      icon: Icons.cloud_sync_outlined,
                      iconColor: greenColor,
                      title: context.l10n.backup_and_restore_title,
                      subtitle: context.l10n.backup_and_restore_subtitle,
                      textColor: textColor,
                      subTextColor: subTextColor,
                      borderColor: borderColor,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const EnhancedBackupScreen()),
                        );
                      },
                    ),
                    const Gap(10),
                    _buildSettingsTile(
                      icon: Icons.info_outline,
                      iconColor: goldColor,
                      title: context.l10n.about_madar_title,
                      subtitle: context.l10n.about_madar_subtitle(
                        context.l10n.madar_version_label,
                        kMadarDeveloperName,
                        kMadarSupportPhone,
                      ),
                      textColor: textColor,
                      subTextColor: subTextColor,
                      borderColor: borderColor,
                      onTap: () => showMadarContactDialog(
                        context,
                        showAboutHeader: true,
                      ),
                    ),
                  ],
                ),
              ),

              // 6. المستشار والتحليل الذكي (Smart Analytics & AI)
              // بوابة زمنية للتجميع: الكارت كله (التبديل + مفتاح Gemini) مخفي
              // في نسخ الإصدار اللي فيها الميزة مقفولة.
              if (AppFeatures.hasSmartAnalytics) ...[
                _buildSectionCard(
                  cardBg: cardBg,
                  borderColor: borderColor,
                  title: context.l10n.smart_advisor_section_title,
                  icon: Icons.psychology_outlined,
                  iconColor: const Color(0xFF2EA043),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF161B22) : const Color(0xFFF6F8FA),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: borderColor),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    context.l10n.enable_smart_analytics_title,
                                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: textColor),
                                  ),
                                  const Gap(2),
                                  Text(
                                    context.l10n.enable_smart_analytics_subtitle,
                                    style: TextStyle(fontSize: 12, color: subTextColor),
                                  ),
                                ],
                              ),
                            ),
                            Switch(
                              value: _smartAnalyticsEnabled,
                              activeColor: const Color(0xFF2EA043),
                              onChanged: (value) async {
                                setState(() => _smartAnalyticsEnabled = value);
                                await ref
                                    .read(smartAdvisorProvider.notifier)
                                    .setEnabled(value);
                              },
                            ),
                          ],
                        ),
                      ),
                      const Gap(16),
                      Text(
                        context.l10n.gemini_api_key_label,
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: textColor),
                      ),
                      const Gap(4),
                      Text(
                        context.l10n.gemini_api_key_subtitle,
                        style: TextStyle(fontSize: 11, color: subTextColor),
                      ),
                      const Gap(8),
                      TextField(
                        controller: _geminiKeyController,
                        obscureText: true,
                        decoration: InputDecoration(
                          hintText: 'AIzaSy...',
                          isDense: true,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.save_outlined, size: 20),
                            tooltip: context.l10n.save_key,
                            onPressed: () async {
                              final savedMsg = context.l10n.gemini_key_saved;
                              await SettingsService.setGeminiApiKey(_geminiKeyController.text);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text(savedMsg)),
                                );
                              }
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Gap(20),
              ],

              const Gap(30),

              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Column(
                    children: [
                      Text(
                        '$kMadarAppTitleAr — $kMadarAppVersion',
                        style: TextStyle(
                          fontFamily: 'NotoSansArabic',
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: textColor,
                        ),
                      ),
                      const Gap(4),
                      Text(
                        'Developed by $kMadarDeveloperName',
                        style: TextStyle(
                          fontSize: 11,
                          letterSpacing: 0.8,
                          fontWeight: FontWeight.w600,
                          color: goldColor,
                        ),
                      ),
                      const Gap(12),
                      buildMadarContactInlineBox(context),
                    ],
                  ),
                ),
              ),
              const Gap(16),
            ],
          ),
        ),
      ),
    );
  }

  String _localizedLicenseType(LicenseType type) {
    final l10n = context.l10n;
    switch (type) {
      case LicenseType.free:
        return l10n.license_type_free;
      case LicenseType.trial:
        return l10n.license_type_trial;
      case LicenseType.basic:
        return l10n.license_type_basic;
      case LicenseType.standard:
        return l10n.license_type_standard;
      case LicenseType.professional:
        return l10n.license_type_professional;
      case LicenseType.enterprise:
        return l10n.license_type_enterprise;
    }
  }

  Widget _buildLicenseSection({
    required bool isNarrow,
    required Color cardBg,
    required Color innerBg,
    required Color textColor,
    required Color subTextColor,
    required Color borderColor,
    required Color goldColor,
    required Color blueColor,
    required Color greenColor,
  }) {
    final l10n = context.l10n;
    final licenseAsync = ref.watch(currentLicenseProvider);
    final license = licenseAsync.valueOrNull;

    final isPermanentFree = license != null &&
        license.type == LicenseType.free &&
        license.daysRemaining >= LicenseConfig.permanentFreeThresholdDays;
    final String trialDaysLabel;
    if (LicenseConfig.freeTrialMinutes > 0) {
      trialDaysLabel = l10n.trial_minutes_badge(LicenseConfig.freeTrialMinutes);
    } else {
      final displayTrialDays = license == null
          ? 0
          : (LicenseConfig.isTimeLimitedTrial
              ? LicenseConfig.freeTrialDays
              : license.expiryDate.difference(license.issueDate).inDays);
      trialDaysLabel =
          (displayTrialDays > 0 &&
              displayTrialDays < LicenseConfig.permanentFreeThresholdDays)
          ? l10n.trial_days_badge(displayTrialDays)
          : '';
    }

    late final String statusTitle;
    late final String statusSubtitle;
    late final String upgradeButtonLabel;
    late final Color statusColor;
    late final IconData statusIcon;

    if (license == null) {
      if (licenseAsync.isLoading) {
        statusTitle = l10n.checking_license_status;
        statusSubtitle = l10n.please_wait_moment;
        upgradeButtonLabel = l10n.upgrade_or_activate_license;
        statusColor = blueColor;
        statusIcon = Icons.hourglass_empty_rounded;
      } else if (LicenseConfig.isPermanentFreeVersion) {
        statusTitle = l10n.free_unlocked_version;
        statusSubtitle = l10n.all_features_unlimited;
        upgradeButtonLabel = l10n.activate_paid_license;
        statusColor = greenColor;
        statusIcon = Icons.verified_user_outlined;
      } else {
        statusTitle = l10n.no_active_license;
        statusSubtitle = l10n.activate_license_instructions;
        upgradeButtonLabel = l10n.activate_license_now;
        statusColor = Colors.redAccent;
        statusIcon = Icons.error_outline;
      }
    } else if (license.isExpired) {
      statusTitle = license.type == LicenseType.trial
          ? l10n.trial_ended_title(trialDaysLabel)
          : l10n.license_expired_title;
      statusSubtitle = l10n.expired_on_preserve_data(
        license.expiryDate.toString().split(' ')[0],
      );
      upgradeButtonLabel = l10n.upgrade_and_activate_now;
      statusColor = Colors.redAccent;
      statusIcon = Icons.timer_off_outlined;
    } else if (isPermanentFree) {
      statusTitle = l10n.free_unlocked_version;
      statusSubtitle = l10n.all_features_unlimited;
      upgradeButtonLabel = l10n.activate_paid_license;
      statusColor = greenColor;
      statusIcon = Icons.verified_user_outlined;
    } else if (license.type == LicenseType.trial) {
      final days = license.daysRemaining;
      final String remainingText;
      if (LicenseConfig.freeTrialMinutes > 0) {
        final rem = license.timeRemaining;
        remainingText = rem.inSeconds <= 0
            ? l10n.ended_word
            : rem.inMinutes >= 1
            ? l10n.remaining_minutes_seconds(rem.inMinutes, rem.inSeconds % 60)
            : l10n.remaining_seconds(rem.inSeconds);
      } else {
        remainingText = days == 0
            ? l10n.remaining_less_than_day
            : l10n.remaining_days(days);
      }
      statusTitle = l10n.trial_period_status(trialDaysLabel, remainingText);
      statusSubtitle = l10n.expires_on_keep_data(
        license.expiryDate.toString().split(' ')[0],
      );
      upgradeButtonLabel = l10n.upgrade_to_paid;
      statusColor = days <= 3 ? Colors.orange : greenColor;
      statusIcon = Icons.hourglass_bottom_rounded;
    } else {
      final days = license.daysRemaining;
      final isLifetime = days >= LicenseConfig.permanentFreeThresholdDays;
      final remainingText = isLifetime
          ? l10n.license_lifetime
          : (days == 0 ? l10n.remaining_less_than_day : l10n.remaining_days(days));
      statusTitle = l10n.active_license_status(
        _localizedLicenseType(license.type),
        remainingText,
      );
      statusSubtitle = isLifetime
          ? l10n.permanent_license_on_device
          : l10n.expires_on_date(license.expiryDate.toString().split(' ')[0]);
      upgradeButtonLabel = l10n.renew_or_change_license;
      statusColor = (!isLifetime && days <= 5) ? Colors.orange : greenColor;
      statusIcon = Icons.verified_rounded;
    }

    final upgradeButton = ElevatedButton.icon(
      onPressed: () async {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ActivationScreen(
              allowBack: !(license?.isExpired ?? false),
            ),
          ),
        );
        if (mounted) {
          ref.invalidate(currentLicenseProvider);
        }
      },
      icon: const Icon(Icons.workspace_premium_rounded, size: 18),
      label: Text(
        upgradeButtonLabel,
        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
      ),
      style: ElevatedButton.styleFrom(
        backgroundColor: goldColor,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        elevation: 0,
      ),
    );

    final detailsButton = OutlinedButton.icon(
      onPressed: () async {
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const LicenseInfoScreen()),
        );
        if (mounted) {
          ref.invalidate(currentLicenseProvider);
        }
      },
      icon: const Icon(Icons.verified_user_outlined, size: 18),
      label: Text(l10n.license_details_btn, style: const TextStyle(fontSize: 13)),
      style: OutlinedButton.styleFrom(
        foregroundColor: blueColor,
        side: BorderSide(color: borderColor),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );

    return _buildSectionCard(
      cardBg: cardBg,
      borderColor: borderColor,
      title: l10n.license_and_upgrade_title,
      icon: Icons.workspace_premium_outlined,
      iconColor: goldColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: innerBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: statusColor.withValues(alpha: 0.45)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(statusIcon, color: statusColor, size: 22),
                ),
                const Gap(12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        statusTitle,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: textColor,
                        ),
                      ),
                      const Gap(3),
                      Text(
                        statusSubtitle,
                        style: TextStyle(fontSize: 12, color: subTextColor),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Gap(12),
          if (isNarrow) ...[
            upgradeButton,
            const Gap(10),
            detailsButton,
          ] else
            Row(
              children: [
                Expanded(child: upgradeButton),
                const Gap(10),
                detailsButton,
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildPreferenceSelectorRow({
    required bool isNarrow,
    required Color innerBg,
    required Color borderColor,
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required Color textColor,
    required Color subTextColor,
    required Widget selector,
  }) {
    final labelRow = Row(
      children: [
        Icon(icon, color: iconColor, size: 22),
        const Gap(12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: textColor),
              ),
              const Gap(2),
              Text(
                subtitle,
                style: TextStyle(fontSize: 12, color: subTextColor),
              ),
            ],
          ),
        ),
      ],
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: innerBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: borderColor),
      ),
      child: isNarrow
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                labelRow,
                const Gap(10),
                selector,
              ],
            )
          : Row(
              children: [
                Expanded(child: labelRow),
                const Gap(12),
                selector,
              ],
            ),
    );
  }

  Widget _buildSectionCard({
    required Color cardBg,
    required Color borderColor,
    required String title,
    required IconData icon,
    required Color iconColor,
    required Widget child,
    Widget? trailing,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final isNarrowCard = constraints.maxWidth < 450;
              if (isNarrowCard && trailing != null) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: iconColor.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(icon, color: iconColor, size: 20),
                        ),
                        const Gap(10),
                        Expanded(
                          child: Text(
                            title,
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                    const Gap(10),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: trailing,
                    ),
                  ],
                );
              }
              return Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: iconColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(icon, color: iconColor, size: 20),
                  ),
                  const Gap(10),
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                  ),
                  if (trailing != null) trailing,
                ],
              );
            },
          ),
          const Gap(14),
          Divider(color: borderColor, height: 1),
          const Gap(14),
          child,
        ],
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    required Color textColor,
    required Color subTextColor,
    required Color innerBg,
    required Color borderColor,
    required Color focusColor,
    String? hint,
    TextDirection? textDirection,
  }) {
    return TextFormField(
      controller: controller,
      style: TextStyle(color: textColor, fontSize: 13),
      textDirection: textDirection,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        hintStyle: TextStyle(color: subTextColor.withValues(alpha: 0.5), fontSize: 12),
        labelStyle: TextStyle(color: subTextColor, fontSize: 12),
        border: OutlineInputBorder(borderSide: BorderSide(color: borderColor)),
        enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: borderColor)),
        focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: focusColor)),
        prefixIcon: Icon(icon, color: focusColor, size: 18),
        filled: true,
        fillColor: innerBg,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      ),
    );
  }

  Widget _buildSettingsTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required Color textColor,
    required Color subTextColor,
    required Color borderColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: iconColor, size: 20),
            ),
            const Gap(12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: textColor)),
                  const Gap(2),
                  Text(subtitle, style: TextStyle(fontSize: 12, color: subTextColor)),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios_rounded, size: 14, color: subTextColor),
          ],
        ),
      ),
    );
  }

  Future<void> _saveLocationId() async {
    final msg = context.l10n.device_id_saved;
    await SettingsService.setDeviceLocationId(_locationIdController.text);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: const Color(0xFF2EA043)),
    );
  }

  Future<void> _syncNow() async {
    final l10n = context.l10n;
    setState(() => _syncing = true);
    try {
      final summary = await ref.read(syncServiceProvider).syncNow();
      final pullSummary = await ref.read(syncServiceProvider).pullNow();
      final lastSynced = await SettingsService.getLastSyncedAt();
      final pending = await ref.read(syncServiceProvider).pendingCount();
      if (!mounted) return;
      setState(() {
        _lastSyncedAt = lastSynced;
        _pendingCount = pending;
      });
      final message = summary.skippedOffline
          ? l10n.no_internet_no_sync
          : l10n.sync_summary_result(
              summary.synced,
              pullSummary.pulled,
              summary.failed + pullSummary.failed,
            );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: (summary.failed + pullSummary.failed) > 0
              ? Colors.orange
              : const Color(0xFF2EA043),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.sync_error_message(e.toString())),
          backgroundColor: Colors.redAccent,
        ),
      );
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  Future<void> _pickLogo() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      allowMultiple: false,
    );
    if (result != null && result.files.single.path != null) {
      final path = result.files.single.path!;
      await SettingsService.setBusinessLogoPath(path);
      if (mounted) setState(() => _logoPath = path);
    }
  }

  Future<void> _saveBusinessInfo() async {
    final l10n = context.l10n;
    try {
      await SettingsService.setBusinessName(_nameController.text);
      await SettingsService.setBusinessPhone(_phoneController.text);
      await SettingsService.setBusinessAddress(_addressController.text);
      await SettingsService.setTaxNumber(_taxController.text);
      await SettingsService.setReceiptFooter(_footerController.text);
      await SettingsService.setBusinessPageUrl(_pageUrlController.text);
      if (_pageUrlController.text.trim().isNotEmpty) {
        await SettingsService.setLabelShowQr(true);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.business_info_saved),
            backgroundColor: const Color(0xFF2EA043),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.save_error_message(e.toString())),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }
}
