import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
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
import 'package:topad/screens/cart_screen.dart';
import 'package:topad/screens/product_screen.dart';
import 'package:topad/widgets/bundle_box.dart';
import 'package:topad/widgets/card_designs.dart';
import 'package:topad/widgets/cart_popup.dart';
import 'package:topad/widgets/common.dart';
import 'package:topad/widgets/option_cards.dart';
import 'package:topad/widgets/order_extras.dart';

/// خيارات المنتج (1.0.27): اللون والرام في صفحة المنتج والسلة والقوائم، بخادم وهمي.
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

const _names = ['أسود', 'برتقالي', 'أصفر', 'أحمر', 'تيتانيوم صحراوي', 'أبيض', 'أزرق داكن', 'وردي', 'بنفسجي'];
const _hex = ['#111111', '#f58220', '#f7ca2e', '#d3302f', '#bfa48f', '#ffffff', '#1b2a4a', '#f4c6d0', '#5b3d8a'];

/// منتج بـ[n] ألوان: السعر والكمية لكل لون
Map<String, dynamic> _colors(int n, {double Function(int)? price, int Function(int)? stock, bool preorder = false}) {
  final p = [for (var i = 0; i < n; i++) price?.call(i) ?? 5.0], s = [for (var i = 0; i < n; i++) stock?.call(i) ?? 4];
  return {
    'id': 7,
    'slug': 'grip',
    'name': 'مسكة جوال',
    'name_en': 'Phone Grip',
    'sku': 'G-0',
    'price': p[0],
    'stock': s[0],
    'preorder': preorder,
    'images': [
      {'url': '/all.png'},
      for (var i = 0; i < n; i++)
        for (final x in ['a', 'b']) {'url': '/$i$x.png', 'v': 'v$i'},
    ],
    'options': {
      'groups': [
        {
          'name': 'اللون',
          'type': 'c',
          'vals': [
            for (var i = 0; i < n; i++) {'id': 'v$i', 't': _names[i], 'c': _hex[i]},
          ],
        },
      ],
      'variants': [
        for (var i = 0; i < n; i++)
          {'id': 100 + i, 'key': 'v$i', 'name': _names[i], 'price': p[i], 'old': null, 'stock': s[i], 'sku': 'G-$i'},
      ],
      'selected': 100,
    },
  };
}

/// لون + رام، وتركيبة (برتقالي/16) غير موجودة
Map<String, dynamic> _phone() {
  final j = _colors(2);
  final o = j['options'] as Map<String, dynamic>;
  (o['groups'] as List).add({
    'name': 'الرام',
    'type': 't',
    'vals': [
      {'id': 'v11', 't': '12 رام'},
      {'id': 'v12', 't': '16 رام'},
    ],
  });
  Map<String, Object?> v(int id, String key, String name, double price, int stock) => {
    'id': id,
    'key': key,
    'name': name,
    'price': price,
    'old': null,
    'stock': stock,
    'sku': 'P-$id',
  };
  o['variants'] = [
    v(1, 'v0-v11', 'أسود / 12 رام', 289, 3),
    v(2, 'v0-v12', 'أسود / 16 رام', 310, 0),
    v(3, 'v1-v11', 'برتقالي / 12 رام', 289, 2),
  ];
  o['selected'] = 1;
  return j;
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await Api.instance.init();
    // الخط الحقيقي: خط الاختبارات أعرض من الواقع
    for (final (family, file) in [('IBMPlexSansArabic', 'IBMPlexSansArabic'), ('Cairo', 'Cairo')]) {
      final l = FontLoader(family);
      for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
        l.addFont(rootBundle.load('assets/fonts/$file-$w.ttf'));
      }
      await l.load();
    }
    final temp = Directory.systemTemp.createTempSync('po').path;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => temp,
    );
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() {
    L.en = false;
    AppColors.dark = false;
    ProductDesigns.style.value = 0;
    HttpOverrides.global = null;
  });

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 6; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 8)));
      await t.pump(const Duration(milliseconds: 80));
    }
  }

  /// صور ملونة جاهزة في الذاكرة بدل الشبكة
  Future<void> photos(WidgetTester t, Iterable<String> urls) => t.runAsync(() async {
    for (final (i, u) in urls.indexed) {
      final rec = ui.PictureRecorder();
      final n = int.tryParse(u.split('/').last.substring(0, 1));
      Canvas(rec)
        ..drawColor(Colors.white, BlendMode.src)
        ..drawCircle(
          const Offset(50, 50),
          36,
          Paint()..color = n == null ? Colors.teal : Color(0xFF000000 | int.parse(_hex[n].substring(1), radix: 16)),
        );
      final image = await rec.endRecording().toImage(100, 100);
      for (final size in [null, NetImage.card, NetImage.thumb]) {
        final key = await photoOf(Api.img(u), size).obtainKey(ImageConfiguration.empty);
        PaintingBinding.instance.imageCache.putIfAbsent(
          key,
          () => OneFrameImageStreamCompleter(SynchronousFuture(ImageInfo(image: image.clone(), debugLabel: '$i'))),
        );
      }
    }
  });

  late Cart cart;
  Future<void> pump(WidgetTester t, Widget home, {Size size = const Size(393, 852), double scale = 1}) async {
    HttpOverrides.global = _Http();
    t.view
      ..physicalSize = size
      ..devicePixelRatio = 1
      ..padding = const FakeViewPadding(top: 47, bottom: 34)
      ..viewPadding = const FakeViewPadding(top: 47, bottom: 34);
    addTearDown(t.view.reset);
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: cart),
          ChangeNotifierProvider(create: (_) => Library()),
          ChangeNotifierProvider(create: (_) => Auth()),
        ],
        child: RepaintBoundary(
          key: const ValueKey('shot'),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildTheme(),
            builder: (context, app) => MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
              child: Directionality(textDirection: L.en ? TextDirection.ltr : TextDirection.rtl, child: app!),
            ),
            home: home,
          ),
        ),
      ),
    );
    await settle(t);
  }

  Future<void> open(
    WidgetTester t,
    Map<String, dynamic> p, {
    Size size = const Size(393, 852),
    double scale = 1,
  }) async {
    _product = p;
    cart = Cart();
    PaintingBinding.instance.imageCache.maximumSize = 5000;
    await photos(t, [for (final i in toList(p['images'])) toS(i['url'])]);
    await pump(
      t,
      const ProductScreen(slug: 'grip'),
      size: size,
      scale: scale,
    );
  }

  Finder card(String name) => find.ancestor(
    of: find.descendant(
      of: find.byType(OptionCards, skipOffstage: false),
      matching: find.text(name, skipOffstage: false),
      skipOffstage: false,
    ),
    matching: find.byType(GestureDetector, skipOffstage: false),
  );
  Future<void> pick(WidgetTester t, String name) async {
    unawaited(Scrollable.ensureVisible(t.element(card(name).first), alignment: 0.5));
    await settle(t);
    await t.tap(card(name).first);
    await settle(t);
  }

  Finder inCards(Finder f) =>
      find.descendant(of: find.byType(OptionCards, skipOffstage: false), matching: f, skipOffstage: false);

  test('قراءة الخيارات: التبديل، والتركيبة الناقصة، والسعر المختلف، وصور كل لون', () {
    final p = ProductDetail.fromJson(_phone());
    final o = p.options!;
    expect([o.varies(0), o.varies(1)], [false, true]);
    expect(o.at(1, 'v12').id, 2);
    expect(p.images, ['/0a.png', '/0b.png', '/all.png']);
    final orange = p.choose(3);
    expect([orange.price, orange.stock, orange.sku], [289, 2, 'P-3']);
    expect(orange.images, ['/1a.png', '/1b.png', '/all.png']);
    expect(orange.options!.exact(1, 'v12'), isNull);
    expect(orange.options!.at(1, 'v12').id, 2); // أول خيار فيه 16 رام
    expect(orange.toCart().name, 'مسكة جوال — برتقالي / 12 رام');
    expect([orange.toProduct().name, orange.toProduct().variantId], ['مسكة جوال', null]);
    expect(orange.toProduct().image, '/0a.png'); // المفضلة بصورة المنتج نفسه
    // منتج عادي، وخيارات خربانة
    expect(ProductDetail.fromJson({'id': 1, 'price': 2}).options, isNull);
    expect(
      ProductDetail.fromJson({
        ..._phone(),
        'options': {'groups': <Object>[], 'variants': <Object>[]},
      }).options,
      isNull,
    );
    expect(ProductDetail.fromJson({..._phone(), 'options': null}).images.length, 5);
  });

  test('لون الإطار مثل المتجر: الأبيض يغمق على الفاتح والأسود يفتح على الليلي', () {
    int hex(String c, {required bool dark}) =>
        OptionValue.fromJson({'id': 'v', 't': '', 'c': c}).edge(dark: dark).toARGB32();
    expect(hex('#ffffff', dark: false), 0xFF9E9E9E);
    expect(hex('#ffffff', dark: true), 0xFFFFFFFF);
    expect(hex('#111111', dark: true), 0xFF888888);
    expect(hex('#f58220', dark: false), 0xFFF58220);
    expect(hex('خطأ', dark: false), 0xFF888888);
  });

  test('السلة: كل لون سطر لوحده برقمه، ويبقى بعد إغلاق التطبيق، وملاحظات الخادم على سطرها', () async {
    final p = ProductDetail.fromJson(_colors(3));
    final c = Cart()
      ..add(p.toCart(), 1)
      ..add(p.choose(101).toCart(), 2)
      ..add(p.choose(101).toCart(), 1);
    expect(c.items.map((i) => [i.key, i.qty]), [
      ['db-7-100', 1],
      ['db-7-101', 3],
    ]);
    expect(c.qtyOf(7), 4);
    c.setQty('db-7-101', 2);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    final again = Cart();
    await again.load();
    expect(again.items.map((i) => [i.key, i.qty, i.name, i.image]).last, [
      'db-7-101',
      2,
      'مسكة جوال — برتقالي',
      '/1a.png',
    ]);
    again.applyIssues([
      {'id': 'db-7-100', 'type': 'unavailable'},
      {'id': 'db-7-101', 'type': 'price_changed', 'price': 9},
    ]);
    expect(again.items.map((i) => [i.key, i.price]), [
      ['db-7-101', 9.0],
    ]);
    again.remove('db-7-101');
    expect(again.isEmpty, isTrue);
  });

  testWidgets('الاختيار يغيّر الصور والسعر والتوفر والرمز بدون فتح الصفحة من جديد، والسلة تأخذ اللون', (t) async {
    for (final style in [0, 1, 2, 3]) {
      ProductDesigns.style.value = style;
      await open(t, _colors(5, price: (i) => i == 1 ? 6.5 : 5, stock: (i) => i == 2 ? 0 : 4));
      String first() => t
          .widgetList<NetImage>(find.descendant(of: find.byType(PageView), matching: find.byType(NetImage)))
          .first
          .path!;
      expect(first(), '/0a.png', reason: '$style');
      expect(inCards(find.text('متوفر')), findsNWidgets(4));
      expect(inCards(find.text('غير متوفر')), findsOneWidget);
      expect(inCards(find.textContaining('6.500')), findsOneWidget);
      // صورة ثانية ثم لون آخر: يرجع لأول صورة
      t.widget<PageView>(find.byType(PageView)).controller!.jumpToPage(1);
      await settle(t);
      await pick(t, 'برتقالي');
      expect(first(), '/1a.png', reason: '$style');
      expect(inCards(find.text('اللون: برتقالي')), findsOneWidget);
      expect(
        find.text('G-1', findRichText: true, skipOffstage: false).evaluate().length +
            find.textContaining('G-1', skipOffstage: false).evaluate().length,
        greaterThan(0),
      );
      await t.tap(find.text('أضف للسلة').last);
      await settle(t);
      expect(cart.items.map((i) => [i.key, i.price, i.image]), [
        ['db-7-101', 6.5, '/1a.png'],
      ]);
      await t.pump(const Duration(seconds: 7)); // نافذة السلة تختفي
      await settle(t);
      // لون نافد: الزر معطّل وليس «أعلمني»
      await pick(t, 'أصفر');
      expect(find.text('أعلمني عند التوفر'), findsNothing);
      expect(find.text('أضف للسلة'), findsNothing);
      await t.tap(find.text('غير متوفر').last, warnIfMissed: false);
      await settle(t);
      expect(cart.count, 1);
      expect(t.takeException(), isNull);
    }
  });

  testWidgets('السعر داخل البطاقة فقط إذا يختلف، والحجز المسبق، وكل الألوان نافدة', (t) async {
    await open(t, _phone());
    expect(inCards(find.textContaining('289.000')), findsOneWidget); // بطاقة 12 رام فقط، والألوان نفس السعر
    expect(inCards(find.textContaining('310.000')), findsOneWidget);
    await open(t, _colors(2, stock: (i) => i == 0 ? 3 : 0, preorder: true));
    expect(inCards(find.text('حجز مسبق')), findsOneWidget);
    await pick(t, 'برتقالي');
    expect(find.text('احجز الآن'), findsOneWidget);
    await open(t, _colors(2, stock: (_) => 0));
    expect(find.text('أعلمني عند التوفر'), findsOneWidget);
  });

  testWidgets('كل المقاسات والأشكال: بدون خروج عن الشاشة، و4 ألوان تنسحب والمختار يجي في الوسط', (t) async {
    for (final style in [0, 1, 2, 3]) {
      ProductDesigns.style.value = style;
      for (final (size, scale) in [
        (const Size(320, 640), 1.0),
        (const Size(393, 852), 1.6),
        (const Size(852, 393), 1.0),
        (const Size(820, 1180), 1.0),
        (const Size(1366, 1024), 1.0),
      ]) {
        for (final n in [2, 3, 4, 9]) {
          AppColors.dark = n.isOdd;
          L.en = n == 4;
          await open(
            t,
            _colors(n, price: (i) => i == 1 ? 125.75 : 5),
            size: size,
            scale: scale,
          );
          expect(t.takeException(), isNull, reason: '$style $size $n');
          final boxes = inCards(
            find.byWidgetPredicate((w) => w.runtimeType.toString() == '_ColorCard', skipOffstage: false),
          );
          expect(boxes, findsNWidgets(n), reason: '$style $size $n');
          expect({for (final e in boxes.evaluate()) (e.renderObject! as RenderBox).size.height.round()}.length, 1);
          final area = t.getRect(find.byType(OptionCards, skipOffstage: false));
          final last = t.getRect(boxes.last);
          if (n < 4) {
            expect(last.left >= area.left - 0.5 && last.right <= area.right + 0.5, isTrue, reason: '$style $size $n');
          } else if (n == 4 && size.width > 800) {
            // تكفي المكان: تبدأ من أول السطر وليس وسطه (إنجليزي)
            expect(t.getRect(boxes.first).left <= area.left + 1, isTrue, reason: '$style $size');
          } else if (n == 9 && size.width < 500) {
            expect(last.left < area.left, isTrue);
            await pick(t, 'تيتانيوم صحراوي');
            expect((t.getCenter(boxes.at(4)).dx - area.center.dx).abs() < 2, isTrue, reason: '$style $size');
            expect(t.takeException(), isNull);
          }
        }
      }
    }
  });

  testWidgets('بطاقة في القوائم: منتج له خيارات يفتح صفحته بدل الإضافة للسلة', (t) async {
    _product = _colors(3);
    cart = Cart();
    final p = Product.fromJson({'id': 7, 'slug': 'grip', 'name': 'مسكة', 'price': 5, 'stock': 2, 'options': true});
    expect(Product.fromJson(p.toJson()).options, isTrue); // محفوظة في المفضلة
    await pump(
      t,
      Scaffold(
        body: Builder(
          builder: (c) => TextButton(onPressed: () => addFromCard(c, p), child: const Text('زر')),
        ),
      ),
    );
    await t.tap(find.text('زر'));
    await settle(t);
    expect(cart.isEmpty, isTrue);
    expect(find.byType(ProductScreen), findsOneWidget);
  });

  testWidgets('4 ألوان أو أكثر: يظهر 3 ونص في الجوال حتى يبان أن فيه ألواناً ثانية', (t) async {
    for (final w in [320.0, 360.0, 393.0, 430.0]) {
      for (final n in [4, 5]) {
        ProductDesigns.style.value = 0;
        await open(t, _colors(n), size: Size(w, 852));
        final boxes = inCards(
          find.byWidgetPredicate((x) => x.runtimeType.toString() == '_ColorCard', skipOffstage: false),
        );
        final first = t.getRect(boxes.first), half = t.getRect(boxes.at(3));
        expect(w - first.right, closeTo(7, 0.6), reason: '$w $n');
        expect(half.right / half.width, closeTo(0.5, 0.02), reason: '$w $n');
        unawaited(Scrollable.ensureVisible(t.element(boxes.first), alignment: 0.5));
        await settle(t);
        await t.dragFrom(Offset(w / 2, t.getCenter(boxes.first).dy), const Offset(600, 0));
        for (var i = 0; i < 60; i++) {
          await t.pump(const Duration(milliseconds: 50)); // لين يهدأ ارتداد آخر السطر
        }
        expect(t.getRect(boxes.last).left, closeTo(7, 0.6), reason: '$w $n');
        expect(t.takeException(), isNull);
      }
    }
  });

  testWidgets('إنجليزي بخط كبير، ولف الجهاز يرجّع المختار في الوسط', (t) async {
    L.en = true;
    for (final (w, scale) in [(393.0, 1.6), (360.0, 1.6), (320.0, 1.15)]) {
      for (final n in [3, 5]) {
        await open(
          t,
          _colors(n, price: (i) => 5.0 + i),
          size: Size(w, 852),
          scale: scale,
        );
        expect(t.takeException(), isNull, reason: '$w $scale $n');
      }
    }
    L.en = false;
    await open(t, _colors(9));
    await pick(t, 'بنفسجي');
    for (final size in [const Size(852, 393), const Size(393, 852)]) {
      t.view.physicalSize = size;
      await settle(t);
    }
    final area = t.getRect(find.byType(OptionCards, skipOffstage: false));
    final last = t.getRect(card('بنفسجي').first);
    // السطر يوصل لحافة الشاشة: 16 أوسع من المحتوى في كل جهة
    expect(last.left >= area.left - 16 && last.right <= area.right + 16, isTrue);
  });

  test('منتج في المفضلة صار له خيارات: يتحدث أول ما تنفتح صفحته', () {
    Product p(bool o) => Product(id: 7, slug: 'g', name: 'م', price: 5, stock: 2, image: '', options: o);
    final l = Library()
      ..toggleFavorite(p(false))
      ..viewed(p(false))
      ..viewed(p(true));
    expect([l.favorites.first.options, l.recent.first.options], [true, true]);
  });

  testWidgets('كمّل جهازك: منتج له خيارات تنفتح صفحته، والعادي ينضاف، حتى لو لون منه في السلة', (t) async {
    _product = _colors(3);
    cart = Cart()..add(ProductDetail.fromJson(_colors(3)).choose(101).toCart(), 1);
    Map<String, Object> item(int id, bool o) => {
      'id': id,
      'slug': 'grip',
      'name': 'كمالية $id',
      'price': 5,
      'stock': 9,
      'options': o,
    };
    await pump(
      t,
      Scaffold(
        body: ListView(
          children: [
            BundleBox(
              section: {
                'title': 'كمّل جهازك',
                'main': {'id': 50, 'slug': 'm', 'name': 'جهاز', 'price': 100, 'stock': 3},
                'items': [item(7, true), item(8, false)],
              },
            ),
          ],
        ),
      ),
    );
    await t.tap(find.byType(AmazonButton).last);
    await settle(t);
    expect(cart.items.map((i) => i.key), containsAll(['db-7-101', 'db-8']));
    expect(cart.qtyOf(7), 1);
    expect(find.byType(ProductScreen), findsOneWidget);
  });

  testWidgets('السلة ونافذة الإضافة: اللون والرام يظهران كاملين مع اسم طويل', (t) async {
    final j = _phone()
      ..['name'] = 'سامسونج جالكسي اس 25 الترا 5G ذاكرة 256 جيجابايت مع شاحن أصلي وكفر حماية Galaxy S25 Ultra';
    final item = ProductDetail.fromJson(j).choose(3).toCart();
    for (final w in [320.0, 393.0]) {
      cart = Cart()..add(item, 1);
      await pump(t, const CartScreen(), size: Size(w, 852));
      CartPopup.show(t.element(find.byType(CartScreen)), product: item);
      await settle(t);
      final names = find.textContaining('برتقالي / 12 رام');
      expect(names, findsNWidgets(2));
      for (final e in names.evaluate()) {
        final r = find.descendant(of: find.byWidget(e.widget), matching: find.byType(RichText));
        expect(t.renderObject<RenderParagraph>(r).didExceedMaxLines, isFalse, reason: '$w');
      }
      expect(t.takeException(), isNull);
      await t.pump(const Duration(seconds: 7));
      await settle(t);
    }
  });

  testWidgets('اطلب مرة ثانية: نفس اللون الذي اشتراه', (t) async {
    _product = _colors(3);
    cart = Cart();
    await pump(
      t,
      const Scaffold(
        body: ReorderButton(
          items: [
            {'slug': 'grip', 'name': 'مسكة', 'variant': 'أصفر', 'qty': 2},
          ],
        ),
      ),
    );
    await t.tap(find.byType(ReorderButton));
    await settle(t);
    expect(cart.items.map((i) => [i.key, i.qty]), [
      ['db-7-102', 2],
    ]);
    expect(orderItemName({'name': 'مسكة', 'variant': 'أصفر'}), 'مسكة — أصفر');
    expect(orderItemName({'name': 'مسكة', 'variant': null}), 'مسكة');
  });
}
