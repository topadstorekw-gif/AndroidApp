import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'i18n.dart';
import 'theme.dart';

/// تفضيلات العميل في الجهاز: الوضع الليلي واللغة
class AppPrefs extends ChangeNotifier with WidgetsBindingObserver {
  AppPrefs._();
  static final instance = AppPrefs._();

  static const _themeKey = 'theme_mode_v1';
  static const _langKey = 'lang_v1';

  ThemeMode themeMode = ThemeMode.system;
  String lang = 'ar';

  bool get isEnglish => lang == 'en';

  Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      themeMode = ThemeMode.values.firstWhere((m) => m.name == p.getString(_themeKey), orElse: () => ThemeMode.system);
      lang = p.getString(_langKey) == 'en' ? 'en' : 'ar';
    } catch (_) {}
    WidgetsBinding.instance.addObserver(this);
    _apply();
  }

  bool get _systemDark => WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.dark;

  void _apply() {
    AppColors.dark = themeMode == ThemeMode.dark || (themeMode == ThemeMode.system && _systemDark);
    L.en = isEnglish;
  }

  Future<void> setTheme(ThemeMode m) async {
    themeMode = m;
    _apply();
    notifyListeners();
    try {
      (await SharedPreferences.getInstance()).setString(_themeKey, m.name);
    } catch (_) {}
  }

  Future<void> setLang(String l) async {
    lang = l == 'en' ? 'en' : 'ar';
    _apply();
    notifyListeners();
    try {
      (await SharedPreferences.getInstance()).setString(_langKey, lang);
    } catch (_) {}
  }

  @override
  void didChangePlatformBrightness() => _followSystem();

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _followSystem();

  /// الآيفون يقلب الوضع لحظة (نهاري وليلي) وهو يصوّر التطبيق في الخلفية: ننتظر الرجوع، ولا نعيد بناء الشاشات إلا إذا تغيّر فعلاً
  void _followSystem() {
    final life = WidgetsBinding.instance.lifecycleState;
    final away = life != null && life != AppLifecycleState.resumed && life != AppLifecycleState.inactive;
    if (themeMode != ThemeMode.system || away || AppColors.dark == _systemDark) return;
    _apply();
    notifyListeners();
  }
}
