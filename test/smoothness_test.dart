import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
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
import 'package:topad/core/prefs.dart';
import 'package:topad/core/theme.dart';
import 'package:topad/screens/home_screen.dart';
import 'package:topad/screens/listing_screen.dart';
import 'package:topad/screens/product_screen.dart';
import 'package:topad/screens/search_screen.dart';
import 'package:topad/widgets/app_gate.dart';
import 'package:topad/widgets/bottom_bar.dart';
import 'package:topad/widgets/brand_card.dart';
import 'package:topad/widgets/card_designs.dart';
import 'package:topad/widgets/common.dart';
import 'package:topad/widgets/product_card.dart';
import 'package:topad/widgets/reviews.dart';
import 'package:topad/widgets/splash.dart';

/// سلاسة التصفح (1.0.19): الجزء اللي يتغيّر فقط ينبني، والصور الصغيرة لا تأخذ الذاكرة بحجمها الكامل.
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

Map<String, dynamic> _json(int i) => {
  'id': i,
  'slug': 'p$i',
  'name': 'منتج رقم $i',
  'price': 10.0 + i,
  'stock': 5,
  'image': 'https://x.test/$i-a.webp',
  'images': [
    for (final k in ['a', 'b', 'c', 'd']) 'https://x.test/$i-$k.webp',
  ],
};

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
  late HttpOverrides? old;
  final nav = GlobalKey<NavigatorState>();

  // خط التطبيق الحقيقي: خط الاختبار الافتراضي عريض جداً فيعطي فائضاً غير حقيقي
  setUpAll(() async {
    final font = FontLoader('Cairo');
    for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      font.addFont(File('assets/fonts/Cairo-$w.ttf').readAsBytes().then(ByteData.sublistView));
    }
    await font.load();
  });

  Future<void> open(WidgetTester t, Widget home, {Object Function(String path)? answer}) async {
    SharedPreferences.setMockInitialValues({});
    old = HttpOverrides.current;
    HttpOverrides.global = _Http();
    _answer = answer ?? (_) => <String, Object>{};
    t.view
      ..physicalSize = const Size(393 * 3, 852 * 3)
      ..devicePixelRatio = 3
      ..padding = const FakeViewPadding(top: 59 * 3, bottom: 34 * 3)
      ..viewPadding = const FakeViewPadding(top: 59 * 3, bottom: 34 * 3);
    CardDesigns.style.value = 2;
    CardDesigns.gallery.value = false;
    addTearDown(() {
      t.view.reset();
      HttpOverrides.global = old;
      CardDesigns.style.value = 0;
      CardDesigns.gallery.value = true;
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
          builder: (_, app) => Directionality(textDirection: TextDirection.rtl, child: app!),
          home: home,
        ),
      ),
    );
    await t.pump();
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 3));
  }

  testWidgets('الشبكة تأخرت عند الفتح: التطبيق يجرب مرة ثانية وحدة بنفسه', (t) async {
    var calls = 0;
    var fails = 1;
    Object answer(String path) {
      if (!path.endsWith('/settings/public')) return <String, Object>{};
      if (++calls <= fails) throw const SocketException('x');
      return <String, Object>{'app': <String, Object>{}};
    }

    await open(t, const AppGate(child: Scaffold()), answer: answer);
    await _settle(t, 2);
    expect(find.text('لا يوجد اتصال بالإنترنت'), findsOneWidget);
    await _settle(t, 10);
    expect(find.text('لا يوجد اتصال بالإنترنت'), findsNothing);
    expect(calls, 2);
    await close(t);

    calls = 0;
    fails = 99;
    await open(t, const AppGate(child: Scaffold()), answer: answer);
    await _settle(t, 30);
    expect(find.text('لا يوجد اتصال بالإنترنت'), findsOneWidget);
    expect(calls, 2);
    await close(t);
  });

  testWidgets('حجم الصورة الصغيرة: الجاهز في الذاكرة يظهر فوراً', (t) async {
    const url = 'https://x.test/ready.webp';
    ui.Image? pic;
    await t.runAsync(() async => pic = await createTestImage(width: 4, height: 4));
    void put(int? decode) => photoOf(url, decode)
        .obtainKey(ImageConfiguration.empty)
        .then(
          (k) => imageCache.putIfAbsent(
            k,
            () => OneFrameImageStreamCompleter(SynchronousFuture(ImageInfo(image: pic!.clone()))),
          ),
        );
    addTearDown(imageCache.clear);
    imageCache.clear();
    expect(photoReady(url), isFalse);
    expect(smallSize(url), NetImage.card);
    put(null);
    expect(photoReady(url), isTrue);
    expect(photoReady(url, NetImage.card), isFalse);
    expect(smallSize(url), NetImage.full);
    put(NetImage.card);
    expect(smallSize(url), NetImage.card);
    expect(photoOf(url, NetImage.full), photoOf(url));
  });

  group('صور المنتج عند لمس البطاقة', () {
    Widget page(int i) => Scaffold(
      body: ListView(
        children: [
          SizedBox(height: 260, child: ProductCard(product: Product.fromJson(_json(i)))),
          const SizedBox(height: 2000),
        ],
      ),
    );

    testWidgets('التمرير لا يحمّلها', (t) async {
      await open(t, page(1));
      final g = await t.startGesture(t.getCenter(find.byType(ProductCard)));
      for (var i = 0; i < 6; i++) {
        await g.moveBy(const Offset(0, -12));
        await t.pump(const Duration(milliseconds: 16));
      }
      await g.up();
      await t.pump(const Duration(seconds: 1));
      expect(_asked('1-b'), isFalse);
      expect(_asked('1-c'), isFalse);
      await close(t);
    });

    testWidgets('الضغطة السريعة تحمّلها', (t) async {
      await open(t, page(3));
      await t.tap(find.byType(ProductCard));
      expect(_asked('3-b'), isTrue);
      expect(_asked('3-c'), isTrue);
      await close(t);
    });

    testWidgets('الإصبع الثابت يحمّلها بعد لحظة', (t) async {
      await open(t, page(1));
      final g = await t.startGesture(t.getCenter(find.byType(ProductCard)));
      await t.pump(const Duration(milliseconds: 40));
      expect(_asked('1-b'), isFalse);
      await t.pump(const Duration(milliseconds: 60));
      expect(_asked('1-b'), isTrue);
      await g.cancel();
      await close(t);
    });
  });

  testWidgets('حجم الصورة في الذاكرة: البطاقة والمصغّرة أصغر من صفحة المنتج، وبنفس مفتاح التحميل المسبق', (t) async {
    await open(
      t,
      Scaffold(
        body: Column(
          children: [
            SizedBox(height: 260, width: 180, child: ProductCard(product: Product.fromJson(_json(1)))),
            const SizedBox(height: 60, width: 60, child: NetImage('https://x.test/z.webp', decode: NetImage.thumb)),
            const SizedBox(height: 60, width: 60, child: NetImage('https://x.test/y.webp')),
          ],
        ),
      ),
    );
    CachedNetworkImage of(String id) => t
        .widgetList<CachedNetworkImage>(find.byType(CachedNetworkImage))
        .firstWhere((w) => w.imageUrl.endsWith('$id.webp'));
    expect(of('1-a').memCacheWidth, NetImage.card);
    expect(of('z').memCacheWidth, NetImage.thumb);
    expect(of('y').memCacheWidth, isNull);
    const url = 'https://x.test/1-a.webp';
    expect(
      photoOf(url, NetImage.card),
      ResizeImage.resizeIfNeeded(NetImage.card, null, const CachedNetworkImageProvider(url)),
    );
    expect(photoOf(url), const CachedNetworkImageProvider(url));
    await close(t);
  });

  testWidgets('صفحة المنتج: الشريط السفلي وتقليب الصور واسم المنتج بالأعلى لا تعيد بناء الصفحة', (t) async {
    final product = {
      ..._json(7),
      'images': [
        for (final k in ['a', 'b', 'c', 'd']) {'url': 'https://x.test/7-$k.webp'},
      ],
      'reviews_enabled': true,
      'rating': {'average': 4.5, 'count': 2},
      'highlights': [for (var i = 0; i < 40; i++) 'ميزة $i'],
      'brand': {
        'name': 'B',
        'name_ar': 'علامة',
        'slug': 'b',
        'color': '#d0040e',
        'count': 9,
        'products': [for (var i = 30; i < 38; i++) _json(i)],
      },
    };
    BrandDesigns.style.value = 4; // أثقل شكل لبطاقة العلامة
    addTearDown(() => BrandDesigns.style.value = 0);
    await open(
      t,
      const Scaffold(),
      answer: (path) => path.endsWith('/blocks')
          ? {
              'blocks': [
                {
                  'title': 'يشترون أيضاً',
                  'products': [for (var i = 20; i < 26; i++) _json(i)],
                },
              ],
            }
          : path.contains('/products/')
          ? {'product': product}
          : <String, Object>{},
    );
    nav.currentState!.push(MaterialPageRoute<void>(builder: (_) => const ProductScreen(slug: 'p7')));
    await _settle(t);
    expect(find.byType(ReviewsSection, skipOffstage: false), findsOneWidget);
    expect(find.text('1/4'), findsOneWidget);
    final gap = t.getSize(find.byKey(const ValueKey('bar-space'), skipOffstage: false)).height;

    var n = await _builds(() async {
      NavAutoHide.hidden.value = true;
      for (var i = 0; i < 20; i++) {
        await t.pump(const Duration(milliseconds: 16));
      }
    });
    expect(n['BrandCard'], isNull);
    expect(n['_StripItem'], isNull);
    expect(n['ProductCard'], isNull, reason: 'الشريط السفلي: $n');
    expect(n['ReviewsSection'], isNull);
    // آخر الصفحة يتبع الشريط فعلاً
    expect(t.getSize(find.byKey(const ValueKey('bar-space'), skipOffstage: false)).height, lessThan(gap));

    n = await _builds(() async {
      await t.fling(find.byType(PageView).first, const Offset(300, 0), 1500);
      await _settle(t, 4);
    });
    expect(find.text('2/4'), findsOneWidget);
    expect(n['BrandCard'], isNull);
    expect(n['_StripItem'], isNull);
    expect(n['ProductCard'], isNull, reason: 'تقليب الصور: $n');
    expect(_asked('7-c'), isTrue); // التالية جاهزة

    n = await _builds(() async {
      await t.drag(find.byType(ListView).first, const Offset(0, -700));
      await _settle(t, 3);
    });
    expect(find.descendant(of: find.byType(AppBar), matching: find.text('منتج رقم 7')), findsOneWidget);
    expect(n['BrandCard'], isNull);
    expect(n['_StripItem'], isNull);
    expect(n['ProductCard'], isNull, reason: 'الاسم بالأعلى: $n');
    expect(t.takeException(), isNull);
    await close(t);
  });

  testWidgets('القائمة لا تنبني من جديد عند فتح صفحة فوقها والرجوع، والشريط السفلي يبقى فيها', (t) async {
    await open(
      t,
      const Scaffold(),
      answer: (_) => {
        'category': {'id': 1, 'name': 'مراوح', 'slug': 'fans'},
        'products': [for (var i = 0; i < 6; i++) _json(i)],
      },
    );
    nav.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => const ListingScreen(kind: ListingKind.category, slug: 'fans'),
      ),
    );
    await _settle(t);
    expect(find.byType(ShellNavBar), findsOneWidget);
    final n = await _builds(() async {
      nav.currentState!.push(MaterialPageRoute<void>(builder: (_) => const Scaffold()));
      await _settle(t, 3);
      nav.currentState!.pop();
      await _settle(t, 3);
    });
    expect(find.byType(ProductCard), findsWidgets);
    expect(n['ListingScreen'], isNull);
    expect(n['ProductCard'], isNull);
    await close(t);
  });

  testWidgets('نتائج البحث: البطاقات القريبة فقط، وآخرها فوق الشريط السفلي', (t) async {
    await open(
      t,
      const Scaffold(),
      answer: (path) => path.endsWith('/search')
          ? {
              'products': [for (var i = 0; i < 60; i++) _json(i)],
              'categories': <Object>[],
            }
          : <String, Object>{},
    );
    nav.currentState!.push(MaterialPageRoute<void>(builder: (_) => const SearchScreen(query: 'منتج')));
    await _settle(t);
    final cards = find.byType(ProductCard, skipOffstage: false);
    expect(cards.evaluate().length, inInclusiveRange(4, 24));
    final list = t.state<ScrollableState>(
      find.descendant(of: find.byType(CustomScrollView), matching: find.byType(Scrollable)).first,
    );
    for (var i = 0; i < 6; i++) {
      list.position.jumpTo(list.position.maxScrollExtent);
      await t.pump();
    }
    final last = t.getRect(find.text('منتج رقم 59', skipOffstage: false).last);
    expect(last.bottom, lessThan(852 - 34));
    expect(t.takeException(), isNull);
    await close(t);
  });

  testWidgets('الرئيسية: الكيبورد لا يعيد بناء الأقسام، والوضع الليلي يعيدها، والقسم البعيد يظهر جاهزاً', (t) async {
    final home = {
      'sections': [
        for (var s = 0; s < 8; s++)
          {
            'type': 'products',
            'id': s,
            'title': 'قسم $s',
            'products': [for (var i = 0; i < 4; i++) _json(s * 10 + i)],
          },
      ],
    };
    await open(t, const HomeScreen(), answer: (path) => path.endsWith('/home') ? home : {'brands': <Object>[]});
    await _settle(t);
    expect(find.text('قسم 0'), findsOneWidget);
    var n = await _builds(() async {
      for (final inset in [20.0, 200.0, 336.0]) {
        t.view
          ..viewInsets = FakeViewPadding(bottom: inset * 3)
          ..padding = const FakeViewPadding(top: 59 * 3);
        await t.pump(const Duration(milliseconds: 16));
      }
    });
    expect(n['SectionHeader'], isNull, reason: '$n');
    expect(n['ProductStrip'], isNull);

    // قسم توصله الشاشة لأول مرة أثناء التمرير: ظاهر كامل من أول لحظة
    final pos = t.state<ScrollableState>(find.byType(Scrollable).first).position;
    pos.jumpTo(pos.maxScrollExtent);
    await t.pump();
    final fade = find.ancestor(of: find.text('قسم 7', skipOffstage: false), matching: find.byType(Opacity));
    expect(t.widget<Opacity>(fade.first).opacity, 1);

    pos.jumpTo(0);
    await _settle(t, 2);
    AppColors.dark = true;
    addTearDown(() => AppColors.dark = false);
    n = await _builds(() async {
      void mark(Element e) {
        e.markNeedsBuild();
        e.visitChildren(mark);
      }

      t.element(find.byType(HomeScreen)).visitChildren(mark);
      await t.pump();
    });
    final title = t.widget<Text>(find.text('قسم 0'));
    expect(n['SectionHeader'], greaterThan(0));
    expect(title.style?.color ?? AppColors.text, AppColors.text);
    await close(t);
  });

  testWidgets('الشريط السفلي: ضغطة على «الرئيسية» ترجع لها في مكانها، وضغطتين ترفعها لأولها', (t) async {
    final home = {
      'sections': [
        for (var s = 0; s < 14; s++)
          {
            'type': 'products',
            'id': s,
            'title': 'قسم $s',
            'products': [for (var i = 0; i < 4; i++) _json(s * 10 + i)],
          },
      ],
    };
    addTearDown(() => shellTab.value = 0);
    await open(
      t,
      ValueListenableBuilder<int>(
        valueListenable: shellTab,
        builder: (_, tab, _) => Scaffold(
          extendBody: true,
          body: IndexedStack(
            index: tab,
            children: const [HomeScreen(), SizedBox(), SizedBox(), SizedBox(), SizedBox()],
          ),
          bottomNavigationBar: AppBottomBar(index: tab, onTap: tapShellTab, items: shellItems(0)),
        ),
      ),
      answer: (path) => path.endsWith('/home') ? home : {'brands': <Object>[]},
    );
    await _settle(t);
    final pos = t.state<ScrollableState>(find.byType(Scrollable).first).position;
    Future<void> tap(String label) async {
      await t.tap(find.text(label).last);
      await t.pump(const Duration(milliseconds: 50));
    }

    for (final far in [300.0, pos.maxScrollExtent]) {
      // من تبويب ثاني: ضغطة وحدة ترجع لنفس المكان
      pos.jumpTo(far);
      await t.pump();
      await tap('الأقسام');
      expect(shellTab.value, 1);
      await tap('الرئيسية');
      await _settle(t, 4);
      expect(shellTab.value, 0);
      expect(pos.pixels, far);
      tapShellTab(0, now: DateTime(2000)); // ضغطة قديمة: لا تُحسب مع اللي بعدها
      await tap('الرئيسية');
      await _settle(t, 4);
      expect(pos.pixels, far, reason: 'ضغطة وحدة');
      // ضغطتين ورا بعض
      tapShellTab(1);
      await tap('الرئيسية');
      await tap('الرئيسية');
      expect(pos.pixels, greaterThan(0), reason: 'بنعومة وليس قفزة');
      await _settle(t, 5);
      expect(pos.pixels, 0);
      tapShellTab(1);
    }
    // لمس الصفحة وهي ترتفع يوقفها
    tapShellTab(0, now: DateTime(2000));
    pos.jumpTo(1200);
    await t.pump();
    homeTopRequests.value++;
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    final g = await t.startGesture(const Offset(200, 400));
    final at = pos.pixels;
    await t.pump(const Duration(milliseconds: 600));
    expect(pos.pixels, at);
    await g.up();
    expect(t.takeException(), isNull);
    await close(t);
  });

  testWidgets('شاشة البداية تختفي والتطبيق تحتها يبقى نفسه', (t) async {
    final key = GlobalKey();
    await t.pumpWidget(
      Directionality(
        textDirection: TextDirection.rtl,
        child: SplashOverlay(child: AppProbe(key: key)),
      ),
    );
    final state = key.currentState;
    final size = t.getSize(find.byKey(key));
    expect(find.byType(Image), findsOneWidget);
    await t.pump(const Duration(milliseconds: 1400));
    await t.pump();
    expect(find.byType(Image), findsNothing);
    expect(key.currentState, same(state));
    expect((state! as _AppProbeState).builds, 1);
    expect(t.getSize(find.byKey(key)), size);
    expect(size, const Size(800, 600));
  });

  testWidgets('الوضع حسب الجهاز: لقطة الخلفية لا تعيد البناء، والتغيير الحقيقي يصل عند الرجوع', (t) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = AppPrefs.instance;
    final d = t.binding.platformDispatcher..platformBrightnessTestValue = Brightness.light;
    await t.runAsync(prefs.load);
    var changes = 0;
    void count() => changes++;
    prefs.addListener(count);
    addTearDown(() {
      prefs.removeListener(count);
      t.binding.removeObserver(prefs);
      d.clearAllTestValues();
      AppColors.dark = false;
    });
    void life(AppLifecycleState s) => t.binding.handleAppLifecycleStateChanged(s);
    void away() => [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused].forEach(life);
    void back() => [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed].forEach(life);

    away();
    d.platformBrightnessTestValue = Brightness.dark;
    d.platformBrightnessTestValue = Brightness.light;
    back();
    expect(changes, 0);

    away();
    d.platformBrightnessTestValue = Brightness.dark;
    expect(changes, 0);
    back();
    expect(changes, 1);
    expect(AppColors.dark, isTrue);

    d.platformBrightnessTestValue = Brightness.light; // والتطبيق مفتوح: فوراً
    expect(changes, 2);
    expect(AppColors.dark, isFalse);
  });
}

class AppProbe extends StatefulWidget {
  const AppProbe({super.key});
  @override
  State<AppProbe> createState() => _AppProbeState();
}

class _AppProbeState extends State<AppProbe> {
  int builds = 0;
  @override
  Widget build(BuildContext context) {
    builds++;
    return const SizedBox.expand();
  }
}
