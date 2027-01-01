import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
// ignore: depend_on_referenced_packages
import 'package:file/local.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
// ignore: depend_on_referenced_packages
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:topad/core/api.dart';
import 'package:topad/core/auth.dart';
import 'package:topad/core/cart.dart';
import 'package:topad/core/i18n.dart';
import 'package:topad/core/library.dart';
import 'package:topad/core/models.dart';
import 'package:topad/core/theme.dart';
import 'package:topad/screens/product_screen.dart';
import 'package:topad/widgets/card_colors.dart';
import 'package:topad/widgets/card_designs.dart';
import 'package:topad/widgets/common.dart';
import 'package:topad/widgets/deals_box.dart';
import 'package:topad/widgets/favorite_button.dart';
import 'package:topad/widgets/option_cards.dart';
import 'package:topad/widgets/product_card.dart';
import 'package:topad/widgets/product_styles.dart';
import 'package:topad/widgets/product_views.dart';

/// ألوان المنتج على البطاقة (1.0.36): كل أشكال البطاقات، والاختيار، وفتح المنتج على اللون.
Map<String, dynamic> _product = {};

class _Http extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _Client();
}

class _Client implements HttpClient {
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async => _Request(
    jsonEncode(
      url.path.endsWith('/blocks')
          ? {'blocks': <Object>[]}
          : url.path.endsWith('/questions')
          ? {'enabled': false}
          : url.path.contains('/products/')
          ? {'product': _product}
          : <String, Object>{},
    ),
  );

  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _Request implements HttpClientRequest {
  _Request(this.body);
  final String body;
  @override
  final HttpHeaders headers = _Headers();
  @override
  Future<HttpClientResponse> close() async => _Response(body);
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _Headers implements HttpHeaders {
  @override
  void forEach(void Function(String name, List<String> values) action) => action('content-type', ['application/json']);
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _Response extends Stream<List<int>> implements HttpClientResponse {
  _Response(this.body);
  final String body;
  @override
  int get statusCode => 200;
  @override
  String get reasonPhrase => 'OK';
  @override
  bool get isRedirect => false;
  @override
  List<RedirectInfo> get redirects => const [];
  @override
  HttpHeaders get headers => _Headers();
  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int>)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => Stream.value(utf8.encode(body)).listen(onData, onError: onError, onDone: onDone, cancelOnError: cancelOnError);
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

/// أي صورة = شعار التطبيق، بدون شبكة
class _Photos implements BaseCacheManager {
  @override
  Stream<FileResponse> getFileStream(
    String url, {
    String? key,
    Map<String, String>? headers,
    bool withProgress = false,
  }) => Stream.value(FileInfo(const LocalFileSystem().file('assets/logo.png'), FileSource.Cache, DateTime(2030), url));
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

const _hex = ['#111111', '#f58220', '#f4f4f4', '#d3302f', '#bfa48f', '#1b2a4a', '#5b3d8a'];
const _long = 'شاحن جداري ريد ماجيك سداسي المنافذ بقوة 80 واط مع كيبل تايب سي أصلي متوافق مع كل الأجهزة والهواتف';

/// منتج بـ[n] ألوان كما يرسله الخادم؛ والخصم على اللون الثاني فقط إذا [mixed]
Map<String, dynamic> _json(int id, int n, {String name = 'مسكة', bool mixed = false, int stock = 4, bool pre = false}) {
  Map<String, Object?> c(int i) => {
    'id': 'v$i',
    'name': 'لون $i',
    'hex': _hex[i],
    'v': 100 + i,
    'price': 5.0 + i,
    'old': mixed && i == 1 ? 99.5 : null,
    'stock': stock,
    'image': '/$id-$i.png',
    'images': i.isEven ? ['/$id-$i.png', '/$id-${i}b.png'] : <String>[],
  };
  return {
    'id': id,
    'slug': 'p$id',
    'name': name,
    'name_en': name == 'مسكة' ? 'Grip' : 'Wall charger six ports 80W with original USB-C cable for all modern phones',
    'price': 5.0,
    'old': null,
    'stock': stock,
    'preorder': pre,
    'image': '/$id-0.png',
    'images': ['/$id-0.png', '/$id-0b.png'],
    'options': true,
    'brand': 'ماركة',
    'created': '2099-01-01',
    if (n > 0) 'colors': [for (var i = 0; i < n; i++) c(i)],
    if (n > 0) 'color': 'v0',
  };
}

Product _p(int id, int n, {String name = 'مسكة', bool mixed = false, int stock = 4, bool pre = false}) =>
    Product.fromJson(_json(id, n, name: name, mixed: mixed, stock: stock, pre: pre));

/// كل الحالات مع بعض
final _mix = [
  _p(1, 4, name: _long, mixed: true),
  _p(2, 0),
  _p(3, 7, name: _long),
  _p(4, 2, stock: 0),
  _p(5, 5, mixed: true, stock: 0, pre: true),
  _p(6, 3, mixed: true),
  _p(7, 6, name: _long, mixed: true),
];

late Library library;

Future<void> show(WidgetTester t, Size size, Widget child, {double text = 1}) async {
  t.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(t.view.reset);
  library = Library();
  await t.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => Cart()),
        ChangeNotifierProvider(create: (_) => Auth()),
        ChangeNotifierProvider.value(value: library),
      ],
      child: MaterialApp(
        theme: buildTheme(),
        builder: (context, app) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(text)),
          child: Directionality(textDirection: L.en ? TextDirection.ltr : TextDirection.rtl, child: app!),
        ),
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [child]),
          ),
        ),
      ),
    ),
  );
  await settle(t);
}

Future<void> settle(WidgetTester t, [int n = 4]) async {
  for (var i = 0; i < n; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await t.pump(const Duration(milliseconds: 100));
  }
}

/// مؤقتات البطاقات والإشعارات تخلص
Future<void> done(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 6));
}

Finder dot(int product, String name) => find.descendant(
  of: find.byWidgetPredicate((w) => w is CardColors && w.p.id == product),
  matching: find.byWidgetPredicate((w) => w is Semantics && w.properties.label == name),
);

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await Api.instance.init();
    for (final family in ['IBMPlexSansArabic', 'Cairo']) {
      final l = FontLoader(family);
      for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
        l.addFont(rootBundle.load('assets/fonts/$family-$w.ttf'));
      }
      await l.load();
    }
    CachedNetworkImageProvider.defaultCacheManager = _Photos();
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() {
    L.en = false;
    AppColors.dark = false;
    CardDesigns.style.value = 0;
    HttpOverrides.global = null;
  });

  /// الشكل ← ودجته بهذه المنتجات
  Map<String, Widget Function(List<Product>)> shapes() => {
    for (final s in psStyles.keys) ...{
      'صف $s': (l) => StyledProducts(key: UniqueKey(), style: s, products: l),
      'شبكة $s': (l) => StyledProducts(key: UniqueKey(), style: s, grid: true, products: l),
    },
    for (final v in ['featured', 'list', 'spot', 'circles', 'bento', 'band'])
      v: (l) => ProductViews(key: UniqueKey(), view: v, products: l),
    for (var v = 0; v <= 12; v++) ...{
      'بطاقة $v': (l) => _style(v, ProductStrip(key: UniqueKey(), products: l)),
      'شبكة بطاقة $v': (l) => _style(v, ProductGrid(key: UniqueKey(), shrink: true, products: l)),
    },
    'قائمة': (l) => Column(children: [for (final p in l) ProductRow(product: p)]),
    'العروض': (l) => _style(
      0,
      DealsBox(
        section: {
          'id': 1,
          'products': [
            for (final p in l) _json(p.id, p.colors.length, name: p.nameAr, mixed: p.everOnSale, stock: p.stock),
          ],
        },
      ),
    ),
  };

  test('قراءة الألوان من الخادم وحفظها، والإيقاف من لوحة التحكم = بدون ألوان', () {
    final p = _p(1, 3);
    expect(p.hasColors, isTrue);
    expect(p.color, 'v0');
    final again = Product.fromJson(Map<String, dynamic>.from(jsonDecode(jsonEncode(p.toJson())) as Map));
    expect(jsonEncode(again.toJson()), jsonEncode(p.toJson()));
    expect(again.colors[1].color, const Color(0xFFF58220));
    final off = _p(1, 0);
    expect(off.hasColors, isFalse);
    expect(off.toJson().containsKey('colors'), isFalse);
    expect(_p(1, 1).hasColors, isFalse, reason: 'لون واحد ما له داعي');
    final x = p.tint(p.colors[1]).tint(p.colors[2]);
    expect((x.image, x.price, x.pick, x.color, identical(x.base, p)), ('/1-2.png', 7.0, 102, 'v2', true));
    // بيانات ناقصة أو غريبة ما توقف التطبيق
    expect(Product.fromJson({..._json(1, 2), 'colors': 'x'}).hasColors, isFalse);
    expect(Product.fromJson({..._json(1, 2), 'colors': <String, Object>{}}).hasColors, isFalse);
  });

  test('المفضلة ما تفقد الألوان لما ينفتح المنتج (صفحته ترسله بدونها) وسعره تغيّر', () async {
    final l = Library()..toggleFavorite(_p(1, 3));
    l.viewed(Product.fromJson({..._json(1, 0), 'price': 4.5}));
    expect((l.favorites.single.price, l.favorites.single.colors.length, l.favorites.single.color), (4.5, 3, 'v0'));
    // وبعد ما يرجع عادياً (بدون خيارات) تروح
    l.viewed(Product.fromJson({..._json(1, 0), 'price': 4, 'options': false}));
    expect(l.favorites.single.hasColors, isFalse);
  });

  testWidgets('الضغط على لون يبدّل الصورة والسعر بدون فتح المنتج، والمفضلة تحفظ المنتج الأصلي', (t) async {
    HttpOverrides.global = _Http();
    await show(t, const Size(393, 1400), ProductGrid(shrink: true, products: [_p(1, 4, mixed: true), _p(2, 0)]));
    final before = t.getSize(find.byType(ProductCard).first);
    expect(find.byWidgetPredicate((w) => w is NetImage && w.path == '/1-0.png'), findsWidgets);
    await t.tap(dot(1, 'لون 1'));
    await settle(t, 8);
    expect(find.byType(ProductScreen), findsNothing);
    expect(find.byWidgetPredicate((w) => w is NetImage && w.path == '/1-1.png'), findsOneWidget);
    expect(find.byWidgetPredicate((w) => w is NetImage && w.path == '/1-0.png'), findsNothing);
    expect(find.textContaining('6.000', findRichText: true), findsOneWidget);
    expect(find.textContaining('99.500', findRichText: true), findsOneWidget);
    expect(t.getSize(find.byType(ProductCard).first), before);
    final on = t.widget<Semantics>(dot(1, 'لون 1'));
    expect(on.properties.selected, isTrue);
    await t.tap(find.byType(FavoriteButton).first);
    await t.pump();
    expect((library.favorites.single.image, library.favorites.single.price), ('/1-0.png', 5.0));
    // ضغطتان سريعتان: الأخيرة هي اللي تثبت
    await t.tap(dot(1, 'لون 3'));
    await t.tap(dot(1, 'لون 2'));
    await settle(t, 8);
    expect(find.textContaining('7.000', findRichText: true), findsOneWidget);
    await done(t);
  });

  testWidgets('فتح المنتج بعد اختيار لون: صفحته على نفس اللون، و«+الباقي» يفتحه', (t) async {
    HttpOverrides.global = _Http();
    _product = {
      'id': 1,
      'slug': 'p1',
      'name': 'مسكة',
      'price': 5.0,
      'stock': 4,
      'images': [
        for (var i = 0; i < 4; i++) {'url': '/1-$i.png', 'v': 'v$i'},
      ],
      'options': {
        'groups': [
          {
            'name': 'اللون',
            'type': 'c',
            'vals': [
              for (var i = 0; i < 4; i++) {'id': 'v$i', 't': 'لون $i', 'c': _hex[i]},
            ],
          },
        ],
        'variants': [
          for (var i = 0; i < 4; i++)
            {'id': 100 + i, 'key': 'v$i', 'name': 'لون $i', 'price': 5.0 + i, 'old': null, 'stock': 4, 'sku': 'G$i'},
        ],
        'selected': 100,
      },
    };
    await show(t, const Size(393, 1400), ProductGrid(shrink: true, products: [_p(1, 7), _p(2, 0)]));
    await t.tap(dot(1, 'لون 2'));
    await settle(t, 8);
    await t.tap(find.text('مسكة').first);
    await settle(t, 12);
    expect(t.widget<OptionCards>(find.byType(OptionCards)).product.options!.current.id, 102);
    Navigator.of(t.element(find.byType(ProductScreen))).pop();
    await settle(t, 12);
    // ما اختار لوناً: يفتح على المعتاد
    await t.tap(find.text('+3'));
    await settle(t, 12);
    expect(find.byType(ProductScreen), findsOneWidget);
    await done(t);
  });

  testWidgets('البطاقة الضيقة 3 ألوان و«+الباقي»، والعادية لين 5', (t) async {
    Future<void> at(double w, int n, {required int dots, String? more}) async {
      await show(
        t,
        const Size(393, 300),
        Align(
          child: SizedBox(
            width: w,
            child: ColorPick(product: _p(1, n), builder: (_, p) => CardColors(p)),
          ),
        ),
      );
      final found = find.descendant(of: find.byType(CardColors), matching: find.byType(GestureDetector));
      expect(found, findsNWidgets(dots), reason: '$w $n');
      expect(find.textContaining('+'), more == null ? findsNothing : findsOneWidget, reason: '$w $n');
      if (more != null) expect(find.text(more), findsOneWidget);
      // كلها داخل عرض البطاقة، بالترتيب من اليمين
      final box = t.getRect(find.byType(CardColors));
      var x = box.right + 4;
      for (var i = 0; i < dots; i++) {
        final r = t.getRect(found.at(i));
        expect(r.right, lessThanOrEqualTo(x + 0.01), reason: '$w $n $i');
        expect(r.left, greaterThanOrEqualTo(box.left - 0.01), reason: '$w $n $i');
        x = r.left;
      }
    }

    await at(160, 5, dots: 5);
    await at(160, 7, dots: 4, more: '+3');
    await at(90, 4, dots: 4);
    await at(90, 5, dots: 3, more: '+2');
    await at(90, 7, dots: 3, more: '+4');
    await at(300, 2, dots: 2);
    await done(t);
  });

  for (final (size, text, dark, en) in [
    (const Size(320, 9000), 1.0, false, false),
    (const Size(393, 9000), 1.0, true, false),
    (const Size(360, 9000), 2.0, false, true),
    (const Size(820, 9000), 1.0, false, false),
    (const Size(852, 9000), 1.6, true, false),
    (const Size(1280, 9000), 1.0, false, true),
  ]) {
    testWidgets(
      'كل الأشكال على ${size.width.toInt()} بخط $text: الألوان تظهر بدون خروج، واللون المخفّض ما يغيّر الارتفاع',
      (t) async {
        AppColors.dark = dark;
        L.en = en;
        for (final MapEntry(key: name, value: build) in shapes().entries) {
          await show(t, size, build(_mix), text: text);
          expect(t.takeException(), isNull, reason: name);
          final row = find.byWidgetPredicate((w) => w is CardColors && w.p.id == 1);
          expect(row, findsOneWidget, reason: name);
          final root = find.byType(SingleChildScrollView).first;
          final height = t.getSize(find.descendant(of: root, matching: find.byType(Column)).first).height;
          await t.tap(dot(1, 'لون 1'));
          // ينتظر صورة اللون (قراءة ملف حقيقية)
          for (var i = 0; i < 40 && t.widget<CardColors>(row).p.color != 'v1'; i++) {
            await settle(t, 1);
          }
          await settle(t, 2);
          expect(t.takeException(), isNull, reason: '$name بعد الاختيار');
          expect(t.widget<CardColors>(row).p.color, 'v1', reason: name);
          expect(
            t.getSize(find.descendant(of: root, matching: find.byType(Column)).first).height,
            height,
            reason: name,
          );
        }
        await done(t);
      },
    );
  }

  test('شبكة البطاقات: بدون ألوان نفس الشبكة السابقة بالضبط، والصف الذي فيه ألوان أطول وحده', () {
    SliverConstraints on(double w, AxisDirection cross) => SliverConstraints(
      axisDirection: AxisDirection.down,
      growthDirection: GrowthDirection.forward,
      userScrollDirection: ScrollDirection.idle,
      scrollOffset: 0,
      precedingScrollExtent: 0,
      overlap: 0,
      remainingPaintExtent: 800,
      crossAxisExtent: w,
      crossAxisDirection: cross,
      viewportMainAxisExtent: 800,
      remainingCacheExtent: 800,
      cacheOrigin: 0,
    );
    String at(SliverGridLayout l, int i) => l.getGeometryForChildIndex(i).toString();
    for (final (w, cols) in [(300.0, 2), (373.0, 2), (800.0, 4)]) {
      for (final cross in [AxisDirection.left, AxisDirection.right]) {
        final plain = [for (var i = 0; i < 9; i++) _p(i + 1, 0)];
        final mine = CardGrid(columns: cols, products: plain).getLayout(on(w, cross));
        final old = SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: cols,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 0.66,
        ).getLayout(on(w, cross));
        for (var i = 0; i < 9; i++) {
          final a = mine.getGeometryForChildIndex(i), b = old.getGeometryForChildIndex(i);
          expect(a.scrollOffset, closeTo(b.scrollOffset, .01));
          expect(a.crossAxisOffset, closeTo(b.crossAxisOffset, .01));
          expect(a.mainAxisExtent, closeTo(b.mainAxisExtent, .01));
          expect(a.crossAxisExtent, closeTo(b.crossAxisExtent, .01));
        }
        expect(mine.computeMaxScrollOffset(9), closeTo(old.computeMaxScrollOffset(9), .01));
        // الصف الثاني فقط فيه ألوان
        plain[cols] = _p(99, 3);
        final l = CardGrid(columns: cols, products: plain).getLayout(on(w, cross));
        expect(at(l, 0), at(mine, 0));
        final h = mine.getGeometryForChildIndex(0).mainAxisExtent;
        expect(l.getGeometryForChildIndex(cols).mainAxisExtent, closeTo(h + CardColors.extra, .01));
        expect(l.computeMaxScrollOffset(9), closeTo(mine.computeMaxScrollOffset(9) + CardColors.extra, .01));
        for (var i = 0; i < 9; i++) {
          final g = l.getGeometryForChildIndex(i);
          for (final y in [g.scrollOffset, g.scrollOffset + g.mainAxisExtent - 1]) {
            expect(l.getMinChildIndexForScrollOffset(y), lessThanOrEqualTo(i));
            expect(l.getMaxChildIndexForScrollOffset(y), greaterThanOrEqualTo(i));
          }
        }
      }
    }
    expect(
      CardGrid(columns: 2, products: const []).getLayout(on(300, AxisDirection.left)).computeMaxScrollOffset(0),
      0,
    );
  });
}

Widget _style(int v, Widget child) {
  CardDesigns.style.value = v;
  // ارتفاعها ثابت من قبل ولا تتسع للخط المكبّر مع الخصم (بألوان وبدونها): تُفحص بالخط العادي
  return MediaQuery.withNoTextScaling(child: child);
}
