import 'api.dart';
import 'models.dart';

/// إعدادات المتجر العامة (GET /api/settings/public) مع نسخة مؤقتة لدقيقة واحدة
/// تُستخدم في السلة والدفع وتسجيل الدخول: الكوبونات، تنبيه أوقات التوصيل، واتساب استعادة كلمة المرور…
class StoreSettings {
  StoreSettings._();

  static Map<String, dynamic>? _cache;
  static DateTime _at = DateTime(2000);
  static Future<Map<String, dynamic>>? _pending;

  static Future<Map<String, dynamic>> get({bool fresh = false}) {
    if (!fresh && _cache != null && DateTime.now().difference(_at) < const Duration(minutes: 1)) {
      return Future.value(_cache!);
    }
    return _pending ??= Api.instance
        .get('settings/public')
        .then((s) {
          _cache = s;
          _at = DateTime.now();
          return s;
        })
        .whenComplete(() => _pending = null);
  }

  /// آخر نسخة محمّلة (بدون انتظار)
  static Map<String, dynamic>? get cached => _cache;

  static bool couponsEnabled(Map<String, dynamic>? s) => s?['coupons_enabled'] != false;
}

/// تنبيه «خارج أوقات عمل التوصيل» كما يحسبه الخادم
class DeliveryNoticeData {
  DeliveryNoticeData({
    required this.enabled,
    required this.active,
    required this.flipIn,
    required this.message,
    required this.countries,
    required this.showCart,
    required this.showCheckout,
    required this.loadedAt,
  });

  final bool enabled;
  final bool active;
  final int flipIn;
  final String message;
  final List<String> countries;
  final bool showCart;
  final bool showCheckout;
  final DateTime loadedAt;

  static DeliveryNoticeData? from(Map<String, dynamic>? settings) {
    final d = settings?['delivery_notice'];
    if (d is! Map) return null;
    return DeliveryNoticeData(
      enabled: d['enabled'] == true,
      active: d['active'] == true,
      flipIn: toI(d['flip_in']),
      message: toS(d['message']),
      countries: (d['countries'] is List ? d['countries'] as List : const []).map(toS).toList(),
      showCart: d['show_cart'] != false,
      showCheckout: d['show_checkout'] != false,
      loadedAt: DateTime.now(),
    );
  }

  /// وقت تغيّر الظهور التالي (بداية الفترة أو نهايتها)
  DateTime get flipAt => loadedAt.add(Duration(seconds: flipIn <= 0 ? 3600 : flipIn));

  /// هل يظهر الآن لهذه الدولة؟ (بعد انتهاء الفترة يجب إعادة التحميل)
  bool visibleFor(String country, {required bool cart}) {
    if (!enabled || message.isEmpty || !(cart ? showCart : showCheckout)) return false;
    if (countries.isNotEmpty && !countries.contains(country)) return false;
    final flipped = !DateTime.now().isBefore(flipAt);
    return flipped ? !active : active;
  }
}
