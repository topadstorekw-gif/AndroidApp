import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

class CartItem {
  CartItem({
    required this.id,
    required this.slug,
    required this.name,
    required this.image,
    required this.price,
    this.old,
    required this.qty,
    required this.stock,
    this.preorder = false,
    this.variantId,
  });

  final int id;

  /// الخيار المختار (لون، رام…)، وnull لمنتج عادي
  final int? variantId;
  final String slug;
  final String name;
  final String image;
  double price;
  double? old;
  int qty;
  int stock;

  /// حجز مسبق: المنتج نافد ويُشحن عند توفره
  bool preorder;

  /// رقم المنتج بالشكل الذي يفهمه الخادم
  String get key => keyOf(id, variantId);
  static String keyOf(int id, int? variant) => variant == null ? 'db-$id' : 'db-$id-$variant';
  double get total => price * qty;

  Map<String, dynamic> toJson() => {
    'id': id,
    'slug': slug,
    'name': name,
    'image': image,
    'price': price,
    'old': old,
    'qty': qty,
    'stock': stock,
    'preorder': preorder,
    if (variantId != null) 'variant': variantId,
  };

  factory CartItem.fromJson(Map<String, dynamic> j) => CartItem(
    id: toI(j['id']),
    slug: toS(j['slug']),
    name: toS(j['name']),
    image: toS(j['image']),
    price: toD(j['price']),
    old: toDN(j['old']),
    qty: toI(j['qty']).clamp(1, 99),
    stock: toI(j['stock']),
    preorder: j['preorder'] == true,
    variantId: toI(j['variant']) > 0 ? toI(j['variant']) : null,
  );
}

/// سلة المشتريات، محفوظة في الجهاز
class Cart extends ChangeNotifier {
  static const _storeKey = 'cart_v1';
  static const _couponKey = 'cart_coupon_v1';
  final List<CartItem> _items = [];

  /// كود الخصم الذي كتبه العميل (يُحفظ مثل الموقع ويُتحقق منه في الخادم)
  String _coupon = '';
  String get coupon => _coupon;

  Future<void> setCoupon(String code) async {
    _coupon = code.trim().toUpperCase();
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_couponKey, _coupon);
    } catch (_) {}
  }

  List<CartItem> get items => List.unmodifiable(_items);
  bool get isEmpty => _items.isEmpty;
  int get count => _items.fold(0, (a, i) => a + i.qty);
  double get subtotal => _items.fold(0.0, (a, i) => a + i.total);

  int qtyOf(int productId) => _items.where((i) => i.id == productId).fold(0, (a, i) => a + i.qty);

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _coupon = prefs.getString(_couponKey) ?? '';
      final raw = prefs.getString(_storeKey);
      if (raw != null) {
        _items
          ..clear()
          ..addAll(toList(jsonDecode(raw)).map(CartItem.fromJson));
      }
    } catch (_) {}
    notifyListeners();
  }

  Future<void> _save() async {
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storeKey, jsonEncode(_items.map((i) => i.toJson()).toList()));
    } catch (_) {}
  }

  int _max(int stock) => stock <= 0 ? 0 : (stock > 99 ? 99 : stock);

  /// يرجع الكمية التي أُضيفت فعلاً (قد تكون أقل إذا المخزون لا يكفي)
  int add(Product p, int qty) {
    final existing = _items.where((i) => i.key == CartItem.keyOf(p.id, p.variantId)).firstOrNull;
    final max = p.isPreorder ? 10 : _max(p.stock);
    if (existing != null) {
      final before = existing.qty;
      existing
        ..preorder = p.isPreorder
        ..stock = p.stock
        ..price = p.price
        ..old = p.old
        ..qty = (existing.qty + qty).clamp(1, max == 0 ? 1 : max);
      _save();
      return existing.qty - before;
    }
    if (max == 0) return 0;
    final q = qty.clamp(1, max);
    _items.add(
      CartItem(
        id: p.id,
        slug: p.slug,
        name: p.name,
        image: p.image,
        price: p.price,
        old: p.old,
        qty: q,
        stock: p.stock,
        preorder: p.isPreorder,
        variantId: p.variantId,
      ),
    );
    _save();
    return q;
  }

  /// [key]: ‏CartItem.key (كل لون سطر لوحده)
  void setQty(String key, int qty) {
    final item = _items.where((i) => i.key == key).firstOrNull;
    if (item == null) return;
    if (qty <= 0) {
      remove(key);
      return;
    }
    final max = item.preorder ? 10 : _max(item.stock);
    item.qty = qty.clamp(1, max == 0 ? 99 : max);
    _save();
  }

  void remove(String key) {
    _items.removeWhere((i) => i.key == key);
    _save();
  }

  void clear() {
    _items.clear();
    _coupon = '';
    SharedPreferences.getInstance().then((p) => p.remove(_couponKey)).ignore();
    _save();
  }

  /// تطبيق ملاحظات الخادم عند الطلب (تغيّر سعر، نقص مخزون، منتج لم يعد متوفراً)
  void applyIssues(List<dynamic> issues) {
    for (final raw in issues.whereType<Map>()) {
      final item = _items.where((i) => i.key == toS(raw['id'])).firstOrNull;
      if (item == null) continue;
      switch (raw['type']) {
        case 'price_changed':
          item
            ..price = toD(raw['price'])
            ..old = toDN(raw['old']);
        case 'low_stock':
          final available = toI(raw['available']);
          item
            ..stock = available
            ..qty = available.clamp(1, 99);
        case 'out_of_stock':
        case 'unavailable':
          _items.remove(item);
      }
    }
    _save();
  }
}
