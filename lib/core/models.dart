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
  }) : nameAr = name;

  final int id;
  final String slug;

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
  );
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
  }) : nameAr = name;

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

  Product toProduct() => Product(
    id: id,
    slug: slug,
    name: nameAr,
    price: price,
    old: old,
    stock: stock,
    image: images.isEmpty ? '' : images.first,
    preorder: preorder,
    nameEn: nameEn,
  );

  factory ProductDetail.fromJson(Map<String, dynamic> j) {
    final brand = j['brand'] is Map ? Map<String, dynamic>.from(j['brand'] as Map) : null;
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
      images: toList(j['images']).map((i) => toS(i['url'])).where((u) => u.isNotEmpty).toList(),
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
