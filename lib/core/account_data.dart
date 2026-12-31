import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'models.dart';

/// بيانات صفحة «حسابي» في الأشكال 1–6: آخر الطلبات والعناوين والتقييمات والأسئلة.
/// كل شكل يطلب اللي يعرضه فقط، وتبقى محفوظة حتى لا تفضى الصفحة عند كل فتح.
class AccountData extends ChangeNotifier {
  AccountData._();
  static final AccountData instance = AccountData._();

  static const _paths = {
    'orders': 'account/orders',
    'addresses': 'account/addresses',
    'reviews': 'account/reviews',
    'questions': 'account/questions',
  };

  int? _who;
  final Map<String, List<Map<String, dynamic>>> _lists = {};
  final Map<String, DateTime> _at = {};
  final Set<String> _busy = {};
  final Set<String> _failed = {};

  /// طُلب تحديثه وهو يتحمل: الرد الجاي أقدم من التغيير، فيُطلب مرة ثانية بعده
  final Set<String> _again = {};

  List<Map<String, dynamic>>? get orders => _lists['orders'];
  List<Map<String, dynamic>>? get addresses => _lists['addresses'];
  List<Map<String, dynamic>>? get reviews => _lists['reviews'];
  List<Map<String, dynamic>>? get questions => _lists['questions'];
  bool get ordersFailed => _failed.contains('orders') && orders == null;

  /// ما يحتاجه كل شكل
  static List<String> needs(int design) => switch (design) {
    1 || 4 => const ['orders'],
    3 || 6 => const ['orders', 'addresses', 'reviews', 'questions'],
    5 => const ['orders', 'reviews', 'questions'],
    _ => const [],
  };

  /// [force] سحب للتحديث، وغيره يتحدث إذا مر عليه 20 ثانية
  Future<void> load(int customer, int design, {bool force = false}) async {
    if (_who != customer) {
      _who = customer;
      _lists.clear();
      _at.clear();
      _busy.clear();
      _failed.clear();
      _again.clear();
    }
    await Future.wait([for (final k in needs(design)) _get(k, force)]);
  }

  Future<void> _get(String k, bool force) async {
    final at = _at[k];
    if (_busy.contains(k)) {
      if (force) _again.add(k);
      return;
    }
    if (!force && at != null && DateTime.now().difference(at) < const Duration(seconds: 20)) return;
    final who = _who;
    _busy.add(k);
    try {
      final r = await Api.instance.get(_paths[k]!);
      if (who != _who) return;
      _lists[k] = toList(r[k]);
      _at[k] = DateTime.now();
      _failed.remove(k);
    } catch (_) {
      if (who != _who) return;
      _failed.add(k);
    } finally {
      if (who == _who) {
        _busy.remove(k);
        notifyListeners();
      }
    }
    if (_again.remove(k)) await _get(k, true);
  }

  /// صفحة «طلباتي»، وبعد إلغاء طلب أو إرجاعه
  Future<void> loadOrders(int customer, {bool force = false}) async {
    if (_who != customer) await load(customer, 0);
    await _get('orders', force);
  }

  Future<void> refreshOrders() async {
    if (_who != null) await _get('orders', true);
  }

  /// كتب تقييماً أو سؤالاً أو عدّله: المحفوظ صار قديماً، ويُطلب من جديد
  void forget(String k) {
    final had = _lists.remove(k) != null;
    _at.remove(k);
    if (_busy.contains(k)) {
      _again.add(k);
    } else if (had && _who != null) {
      unawaited(_get(k, true)); // «حسابي» تحت الصفحة، والرجوع من إشعار ما يحدّثها
    }
  }

  /// خروج: لا يبقى شيء من الحساب السابق
  void clear() {
    _who = null;
    _lists.clear();
    _at.clear();
    _busy.clear();
    _failed.clear();
    _again.clear();
  }
}
