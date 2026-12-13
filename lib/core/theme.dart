import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// ألوان الموقع نفسها — ومجموعة ثانية للوضع الليلي (AppColors.dark يضبطه AppPrefs)
class AppColors {
  AppColors._();
  static bool dark = false;

  static Color _p(int light, int night) => Color(dark ? night : light);

  static Color get header => _p(0xFF131921, 0xFF0D1117);
  static Color get nav => _p(0xFF232F3E, 0xFF1C2633);
  static Color get accent => const Color(0xFFFEBD69);
  static Color get accentDark => const Color(0xFFF3A847);
  static Color get orange => const Color(0xFFFF9900);
  static Color get page => _p(0xFFE3E6E6, 0xFF0B0E12);
  static Color get text => _p(0xFF0F1111, 0xFFE8EAED);
  static Color get muted => _p(0xFF565959, 0xFF9AA1A9);
  static Color get sale => _p(0xFFCC0C39, 0xFFFF5C7A);
  static Color get green => _p(0xFF007600, 0xFF4CCB6E);
  static Color get link => _p(0xFF007185, 0xFF5BC8DC);
  static Color get border => _p(0xFFD5D9D9, 0xFF2D3540);

  /// خلفية البطاقات والصفحات البيضاء
  static Color get card => _p(0xFFFFFFFF, 0xFF161B22);

  /// خلفية رمادية فاتحة (صناديق، شرائح)
  static Color get soft => _p(0xFFF7F8F8, 0xFF1F252D);

  /// أخضر الخصومات والعروض، برتقالي التنبيهات، أزرق المعلومات
  static Color get success => _p(0xFF067D62, 0xFF4CCB9A);
  static Color get warn => _p(0xFFB26A00, 0xFFF0B04A);
  static Color get info => _p(0xFF0066C0, 0xFF6AB4F5);
  static Color get infoText => _p(0xFF0B3A66, 0xFFA9CFF5);

  /// خلفيات ملوّنة فاتحة (تنبيه، عرض، معلومة) بنسخة داكنة لليل
  static Color get warnBg => _p(0xFFFFF7E6, 0xFF2E2614);
  static Color get warnBgStrong => _p(0xFFFFE9C2, 0xFF3A2E1C);
  static Color get successBg => _p(0xFFEAF6F2, 0xFF13291F);
  static Color get infoBg => _p(0xFFF0F7FF, 0xFF132235);

  /// أيقونات القوائم
  static Color get icon => _p(0xFF232F3E, 0xFFF3A847);

  /// لون الأزرار الأساسية الداكنة (نص أبيض فوقها)
  static Color get onAccent => const Color(0xFF0F1111);
}

bool get _apple => defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.macOS;

/// خط التطبيق (null = خط النظام على الآيفون)
String? get appFont => _apple ? null : 'IBMPlexArabic';

ThemeData buildTheme() {
  final dark = AppColors.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.orange,
    brightness: dark ? Brightness.dark : Brightness.light,
    primary: dark ? AppColors.accent : AppColors.nav,
    onPrimary: dark ? AppColors.onAccent : Colors.white,
    secondary: AppColors.accent,
    surface: AppColors.card,
    onSurface: AppColors.text,
  );
  return ThemeData(
    brightness: dark ? Brightness.dark : Brightness.light,
    // الآيفون: خط النظام San Francisco (SF Pro للإنجليزي و SF Arabic للعربي) — طلب المالك.
    // أندرويد: IBM Plex Sans Arabic المضمّن (تصميم 4، أقرب خط لـ Amazon Ember؛ رخصة Apple لا تسمح بتضمين SF).
    fontFamily: appFont,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.page,
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.header,
      foregroundColor: Colors.white,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: const Color(0xFFFFD814),
        foregroundColor: AppColors.onAccent,
        disabledBackgroundColor: dark ? const Color(0xFF2A3038) : const Color(0xFFE7E9EC),
        minimumSize: const Size.fromHeight(46),
        elevation: 0,
        textStyle: TextStyle(fontFamily: appFont, fontSize: 15, fontWeight: FontWeight.w600),
        shape: const StadiumBorder(side: BorderSide(color: Color(0xFFFCD200))),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.card,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: dark ? AppColors.border : const Color(0xFF888C8C)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: dark ? AppColors.border : const Color(0xFF888C8C)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFF007185), width: 1.5),
      ),
    ),
    cardTheme: CardThemeData(
      color: AppColors.card,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.nav,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    dividerTheme: DividerThemeData(color: dark ? AppColors.border : const Color(0xFFEAEDED), thickness: 1),
    listTileTheme: ListTileThemeData(iconColor: dark ? AppColors.accent : AppColors.nav, textColor: AppColors.text),
    bottomSheetTheme: BottomSheetThemeData(backgroundColor: AppColors.card),
    dialogTheme: DialogThemeData(backgroundColor: AppColors.card),
    popupMenuTheme: PopupMenuThemeData(color: AppColors.card),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.card,
      indicatorColor: AppColors.accent.withValues(alpha: 0.45),
      labelTextStyle: WidgetStateProperty.all(const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
    ),
  );
}
