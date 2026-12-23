import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pos_offline_desktop/core/l10n/locale_utils.dart';
import 'package:pos_offline_desktop/core/provider/locale_provider.dart';
import 'package:pos_offline_desktop/core/services/settings_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('SettingsService locale persistence', () {
    test('defaults to Arabic (ar) when no preference is stored', () async {
      SharedPreferences.setMockInitialValues({});
      final locale = await SettingsService.getAppLocale();
      expect(locale, const Locale('ar'));
    });

    test('persists and reloads English (en)', () async {
      SharedPreferences.setMockInitialValues({});
      await SettingsService.setAppLocale(const Locale('en'));
      final reloaded = await SettingsService.getAppLocale();
      expect(reloaded, const Locale('en'));
    });

    test('normalizes unsupported locale codes to Arabic (ar)', () async {
      SharedPreferences.setMockInitialValues({'app_locale': 'fr'});
      expect(await SettingsService.getAppLocale(), const Locale('ar'));

      await SettingsService.setAppLocale(const Locale('de'));
      expect(await SettingsService.getAppLocale(), const Locale('ar'));
    });
  });

  group('LocaleNotifier', () {
    test('loads persisted locale and toggles/sets safely', () async {
      SharedPreferences.setMockInitialValues({'app_locale': 'en'});
      final notifier = LocaleNotifier(loadFromStorage: false);
      expect(notifier.state, const Locale('ar'));
      expect(notifier.isArabic, isTrue);

      await notifier.load();
      expect(notifier.state, const Locale('en'));
      expect(notifier.isArabic, isFalse);

      await notifier.toggleLocale();
      expect(notifier.state, const Locale('ar'));
      expect(await SettingsService.getAppLocale(), const Locale('ar'));

      await notifier.setLocale(const Locale('es'));
      expect(notifier.state, const Locale('ar'));
      expect(await SettingsService.getAppLocale(), const Locale('ar'));
    });
  });

  group('PrintLanguageNotifier & resolvedPrintLocaleProvider', () {
    test('defaults to auto and persists ar / en / invalid fallback', () async {
      SharedPreferences.setMockInitialValues({});
      expect(await SettingsService.getPrintLanguage(), 'auto');

      await SettingsService.setPrintLanguage('en');
      expect(await SettingsService.getPrintLanguage(), 'en');

      await SettingsService.setPrintLanguage('fr');
      expect(await SettingsService.getPrintLanguage(), 'auto');
    });

    test('resolvedPrintLocaleProvider follows UI when auto and stays pinned otherwise', () async {
      SharedPreferences.setMockInitialValues({});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(container.read(localeProvider), const Locale('ar'));
      expect(container.read(printLanguageProvider), 'auto');
      expect(container.read(resolvedPrintLocaleProvider), const Locale('ar'));

      await container.read(localeProvider.notifier).setLocale(const Locale('en'));
      expect(container.read(resolvedPrintLocaleProvider), const Locale('en'));

      await container
          .read(printLanguageProvider.notifier)
          .setPrintLanguage('ar');
      expect(container.read(resolvedPrintLocaleProvider), const Locale('ar'));

      await container.read(localeProvider.notifier).setLocale(const Locale('ar'));
      await container
          .read(printLanguageProvider.notifier)
          .setPrintLanguage('en');
      expect(container.read(resolvedPrintLocaleProvider), const Locale('en'));
    });
  });

  group('locale_utils', () {
    test('normalizeToAscii converts Arabic/Persian digits and separators', () {
      expect(normalizeToAscii('١٢٣٫٥٠'), '123.50');
      expect(normalizeToAscii('١٬٢٥٠٫٧٥'), '1250.75');
      expect(normalizeToAscii('۱۲۳'), '123');
      expect(normalizeToAscii(''), '');
      expect(normalizeToAscii('42.5'), '42.5');
    });

    test('isolateLtr / isolateRtl / stripBidiIsolates round-trip cleanly', () {
      const code = '+201001234567';
      final isolatedLtr = isolateLtr(code);
      expect(isolatedLtr, '\u2066$code\u2069');
      expect(stripBidiIsolates(isolatedLtr), code);

      final isolatedRtl = isolateRtl('فاتورة');
      expect(isolatedRtl, '\u2067فاتورة\u2069');
      expect(stripBidiIsolates(isolatedRtl), 'فاتورة');

      expect(isolateLtr(''), '');
      expect(stripBidiIsolates(''), '');
    });
  });

  group('ARB parity and duplicate key guard', () {
    test('app_en.arb and app_ar.arb have zero duplicate keys and 100% key/placeholder parity', () {
      final enFile = File('lib/l10n/app_en.arb');
      final arFile = File('lib/l10n/app_ar.arb');
      expect(enFile.existsSync(), isTrue);
      expect(arFile.existsSync(), isTrue);

      final keyLineRegex = RegExp(r'^  "([^"]+)"\s*:');
      for (final file in [enFile, arFile]) {
        final seen = <String>{};
        final duplicates = <String>[];
        for (final line in file.readAsLinesSync()) {
          final match = keyLineRegex.firstMatch(line);
          if (match != null) {
            final key = match.group(1)!;
            if (!seen.add(key)) {
              duplicates.add(key);
            }
          }
        }
        expect(duplicates, isEmpty, reason: 'Duplicate keys found in ${file.path}: $duplicates');
      }

      final enMap = jsonDecode(enFile.readAsStringSync()) as Map<String, dynamic>;
      final arMap = jsonDecode(arFile.readAsStringSync()) as Map<String, dynamic>;

      final enKeys = enMap.keys.where((k) => !k.startsWith('@')).toSet();
      final arKeys = arMap.keys.where((k) => !k.startsWith('@')).toSet();

      expect(enKeys.difference(arKeys), isEmpty, reason: 'Keys missing in app_ar.arb');
      expect(arKeys.difference(enKeys), isEmpty, reason: 'Extra keys in app_ar.arb');

      final placeholderRegex = RegExp(r'\{([a-zA-Z_][a-zA-Z0-9_]*)(?:,|\})');
      for (final key in enKeys) {
        final enPlaceholders = placeholderRegex
            .allMatches(enMap[key] as String)
            .map((m) => m.group(1)!)
            .toSet();
        final arPlaceholders = placeholderRegex
            .allMatches(arMap[key] as String)
            .map((m) => m.group(1)!)
            .toSet();
        expect(
          arPlaceholders,
          equals(enPlaceholders),
          reason: 'Placeholder mismatch for key "$key"',
        );
      }
    });
  });

  group('Phase 2 RTL regression guard', () {
    test('UI screens/dialogs do not hardcode Directionality(textDirection: TextDirection.rtl)', () {
      const allowedFiles = <String>{
        'lib/widgets/invoice_print_view.dart',
        'lib/widgets/universal_invoice_layout.dart',
        'lib/ui/reports/widgets/customer_monthly_report_page.dart',
        'lib/screens/license/license_misconfiguration_screen.dart',
      };
      final hardcodedRtlPattern = RegExp(
        r'Directionality\s*\(\s*textDirection:\s*(?:ui\.)?TextDirection\.rtl',
        multiLine: true,
      );
      final offenders = <String>[];

      for (final dirPath in ['lib/ui', 'lib/screens', 'lib/widgets']) {
        final dir = Directory(dirPath);
        if (!dir.existsSync()) continue;
        for (final entity in dir.listSync(recursive: true)) {
          if (entity is! File || !entity.path.endsWith('.dart')) continue;
          final normalized = entity.path.replaceAll('\\', '/');
          if (allowedFiles.contains(normalized)) continue;
          final content = entity.readAsStringSync();
          if (hardcodedRtlPattern.hasMatch(content)) {
            offenders.add(normalized);
          }
        }
      }

      expect(
        offenders,
        isEmpty,
        reason: 'Hardcoded Directionality(..., TextDirection.rtl) found in: $offenders',
      );
    });
  });
}
