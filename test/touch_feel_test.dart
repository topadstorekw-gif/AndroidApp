import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:topad/core/cart.dart';
import 'package:topad/core/library.dart';
import 'package:topad/core/models.dart';
import 'package:topad/core/touch_feel.dart';
import 'package:topad/widgets/card_designs.dart';
import 'package:topad/widgets/deals_box.dart';
import 'package:topad/widgets/product_card.dart';
import 'package:topad/widgets/product_styles.dart';
import 'package:topad/widgets/search_suggest.dart';
import 'package:topad/widgets/trimmed_photo.dart';

/// 1.0.10 (طلب المالك): الدخول لمنتج بالغلط أثناء التمرير، وسرعة التمرير، والصور الصغيرة في البطاقات

Product item(int id, {int photos = 1}) => Product(
  id: id,
  slug: 'p$id',
  name: 'منتج $id',
  price: 10,
  stock: 50,
  image: '',
  images: photos > 1 ? List.filled(photos, '') : const [],
);

/// كم مرة انفتحت صفحة منتج
class Opens extends NavigatorObserver {
  int n = 0;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (previousRoute != null) n++;
  }
}

late Opens opens;

/// صفحة طويلة من الصفوف مثل الرئيسية
Future<void> page(WidgetTester t, {int photos = 1, String? style}) async {
  t.view
    ..physicalSize = const Size(440, 956)
    ..devicePixelRatio = 1;
  addTearDown(t.view.reset);
  opens = Opens();
  await t.pumpWidget(
    MultiProvider(
      key: UniqueKey(),
      providers: [
        ChangeNotifierProvider(create: (_) => Cart()),
        ChangeNotifierProvider(create: (_) => Library()),
      ],
      child: MaterialApp(
        scrollBehavior: const CalmScrollBehavior(),
        navigatorObservers: [opens],
        builder: (_, app) => Directionality(textDirection: TextDirection.rtl, child: app!),
        home: Scaffold(
          body: ListView(
            children: [
              for (var s = 0; s < 40; s++)
                SizedBox(
                  key: ValueKey('row$s'),
                  child: style == null
                      ? ProductStrip(products: [for (var i = 0; i < 20; i++) item(s * 100 + i, photos: photos)])
                      : StyledProducts(
                          style: style,
                          products: [for (var i = 0; i < 20; i++) item(s * 100 + i, photos: photos)],
                        ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
  await t.pump(const Duration(milliseconds: 300));
}

ScrollPosition vertical(WidgetTester t) => t.stateList<ScrollableState>(find.byType(Scrollable)).first.position;

ScrollPosition firstRow(WidgetTester t) => t
    .state<ScrollableState>(
      find.descendant(of: find.byKey(const ValueKey('row0')), matching: find.byType(Scrollable)).first,
    )
    .position;

/// داخل صورة أول بطاقة (يمين الشاشة)
const _photo = Offset(330, 90);

Future<void> run(WidgetTester t, int ms) async {
  for (var i = 0; i < ms ~/ 16; i++) {
    await t.pump(const Duration(milliseconds: 16));
  }
}

/// يغلق الصفحة ومؤقتاتها (صفحة المنتج تطلب من الخادم وتفشل في الاختبار)
Future<void> close(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 5));
  t.takeException();
}

Future<void> touch(WidgetTester t, Offset by) async {
  final g = await t.startGesture(_photo);
  for (var i = 1; i <= 4; i++) {
    await g.moveBy(by / 4, timeStamp: Duration(milliseconds: 10 * i));
    await t.pump(const Duration(milliseconds: 10));
  }
  await g.up(timeStamp: const Duration(milliseconds: 45));
  await t.pump(const Duration(milliseconds: 50));
}

void main() {
  // خط التطبيق الحقيقي: خط الاختبار الافتراضي أعرض ويُخرج النصوص عن مكانها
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
  tearDown(() => CardDesigns.style.value = 0);

  final ios = TargetPlatformVariant.only(TargetPlatform.iOS);

  for (final (name, design, style) in [('الأساسي', 0, null), ('التصميم 2', 2, null), ('شكل قسم', 0, 'clean')]) {
    testWidgets('$name: السحبة القصيرة لا تفتح المنتج، والضغط يفتحه', (t) async {
      CardDesigns.style.value = design;
      for (final photos in [1, 3]) {
        for (final d in [10.0, 14.0, 17.0, 30.0]) {
          for (final by in [Offset(d, 0), Offset(-d, 0), Offset(0, d), Offset(0, -d)]) {
            await page(t, photos: photos, style: style);
            await touch(t, by);
            expect(opens.n, 0, reason: 'صور $photos، سحبة $by');
          }
        }
        for (final by in [Offset.zero, const Offset(5, 3)]) {
          await page(t, photos: photos, style: style);
          await touch(t, by);
          expect(opens.n, 1, reason: 'صور $photos، ضغطة $by');
          await close(t);
        }
      }
    }, variant: ios);
  }

  for (final photos in [1, 3]) {
    testWidgets('لمس الصف وهو يتحرك يوقفه فقط ($photos صور)', (t) async {
      for (final wait in [48, 96, 176]) {
        await page(t, photos: photos);
        final row = firstRow(t);
        // السحب على صور المنتج يقلّبها، وبعد آخر صورة يكمل على الصف
        for (var i = 1; i < photos; i++) {
          await t.flingFrom(_photo, const Offset(100, 0), 1500);
          await run(t, 900);
        }
        expect(row.pixels, 0);
        await t.flingFrom(_photo, const Offset(100, 0), 2500);
        await run(t, wait);
        expect(row.isScrollingNotifier.value, isTrue, reason: '$wait');
        await t.tapAt(_photo);
        await t.pump(const Duration(milliseconds: 50));
        expect(opens.n, 0, reason: '$wait');
        // بعد ما يوقف، الضغط يفتح كالعادة
        await run(t, 2500);
        expect(row.isScrollingNotifier.value, isFalse);
        await t.tapAt(_photo);
        await t.pump(const Duration(milliseconds: 50));
        expect(opens.n, 1, reason: '$wait');
        await close(t);
      }
    }, variant: ios);
  }

  testWidgets('السحبة تكمل مع سرعة الإصبع وتقف على بداية بطاقة', (t) async {
    for (final (style, photos) in [(null, 1), (null, 3), ('clean', 1)]) {
      for (final (v, least, most) in [(800.0, 0.9, 3.05), (2500.0, 2.9, 5.05), (7000.0, 3.9, 6.05)]) {
        await page(t, style: style, photos: photos);
        final row = firstRow(t);
        for (var i = 1; i < photos; i++) {
          await t.flingFrom(_photo, const Offset(100, 0), 1500);
          await run(t, 900);
        }
        await t.flingFrom(_photo, const Offset(100, 0), v);
        await run(t, 2500);
        final step = (row as ScrollPositionWithSingleContext).physics is CardSnapPhysics
            ? (row.physics as CardSnapPhysics).itemExtent
            : 0;
        final cards = row.pixels / step;
        expect(cards, inInclusiveRange(least, most), reason: '$style $photos $v');
        expect((cards - cards.round()).abs(), lessThan(0.02), reason: '$style $v $cards');
      }
    }
  }, variant: ios);

  test('صفوف المنتجات: كل السرعات والمقاسات تبدأ بسرعة الإصبع وتهدأ بالتدريج وتقف على بطاقة', () {
    for (final (view, step) in [(320.0, 162.0), (390.0, 174.0), (440.0, 195.0), (820.0, 210.0), (1180.0, 210.0)]) {
      final row = CardSnapPhysics(itemExtent: step, parent: const BouncingScrollPhysics());
      for (final from in [step * 6, step * 6 + 20, step * 6.5, step * 7 - 20]) {
        for (final v in [30.0, 120.0, 400.0, 900.0, 1500.0, 2500.0, 4000.0, 8000.0]) {
          for (final side in [1, -1]) {
            final m = FixedScrollMetrics(
              pixels: from,
              minScrollExtent: 0,
              maxScrollExtent: step * 30,
              viewportDimension: view,
              axisDirection: AxisDirection.left,
              devicePixelRatio: 3,
            );
            final why = 'شاشة $view من $from سرعة ${v * side}';
            final sim = row.createBallisticSimulation(m, v * side)!;
            expect(sim.dx(0), closeTo(v * side, 1), reason: why);
            var at = from, time = 0.0, top = v;
            while (!sim.isDone(time) && time < 5) {
              time += 1 / 120;
              final x = sim.x(time);
              expect((x - at) * side, greaterThan(-0.5), reason: 'يرجع: $why');
              top = math.max(top, sim.dx(time).abs());
              at = x;
            }
            expect(time, lessThan(1.3), reason: why);
            expect((at / step - (at / step).round()).abs(), lessThan(0.01), reason: why);
            final moved = (at - from) * side;
            expect(moved, greaterThanOrEqualTo(math.min(v * .26, view * 2) * .6 - 1), reason: 'وقف بدري: $why');
            expect(moved, lessThanOrEqualTo(view * 2 + step), reason: why);
            // السحبة الفعلية ما تتسارع بعد الإفلات
            if (v >= 1500) expect(top, closeTo(v, 1), reason: 'تسارع: $why');
          }
        }
      }
    }
  });

  testWidgets('النزول أهدأ شوي من الافتراضي، ونهايته ناعمة بدون وقوف مفاجئ، والأطراف كما هي', (t) async {
    const calm = CalmScrollPhysics(parent: RangeMaintainingScrollPhysics());
    const normal = BouncingScrollPhysics(parent: RangeMaintainingScrollPhysics());
    await page(t);
    final at = vertical(t);
    at.jumpTo(3000);
    (double, double) glide(ScrollPhysics p, double v) {
      final s = p.createBallisticSimulation(at, v)!;
      var time = 0.0;
      while (!s.isDone(time) && time < 10) {
        time += 0.004;
      }
      return (s.x(time) - 3000, time);
    }

    for (final v in [1000.0, 2000.0, 4000.0, -2000.0]) {
      final (a, ta) = glide(calm, v);
      final (b, tb) = glide(normal, v);
      expect(a.sign, v.sign);
      expect(a.abs(), inInclusiveRange(b.abs() * 0.8, b.abs() * 0.98), reason: '$v: $a بدل $b');
      expect(ta, inInclusiveRange(1.1, tb - .3), reason: '$v: $ta بدل $tb');
    }
    // فيزياء الصفحة الفعلية
    expect('${vertical(t).physics}', contains('CalmScrollPhysics'));
    // الشد عند الطرف (السحب للتحديث) بنفس الثقل
    at.jumpTo(0);
    at.correctPixels(-60);
    expect(calm.applyPhysicsToUserOffset(at, 10), normal.applyPhysicsToUserOffset(at, 10));
    at.correctPixels(0);
  }, variant: ios);

  testWidgets('السحبة تكمل بنعومة حتى لو تغيّر ارتفاع الصفحة أثناءها (شريط يختفي)', (t) async {
    Future<double> fling({required bool resize}) async {
      final bar = ValueNotifier(resize ? 90.0 : 0.0);
      await t.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          scrollBehavior: const CalmScrollBehavior(),
          home: Column(
            children: [
              Expanded(
                child: ListView.builder(
                  itemCount: 400,
                  itemExtent: 100,
                  itemBuilder: (_, i) => ColoredBox(color: Colors.white, child: Text('$i')),
                ),
              ),
              ValueListenableBuilder(
                valueListenable: bar,
                builder: (_, h, _) => SizedBox(height: h),
              ),
            ],
          ),
        ),
      );
      final p = vertical(t);
      await t.fling(find.byType(ListView), const Offset(0, -200), 1500);
      await t.pump(); // أول إطار يبدأ الحركة
      var last = p.pixels, stuck = 0;
      for (var i = 0; i < 180; i++) {
        if (bar.value > 0) bar.value = (bar.value - 6).clamp(0, 90);
        await t.pump(const Duration(milliseconds: 16));
        if (i > 0 && i < 40 && p.pixels - last < 1) stuck++;
        last = p.pixels;
      }
      expect(stuck, 0, reason: 'ما توقف بنص الطريق');
      return p.pixels;
    }

    final plain = await fling(resize: false), moving = await fling(resize: true);
    expect(moving, closeTo(plain, plain * .06));
  }, variant: ios);

  testWidgets('الأندرويد: تمرير النظام كما هو', (t) async {
    await page(t);
    expect('${vertical(t).physics}', allOf(contains('ClampingScrollPhysics'), isNot(contains('Calm'))));
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  group('قص الفراغ الأبيض', () {
    /// صورة 100×100 بلون [bg] وفيها مستطيل [box] بلون [fg]
    Uint8List px(Rect box, {int bg = 255, int alpha = 255, int fg = 40}) {
      final b = Uint8List(100 * 100 * 4);
      for (var y = 0; y < 100; y++) {
        for (var x = 0; x < 100; x++) {
          final inside = box.contains(Offset(x + 0.5, y + 0.5));
          final i = (y * 100 + x) * 4;
          b.fillRange(i, i + 3, inside ? fg : bg * alpha ~/ 255);
          b[i + 3] = inside ? 255 : alpha;
        }
      }
      return b;
    }

    test('المنتج الصغير يُقص حوله بهامش، والخلفية الشفافة مثل البيضاء', () {
      const box = Rect.fromLTRB(20, 25, 80, 75);
      for (final alpha in [255, 0]) {
        final c = TrimmedPhoto.contentBox(px(box, alpha: alpha), 100, 100)!;
        expect(c.left, inInclusiveRange(0.16, 0.19));
        expect(c.top, inInclusiveRange(0.21, 0.24));
        expect(c.right, inInclusiveRange(0.81, 0.84));
        expect(c.bottom, inInclusiveRange(0.76, 0.79));
      }
    });

    test('الممتلئة والملوّنة والبيضاء كلها كما هي', () {
      expect(TrimmedPhoto.contentBox(px(const Rect.fromLTRB(1, 1, 99, 99)), 100, 100), isNull);
      expect(TrimmedPhoto.contentBox(px(const Rect.fromLTRB(30, 30, 60, 60), bg: 200), 100, 100), isNull);
      expect(TrimmedPhoto.contentBox(px(Rect.zero), 100, 100), isNull);
    });

    test('المنتج الصغير جداً لا يُكبَّر أكثر من اللازم', () {
      final c = TrimmedPhoto.contentBox(px(const Rect.fromLTRB(48, 48, 53, 53)), 100, 100)!;
      expect(c.width, closeTo(0.45, 0.01));
      expect(c.contains(const Offset(0.5, 0.5)), isTrue);
    });

    test('الزجاج الشفاف الخفيف جنب المنتج لا يُقص (حماية شاشة)', () {
      // جهاز غامق وجنبه زجاج يفرق عن الخلفية 7 درجات فقط
      final b = px(const Rect.fromLTRB(20, 20, 50, 80));
      for (var y = 20; y < 80; y++) {
        for (var x = 55; x < 80; x++) {
          b.fillRange((y * 100 + x) * 4, (y * 100 + x) * 4 + 3, 248);
        }
      }
      expect(TrimmedPhoto.contentBox(b, 100, 100)!.right, greaterThan(0.8));
    });

    test('خلفية رمادية فاتحة جداً متساوية: يُقص حول المنتج فقط', () {
      final c = TrimmedPhoto.contentBox(px(const Rect.fromLTRB(30, 20, 70, 80), bg: 247), 100, 100)!;
      expect(c.left, inInclusiveRange(0.25, 0.29));
      expect(c.top, inInclusiveRange(0.15, 0.19));
    });

    testWidgets('العرض: المنتج يكبر في مكانه، والممتلئة والخربانة كما هي، والانتقال لصفحة المنتج يرجعها كاملة', (
      t,
    ) async {
      Future<ui.Image> make(Rect box) async {
        final rec = ui.PictureRecorder();
        ui.Canvas(rec)
          ..drawColor(const Color(0xFFFFFFFF), BlendMode.src)
          ..drawRect(box, Paint()..color = const Color(0xFF224466));
        return rec.endRecording().toImage(400, 400);
      }

      final key = GlobalKey();

      /// حدود المنتج (غير الأبيض) على الشاشة داخل مربع 200×200
      Future<Rect> drawn(ImageProvider image, {Animation<double>? toFull}) async {
        await t.pumpWidget(
          Directionality(
            textDirection: TextDirection.rtl,
            child: Center(
              child: RepaintBoundary(
                key: key,
                child: ColoredBox(
                  color: const Color(0xFFFFFFFF),
                  child: SizedBox.square(dimension: 200, child: TrimmedPhoto(image, toFull: toFull)),
                ),
              ),
            ),
          ),
        );
        for (var i = 0; i < 5; i++) {
          await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
          await t.pump();
        }
        final box = await t.runAsync(() async {
          final img = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage();
          final d = (await img.toByteData())!;
          var l = 200, u = 200, r = 0, b = 0;
          for (var y = 0; y < 200; y++) {
            for (var x = 0; x < 200; x++) {
              if (d.getUint8((y * 200 + x) * 4) > 200) continue;
              if (x < l) l = x;
              if (x > r) r = x;
              if (y < u) u = y;
              if (y > b) b = y;
            }
          }
          return Rect.fromLTRB(l.toDouble(), u.toDouble(), r + 1, b + 1);
        });
        return box!;
      }

      // المنتج نصف الصورة وعلى جنب: يصير تقريباً بعرض المربع كله وفي وسطه
      final small = _Fixed((await t.runAsync(() => make(const Rect.fromLTRB(40, 100, 240, 260))))!);
      final a = await drawn(small);
      expect(a.width, inInclusiveRange(180, 192));
      expect(a.height, inInclusiveRange(143, 156));
      expect(a.center.dx, closeTo(100, 2));
      expect(a.center.dy, closeTo(100, 2));
      // آخر حركة الانتقال = الصورة كاملة، وأولها = البطاقة
      final end = await drawn(small, toFull: const AlwaysStoppedAnimation(1));
      expect(end.left, closeTo(20, 1.5));
      expect(end.width, closeTo(100, 2));
      expect((await drawn(small, toFull: const AlwaysStoppedAnimation(0))).width, closeTo(a.width, 1));
      // ممتلئة
      final full = _Fixed((await t.runAsync(() => make(const Rect.fromLTRB(4, 4, 396, 396))))!);
      expect((await drawn(full)).width, closeTo(196, 1.5));
    });
  });

  testWidgets('صورة البطاقة تثبت تحت الإصبع إذا وقف السحب، وترجع لبداية بطاقة بعد الإفلات', (t) async {
    await page(t, photos: 3);
    final row = firstRow(t);
    for (var i = 1; i < 3; i++) {
      await t.flingFrom(_photo, const Offset(100, 0), 1500);
      await run(t, 900);
    }
    final g = await t.startGesture(_photo);
    for (var i = 0; i < 11; i++) {
      await g.moveBy(const Offset(10, 0));
      await t.pump(const Duration(milliseconds: 16));
    }
    final held = row.pixels;
    expect(held, greaterThan(40));
    await run(t, 500);
    expect(row.pixels, held);
    await g.up();
    await run(t, 1500);
    final step = (row.physics as CardSnapPhysics).itemExtent;
    expect((row.pixels / step - (row.pixels / step).round()).abs(), lessThan(0.02));
  }, variant: ios);

  testWidgets('الصف يقف على بداية بطاقة بعد تدوير الجوال', (t) async {
    final products = [for (var i = 0; i < 20; i++) item(i)];
    Future<void> show(Size size) async {
      t.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      await t.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => Cart()),
            ChangeNotifierProvider(create: (_) => Library()),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: ListView(
                children: [StyledProducts(style: 'clean', products: products)],
              ),
            ),
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 300));
    }

    addTearDown(t.view.reset);
    await show(const Size(393, 852));
    await show(const Size(852, 393));
    final list = find.descendant(of: find.byType(StyledProducts), matching: find.byType(ListView));
    final step = t.widget<ListView>(list).itemExtent!;
    await t.fling(list, const Offset(-150, 0), 1500);
    await run(t, 2000);
    final at = t.state<ScrollableState>(find.descendant(of: list, matching: find.byType(Scrollable)).first).position;
    expect(at.pixels, greaterThan(0));
    expect((at.pixels / step - (at.pixels / step).round()).abs(), lessThan(0.02));
  }, variant: ios);

  testWidgets('اقتراحات البحث: السحبة القصيرة لا تفتح المنتج، والضغط يفتحه', (t) async {
    t.view
      ..physicalSize = const Size(440, 956)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final products = [for (var i = 1; i <= 6; i++) item(i)];
    for (final style in [1, 2, 3]) {
      for (final list in [false, true]) {
        var n = 0;
        await t.pumpWidget(
          MultiProvider(
            key: UniqueKey(),
            providers: [
              ChangeNotifierProvider(create: (_) => Cart()),
              ChangeNotifierProvider(create: (_) => Library()),
            ],
            child: MaterialApp(
              theme: ThemeData(fontFamily: 'Cairo'),
              home: Scaffold(
                body: SearchSuggestions(
                  style: style,
                  listMode: list,
                  onView: () {},
                  d: SuggestData(
                    text: 'منتج',
                    past: const [],
                    categories: const [],
                    products: products,
                    total: 6,
                    onSubmit: (_) {},
                    onFill: (_) {},
                    onCategory: (_) {},
                    onProduct: (_) => n++,
                  ),
                ),
              ),
            ),
          ),
        );
        await t.pump(const Duration(milliseconds: 300));
        final at = t.getCenter(find.textContaining('منتج 1', findRichText: true).first);
        for (final by in [const Offset(0, -10), const Offset(0, -16), const Offset(13, 0)]) {
          final g = await t.startGesture(at);
          await g.moveBy(by / 2);
          await g.moveBy(by / 2);
          await g.up();
          await t.pump(const Duration(milliseconds: 400));
          expect(n, 0, reason: 'شكل $style قائمة $list $by');
        }
        await t.tapAt(at);
        expect(n, 1, reason: 'شكل $style قائمة $list');
        await t.pump(const Duration(milliseconds: 400));
      }
    }
  }, variant: ios);

  testWidgets('بوكس العروض: السحبة القوية تكمل وتقف على بداية بطاقة، وآخر بطاقة توصلها', (t) async {
    t.view
      ..physicalSize = const Size(440, 956)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        scrollBehavior: const CalmScrollBehavior(),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: ListView(
              children: [
                DealsBox(
                  section: {
                    'id': 1,
                    'title': 'عروض',
                    'products': [
                      for (var i = 1; i <= 12; i++) {'id': i, 'slug': 'p$i', 'name': 'منتج $i', 'price': 5, 'stock': 5},
                    ],
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await t.pump();
    final list = find.descendant(of: find.byType(DealsBox), matching: find.byType(ListView));
    final at = t.state<ScrollableState>(find.descendant(of: list, matching: find.byType(Scrollable)).first).position;
    final step = t.widget<ListView>(list).itemExtent!;
    await t.fling(list, const Offset(100, 0), 5000);
    await run(t, 2000);
    expect(at.pixels / step, closeTo((at.pixels / step).round(), 0.02));
    expect(at.pixels / step, inInclusiveRange(2.9, 7.05));
    at.jumpTo(at.maxScrollExtent);
    await run(t, 1000);
    final last = t.getRect(find.text('منتج 12'));
    expect(last.left, greaterThanOrEqualTo(12));
    expect(at.pixels, closeTo(at.maxScrollExtent, 1));
    await close(t);
  }, variant: ios);
}

class _Fixed extends ImageProvider<_Fixed> {
  const _Fixed(this.img);

  final ui.Image img;

  @override
  Future<_Fixed> obtainKey(ImageConfiguration configuration) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(_Fixed key, ImageDecoderCallback decode) =>
      OneFrameImageStreamCompleter(SynchronousFuture(ImageInfo(image: img)));
}
