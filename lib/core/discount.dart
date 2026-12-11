import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'cart.dart';
import 'i18n.dart';
import 'models.dart';

/// الخصم في السلة والدفع: كود الخصم أو أفضل «عرض تلقائي» — الحساب كله في الخادم
/// POST /api/cart/discount {items, code?, country?, phone?, email?}
/// ← {codes_enabled, coupon|null, error|null, offer|null}
class DiscountState extends ChangeNotifier {
  DiscountState([this._codesEnabled = true]);

  bool _codesEnabled;
  Map<String, dynamic>? coupon;
  Map<String, dynamic>? offer;
  String? error;
  bool loading = false;
  String? _key;
  int _seq = 0;
  Timer? _timer;

  /// خانة كود الخصم مفعّلة من لوحة التحكم؟
  bool get codesEnabled => _codesEnabled;

  set codesEnabled(bool v) {
    if (v == _codesEnabled) return;
    _codesEnabled = v;
    notifyListeners();
  }

  /// الكوبون المطبّق أو العرض التلقائي
  Map<String, dynamic>? get applied => coupon ?? offer;

  double amount(double subtotal) {
    final a = applied;
    if (a == null) return 0;
    return math.min((toD(a['discount']) * 1000).round() / 1000, subtotal);
  }

  bool get freeShipping => applied?['free_shipping'] == true;

  Map<String, dynamic> _payload(Cart cart, String code, String? country, String? phone, String? email) => {
    'items': cart.items.map((i) => {'id': i.key, 'qty': i.qty}).toList(),
    if (code.isNotEmpty) 'code': code,
    if (country != null && country.isNotEmpty) 'country': country,
    if (phone != null && phone.isNotEmpty) 'phone': phone,
    if (email != null && email.isNotEmpty) 'email': email,
  };

  void _apply(Map<String, dynamic> r) {
    _codesEnabled = r['codes_enabled'] != false;
    coupon = r['coupon'] is Map ? Map<String, dynamic>.from(r['coupon'] as Map) : null;
    offer = r['offer'] is Map ? Map<String, dynamic>.from(r['offer'] as Map) : null;
    error = toS(r['error']).isEmpty ? null : toS(r['error']);
  }

  /// إعادة الحساب عند تغيّر السلة أو الدولة (بتأخير بسيط حتى لا تتكرر الطلبات)
  void refresh(Cart cart, {String? country, String? phone, String? email, bool now = false}) {
    if (cart.isEmpty) {
      _timer?.cancel();
      _key = null;
      if (coupon != null || offer != null || error != null) {
        coupon = offer = error = null;
        notifyListeners();
      }
      return;
    }
    final body = _payload(cart, cart.coupon, country, phone, email);
    final key = jsonEncode(body);
    if (key == _key) return;
    _timer?.cancel();
    _timer = Timer(now ? Duration.zero : const Duration(milliseconds: 350), () => _fetch(cart, body, key));
  }

  Future<void> _fetch(Cart cart, Map<String, dynamic> body, String key) async {
    final my = ++_seq;
    loading = true;
    notifyListeners();
    try {
      final r = await Api.instance.post('cart/discount', body);
      if (my != _seq) return;
      _key = key;
      _apply(r);
      // الخانة أُوقفت من لوحة التحكم: نزيل الكود حتى لا يُرفض الطلب
      if (!_codesEnabled && cart.coupon.isNotEmpty) {
        await cart.setCoupon('');
        error = null;
        _key = null;
      }
    } catch (_) {
      if (my != _seq) return;
      // عند فشل الاتصال لا نعرض خصماً؛ الخادم يحسبه عند تأكيد الطلب
      _key = null;
    } finally {
      if (my == _seq) {
        loading = false;
        notifyListeners();
      }
    }
  }

  /// تطبيق كود جديد ← null عند النجاح أو رسالة الخطأ
  Future<String?> applyCode(Cart cart, String raw, {String? country, String? phone, String? email}) async {
    final code = raw.trim().toUpperCase();
    if (code.isEmpty) return tr('اكتب كود الخصم.');
    if (cart.isEmpty) return tr('أضف منتجات إلى السلة أولاً.');
    _timer?.cancel();
    final my = ++_seq;
    loading = true;
    notifyListeners();
    try {
      final body = _payload(cart, code, country, phone, email);
      final r = await Api.instance.post('cart/discount', body);
      if (my != _seq) return null;
      if (r['coupon'] is Map) {
        await cart.setCoupon(code);
        _key = jsonEncode(_payload(cart, cart.coupon, country, phone, email));
        _apply(r);
        return null;
      }
      _codesEnabled = r['codes_enabled'] != false;
      return toS(r['error']).isEmpty ? tr('هذا الكود غير صحيح أو منتهي.') : toS(r['error']);
    } catch (e) {
      return e.toString();
    } finally {
      if (my == _seq) {
        loading = false;
        notifyListeners();
      }
    }
  }

  Future<void> removeCode(Cart cart, {String? country, String? phone, String? email}) async {
    await cart.setCoupon('');
    coupon = null;
    error = null;
    _key = null;
    refresh(cart, country: country, phone: phone, email: email, now: true);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
