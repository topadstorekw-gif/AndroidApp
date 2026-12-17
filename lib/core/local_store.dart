import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

/// بيانات تُحفظ في الجهاز: الطلبات السابقة، وبيانات الشحن الأخيرة
class LocalStore {
  static const _ordersKey = 'orders_v1';
  static const _addressKey = 'checkout_v1';

  static Future<List<Map<String, dynamic>>> orders() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return toList(jsonDecode(prefs.getString(_ordersKey) ?? '[]'));
    } catch (_) {
      return [];
    }
  }

  /// حفظ طلب جديد (الرقم + مفتاح عرض الطلب من رابط view_url)
  static Future<void> addOrder(Map<String, dynamic> order, String viewUrl) async {
    final uri = Uri.tryParse(viewUrl.startsWith('http') ? viewUrl : 'https://x/$viewUrl');
    final n = uri?.queryParameters['n'] ?? toS(order['number']);
    final k = uri?.queryParameters['k'] ?? '';
    if (k.isEmpty) return;
    final list = await orders();
    list.removeWhere((o) => o['n'] == n);
    list.insert(0, {
      'n': n,
      'k': k,
      'total': toD(order['total']),
      'created_at': toS(order['created_at']),
      'count': toList(order['items']).fold<int>(0, (a, i) => a + toI(i['qty'])),
    });
    final prefs = await SharedPreferences.getInstance();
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
