import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// ألوان الموقع نفسها
class AppColors {
  static const header = Color(0xFF131921);
  static const nav = Color(0xFF232F3E);
  static const accent = Color(0xFFFEBD69);
  static const accentDark = Color(0xFFF3A847);
  static const orange = Color(0xFFFF9900);
  static const page = Color(0xFFEAEDED);
  static const text = Color(0xFF0F1111);
  static const muted = Color(0xFF565959);
  static const sale = Color(0xFFCC0C39);
  static const green = Color(0xFF007600);
  static const link = Color(0xFF007185);
  static const border = Color(0xFFD5D9D9);
}

bool get _apple => defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.macOS;

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.orange,
    primary: AppColors.nav,
    secondary: AppColors.accent,
    surface: Colors.white,
  );
  return ThemeData(
    // الآيفون: خط النظام نفسه (SF). أندرويد: Noto Sans Arabic المضمّن في التطبيق (أقرب خط مجاني له)
    fontFamily: _apple ? null : 'NotoSansArabic',
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.page,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.header,
      foregroundColor: Colors.white,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.accent,
        foregroundColor: AppColors.text,
        disabledBackgroundColor: const Color(0xFFE7E9EC),
        minimumSize: const Size.fromHeight(48),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFF888C8C)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFF888C8C)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFFE77600), width: 2),
      ),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.nav,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    dividerTheme: const DividerThemeData(color: Color(0xFFEAEDED), thickness: 1),
    listTileTheme: const ListTileThemeData(iconColor: AppColors.nav),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: AppColors.accent.withValues(alpha: 0.45),
      labelTextStyle: WidgetStateProperty.all(const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
    ),
  );
}
