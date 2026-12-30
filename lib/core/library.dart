import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  void removeFavorite(int id) {
    _favorites.removeWhere((x) => x.id == id);
    _save(_favKey, _favorites);
  }

  /// عند فتح صفحة منتج (الأحدث أولاً، بدون تكرار)
  void viewed(Product p) {
    final last = _recent.firstOrNull;
    if (last != null && last.id == p.id && last.price == p.price && last.options == p.options) return;
    _recent
      ..removeWhere((x) => x.id == p.id)
      ..insert(0, p);
    if (_recent.length > _recentMax) _recent.removeRange(_recentMax, _recent.length);
    // تحديث السعر/المخزون في المفضلة أيضاً
    final i = _favorites.indexWhere((x) => x.id == p.id);
    if (i >= 0) {
      _favorites[i] = p;
      _save(_favKey, _favorites);
    }
    _save(_recentKey, _recent);
  }

  void clearRecent() {
    _recent.clear();
    _save(_recentKey, _recent);
  }
}
