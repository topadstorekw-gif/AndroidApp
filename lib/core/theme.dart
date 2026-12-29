import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  static Color get page => _p(0xFFEAEDED, 0xFF0B0E12);
  static Color get text => _p(0xFF0F1111, 0xFFE8EAED);
  static Color get muted => _p(0xFF62686A, 0xFF9AA1A9);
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

/// خط التطبيق من لوحة التحكم (settings/public.app.font_style): 0 الافتراضي، 1 Cairo، 2 IBM Plex Sans Arabic.
/// يُحفظ في الجهاز حتى يظهر من أول فتح.
class AppFont {
  AppFont._();

  static final style = ValueNotifier<int>(0);
  static const _key = 'font_style_v1';

  static String? get family => switch (style.value) {
    1 => 'Cairo',
    2 => 'IBMPlexSansArabic',
    _ => null,
  };

  static Future<void> load() async {
    try {
      style.value = ((await SharedPreferences.getInstance()).getInt(_key) ?? 0).clamp(0, 2);
    } catch (_) {}
  }

  static void set(int v) {
    v = v.clamp(0, 2);
    if (v == style.value) return;
    style.value = v;
    SharedPreferences.getInstance().then((p) => p.setInt(_key, v)).catchError((_) => false);
  }
}

bool get _apple => defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.macOS;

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
    // الخط يختاره المالك من لوحة التحكم (AppFont): Cairo أو IBM Plex Sans Arabic.
    // الافتراضي: الآيفون خط النظام San Francisco، وأندرويد Cairo (رخصة Apple لا تسمح بتضمين SF ولا استخدامه على أندرويد).
    fontFamily: AppFont.family ?? (_apple ? null : 'Cairo'),
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.page,
    appBarTheme: AppBarTheme(
      // فاتح في النهاري مثل رأس الرئيسية، وداكن في الليلي (طلب المالك، 1.0.17)
      backgroundColor: dark ? AppColors.header : AppColors.card,
      foregroundColor: AppColors.text,
      surfaceTintColor: Colors.transparent,
      systemOverlayStyle: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      elevation: 0,
      scrolledUnderElevation: 0,
      shape: Border(bottom: BorderSide(color: dark ? const Color(0xFF1C222B) : const Color(0xFFE3E6E8))),
      centerTitle: false,
      titleTextStyle: TextStyle(color: AppColors.text, fontSize: 18, fontWeight: FontWeight.w700),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.accent,
        foregroundColor: AppColors.onAccent,
        disabledBackgroundColor: dark ? const Color(0xFF2A3038) : const Color(0xFFE7E9EC),
        minimumSize: const Size.fromHeight(48),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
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
        borderSide: const BorderSide(color: Color(0xFFE77600), width: 2),
      ),
    ),
    cardTheme: CardThemeData(
      color: AppColors.card,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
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

/// ظل ناعم موحّد للبطاقات والصناديق (بدل الحدود الحادة)
class AppShadow {
  AppShadow._();

  static List<BoxShadow> get soft => AppColors.dark
      ? const [BoxShadow(color: Color(0x40000000), blurRadius: 14, offset: Offset(0, 4))]
      : const [
          BoxShadow(color: Color(0x0F000000), blurRadius: 16, offset: Offset(0, 5)),
          BoxShadow(color: Color(0x08000000), blurRadius: 2, offset: Offset(0, 1)),
        ];
}
