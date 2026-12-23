import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/settings_service.dart';

/// Holds and persists the active UI [Locale] (`ar` or `en`).
final localeProvider = StateNotifierProvider<LocaleNotifier, Locale>((ref) {
  return LocaleNotifier();
});

class LocaleNotifier extends StateNotifier<Locale> {
  LocaleNotifier({
    Locale initialLocale = const Locale('ar'),
    bool loadFromStorage = true,
  }) : super(initialLocale) {
    if (loadFromStorage) {
      load();
    }
  }

  /// Loads the persisted locale from [SettingsService] on startup.
  Future<void> load() async {
    final saved = await SettingsService.getAppLocale();
    if (mounted) {
      state = saved;
    }
  }

  /// Updates the active locale immediately and persists it.
  Future<void> setLocale(Locale locale) async {
    final normalized =
        SettingsService.supportedLanguageCodes.contains(locale.languageCode)
            ? Locale(locale.languageCode)
            : const Locale('ar');
    state = normalized;
    await SettingsService.setAppLocale(normalized);
  }

  /// Toggles between Arabic (`ar`) and English (`en`).
  Future<void> toggleLocale() async {
    final next = state.languageCode == 'ar'
        ? const Locale('en')
        : const Locale('ar');
    await setLocale(next);
  }

  bool get isArabic => state.languageCode == 'ar';
}

/// Holds and persists the preferred language for printed receipts/PDFs:
/// `'auto'` (follow app UI language), `'ar'`, or `'en'`.
final printLanguageProvider =
    StateNotifierProvider<PrintLanguageNotifier, String>((ref) {
  return PrintLanguageNotifier();
});

class PrintLanguageNotifier extends StateNotifier<String> {
  PrintLanguageNotifier({
    String initialPreference = 'auto',
    bool loadFromStorage = true,
  }) : super(
          SettingsService.supportedPrintLanguages.contains(initialPreference)
              ? initialPreference
              : 'auto',
        ) {
    if (loadFromStorage) {
      load();
    }
  }

  Future<void> load() async {
    final saved = await SettingsService.getPrintLanguage();
    if (mounted) {
      state = saved;
    }
  }

  Future<void> setPrintLanguage(String value) async {
    final normalized =
        SettingsService.supportedPrintLanguages.contains(value) ? value : 'auto';
    state = normalized;
    await SettingsService.setPrintLanguage(normalized);
  }
}

/// Resolves the effective [Locale] to use when generating PDFs/receipts:
/// follows [localeProvider] when [printLanguageProvider] is `'auto'`.
final resolvedPrintLocaleProvider = Provider<Locale>((ref) {
  final pref = ref.watch(printLanguageProvider);
  if (pref == 'ar') return const Locale('ar');
  if (pref == 'en') return const Locale('en');
  return ref.watch(localeProvider);
});

