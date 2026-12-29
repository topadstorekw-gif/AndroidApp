import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/gestures.dart';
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
import 'package:topad/core/theme.dart';
import 'package:topad/screens/home_screen.dart';
import 'package:topad/screens/notifications_screen.dart';
import 'package:topad/widgets/brands_mosaic.dart';
import 'package:topad/widgets/brands_posters.dart';
import 'package:topad/widgets/category_card_styles.dart';
import 'package:topad/widgets/category_tiles.dart';
import 'package:topad/widgets/common.dart';
import 'package:topad/widgets/deals_box.dart';
import 'package:topad/widgets/home_slider.dart';
import 'package:topad/widgets/product_card.dart';
import 'package:topad/widgets/product_styles.dart';
import 'package:topad/widgets/product_views.dart';
import 'package:topad/widgets/product_views_more.dart';
import 'package:topad/widgets/product_week.dart';
import 'package:topad/widgets/product_week_hero.dart';
import 'package:topad/widgets/ship_bar.dart';

Map<String, dynamic> _s(String id) => {
  'image': {
    for (final k in const ['desktop', 'tablet', 'mobile']) k: 'https://x.test/$id-$k.webp',
  },
  'alt': id,
  'link': '/c/$id',
};

Map<String, dynamic> _data(
  List<String> ids, {
  bool autoplay = false,
  int interval = 5,
  String effect = 'slide',
  Object? shadow,
}) => {
  'autoplay': autoplay,
  'interval': interval,
  'effect': effect,
  'shadow': ?shadow,
  'slides': [for (final id in ids) _s(id)],
};

/// نفس الشجرة كل مرة (مثل سحب الرئيسية للتحديث): الحالة تبقى والبيانات تتغير
Future<void> _show(WidgetTester t, Widget child, {Size size = const Size(393, 852), bool still = false}) async {
  t.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: buildTheme(),
      builder: (context, app) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: still),
        child: Directionality(textDirection: L.en ? TextDirection.ltr : TextDirection.rtl, child: app!),
      ),
      home: Scaffold(body: ListView(children: [child])),
    ),
  );
  await t.pump();
  await t.pump();
}

Future<void> _slider(WidgetTester t, Map<String, dynamic> d, {Size size = const Size(393, 852), bool still = false}) =>
    _show(t, HomeSlider.maybe(d)!, size: size, still: still);

PageController _ctrl(WidgetTester t) => t.widget<PageView>(find.byType(PageView)).controller!;

/// وصف الشريحة اللي في وسط الشاشة
String? _center(WidgetTester t) {
  final mid = t.view.physicalSize.width / 2;
  for (final e in find.byType(CachedNetworkImage).evaluate()) {
    final r = t.getRect(find.ancestor(of: find.byWidget(e.widget), matching: find.byType(GestureDetector)).first);
    if (r.left < mid && r.right > mid) {
      return (e.widget as CachedNetworkImage).imageUrl.split('/').last.split('-').first;
    }
  }
  return null;
}

/// النقطة المختارة (العريضة)
int _dot(WidgetTester t) {
  final dots = t.widgetList<AnimatedContainer>(find.byType(AnimatedContainer)).toList();
  return dots.indexWhere((d) => d.constraints!.maxWidth == 22);
}

Future<void> _next(WidgetTester t) async {
  _ctrl(t).nextPage(duration: const Duration(milliseconds: 200), curve: Curves.linear);
  await t.pump();
  await t.pump(const Duration(milliseconds: 300));
  await t.pump();
}

/// تمشي [s] ثواني ثم تخلص حركة التقليب
Future<void> _wait(WidgetTester t, int s) async {
  for (var i = 0; i < s; i++) {
    await t.pump(const Duration(seconds: 1));
  }
  await t.pump(const Duration(milliseconds: 600));
  await t.pump();
}

List<BoxShadow>? _shadowOf(WidgetTester t) => t
    .widgetList<DecoratedBox>(find.descendant(of: find.byType(PageView), matching: find.byType(DecoratedBox)))
    .map((d) => (d.decoration as BoxDecoration).boxShadow)
    .nonNulls
    .firstOrNull;

/// خادم وهمي: كل طلب يرجع JSON من [answer]
class _Http extends HttpOverrides {
  _Http(this.answer);
  final Object Function(String path) answer;

  @override
  HttpClient createHttpClient(SecurityContext? context) => _Client(this);
}

class _Client implements HttpClient {
  _Client(this.http);
  final _Http http;

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async => _Request(jsonEncode(http.answer(url.path)));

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

Map<String, dynamic> _p(int id, [String? name]) => {
  'id': id,
  'slug': 'p$id',
  'name': name ?? 'منتج $id',
  'price': 5,
  'old': 9,
  'stock': 50,
  'image': '',
};

void main() {
  setUpAll(() async {
    final font = FontLoader('Cairo');
    for (final f in Directory(
      'assets/fonts',
    ).listSync().whereType<File>().where((f) => f.path.contains('Cairo-') && f.path.endsWith('.ttf'))) {
      font.addFont(f.readAsBytes().then((b) => ByteData.sublistView(b)));
    }
    await font.load();
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => L.en = false);

  group('السلايدر بعد تحديث الرئيسية', () {
    testWidgets('شرائح جديدة وترتيب جديد، ويبقى على نفس الشريحة', (t) async {
      await _slider(t, _data(['a', 'b', 'c']));
      expect(_center(t), 'a');
      await _next(t);
      expect(_center(t), 'b');
      expect(_dot(t), 1);

      final old = _ctrl(t);
      await _slider(t, _data(['c', 'a', 'd', 'b'])); // b صارت الرابعة
      expect(() => old.addListener(() {}), throwsFlutterError); // المتحكم القديم انتهى
      expect(_center(t), 'b');
      expect(_dot(t), 3);
      await _next(t);
      expect(_center(t), 'c');
      expect(_dot(t), 0);

      await _slider(t, _data(['a', 'd'])); // c انحذفت وعدد الشرائح قل
      expect(_center(t), 'a');
      expect(_dot(t), 0);
      expect(t.takeException(), isNull);
    });

    testWidgets('نفس الشرائح: نفس المتحكم والمكان', (t) async {
      await _slider(t, _data(['a', 'b', 'c']));
      await _next(t);
      final c = _ctrl(t);
      await _slider(t, _data(['a', 'b', 'c'], interval: 9));
      expect(_ctrl(t), same(c));
      expect(_center(t), 'b');
    });

    testWidgets('صورة جديدة لنفس الشريحة تظهر في مكانها', (t) async {
      await _slider(t, _data(['a', 'b', 'c']));
      await _next(t);
      await _slider(t, _data(['a', 'x', 'c']));
      expect(_center(t), 'x');
      expect(_dot(t), 1);
    });

    testWidgets('شريحة وحدة ↔ أكثر: عرض الشريحة والنقاط تتغير', (t) async {
      await _slider(t, _data(['a'], autoplay: true));
      expect(_ctrl(t).viewportFraction, 1);
      expect(_dot(t), -1);
      await _slider(t, _data(['a', 'b'], autoplay: true));
      expect(_ctrl(t).viewportFraction, 1);
      expect(_center(t), 'a');
      expect(_dot(t), 0);
      await _wait(t, 5);
      expect(_center(t), 'b');
      await _slider(t, _data(['a'], autoplay: true));
      expect(_ctrl(t).viewportFraction, 1);
      expect(_center(t), 'a');
      await _wait(t, 8);
      expect(_center(t), 'a');
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('التشغيل التلقائي ومدته يتغيران بدون إعادة تشغيل التطبيق', (t) async {
      await _slider(t, _data(['a', 'b', 'c']));
      await _wait(t, 20);
      expect(_center(t), 'a');
      await _slider(t, _data(['a', 'b', 'c'], autoplay: true, interval: 3));
      await _wait(t, 3);
      expect(_center(t), 'b');
      await _slider(t, _data(['a', 'b', 'c'], autoplay: true, interval: 10));
      await _wait(t, 8);
      expect(_center(t), 'b');
      await _wait(t, 2);
      expect(_center(t), 'c');
      await _slider(t, _data(['a', 'b', 'c']));
      await _wait(t, 20);
      expect(_center(t), 'c');
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('الحركة تتغير في نفس المكان', (t) async {
      await _slider(t, _data(['a', 'b', 'c']));
      await _next(t);
      for (final fx in ['cube', 'cards', 'fade', 'zoom', 'parallax', 'slide', 'غير معروفة']) {
        await _slider(t, _data(['a', 'b', 'c'], effect: fx));
        expect(_center(t), 'b', reason: fx);
        expect(_ctrl(t).viewportFraction, 1, reason: fx);
      }
      expect(t.takeException(), isNull);
    });
  });

  testWidgets('صور الشرائح المجاورة تتحمل قبل الحركة (المكعب والتلاشي)', (t) async {
    imageCache.clear();
    await _slider(t, _data(['p1', 'p2', 'p3', 'p4', 'p5'], effect: 'cube'));
    expect(find.byType(CachedNetworkImage), findsOneWidget);
    bool asked(String id) =>
        imageCache.statusForKey(CachedNetworkImageProvider('https://x.test/$id-mobile.webp')).tracked;
    expect(['p2', 'p3', 'p4', 'p5'].map(asked), [true, false, false, true]);
    await _next(t);
    expect(asked('p3'), isTrue);
  });

  group('حركة المكعب', () {
    Future<List<Matrix4>> half(WidgetTester t, {bool still = false}) async {
      await _slider(t, _data(['a', 'b', 'c'], effect: 'cube'), still: still);
      final c = _ctrl(t);
      c.jumpTo(c.offset + c.position.viewportDimension * c.viewportFraction / 2);
      await t.pump();
      return t
          .widgetList<Transform>(find.descendant(of: find.byType(PageView), matching: find.byType(Transform)))
          .map((x) => x.transform)
          .where((m) => !m.isIdentity()) // بدون تأثير حافة القائمة
          .toList();
    }

    for (final lang in ['ar', 'en']) {
      testWidgets('وجهان ملتفان حول الحافة المشتركة ($lang)', (t) async {
        L.en = lang == 'en';
        final m = await half(t);
        expect(m, hasLength(2));
        // cos(35°) لكل وجه، والالتفاف متعاكس
        for (final x in m) {
          expect(x.entry(2, 2), closeTo(0.819, 0.001));
        }
        expect(m[0].entry(3, 0), closeTo(-m[1].entry(3, 0), 1e-9));
        // الحافة المشتركة أقرب من البعيدة، وفي وسط الشاشة
        final a = t.getRect(find.byType(CachedNetworkImage).at(0)),
            b = t.getRect(find.byType(CachedNetworkImage).at(1));
        final left = a.center.dx < b.center.dx ? a : b, right = left == a ? b : a;
        expect(left.right, closeTo(393 / 2, 1));
        expect(right.left, closeTo(393 / 2, 1));
      });
    }

    testWidgets('إيقاف الحركة من الجهاز = انزلاق عادي بدون تشغيل تلقائي', (t) async {
      expect(await half(t, still: true), isEmpty);
      expect(_ctrl(t).viewportFraction, 1);
      await _slider(t, _data(['a', 'b'], effect: 'fade', autoplay: true, interval: 3), still: true);
      final at = _ctrl(t).page;
      await _wait(t, 7);
      expect(_ctrl(t).page, at);
    });

    testWidgets('الحركات بلا أخطاء على كل المقاسات', (t) async {
      for (final size in const [Size(360, 740), Size(820, 1180), Size(1280, 800), Size(852, 393)]) {
        for (final fx in ['slide', 'fade', 'zoom', 'parallax', 'cube', 'cards']) {
          await _slider(t, _data(['a', 'b', 'c'], effect: fx), size: size);
          final c = _ctrl(t);
          c.jumpTo(c.offset + 120);
          await t.pump();
          expect(t.takeException(), isNull, reason: '$fx $size');
          expect(find.byType(CachedNetworkImage), findsAtLeast(2), reason: '$fx $size');
          c.jumpToPage(c.page!.round());
          await t.pump();
        }
      }
    });
  });

  testWidgets('السلايدر واقف: صورة وحدة فقط بهامش 12، ولا يبان طرف المجاورة', (t) async {
    for (final lang in ['ar', 'en']) {
      L.en = lang == 'en';
      for (final size in const [Size(320, 640), Size(440, 956), Size(852, 393), Size(820, 1180), Size(1280, 800)]) {
        for (final fx in ['slide', 'fade', 'zoom', 'parallax', 'cube', 'cards']) {
          await _slider(t, _data(['a', 'b', 'c'], effect: fx), size: size);
          for (var i = 0; i < 3; i++) {
            final pics = find.byType(ClipRRect).evaluate().map((e) => t.getRect(find.byWidget(e.widget)));
            final seen = pics.where((r) => r.right > 0 && r.left < size.width).toList();
            expect(seen, hasLength(1), reason: '$lang $fx $size');
            expect(seen.single.left, closeTo(12, 0.01), reason: '$lang $fx $size');
            expect(size.width - seen.single.right, closeTo(12, 0.01), reason: '$lang $fx $size');
            await _next(t);
          }
        }
      }
    }
    expect(t.takeException(), isNull);
  });

  testWidgets('السلايدر بدون ظل، حتى لو أرسله الخادم', (t) async {
    await _slider(t, _data(['a', 'b'], shadow: {'enabled': true, 'strength': 80, 'color': '#d01020'}));
    expect(_shadowOf(t), isNull);
  });

  testWidgets('تغيّر ترتيب بوكسات العروض: مكان التمرير ما ينتقل لبوكس ثاني', (t) async {
    Map<String, dynamic> deals(int id) => {
      'id': id,
      'title': 'عروض $id',
      'products': [
        for (var i = 0; i < 8; i++)
          {'id': id * 10 + i, 'slug': 'p$i', 'name': 'منتج', 'price': 5, 'old': 9, 'image': ''},
      ],
    };
    double at() => t.state<ScrollableState>(find.byType(Scrollable).last).position.pixels;
    await _show(t, DealsBox(section: deals(1)));
    await t.drag(find.byType(ListView).last, const Offset(250, 0), kind: PointerDeviceKind.touch);
    await t.pump(const Duration(seconds: 1));
    expect(at(), greaterThan(50));
    final before = at();
    await _show(t, DealsBox(section: {...deals(1), 'title': 'جديد', 'bg': '#101010'}));
    expect(find.text('جديد'), findsOneWidget);
    expect(at(), before);
    await _show(t, DealsBox(section: deals(2)));
    expect(at(), 0);
    await t.pumpWidget(const SizedBox());
  });

  group('الرئيسية كاملة: سحب للتحديث بعد تغيير «واجهة المتجر»', () {
    late Map<String, dynamic> home;
    Map<String, dynamic> settings = {};

    Map<String, dynamic> products(int id, String view, {String style = 'classic', int from = 0}) => {
      'type': 'products',
      'id': id,
      'title': 'قسم $id',
      'layout': view == 'grid' ? 'grid' : 'carousel',
      'view': view,
      'style': style,
      'products': [for (var i = 0; i < 8; i++) _p(id * 100 + from + i)],
    };
    Map<String, dynamic> cards(String style) => {
      'type': 'categories',
      'style': style,
      'cards': [
        for (var i = 0; i < 2; i++)
          {
            'title': 'بطاقة $i',
            'link': '/c/x',
            'items': [
              for (var k = 0; k < 4; k++) {'name': 'عنصر $k', 'image': '', 'link': '/c/x'},
            ],
          },
      ],
    };
    Map<String, dynamic> tabs(int id, {String view = 'carousel'}) => {
      'type': 'tabs',
      'id': id,
      'title': 'تبويبات $id',
      'view': view,
      'tabs': [
        for (var i = 1; i < 4; i++)
          {
            'id': i,
            'name': 'قسم$id/$i',
            'link': '/c/x',
            'products': [for (var k = 0; k < 4; k++) _p(id * 1000 + i * 10 + k)],
          },
      ],
    };
    Map<String, dynamic> week(String style, int id, {int at = 0}) => {
      'title': 'منتج الأسبوع',
      'note': '',
      'style': style,
      'at': at,
      'ends_at': null,
      'product': _p(id, 'أسبوع $id'),
      'products': [_p(id, 'أسبوع $id')],
    };

    var ready = false;
    Future<void> open(WidgetTester t) async {
      t.view
        ..physicalSize =
            const Size(393, 6000) // كل الأقسام مبنية
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final old = HttpOverrides.current;
      HttpOverrides.global = _Http(
        (path) => path.endsWith('/brands')
            ? {
                'brands': [
                  for (var i = 1; i < 9; i++)
                    {'id': i, 'slug': 'b$i', 'name': 'B$i', 'logo': 'https://x.test/b$i.webp', 'home': true},
                ],
              }
            : (path.endsWith('/settings/public') ? settings : home),
      );
      addTearDown(() => HttpOverrides.global = old);
      ShipBar.enabled.value = false;
      if (!ready) await t.runAsync(Api.instance.init);
      ready = true;
      await t.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => Cart()),
            ChangeNotifierProvider(create: (_) => Auth()),
            ChangeNotifierProvider(create: (_) => Library()),
          ],
          child: MaterialApp(
            theme: buildTheme(),
            builder: (_, app) => Directionality(textDirection: TextDirection.rtl, child: app!),
            home: const HomeScreen(),
          ),
        ),
      );
    }

    /// ينتظر رد الخادم الوهمي ثم حركة ظهور الأقسام
    Future<void> settle(WidgetTester t) async {
      for (var i = 0; i < 8; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
        await t.pump(const Duration(milliseconds: 200));
      }
    }

    Future<void> refresh(WidgetTester t, Map<String, dynamic> next) async {
      home = next;
      final done = t.widget<RefreshIndicator>(find.byType(RefreshIndicator)).onRefresh();
      await settle(t);
      await done;
      await t.pump();
      expect(t.takeException(), isNull);
    }

    Future<void> close(WidgetTester t) async {
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 2));
    }

    double top(WidgetTester t, Finder f) => t.getTopLeft(f).dy;
    double scroll(WidgetTester t, Finder inside) =>
        t.state<ScrollableState>(find.descendant(of: inside, matching: find.byType(Scrollable)).first).position.pixels;

    testWidgets('الرأس يتحرك مع الصفحة نقطة بنقطة: الترحيب يختفي والبحث يثبت فوق، والمحتوى ما ينقز', (t) async {
      home = {
        'hero': {'enabled': false},
        'sections': [for (var i = 1; i < 7; i++) products(i, 'grid')],
      };
      await open(t);
      await settle(t);
      t.view.physicalSize = const Size(393, 852);
      await t.pump();
      final box = find.ancestor(of: find.text('ابحث في ملك المستقبل'), matching: find.byType(InkWell)).first;
      final hello = find.text('وش ودك تتسوق اليوم؟');
      final first = find.text('قسم 1');
      final p = t.state<ScrollableState>(find.byType(Scrollable).first).position;
      final y0 = top(t, box), c0 = top(t, first);
      expect(c0, greaterThan(t.getBottomLeft(box).dy), reason: 'المحتوى يبدأ تحت البحث');
      double? pinned;
      for (var y = 4.0; y <= 200; y += 4) {
        p.jumpTo(y);
        await t.pump();
        expect(top(t, first), closeTo(c0 - y, .01), reason: 'المحتوى يمشي مع الإصبع فقط');
        expect(top(t, box), closeTo((y0 - y).clamp(6, y0), .01), reason: '$y');
        if (top(t, box) < 6.01) pinned ??= y;
      }
      expect(pinned, inInclusiveRange(40, 64));
      expect(hello, findsNothing);
      expect(t.getSize(box).height, 44);
      // الصعود يرجّع كل شي مكانه
      p.jumpTo(0);
      await t.pump();
      expect(top(t, box), y0);
      expect(t.getSize(box).height, 48);
      expect(hello, findsOneWidget);
      // المنتجات خلف الترحيب تنضغط بعد النزول (الرأس ما يمنع اللمس إلا مربع البحث)
      p.jumpTo(300);
      await t.pump();
      expect(find.byType(InboxBell), findsNothing);
      expect(t.takeException(), isNull);
      await close(t);
    });

    testWidgets('كل ترتيب وشكل جديد يظهر: أقسام وبطاقات وعلامات ومنتج الأسبوع وسلايدر', (t) async {
      home = {
        'slider': _data(['a', 'b']),
        'hero': {'enabled': false},
        'product_week': week('classic', 1),
        'sections': [
          cards('soft'),
          products(1, 'carousel'),
          products(2, 'circles'),
          products(3, 'grid', style: 'dark'),
          {'type': 'brands', 'style': 'posters', 'title': ''},
        ],
      };
      await open(t);
      await settle(t);
      expect(find.byType(HomeSlider), findsOneWidget);
      expect(find.text('أسبوع 1'), findsOneWidget);
      expect(find.byType(StyledCategoryCard), findsNWidgets(2));
      expect(find.byType(CirclesView), findsOneWidget);
      expect(find.byType(BrandsPosters), findsOneWidget);
      expect(top(t, find.text('قسم 1')), lessThan(top(t, find.text('قسم 2'))));

      // منتج أسبوع آخر في نفس المكان
      await refresh(t, {...home, 'product_week': week('classic', 4)});
      expect(find.text('أسبوع 1'), findsNothing);
      expect(find.text('أسبوع 4'), findsOneWidget);

      // نفس الشكل ومنتج أسبوع آخر، ومكانه بين الأقسام؛ والأقسام بترتيب معكوس وأشكال أخرى
      await refresh(t, {
        ...home,
        'slider': _data(['c', 'd', 'e']),
        'product_week': week('classic', 2, at: 2),
        'sections': [
          {'type': 'brands', 'style': 'mosaic', 'title': ''},
          products(3, 'band'),
          products(2, 'bento'),
          products(1, 'carousel', style: 'circle'),
          cards('tiles'),
        ],
      });
      expect(_dot(t), 0);
      expect(_center(t), 'c');
      expect(find.text('أسبوع 4'), findsNothing);
      expect(top(t, find.text('أسبوع 2')), greaterThan(top(t, find.text('قسم 3'))));
      expect(top(t, find.text('أسبوع 2')), lessThan(top(t, find.text('قسم 2'))));
      expect(top(t, find.text('قسم 2')), lessThan(top(t, find.text('قسم 1'))));
      expect(find.byType(BrandsPosters), findsNothing);
      expect(top(t, find.byType(BrandsMosaic)), lessThan(top(t, find.text('قسم 3'))));
      expect(find.byType(CirclesView), findsNothing);
      expect(find.byType(BentoView), findsOneWidget);
      expect(find.byType(BandView), findsOneWidget);
      expect(find.byType(StyledProducts), findsOneWidget);
      expect(find.byType(StyledCategoryCard), findsNothing);
      expect(top(t, find.byType(CategoryTiles)), greaterThan(top(t, find.text('قسم 1'))));
      // «الشريط» خلفيته على القسم كله
      final band = find.ancestor(of: find.byType(BandView), matching: find.byType(Container)).first;
      expect((t.widget<Container>(band).decoration! as BoxDecoration).gradient, isNotNull);

      // بدون سلايدر، والأسبوع بالشكل الأصفر، ثم بدونه
      await refresh(t, {...home, 'slider': null, 'product_week': week('hero', 3)});
      expect(find.byType(HomeSlider), findsNothing);
      expect(find.byType(ProductWeekHero), findsOneWidget);
      await refresh(t, {...home, 'product_week': null});
      expect(find.byType(ProductWeekHero), findsNothing);
      expect(find.byType(ProductWeekCard), findsNothing);
      await close(t);
    });

    testWidgets('إيقاف شريط الشحن من لوحة التحكم يظهر عند سحب الصفحة', (t) async {
      home = {
        'sections': [products(1, 'grid')],
      };
      settings = {
        'app': {'ship_bar': true},
      };
      addTearDown(() => settings = {});
      await open(t);
      await settle(t);
      expect(find.byType(ShipBar), findsOneWidget);
      settings = {
        'app': {'ship_bar': false},
      };
      await refresh(t, home);
      expect(find.byType(ShipBar), findsNothing);
      await close(t);
    });

    testWidgets('كل طرق العرض وكل أشكال البطاقات تتبدل في نفس القسم، وبمنتجات جديدة', (t) async {
      home = {
        'sections': [products(1, 'grid')],
      };
      await open(t);
      await settle(t);
      var from = 0;
      for (final v in ['carousel', 'featured', 'list', 'spot', 'circles', 'bento', 'band', 'grid']) {
        from = from == 0 ? 50 : 0;
        await refresh(t, {
          'sections': [products(1, v, from: from)],
        });
        expect(find.text('منتج ${100 + from}'), findsWidgets, reason: v);
        expect(find.text('منتج ${150 - from}'), findsNothing, reason: v);
        final own = v != 'carousel' && v != 'grid';
        expect(find.byType(ProductViews), own ? findsOneWidget : findsNothing, reason: v);
        expect(find.byType(ProductStrip), v == 'carousel' ? findsOneWidget : findsNothing, reason: v);
        expect(find.byType(ProductGrid), v == 'grid' ? findsOneWidget : findsNothing, reason: v);
      }
      for (final st in psStyles.keys) {
        for (final v in ['carousel', 'grid']) {
          await refresh(t, {
            'sections': [products(1, v, style: st)],
          });
          final w = t.widget<StyledProducts>(find.byType(StyledProducts));
          expect((w.style, w.grid), (st, v == 'grid'));
        }
      }
      await close(t);
    });

    testWidgets('تغيّر الترتيب: مكان التمرير والتبويب المختار يبقيان مع قسمهما', (t) async {
      home = {
        'sections': [tabs(7), tabs(8), products(1, 'circles'), products(2, 'circles')],
      };
      await open(t);
      await settle(t);
      Finder row(int id) => find.ancestor(of: find.text('قسم $id'), matching: find.byType(Reveal));
      await t.tap(find.text('قسم8/2'));
      await settle(t);
      expect(find.text('منتج 8020'), findsOneWidget);
      await t.drag(
        find.descendant(of: row(2), matching: find.byType(Scrollable)).first,
        const Offset(260, 0),
        kind: PointerDeviceKind.touch,
      );
      await settle(t);
      final at = scroll(t, row(2));
      expect(at, greaterThan(100));

      await refresh(t, {
        'sections': [products(2, 'circles'), tabs(8), products(1, 'circles'), tabs(7)],
      });
      expect(scroll(t, row(2)), at);
      expect(scroll(t, row(1)), 0);
      expect(find.text('منتج 8020'), findsOneWidget);
      expect(find.text('منتج 7010'), findsOneWidget);
      await close(t);
    });
  });
}
