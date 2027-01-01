import 'dart:ui' show Color;

import 'i18n.dart';

double toD(dynamic v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
double? toDN(dynamic v) => v == null ? null : toD(v);
int toI(dynamic v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
String toS(dynamic v) => v == null ? '' : '$v';
List<Map<String, dynamic>> toList(dynamic v) =>
    v is List ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : [];
Map<String, dynamic> toMap(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : {};

/// السعر بالدينار الكويتي بثلاث خانات، مثل الموقع
String kwd(num n) => L.en ? 'KWD ${n.toStringAsFixed(3)}' : '${n.toStringAsFixed(3)} د.ك';

/// منتج في القوائم والبطاقات
class Product {
  Product({
    required this.id,
    required this.slug,
    required String name,
    required this.price,
    this.old,
    required this.stock,
    required this.image,
    this.brand = '',
    this.subs = const [],
    this.devices = const [],
    this.created = '',
    this.preorder = false,
    this.nameEn = '',
    this.images = const [],
    this.options = false,
    this.variantId,
    this.colors = const [],
    this.color = '',
    this.base,
    this.pick,
  }) : nameAr = name;

  final int id;
  final String slug;

  /// ألوانه على البطاقة (لونان أو أكثر، وإلا فاضية)، و[color] المعروض منها الآن
  final List<ProductColor> colors;
  final String color;
  bool get hasColors => colors.length > 1;

  /// بعد اختيار لون من البطاقة [tint]: المنتج الأصلي (للمفضلة)، والخيار الذي تفتح عليه صفحته
  final Product? base;
  final int? pick;

  /// أي لون منه عليه خصم: البطاقة تحجز مكان السعر القديم
  bool get everOnSale => onSale || colors.any((c) => c.onSale);

  /// المنتج نفسه بصور هذا اللون وسعره وكميته
  Product tint(ProductColor c) => Product(
    id: id,
    slug: slug,
    name: nameAr,
    price: c.price,
    old: c.old,
    stock: c.stock,
    image: c.image.isEmpty ? image : c.image,
    brand: brand,
    subs: subs,
    devices: devices,
    created: created,
    preorder: preorder,
    nameEn: nameEn,
    images: c.image.isEmpty ? images : c.images,
    options: options,
    colors: colors,
    color: c.id,
    base: base ?? this,
    pick: c.variant,
  );

  /// له خيارات (لون، رام…): الاختيار من صفحته، فلا يُضاف للسلة من البطاقة
  final bool options;

  /// الخيار المختار (سطر السلة فقط)
  final int? variantId;

  /// الاسم العربي، و name يرجع الإنجليزي إذا كانت لغة التطبيق إنجليزية وله اسم إنجليزي
  final String nameAr;
  String get name => pickName(nameAr, nameEn);
  final double price;
  final double? old;
  final int stock;
  final String image;
  final String brand;
  final List<int> subs;

  /// أرقام الأجهزة التي يناسبها المنتج (صفحات الأقسام فقط، فاضية مع خادم قديم)
  final List<int> devices;
  final String created;

  /// الحجز المسبق: المنتج نافد لكن يمكن طلبه ويُشحن عند توفره
  final bool preorder;
  final String nameEn;

  /// صور المنتج للتقليب داخل البطاقة (من المتجر: حتى 5، أو فاضية إذا صورة واحدة)
  final List<String> images;

  bool get inStock => stock > 0;
  bool get canBuy => stock > 0 || preorder;
  bool get isPreorder => stock <= 0 && preorder;
  bool get onSale => old != null && old! > price;
  int get discountPercent => onSale ? (((old! - price) / old!) * 100).round() : 0;

  Map<String, dynamic> toJson() => {
    'id': id,
    'slug': slug,
    'name': nameAr,
    'price': price,
    'old': old,
    'stock': stock,
    'image': image,
    'brand': brand,
    'preorder': preorder,
    'name_en': nameEn,
    if (images.isNotEmpty) 'images': images,
    if (options) 'options': true,
    if (hasColors) ...{'colors': colors.map((c) => c.toJson()).toList(), 'color': color},
  };

  factory Product.fromJson(Map<String, dynamic> j) => Product(
    id: toI(j['id']),
    slug: toS(j['slug']),
    name: toS(j['name']),
    price: toD(j['price']),
    old: toDN(j['old']),
    stock: toI(j['stock']),
    image: toS(j['image']),
    brand: j['brand'] is String ? j['brand'] as String : '',
    subs: j['subs'] is List ? (j['subs'] as List).map(toI).toList() : const [],
    devices: j['devices'] is List ? (j['devices'] as List).map(toI).toList() : const [],
    created: toS(j['created']),
    preorder: j['preorder'] == true,
    nameEn: toS(j['name_en']),
    images: j['images'] is List ? (j['images'] as List).map(toS).where((u) => u.isNotEmpty).toList() : const [],
    options: j['options'] == true,
    colors: toList(j['colors']).map(ProductColor.fromJson).where((c) => c.id.isNotEmpty).toList(),
    color: toS(j['color']),
  );
}

/// لون من ألوان المنتج على بطاقته (من الخادم `colors[]`)
class ProductColor {
  ProductColor({
    required this.id,
    required this.name,
    required this.color,
    required this.variant,
    required this.price,
    this.old,
    required this.stock,
    required this.image,
    this.images = const [],
  });

  final String id;
  final String name;
  final Color color;

  /// الخيار الذي يفتح عليه المنتج
  final int variant;
  final double price;
  final double? old;
  final int stock;
  final String image;
  final List<String> images;

  bool get onSale => old != null && old! > price;

  factory ProductColor.fromJson(Map<String, dynamic> j) => ProductColor(
    id: toS(j['id']),
    name: toS(j['name']),
    color: OptionValue.fromJson({'c': j['hex']}).color,
    variant: toI(j['v']),
    price: toD(j['price']),
    old: toDN(j['old']),
    stock: toI(j['stock']),
    image: toS(j['image']),
    images: j['images'] is List ? (j['images'] as List).map(toS).where((u) => u.isNotEmpty).toList() : const [],
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'hex': '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}',
    'v': variant,
    'price': price,
    'old': old,
    'stock': stock,
    'image': image,
    if (images.isNotEmpty) 'images': images,
  };
}

/// صفحة المنتج كاملة
class ProductDetail {
  ProductDetail({
    required this.id,
    required this.slug,
    required String name,
    required this.nameEn,
    required this.shortDescription,
    required this.description,
    required this.highlights,
    required this.specs,
    required this.price,
    this.old,
    required this.sku,
    required this.stock,
    required this.images,
    this.brandName,
    this.brandSlug,
    this.brandLogo,
    this.brandColor = '',
    this.brandCount = 0,
    this.brandProducts = const [],
    required this.categories,
    this.ratingAvg,
    this.ratingCount = 0,
    this.preorder = false,
    this.preorderNote = '',
    this.warrantyMonths,
    this.superContent,
    this.options,
    this.photos = const [],
    this._first,
  }) : nameAr = name;

  /// خيارات المنتج (null = منتج عادي). السعر والمخزون والرمز والصور هنا كلها للخيار المختار
  final ProductOptions? options;

  /// كل الصور، ومعها رقم اللون صاحب الصورة (null = صورة عامة)
  final List<(String, String?)> photos;

  /// المنتج كما وصل من المتجر (قبل ما يغيّر العميل الخيار): للمفضلة والمشاركة
  final ProductDetail? _first;

  /// أول صورة للون
  String? photoOf(String value) => photos.where((i) => i.$2 == value).firstOrNull?.$1;

  /// كل الخيارات نافدة
  bool get allGone => !canBuy && (options?.variants.every((v) => v.stock <= 0) ?? true);

  /// صور الخيار: صور قيمه أولاً ثم العامة، وإذا ما فيه = الكل (نفس ProductOptions::gallery في المتجر)
  static List<String> _gallery(List<(String, String?)> all, List<String> keys) {
    final own = [
      for (final i in all)
        if (i.$2 != null && keys.contains(i.$2)) i.$1,
      for (final i in all)
        if (i.$2 == null) i.$1,
    ];
    return own.isEmpty ? [for (final i in all) i.$1] : own;
  }

  /// نفس الصفحة بخيار آخر
  ProductDetail choose(int variantId) {
    final o = options?.select(variantId);
    if (o == null) return this;
    final v = o.current;
    return ProductDetail(
      id: id,
      slug: slug,
      name: nameAr,
      nameEn: nameEn,
      shortDescription: shortDescription,
      description: description,
      highlights: highlights,
      specs: specs,
      price: v.price,
      old: v.old,
      sku: v.sku,
      stock: v.stock,
      images: _gallery(photos, o.keys),
      brandName: brandName,
      brandSlug: brandSlug,
      brandLogo: brandLogo,
      brandColor: brandColor,
      brandCount: brandCount,
      brandProducts: brandProducts,
      categories: categories,
      ratingAvg: ratingAvg,
      ratingCount: ratingCount,
      preorder: preorder,
      preorderNote: preorderNote,
      warrantyMonths: warrantyMonths,
      superContent: superContent,
      options: o,
      photos: photos,
      first: _first ?? this,
    );
  }

  final int id;
  final String slug;
  final String nameAr;
  String get name => pickName(nameAr, nameEn);
  final String nameEn;
  final String shortDescription;
  final String description;
  final List<String> highlights;
  final List<Spec> specs;
  final double price;
  final double? old;
  final String sku;
  final int stock;
  final List<String> images;
  final String? brandName;
  final String? brandSlug;
  final String? brandLogo;

  /// لبطاقة العلامة (BrandCard): لونها وعدد منتجاتها ومنتجات منها، حسب الشكل المختار من اللوحة
  final String brandColor;
  final int brandCount;
  final List<Product> brandProducts;
  final List<Map<String, dynamic>> categories;

  /// التقييمات (null = متوقفة من لوحة التحكم)
  final double? ratingAvg;
  final int ratingCount;
  bool get hasReviews => ratingAvg != null;

  final bool preorder;
  final String preorderNote;

  /// مدة ضمان المنتج بالأشهر (null = بدون ضمان)
  final int? warrantyMonths;

  /// «المنتج الخارق»: {animate, sticky, blocks: [...]} من لوحة التحكم (null = غير مفعّل)
  final Map<String, dynamic>? superContent;

  bool get inStock => stock > 0;
  bool get isPreorder => stock <= 0 && preorder;
  bool get canBuy => stock > 0 || preorder;
  bool get onSale => old != null && old! > price;
  int get discountPercent => onSale ? (((old! - price) / old!) * 100).round() : 0;

  /// المنتج نفسه (المفضلة، شاهدتها مؤخراً، المشاركة) بدون الخيار الذي يتصفحه العميل
  Product toProduct() => _first?.toProduct() ?? _product();

  /// سطر السلة: بالخيار المختار، واسمه «المنتج — أزرق» مثل الموقع
  Product toCart() => _product(options?.current);

  Product _product([OptionVariant? v]) => Product(
    id: id,
    slug: slug,
    name: v == null ? nameAr : '$nameAr — ${v.name}',
    price: price,
    old: old,
    stock: stock,
    image: images.isEmpty ? '' : images.first,
    preorder: preorder,
    nameEn: v == null || nameEn.isEmpty ? nameEn : '$nameEn — ${v.name}',
    options: options != null,
    variantId: v?.id,
  );

  factory ProductDetail.fromJson(Map<String, dynamic> j) {
    final brand = j['brand'] is Map ? Map<String, dynamic>.from(j['brand'] as Map) : null;
    final options = ProductOptions.fromJson(j['options']);
    final photos = [
      for (final i in toList(j['images']))
        if (toS(i['url']).isNotEmpty) (toS(i['url']), i['v'] == null ? null : toS(i['v'])),
    ];
    return ProductDetail(
      id: toI(j['id']),
      slug: toS(j['slug']),
      name: toS(j['name']),
      nameEn: toS(j['name_en']),
      shortDescription: toS(j['short_description']),
      description: toS(j['description']),
      highlights: j['highlights'] is List ? (j['highlights'] as List).map(toS).where((s) => s.isNotEmpty).toList() : [],
      specs: toList(j['specs'])
          .map((s) => Spec(toS(s['k']), toS(s['v']), toS(s['icon'])))
          .where((e) => e.key.isNotEmpty || e.value.isNotEmpty)
          .toList(),
      price: toD(j['price']),
      old: toDN(j['old']),
      sku: toS(j['sku']),
      stock: toI(j['stock']),
      images: options == null ? [for (final i in photos) i.$1] : _gallery(photos, options.keys),
      options: options,
      photos: photos,
      brandName: brand == null ? null : toS(brand['name_ar'] ?? brand['name']),
      brandSlug: brand == null ? null : toS(brand['slug']),
      brandLogo: brand == null ? null : toS(brand['logo']),
      brandColor: toS(brand?['color']),
      brandCount: toI(brand?['count']),
      brandProducts: toList(brand?['products']).map(Product.fromJson).toList(),
      categories: toList(j['categories']),
      ratingAvg: j['rating'] is Map ? toD((j['rating'] as Map)['average']) : null,
      ratingCount: j['rating'] is Map ? toI((j['rating'] as Map)['count']) : 0,
      preorder: j['preorder'] == true,
      preorderNote: toS(j['preorder_note']),
      warrantyMonths: toI(j['warranty_months']) > 0 ? toI(j['warranty_months']) : null,
      superContent: j['super'] is Map ? Map<String, dynamic>.from(j['super'] as Map) : null,
    );
  }
}

/// خيارات منتج واحد من المتجر (`options` في صفحة المنتج): المجموعات، وكل تركيبة لها سعرها وكميتها، والمختارة الآن
class ProductOptions {
  ProductOptions._(this.groups, this.variants, this.current) : keys = current.keys;

  final List<OptionGroup> groups;
  final List<OptionVariant> variants;
  final OptionVariant current;

  /// قيمة كل مجموعة في الخيار المختار
  final List<String> keys;

  static ProductOptions? fromJson(dynamic j) {
    if (j is! Map) return null;
    final groups = toList(j['groups']).map(OptionGroup.fromJson).toList();
    final variants = toList(j['variants'])
        .map(OptionVariant.fromJson)
        .where((v) => v.id > 0 && v.keys.length == groups.length)
        .toList();
    if (groups.isEmpty || variants.isEmpty) return null;
    final selected = toI(j['selected']);
    return ProductOptions._(
      groups,
      variants,
      variants.firstWhere((v) => v.id == selected, orElse: () => variants.first),
    );
  }

  ProductOptions? select(int id) {
    final v = variants.where((v) => v.id == id).firstOrNull;
    return v == null ? null : ProductOptions._(groups, variants, v);
  }

  OptionValue? value(int group) => groups[group].values.where((v) => v.id == keys[group]).firstOrNull;

  /// التركيبة نفسها بعد تبديل قيمة مجموعة واحدة (null = غير موجودة)
  OptionVariant? exact(int group, String value) => variants
      .where((v) => [for (final (i, k) in v.keys.indexed) k == (i == group ? value : keys[i])].every((ok) => ok))
      .firstOrNull;

  /// الخيار بعد الضغط على قيمة: التركيبة نفسها، وإلا أول خيار فيه هذه القيمة
  OptionVariant at(int group, String value) =>
      exact(group, value) ?? variants.firstWhere((v) => v.keys[group] == value, orElse: () => current);

  /// السعر يختلف بين قيم المجموعة؟ عندها يظهر داخل كل بطاقة
  bool varies(int group) {
    final seen = <String, double>{};
    return variants.any((v) {
      final k = [...v.keys]..removeAt(group);
      return seen.putIfAbsent(k.join('-'), () => v.price) != v.price;
    });
  }
}

class OptionGroup {
  OptionGroup(this.name, this.color, this.values);
  final String name;

  /// مجموعة ألوان (بطاقات بصور)، وإلا نص (رام، مساحة)
  final bool color;
  final List<OptionValue> values;

  factory OptionGroup.fromJson(Map<String, dynamic> j) =>
      OptionGroup(toS(j['name']), j['type'] == 'c', toList(j['vals']).map(OptionValue.fromJson).toList());
}

class OptionValue {
  OptionValue(this.id, this.name, this.color);
  final String id;
  final String name;

  /// اللون من لوحة التحكم
  final Color color;

  factory OptionValue.fromJson(Map<String, dynamic> j) {
    final c = RegExp(r'^#([0-9a-fA-F]{6})$').firstMatch(toS(j['c']))?.group(1);
    return OptionValue(toS(j['id']), toS(j['t']), Color(0xFF000000 | int.parse(c ?? '888888', radix: 16)));
  }

  /// لون الإطار: الفاتح جداً يغمق على الخلفية الفاتحة، والغامق يفتح على الليلية حتى يظهر (نفس ProductOptions::edge)
  Color edge({required bool dark}) {
    final l = 0.3 * color.r + 0.59 * color.g + 0.11 * color.b;
    if (!dark && l > 0.8) return Color.lerp(color, const Color(0xFF000000), 0.38)!;
    if (dark && l < 0.35) return Color.lerp(color, const Color(0xFFFFFFFF), 0.5)!;
    return color;
  }
}

/// تركيبة واحدة (أزرق / 16 رام) بسعرها وكميتها
class OptionVariant {
  OptionVariant({
    required this.id,
    required this.keys,
    required this.name,
    required this.price,
    this.old,
    required this.stock,
    required this.sku,
  });

  final int id;
  final List<String> keys;
  final String name;
  final double price;
  final double? old;
  final int stock;
  final String sku;

  factory OptionVariant.fromJson(Map<String, dynamic> j) => OptionVariant(
    id: toI(j['id']),
    keys: toS(j['key']).split('-'),
    name: toS(j['name']),
    price: toD(j['price']),
    old: toDN(j['old']),
    stock: toI(j['stock']),
    sku: toS(j['sku']),
  );
}

class Category {
  Category({
    required this.id,
    required this.slug,
    required this.name,
    required this.image,
    this.children = const [],
    this.count,
  });

  final int id;
  final String slug;
  final String name;
  final String image;
  final List<Category> children;
  final int? count;

  factory Category.fromJson(Map<String, dynamic> j) => Category(
    id: toI(j['id']),
    slug: toS(j['slug']),
    name: toS(j['name']),
    image: toS(j['image']),
    children: toList(j['children']).map(Category.fromJson).toList(),
    count: j['count'] == null ? null : toI(j['count']),
  );
}

/// جهاز في شريط «شنو جهازك؟» داخل القسم (يضيفه المالك من لوحة التحكم)
class FitDevice {
  FitDevice({required this.id, required this.nameAr, this.nameEn = '', this.image = ''});

  final int id;
  final String nameAr;
  final String nameEn;
  String get name => pickName(nameAr, nameEn);

  /// الصورة المصغّرة إن وُجدت، أو فاضية (تظهر أيقونة جوال)
  final String image;

  factory FitDevice.fromJson(Map<String, dynamic> j) => FitDevice(
    id: toI(j['id']),
    nameAr: toS(j['name']),
    nameEn: toS(j['name_en']),
    image: toS(j['image_thumb']).isNotEmpty ? toS(j['image_thumb']) : toS(j['image']),
  );
}

class Brand {
  Brand({
    required this.slug,
    required this.name,
    required this.nameAr,
    required this.logo,
    required this.count,
    this.color = '',
    this.home,
  });

  /// محددة للصفحة الرئيسية من لوحة التحكم (null: خادم قديم لا يرسلها)
  final bool? home;

  /// لون العلامة من لوحة التحكم (#rrggbb)
  final String color;

  final String slug;
  final String name;
  final String nameAr;
  final String logo;
  final int count;

  factory Brand.fromJson(Map<String, dynamic> j) => Brand(
    slug: toS(j['slug']),
    name: toS(j['name']),
    nameAr: toS(j['name_ar']),
    logo: toS(j['logo']),
    count: toI(j['count']),
    color: toS(j['color']),
    home: j['home'] is bool ? j['home'] as bool : null,
  );
}

/// صف في جدول المواصفات: الاسم والقيمة، والأيقونة (اختيارية) من محرر المنتج في اللوحة
class Spec {
  const Spec(this.key, this.value, [this.icon = '']);
  final String key;
  final String value;
  final String icon;
}
