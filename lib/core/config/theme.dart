import 'package:flutter/material.dart';
import '../theme/madar_colors.dart';

class AppTheme {
  static const String arabicFontFamily = 'NotoSansArabic';
  static const String latinFontFamily = 'Roboto';

  static String fontFamilyFor(Locale locale) =>
      locale.languageCode == 'en' ? latinFontFamily : arabicFontFamily;

  static List<String> fontFamilyFallbackFor(Locale locale) =>
      locale.languageCode == 'en'
          ? const [arabicFontFamily, 'DejaVuSans']
          : const [latinFontFamily, 'DejaVuSans'];

  static ThemeData getLightTheme({Locale locale = const Locale('ar')}) {
    final fontFamily = fontFamilyFor(locale);
    final fontFallback = fontFamilyFallbackFor(locale);
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: const ColorScheme.light(
        primary: MadarColors.lightPrimary, // #0066FF
        onPrimary: Colors.white,
        primaryContainer: MadarColors.lightBabyBlueContainer, // #E0F2FE
        onPrimaryContainer: MadarColors.lightPrimary,
        secondary: MadarColors.lightDeepCobalt, // #0A2540
        onSecondary: Colors.white,
        secondaryContainer: MadarColors.lightBgSurface, // #EBF4FC
        onSecondaryContainer: MadarColors.lightDeepCobalt,
        tertiary: Color(0xFF0284C7),
        surface: MadarColors.lightBgCard, // #FFFFFF
        onSurface: MadarColors.lightTextPrimary, // #0B192C
        surfaceContainerHighest: MadarColors.lightBgSurface,
        surfaceContainerLow: Color(0xFFF8FAFD),
        outline: MadarColors.lightBorder, // #CDE2F5
        outlineVariant: MadarColors.lightBorderSubtle, // #E2EFF9
        error: Color(0xFFEF4444),
        onError: Colors.white,
      ),
      fontFamily: fontFamily,
      fontFamilyFallback: fontFallback,
      appBarTheme: getAppBarTheme(isDark: false, locale: locale),
      scaffoldBackgroundColor: MadarColors.lightBgApp, // #F2F7FC
      cardTheme: const CardThemeData(
        color: MadarColors.lightBgCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(14)),
          side: BorderSide(color: MadarColors.lightBorder, width: 1.2),
        ),
      ),
      elevatedButtonTheme: getElevatedButtonTheme(isDark: false, locale: locale),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: MadarColors.lightPrimary,
          backgroundColor: const Color(0x0F0066FF), // Translucent blue tint
          side: const BorderSide(color: MadarColors.lightPrimary, width: 1.5),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          textStyle: TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 14,
            fontFamily: fontFamily,
            fontFamilyFallback: fontFallback,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: MadarColors.lightBabyBlueContainer,
          foregroundColor: MadarColors.lightPrimary,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          textStyle: TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 14,
            fontFamily: fontFamily,
            fontFamilyFallback: fontFallback,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: MadarColors.lightBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: MadarColors.lightBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: MadarColors.lightPrimary, width: 2),
        ),
        hintStyle: const TextStyle(color: MadarColors.lightTextMuted),
        labelStyle: const TextStyle(color: MadarColors.lightTextSecondary),
      ),
      dataTableTheme: DataTableThemeData(
        headingRowColor: WidgetStateProperty.all(MadarColors.lightBgSurface),
        dataRowColor: WidgetStateProperty.all(Colors.white),
        headingTextStyle: TextStyle(
          color: MadarColors.lightTextPrimary,
          fontWeight: FontWeight.bold,
          fontFamily: fontFamily,
          fontFamilyFallback: fontFallback,
        ),
        dataTextStyle: TextStyle(
          color: MadarColors.lightTextPrimary,
          fontFamily: fontFamily,
          fontFamilyFallback: fontFallback,
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: MadarColors.lightBorderSubtle,
        thickness: 1,
        space: 1,
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: Colors.white,
        selectedItemColor: MadarColors.lightPrimary,
        unselectedItemColor: MadarColors.lightTextMuted,
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: Colors.white,
        headerBackgroundColor: MadarColors.lightPrimary,
        headerForegroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        weekdayStyle: TextStyle(
          color: MadarColors.lightTextSecondary,
          fontWeight: FontWeight.w600,
          fontFamily: fontFamily,
          fontFamilyFallback: fontFallback,
        ),
        dayStyle: TextStyle(
          color: MadarColors.lightTextPrimary,
          fontFamily: fontFamily,
          fontFamilyFallback: fontFallback,
        ),
        yearStyle: TextStyle(
          color: MadarColors.lightTextPrimary,
          fontFamily: fontFamily,
          fontFamilyFallback: fontFallback,
        ),
        dayBackgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return MadarColors.lightPrimary;
          }
          return Colors.transparent;
        }),
        dayForegroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return Colors.white;
          }
          if (states.contains(WidgetState.disabled)) {
            return MadarColors.lightTextMuted;
          }
          return MadarColors.lightTextPrimary;
        }),
        todayForegroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return Colors.white;
          }
          return MadarColors.lightPrimary;
        }),
        todayBackgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return MadarColors.lightPrimary;
          }
          return MadarColors.lightBabyBlueContainer;
        }),
        todayBorder: const BorderSide(
          color: MadarColors.lightPrimary,
          width: 1.5,
        ),
        rangePickerBackgroundColor: Colors.white,
        rangePickerHeaderBackgroundColor: MadarColors.lightPrimary,
        rangePickerHeaderForegroundColor: Colors.white,
        rangeSelectionBackgroundColor: MadarColors.lightBabyBlueContainer,
        yearBackgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return MadarColors.lightPrimary;
          }
          return Colors.transparent;
        }),
        yearForegroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return Colors.white;
          }
          return MadarColors.lightTextPrimary;
        }),
      ),
    );
  }

  static ThemeData getDarkTheme({Locale locale = const Locale('ar')}) {
    final fontFamily = fontFamilyFor(locale);
    final fontFallback = fontFamilyFallbackFor(locale);
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: const ColorScheme.dark(
        secondary: Color(0xFFBDBDBD), // Light grey
        primary: Colors.white, // White
        surface: Color(0xFF0D1117), // GitHub dark
        onPrimary: Color(0xFF0D1117),
        onSecondary: Color(0xFF0D1117),
        onSurface: Color(0xFFE6EDF3),
        surfaceTint: Color(0xFF30363D),
        surfaceContainerHighest: Color(0xFF161B22),
      ),
      fontFamily: fontFamily,
      fontFamilyFallback: fontFallback,
      appBarTheme: getAppBarTheme(isDark: true, locale: locale),
      scaffoldBackgroundColor: const Color(0xFF0D1117),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: Color(0xFF161B22),
        selectedItemColor: Colors.white,
        unselectedItemColor: Color(0xFF8B949E),
      ),
      elevatedButtonTheme: getElevatedButtonTheme(isDark: true, locale: locale),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.white,
          backgroundColor: const Color(0x1AFFFFFF),
          side: const BorderSide(color: Color(0xFF30363D), width: 1.5),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          textStyle: TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 14,
            fontFamily: fontFamily,
            fontFamilyFallback: fontFallback,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: const Color(0xFF21262D),
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          textStyle: TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 14,
            fontFamily: fontFamily,
            fontFamilyFallback: fontFallback,
          ),
        ),
      ),
      cardTheme: const CardThemeData(
        color: Color(0xFF161B22),
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF21262D),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF30363D)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF30363D)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.white, width: 2),
        ),
      ),
      listTileTheme: const ListTileThemeData(
        selectedColor: Color(0xFFC9A84C),
        style: ListTileStyle.list,
      ),
      dataTableTheme: DataTableThemeData(
        headingRowColor: WidgetStateProperty.all(const Color(0xFF21262D)),
        dataRowColor: WidgetStateProperty.all(const Color(0xFF161B22)),
        headingTextStyle: TextStyle(
          color: const Color(0xFFE6EDF3),
          fontWeight: FontWeight.bold,
          fontFamily: fontFamily,
          fontFamilyFallback: fontFallback,
        ),
        dataTextStyle: TextStyle(
          color: const Color(0xFFE6EDF3),
          fontFamily: fontFamily,
          fontFamilyFallback: fontFallback,
        ),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: const Color(0xFF161B22),
        headerBackgroundColor: const Color(0xFF0D1117),
        headerForegroundColor: const Color(0xFFE6EDF3),
        surfaceTintColor: Colors.transparent,
        weekdayStyle: TextStyle(
          color: const Color(0xFF8B949E),
          fontWeight: FontWeight.w600,
          fontFamily: fontFamily,
          fontFamilyFallback: fontFallback,
        ),
        dayStyle: TextStyle(
          color: const Color(0xFFE6EDF3),
          fontFamily: fontFamily,
          fontFamilyFallback: fontFallback,
        ),
        yearStyle: TextStyle(
          color: const Color(0xFFE6EDF3),
          fontFamily: fontFamily,
          fontFamilyFallback: fontFallback,
        ),
        dayBackgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const Color(0xFFC9A84C);
          }
          return Colors.transparent;
        }),
        dayForegroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const Color(0xFF0D1117);
          }
          if (states.contains(WidgetState.disabled)) {
            return const Color(0xFF484F58);
          }
          return const Color(0xFFE6EDF3);
        }),
        todayForegroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const Color(0xFF0D1117);
          }
          return const Color(0xFFC9A84C);
        }),
        todayBackgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const Color(0xFFC9A84C);
          }
          return const Color(0x1FC9A84C);
        }),
        todayBorder: const BorderSide(color: Color(0xFFC9A84C), width: 1.5),
        rangePickerBackgroundColor: const Color(0xFF161B22),
        rangePickerHeaderBackgroundColor: const Color(0xFF0D1117),
        rangePickerHeaderForegroundColor: const Color(0xFFE6EDF3),
        rangeSelectionBackgroundColor: const Color(0x33C9A84C),
        yearBackgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const Color(0xFFC9A84C);
          }
          return Colors.transparent;
        }),
        yearForegroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const Color(0xFF0D1117);
          }
          return const Color(0xFFE6EDF3);
        }),
      ),
    );
  }

  static ElevatedButtonThemeData getElevatedButtonTheme({
    required bool isDark,
    Locale locale = const Locale('ar'),
  }) {
    final fontFamily = fontFamilyFor(locale);
    final fontFallback = fontFamilyFallbackFor(locale);
    return ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        backgroundColor: isDark ? Colors.white : MadarColors.lightPrimary,
        foregroundColor: isDark ? Colors.black : Colors.white,
        elevation: 0,
        textStyle: TextStyle(
          color: isDark ? Colors.black : Colors.white,
          fontWeight: FontWeight.w700,
          fontSize: 15,
          fontFamily: fontFamily,
          fontFamilyFallback: fontFallback,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      ),
    );
  }

  static AppBarTheme getAppBarTheme({
    required bool isDark,
    Locale locale = const Locale('ar'),
  }) {
    final fontFamily = fontFamilyFor(locale);
    final fontFallback = fontFamilyFallbackFor(locale);
    return AppBarTheme(
      backgroundColor: isDark
          ? const Color(0xFF161B22)
          : Colors.white,
      foregroundColor: isDark
          ? const Color(0xFFE6EDF3)
          : MadarColors.lightTextPrimary,
      elevation: 0,
      centerTitle: true,
      titleTextStyle: TextStyle(
        fontWeight: FontWeight.w700,
        fontSize: 20,
        color: isDark ? const Color(0xFFE6EDF3) : MadarColors.lightTextPrimary,
        fontFamily: fontFamily,
        fontFamilyFallback: fontFallback,
      ),
    );
  }
}
