import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:topad/core/api.dart';
import 'package:topad/core/auth.dart';
import 'package:topad/core/cart.dart';
import 'package:topad/core/library.dart';
import 'package:topad/core/models.dart';
import 'package:topad/core/theme.dart';
import 'package:topad/screens/home_screen.dart';
import 'package:topad/screens/product_screen.dart';
import 'package:topad/widgets/app_gate.dart';
import 'package:topad/widgets/bottom_bar.dart';
import 'package:topad/widgets/common.dart';
import 'package:topad/widgets/home_slider.dart';
import 'package:topad/widgets/product_views.dart';
import 'package:topad/widgets/product_week.dart';
import 'package:topad/widgets/reviews.dart';
import 'package:topad/widgets/ship_bar.dart';
import 'package:topad/widgets/super_product.dart';

/// إصلاحات الرئيسية وصفحة المنتج بعد 1.0.31: الاتصال، والحركات المخفية، والآيباد بالعرض، والجوال بالعرض.
Object Function(String path) _answer = (_) => <String, Object>{};

class _Http extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _Client();
}

class _Client implements HttpClient {
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async => _Request(jsonEncode(_answer(url.path)));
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

const _pics = ['a', 'b', 'c', 'd'];

Map<String, dynamic> _json(int i) => {
  'id': i,
  'slug': 'p$i',
  'name': 'منتج رقم $i',
  'price': 10.0 + i,
  'stock': 5,
  'image': 'https://x.test/$i-a.webp',
  'images': [for (final k in _pics) 'https://x.test/$i-$k.webp'],
};

final _phone = {
  ..._json(7),
  'name': 'هاتف ريد ماجيك 10 برو',
  'name_en': 'RedMagic 10 Pro',
  'sku': 'RM10PRO',
  'price': 289.0,
  'images': [
    for (final k in _pics) {'url': 'https://x.test/7-$k.webp'},
  ],
  'reviews_enabled': true,
  'rating': {'average': 4.5, 'count': 2},
  'highlights': [for (var i = 0; i < 20; i++) 'ميزة $i'],
  'description': '<p>وصف المنتج</p>',
  'warranty_months': 12,
  'brand': {'name': 'ريد ماجيك', 'slug': 'rm', 'logo': null, 'count': 9},
  'options': {
    'groups': [
      {
        'name': 'اللون',
        'type': 'c',
        'vals': [
          {'id': 'v0', 't': 'أسود', 'c': '#111111'},
          {'id': 'v1', 't': 'برتقالي', 'c': '#f58220'},
        ],
      },
      {
        'name': 'الرام',
        'type': 't',
        'vals': [
          {'id': 'r0', 't': '12 رام'},
          {'id': 'r1', 't': '16 رام'},
        ],
      },
    ],
    'variants': [
      for (final (i, k) in const ['v0-r0', 'v0-r1', 'v1-r0', 'v1-r1'].indexed)
        {'id': i + 1, 'key': k, 'name': k, 'price': 289.0 + i, 'old': null, 'stock': 5, 'sku': 'P-$i'},
    ],
    'selected': 1,
  },
};

Object _product(String path) => path.endsWith('/blocks')
    ? {
        'blocks': [
          {
            'title': 'يشترون أيضاً',
            'products': [for (var i = 20; i < 26; i++) _json(i)],
          },
        ],
      }
    : path.contains('/products/')
    ? {'product': _phone}
    : <String, Object>{};

/// كم مرة انبنى كل نوع أثناء [run]
Future<Map<String, int>> _builds(Future<void> Function() run) async {
  final n = <String, int>{};
  debugOnRebuildDirtyWidget = (e, _) => n.update('${e.widget.runtimeType}', (v) => v + 1, ifAbsent: () => 1);
  try {
    await run();
  } finally {
    debugOnRebuildDirtyWidget = null;
  }
  return n;
}

Future<void> _settle(WidgetTester t, [int n = 8]) async {
  for (var i = 0; i < n; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
    await t.pump(const Duration(milliseconds: 200));
  }
}

Future<void>? _ready; // مرة واحدة لكل الملف

bool _asked(String id) => imageCache.statusForKey(CachedNetworkImageProvider('https://x.test/$id.webp')).tracked;

void main() {
  final nav = GlobalKey<NavigatorState>();

  setUpAll(() async {
    final font = FontLoader('Cairo');
    for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      font.addFont(File('assets/fonts/Cairo-$w.ttf').readAsBytes().then(ByteData.sublistView));
    }
    await font.load();
    final temp = Directory.systemTemp.createTempSync('hp').path;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => temp,
    );
  });
  tearDown(() {
    AppColors.dark = false;
    ProductDesigns.style.value = 0;
  });

  void screen(WidgetTester t, Size s) {
    final tall = s.height > s.width;
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = s
      ..padding = FakeViewPadding(top: tall ? 47 : 24, bottom: 20)
      ..viewPadding = FakeViewPadding(top: tall ? 47 : 24, bottom: 20);
  }

  Future<void> open(
    WidgetTester t,
    Widget home, {
    Size size = const Size(393, 852),
    bool still = false,
    Object Function(String path)? answer,
  }) async {
    SharedPreferences.setMockInitialValues({});
    final old = HttpOverrides.current;
    HttpOverrides.global = _Http();
    _answer = answer ?? (_) => <String, Object>{};
    imageCache
      ..clear()
      ..clearLiveImages();
    screen(t, size);
    addTearDown(() {
      t.view.reset();
      HttpOverrides.global = old;
      NavAutoHide.show();
      imageCache.clear();
    });
    await t.runAsync(() => _ready ??= Api.instance.init());
    await t.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => Cart()),
          ChangeNotifierProvider(create: (_) => Auth()),
          ChangeNotifierProvider(create: (_) => Library()),
        ],
        child: MaterialApp(
          navigatorKey: nav,
          theme: buildTheme(),
          builder: (context, app) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: still),
            child: Directionality(textDirection: TextDirection.rtl, child: app!),
          ),
          home: home,
        ),
      ),
    );
    await t.pump();
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 6));
  }

  /// تبويبات الشريط السفلي: المخفي يبقى حياً داخل IndexedStack
  Widget tabs(ValueNotifier<int> tab, Widget child) => Scaffold(
    body: ValueListenableBuilder<int>(
      valueListenable: tab,
      child: ListView(children: [child]),
      builder: (_, i, child) => IndexedStack(index: i, children: [child!, const SizedBox.expand()]),
    ),
  );

  Future<void> seconds(WidgetTester t, int n) async {
    for (var i = 0; i < n; i++) {
      await t.pump(const Duration(seconds: 1));
    }
  }

  group('الرئيسية والاتصال', () {
    final home = {
      'hero': {'enabled': true, 'title': 'أهلاً', 'image': 'https://x.test/hero.webp'},
      'sections': [
        {'type': 'hero', 'id': 1},
      ],
    };

    testWidgets('فشل العلامات وحدها لا يوقف الصفحة، وصورة البنر محفوظة في الجهاز', (t) async {
      await open(
        t,
        const HomeScreen(),
        answer: (p) => p.endsWith('/brands')
            ? throw const SocketException('x')
            : p.endsWith('/home')
            ? home
            : <String, Object>{},
      );
      await _settle(t);
      expect(find.byType(ErrorView), findsNothing);
      expect(find.text('أهلاً'), findsOneWidget);
      final box = t.widgetList<Container>(find.ancestor(of: find.text('أهلاً'), matching: find.byType(Container)));
      final image = box.map((c) => (c.decoration as BoxDecoration?)?.image).nonNulls.single;
      expect(image.image, photoOf('https://x.test/hero.webp'));
      await close(t);
    });

    testWidgets('رجوع الاتصال يبلّغ الصفحات مرة واحدة، والفتح العادي لا يبلّغ', (t) async {
      var fails = 0;
      Object answer(String path) =>
          path.endsWith('/settings/public') && fails-- > 0 ? throw const SocketException('x') : <String, Object>{};
      final before = connectionBack.value;
      await open(t, const AppGate(child: Scaffold()), answer: answer);
      await _settle(t, 10);
      expect(connectionBack.value, before);
      await close(t);

      fails = 1;
      await open(t, const AppGate(child: Scaffold()), answer: answer);
      await _settle(t, 2);
      expect(find.text('لا يوجد اتصال بالإنترنت'), findsOneWidget);
      expect(connectionBack.value, before);
      await _settle(t, 10);
      expect(find.text('لا يوجد اتصال بالإنترنت'), findsNothing);
      expect(connectionBack.value, before + 1);
      await close(t);
    });
  });

  testWidgets('القائمة المرقمة: صور المربعات الصغيرة بحجم البطاقة، والصورة الكبيرة تبقى كاملة', (t) async {
    final products = [for (var i = 1; i < 4; i++) Product.fromJson(_json(i))];
    List<int?> sizes() => [for (final w in t.widgetList<NetImage>(find.byType(NetImage))) w.decode];
    await open(
      t,
      Scaffold(
        body: ListView(
          children: [ProductViews(view: 'list', products: products)],
        ),
      ),
    );
    expect(sizes(), everyElement(NetImage.card));
    expect(sizes(), hasLength(3));
    await open(
      t,
      Scaffold(
        body: ListView(
          children: [ProductViews(view: 'spot', products: products)],
        ),
      ),
    );
    expect(sizes(), contains(NetImage.full));
    await close(t);
  });

  for (final v in [1, 2, 3]) {
    testWidgets('الشكل $v: تقليب الصور والشريط العلوي لا يعيدان بناء الصفحة، والتالية جاهزة', (t) async {
      ProductDesigns.style.value = v;
      await open(t, const ProductScreen(slug: 'p7'), answer: _product);
      await _settle(t);
      expect(find.byType(ReviewsSection, skipOffstage: false), findsOneWidget);
      expect(_asked('7-b'), isTrue);
      expect(_asked('7-c'), isFalse);
      if (v > 1) {
        // المصغّرة بحجم صغير في الذاكرة
        final thumbs = t.widgetList<NetImage>(find.byType(NetImage)).where((w) => w.decode == NetImage.thumb);
        expect(thumbs.length, greaterThanOrEqualTo(4));
      }
      void still(Map<String, int> n) {
        for (final k in ['ReviewsSection', 'ProductBlockItems', '_StripItem', 'ProductCard', 'ProductScreen']) {
          expect(n[k], isNull, reason: '$k: $n');
        }
      }

      final cur = find.bySemanticsLabel('صورة 2');
      if (v == 1) expect(cur, findsNothing);
      still(
        await _builds(() async {
          await t.fling(find.byType(PageView).first, const Offset(300, 0), 1500);
          await seconds(t, 2);
          expect(_asked('7-c'), isTrue); // التالية تتحمل قبل ما توصلها
          await _settle(t, 4);
        }),
      );
      expect(t.widget<PageView>(find.byType(PageView).first).controller!.page, 1);
      if (v == 1) expect(cur, findsOneWidget);
      if (v == 2) expect(t.getSemantics(cur).flagsCollection.isSelected.toString(), contains('rue'));
      if (v == 3) expect(find.text('2 / 4'), findsOneWidget);

      final title = find.descendant(of: find.byType(Scaffold), matching: find.byKey(const ValueKey('bar')));
      expect(title, findsNothing);
      if (v == 3) {
        // أزرار البطاقة تختفي أولاً فيظهر الشريط السفلي، ثم يُقاس الشريط العلوي وحده
        await _settle(t, 1);
      }
      final n = await _builds(() async {
        await t.drag(find.byType(ListView).first, const Offset(0, -420));
        await _settle(t, 3);
      });
      expect(title, findsOneWidget);
      if (v < 3) still(n);
      expect(t.takeException(), isNull);
      await close(t);
    });
  }

  group('تبويب مخفي', () {
    testWidgets('السلايدر وشريط الشحن يقفان ويكملان عند الرجوع', (t) async {
      final tab = ValueNotifier(0);
      final slider = HomeSlider.maybe({
        'interval': 3,
        'slides': [
          for (var i = 0; i < 3; i++)
            {
              'image': {'mobile': 'https://x.test/s$i.webp'},
            },
        ],
      })!;
      await open(t, tabs(tab, Column(children: [slider, const ShipBar()])));
      double page() => t.widget<PageView>(find.byType(PageView, skipOffstage: false)).controller!.page!;
      Key bar() => t
          .widget<AnimatedSwitcher>(
            find.descendant(
              of: find.byType(ShipBar, skipOffstage: false),
              matching: find.byType(AnimatedSwitcher, skipOffstage: false),
            ),
          )
          .child!
          .key!;
      final (p0, b0) = (page(), bar());
      await seconds(t, 5);
      expect(page(), greaterThan(p0));
      expect(bar(), isNot(b0));

      tab.value = 1;
      await t.pump();
      await seconds(t, 1);
      final (p1, b1) = (page(), bar());
      await seconds(t, 7);
      expect(page(), p1);
      expect(bar(), b1);
      tab.value = 0;
      await seconds(t, 5);
      expect(page(), greaterThan(p1));
      expect(bar(), isNot(b1));
      await close(t);
    });

    testWidgets('منتج الأسبوع: العدّاد وحده ينبني كل ثانية، ويقف وهو مخفي، والمؤقت ينتهي مع العرض', (t) async {
      final tab = ValueNotifier(0);
      Map<String, dynamic> week(Duration left) => {
        'title': 'منتج الأسبوع',
        'ends_at': DateTime.now().add(left).toIso8601String(),
        'product': _json(1),
        'products': [_json(1), _json(2)],
      };
      await open(t, tabs(tab, ProductWeekCard.maybe(week(const Duration(hours: 5)))!));
      var n = await _builds(() => seconds(t, 3));
      expect(n['_Countdown'] ?? n['ValueListenableBuilder<Duration>'], 3, reason: '$n');
      expect(n['ProductWeekCard'], isNull);
      expect(n['_WeekItem'], isNull);
      tab.value = 1;
      await t.pump();
      n = await _builds(() => seconds(t, 3));
      expect(n['ValueListenableBuilder<Duration>'], isNull, reason: '$n');
      await close(t);

      // انتهى العرض والصفحة مفتوحة
      await open(t, tabs(ValueNotifier(0), ProductWeekCard.maybe(week(const Duration(milliseconds: 150)))!));
      expect(find.text('منتج الأسبوع'), findsOneWidget);
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      await seconds(t, 2);
      expect(find.text('منتج الأسبوع'), findsNothing);
      n = await _builds(() => seconds(t, 3));
      expect(n, isEmpty);
      expect(t.takeException(), isNull);
      await close(t);
    });
  });

  group('المنتج الخارق: النبض', () {
    Widget page() => Scaffold(
      body: ListView(
        scrollCacheExtent: const ScrollCacheExtent.pixels(50000),
        children: [
          const SizedBox(height: 1500),
          SuperProductView(
            data: const {
              'blocks': [
                {'type': 'video', 'url': 'https://x.test/v.mp4'},
                {
                  'type': 'hotspots',
                  'image': '',
                  'points': [
                    {'x': 50, 'y': 50, 'title': 'نقطة'},
                  ],
                },
              ],
            },
          ),
          const SizedBox(height: 3000),
        ],
      ),
    );

    testWidgets('يشتغل وهو ظاهر فقط', (t) async {
      await open(t, page());
      await seconds(t, 1);
      expect(t.binding.transientCallbackCount, 0);
      final pos = t.state<ScrollableState>(find.byType(Scrollable).first).position;
      pos.jumpTo(1200);
      await seconds(t, 6); // حركة الظهور خلصت، وأكثر من نبضة
      expect(t.binding.transientCallbackCount, 2);
      pos.jumpTo(3600);
      await seconds(t, 3); // تخلص حركة ظهور ما مرّ عليه
      expect(t.binding.transientCallbackCount, 0);
      pos.jumpTo(1200);
      await seconds(t, 3);
      expect(t.binding.transientCallbackCount, 2);
      expect(t.takeException(), isNull);
      await close(t);
    });

    testWidgets('واقف مع تقليل الحركة', (t) async {
      await open(t, page(), still: true);
      t.state<ScrollableState>(find.byType(Scrollable).first).position.jumpTo(1200);
      await seconds(t, 1);
      expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
      expect(t.binding.transientCallbackCount, 0);
      await close(t);
    });
  });

  group('صفحة المنتج الأساسية', () {
    final price = find.text(kwd(289));

    testWidgets('الآيباد بالعرض: الصورة في جهة والسعر والخيارات في الجهة الثانية بدون نزول', (t) async {
      for (final size in const [Size(1180, 820), Size(1366, 1024), Size(1024, 768)]) {
        await open(
          t,
          const ProductScreen(slug: 'p7'),
          size: size,
          answer: _product,
        );
        await _settle(t);
        final gallery = t.getRect(find.byType(PageView).first);
        final buy = t.getRect(find.text('أضف للسلة'));
        expect(gallery.left, greaterThan(size.width / 2 - 1), reason: '$size'); // جهة البداية
        expect(t.getRect(price).right, lessThan(gallery.left));
        expect(t.getRect(find.text('متوفر').first).right, lessThan(gallery.left));
        for (final s in ['برتقالي', '16 رام']) {
          expect(t.getRect(find.text(s)).right, lessThan(gallery.left));
          expect(t.getRect(find.text(s)).bottom, lessThan(buy.top), reason: '$s $size');
        }
        expect(buy.right, lessThan(gallery.left)); // الأزرار تحت المعلومات
        // الباقي بعرض 820 في الوسط
        final reviews = t.getRect(find.byType(ReviewsSection, skipOffstage: false));
        expect(reviews.width, closeTo(size.width < 820 ? size.width : 820, 0.1));
        expect(reviews.center.dx, closeTo(size.width / 2, 0.1));
        expect(t.takeException(), isNull);
        await close(t);
      }
    });

    testWidgets('الجوال والآيباد بالطول عمود واحد، ولف الجهاز يبقي الصورة', (t) async {
      await open(
        t,
        const ProductScreen(slug: 'p7'),
        size: const Size(1024, 1366),
        answer: _product,
      );
      await _settle(t);
      Rect gallery() => t.getRect(find.byType(PageView).first);
      expect(gallery().width, 820);
      expect(t.getRect(price).top, greaterThan(gallery().bottom));
      await t.fling(find.byType(PageView).first, const Offset(400, 0), 1500);
      await _settle(t, 4);
      expect(find.text('2/4'), findsOneWidget);
      screen(t, const Size(1366, 1024));
      await _settle(t, 4);
      expect(find.text('2/4'), findsOneWidget);
      expect(t.widget<PageView>(find.byType(PageView).first).controller!.page, 1);
      expect(t.getRect(price).right, lessThan(gallery().left));
      screen(t, const Size(1024, 1366));
      await _settle(t, 4);
      expect(t.widget<PageView>(find.byType(PageView).first).controller!.page, 1);

      screen(t, const Size(393, 852));
      await _settle(t, 4);
      expect(gallery().width, 393);
      expect(t.takeException(), isNull);
      await close(t);
    });

    testWidgets('أثناء التحميل على الآيباد بالعرض: نفس العمودين', (t) async {
      await open(
        t,
        ProductScreen(slug: 'p7', preview: Product.fromJson(_json(7))),
        size: const Size(1180, 820),
      );
      expect(t.getRect(find.byType(NetImage).first).left, greaterThan(589));
      expect(t.getRect(find.text('منتج رقم 7')).right, lessThan(590));
      expect(t.takeException(), isNull);
      await _settle(t);
      await close(t);
    });

    for (final v in [0, 1, 2, 3]) {
      testWidgets('الجوال بالعرض، الشكل $v: أزرار الشراء أنحف، وبالطول كما هي', (t) async {
        ProductDesigns.style.value = v;
        Finder button() => find.ancestor(of: find.text('اشترِ الآن').hitTestable(), matching: find.byType(InkWell));
        double height() => t.getSize(button().first).height;
        await open(
          t,
          const ProductScreen(slug: 'p7'),
          size: const Size(844, 390),
          answer: _product,
        );
        await _settle(t);
        if (v == 3) {
          await t.drag(find.byType(ListView).first, const Offset(0, -1400));
          await _settle(t, 3);
        }
        expect(height(), 40);
        screen(t, const Size(393, 852));
        await _settle(t, 3);
        expect(height(), v == 0 ? 48 : 50);
        expect(t.takeException(), isNull);
        await close(t);
      });
    }

    for (final v in [0, 1]) {
      testWidgets('فشل السحب للتحديث: رسالة والمنتج يبقى (الشكل $v)', (t) async {
        ProductDesigns.style.value = v;
        var down = false;
        await open(
          t,
          const ProductScreen(slug: 'p7'),
          answer: (p) => down ? throw const SocketException('x') : _product(p),
        );
        await _settle(t);
        expect(find.byType(SnackBar), findsNothing);
        down = true;
        final done = t.widget<RefreshIndicator>(find.byType(RefreshIndicator)).onRefresh();
        await _settle(t, 3);
        await done;
        await t.pump();
        expect(find.byType(SnackBar), findsOneWidget);
        expect(find.byType(ErrorView), findsNothing);
        expect(find.text('هاتف ريد ماجيك 10 برو'), findsWidgets);
        await close(t);
      });
    }
  });
}
