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

  /// آخر عمليات البحث (حتى 8، الأحدث أولاً)
  static const _searchKey = 'searches_v1';

  static Future<List<String>> searches() async {
    try {
      return (await SharedPreferences.getInstance()).getStringList(_searchKey) ?? [];
    } catch (_) {
      return [];
    }
  }

  static Future<void> addSearch(String q) async {
    final s = q.trim();
    if (s.length < 2) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = (prefs.getStringList(_searchKey) ?? [])..removeWhere((e) => e == s);
      list.insert(0, s);
      await prefs.setStringList(_searchKey, list.take(8).toList());
    } catch (_) {}
  }

  static Future<void> clearSearches() async {
    try {
      await (await SharedPreferences.getInstance()).remove(_searchKey);
    } catch (_) {}
  }
}
