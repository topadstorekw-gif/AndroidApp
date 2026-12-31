import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

/// بيانات تُحفظ في الجهاز: الطلبات السابقة، وبيانات الشحن الأخيرة
class LocalStore {
  static const _ordersKey = 'orders_v1';
  static const _addressKey = 'checkout_v1';
  static const _customerKey = 'customer_v1';

  static Future<List<Map<String, dynamic>>> orders() async {
    try {
      return _orders(await SharedPreferences.getInstance());
    } catch (_) {
      return [];
    }
  }

  /// العميل الداخل الآن (null = خرج أو انتهت جلسته). إذا كان فيه عميل قبله نمسح بياناته من الجوال:
  /// آخر بيانات شحن، والطلبات التي أرسلها وهو داخل. طلبات الزائر والسلة والمفضلة تبقى.
  /// القديمة المحفوظة قبل هذا الإصدار بدون رقم عميل: لا يُعرف صاحبها، فتبقى.
  static Future<void> setCustomer(int? id) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      // بدون انتظار بين القراءة والكتابة، حتى لا يتداخل مع حفظ طلب
      final before = prefs.getInt(_customerKey);
      if (before == id) return;
      await Future.wait([
        if (id == null) prefs.remove(_customerKey) else prefs.setInt(_customerKey, id),
        if (before != null) ...[
          prefs.remove(_addressKey),
          prefs.setString(
            _ordersKey,
            jsonEncode(_orders(prefs).where((o) => o['customer'] == null || o['customer'] == id).toList()),
          ),
        ],
      ]);
    } catch (_) {}
  }

  static List<Map<String, dynamic>> _orders(SharedPreferences prefs) {
    try {
      return toList(jsonDecode(prefs.getString(_ordersKey) ?? '[]'));
    } catch (_) {
      return [];
    }
  }

  /// حفظ طلب جديد (الرقم + مفتاح عرض الطلب من رابط view_url). [customer]: رقم العميل إذا أرسله وهو داخل
  static Future<void> addOrder(Map<String, dynamic> order, String viewUrl, {int? customer}) async {
    final uri = Uri.tryParse(viewUrl.startsWith('http') ? viewUrl : 'https://x/$viewUrl');
    final n = uri?.queryParameters['n'] ?? toS(order['number']);
    final k = uri?.queryParameters['k'] ?? '';
    if (k.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final list = _orders(prefs);
    list.removeWhere((o) => o['n'] == n);
    list.insert(0, {
      'n': n,
      'k': k,
      'total': toD(order['total']),
      'created_at': toS(order['created_at']),
      'count': toList(order['items']).fold<int>(0, (a, i) => a + toI(i['qty'])),
      'customer': ?customer,
    });
    await prefs.setString(_ordersKey, jsonEncode(list.take(50).toList()));
  }

  static Future<Map<String, dynamic>> address() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_addressKey);
      return raw == null ? {} : Map<String, dynamic>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return {};
    }
  }

  static Future<void> saveAddress(Map<String, dynamic> data) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_addressKey, jsonEncode(data));
    } catch (_) {}
  }
}

/// عمليات البحث الأخيرة في الجهاز (حتى 10، الأحدث أولاً، بدون تكرار)
class SearchHistory {
  static const _key = 'search_history_v1';
  static const max = 10;

  static Future<List<String>> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getStringList(_key) ?? [];
    } catch (_) {
      return [];
    }
  }

  static Future<List<String>> _save(List<String> list) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_key, list);
    } catch (_) {}
    return list;
  }

  static Future<List<String>> add(String raw) async {
    final q = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    final list = await load();
    if (q.isEmpty) return list;
    list.removeWhere((e) => e.toLowerCase() == q.toLowerCase());
    list.insert(0, q.length > 80 ? q.substring(0, 80) : q);
    return _save(list.take(max).toList());
  }

  static Future<List<String>> remove(String q) async => _save((await load())..remove(q));

  static Future<List<String>> clear() => _save([]);
}
