import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'models.dart';

/// المفضلة ❤️ و«شاهدتها مؤخراً» — محفوظة في الجهاز
class Library extends ChangeNotifier {
  static const _favKey = 'favorites_v1';
  static const _recentKey = 'recent_v1';
  static const _recentMax = 20;

  final List<Product> _favorites = [];
  final List<Product> _recent = [];

  List<Product> get favorites => List.unmodifiable(_favorites);
  List<Product> get recent => List.unmodifiable(_recent);

  bool isFavorite(int id) => _favorites.any((p) => p.id == id);

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _favorites
        ..clear()
        ..addAll(toList(jsonDecode(prefs.getString(_favKey) ?? '[]')).map(Product.fromJson));
      _recent
        ..clear()
        ..addAll(toList(jsonDecode(prefs.getString(_recentKey) ?? '[]')).map(Product.fromJson));
    } catch (_) {}
    notifyListeners();
  }

  Future<void> _save(String key, List<Product> list) async {
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, jsonEncode(list.map((p) => p.toJson()).toList()));
    } catch (_) {}
  }

  /// يرجع true إذا أصبح في المفضلة
  bool toggleFavorite(Product p) {
    final had = isFavorite(p.id);
    if (had) {
      _favorites.removeWhere((x) => x.id == p.id);
    } else {
      _favorites.insert(0, p);
    }
    _save(_favKey, _favorites);
    return !had;
  }

  /// أسعار المفضلة وتوفرها من المتجر الآن (عند فتح الصفحة والسحب للتحديث). الترتيب والأرقام ما تتغير،
  /// فتنبيه نزول السعر كما هو (Push يرسل الأرقام فقط إذا تغيّرت).
  /// خادم قديم أو انقطاع: تبقى كما هي بدون رسالة.
  Future<void> refreshFavorites() async {
    final ids = [for (final p in _favorites) p.id];
    final asked = <int>{};
    final now = <int, Product>{};
    for (var i = 0; i < ids.length; i += 100) {
      final part = ids.skip(i).take(100).toList();
      try {
        final list = (await Api.instance.get('products', query: {'ids': part.join(',')}))['products'];
        if (list is! List) break;
        asked.addAll(part);
        for (final j in toList(list)) {
          now[toI(j['id'])] = Product.fromJson(j);
        }
      } catch (_) {
        break;
      }
    }
    var changed = false;
    for (var i = 0; i < _favorites.length; i++) {
      final old = _favorites[i];
      if (!asked.contains(old.id)) continue;
      // المتجر رد وما ذكره = ما عاد يُباع: يبقى في القائمة «نفدت الكمية»
      final p = now[old.id] ?? _with(old, {'stock': 0, 'preorder': false, 'options': false, 'colors': null});
      if (jsonEncode(p.toJson()) == jsonEncode(old.toJson())) continue;
      _favorites[i] = p;
      changed = true;
    }
    if (changed) await _save(_favKey, _favorites);
  }

  static Product _with(Product p, Map<String, dynamic> change) =>
      Product.fromJson({...p.toJson(), 'created': p.created, ...change});

  static bool _same(Product a, Product b) =>
      a.slug == b.slug &&
      a.nameAr == b.nameAr &&
      a.nameEn == b.nameEn &&
      a.image == b.image &&
      a.price == b.price &&
      a.old == b.old &&
      a.stock == b.stock &&
      a.preorder == b.preorder &&
      a.options == b.options;

  /// عند فتح صفحة منتج (الأحدث أولاً، بدون تكرار)
  void viewed(Product p) {
    // تحديث السعر/المخزون في المفضلة أولاً، حتى لو كان هو آخر منتج انفتح
    final i = _favorites.indexWhere((x) => x.id == p.id);
    if (i >= 0 && !_same(_favorites[i], p)) {
      // صفحة المنتج لا ترسل العلامة وصور التقليب مع هذه النسخة: تبقى المحفوظة
      final old = _favorites[i];
      _favorites[i] = _with(p, {
        if (p.brand.isEmpty) 'brand': old.brand,
        if (p.images.isEmpty && p.image == old.image) 'images': old.images,
        if (p.created.isEmpty) 'created': old.created,
        if (!p.hasColors && old.hasColors && p.options) ...{
          'colors': old.colors.map((c) => c.toJson()).toList(),
          'color': old.color,
        },
      });
      _save(_favKey, _favorites);
    }
    final last = _recent.firstOrNull;
    if (last != null && last.id == p.id && last.price == p.price && last.options == p.options) return;
    _recent
      ..removeWhere((x) => x.id == p.id)
      ..insert(0, p);
    if (_recent.length > _recentMax) _recent.removeRange(_recentMax, _recent.length);
    _save(_recentKey, _recent);
  }

  void clearRecent() {
    _recent.clear();
    _save(_recentKey, _recent);
  }
}
