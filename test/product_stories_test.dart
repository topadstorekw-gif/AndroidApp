import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:topad/core/auth.dart';
import 'package:topad/core/cart.dart';
import 'package:topad/core/i18n.dart';
import 'package:topad/core/library.dart';
import 'package:topad/core/theme.dart';
import 'package:topad/screens/listing_screen.dart';
import 'package:topad/screens/product_screen.dart';
import 'package:topad/widgets/common.dart';
import 'package:topad/widgets/fill_photo.dart';
import 'package:topad/widgets/product_stories.dart';

const _long = 'سماعه هايبر اكس ابره كلاود III 3 الاصدار الجديد المصغر Hyperx EarBuds Cloud III 3.5mm';

Map<String, dynamic> _data({int n = 3, int stock = 5, int seconds = 6}) => {
  'seconds': seconds,
  'products': [
    for (var i = 1; i <= n; i++)
      {
        'id': i,
        'slug': 'p$i',
        'name': '$_long $i',
        'price': 1123.0,
        'old': i.isOdd ? 1328.0 : null,
        'stock': stock,
        'image': 'https://x.test/$i.webp',
        'thumb': 'https://x.test/$i-t.webp',
      },
  ],
};

/// صورة، منتج، صورة: كما يرسلها الخادم من 1.0.15
Map<String, dynamic> _mixed({String link = '/c/audio', int w = 1080, int h = 1920}) => {
  ..._data(n: 1),
  'items': [
    {
      'type': 'image',
      'id': 'sabc1234',
      'name': 'عروض الشتاء',
      'image': 'https://x.test/a.webp',
      'w': w,
      'h': h,
      'link': link,
    },
    {'type': 'product', ...(_data(n: 1)['products'] as List).first as Map},
    {
      'type': 'image',
      'id': 'sdef5678',
      'name': 'انستا',
      'image': 'https://x.test/b.webp',
      'link': 'https://instagram.com/x',
    },
    {'type': 'video', 'id': 'x', 'slug': 'x', 'name': 'نوع جديد'},
    {'type': 'image', 'id': 'sbad', 'name': 'بدون رابط', 'image': 'https://x.test/c.webp', 'link': ''},
  ],
};

late Cart _cart;

Future<void> _show(
  WidgetTester t,
  Object? raw, {
  Size size = const Size(393, 852),
  double text = 1,
  bool still = false,
}) async {
  t.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(t.view.reset);
  _cart = Cart();
  await t.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: _cart),
        ChangeNotifierProvider(create: (_) => Library()),
        ChangeNotifierProvider(create: (_) => Auth()),
      ],
      child: MaterialApp(
        theme: buildTheme(),
        builder: (context, app) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: still, textScaler: TextScaler.linear(text)),
          child: Directionality(textDirection: L.en ? TextDirection.ltr : TextDirection.rtl, child: app!),
        ),
        home: Scaffold(body: ListView(children: [const SizedBox(height: 100), ?ProductStories.maybe(raw)])),
      ),
    ),
  );
  await t.pump();
}

final _viewer = find.byType(StoryViewer);
Finder _circle(int i) => find.descendant(of: find.byType(ProductStories), matching: find.text('$_long $i'));
Finder _in(String s) => find.descendant(of: _viewer, matching: find.text(s));

Future<void> _open(WidgetTester t, [int i = 1]) async {
  await t.tap(_circle(i));
  await t.pump();
  await t.pump(const Duration(milliseconds: 400));
  await t.pump();
}

Future<void> _closed(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 400));
  await t.pump(const Duration(seconds: 2));
  expect(_viewer, findsNothing);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() {
    L.en = false;
    AppColors.dark = false;
  });

  test('بدون بيانات أو خادم قديم: لا يظهر شيء', () {
    expect(ProductStories.maybe(null), isNull);
    expect(ProductStories.maybe({'seconds': 6, 'products': []}), isNull);
    expect(ProductStories.maybe({'products': 'x'}), isNull);
    expect((ProductStories.maybe({..._data(), 'seconds': 0}) as ProductStories).seconds, 6);
  });

  testWidgets('الدائرة: الاسم القصير من اللوحة، والعارض باسم المنتج الكامل، ونص الدائرة الأخيرة يبان على كل عرض', (
    t,
  ) async {
    final raw = {
      'seconds': 6,
      'items': [
        for (final p in _data(n: 14)['products'] as List)
          {'type': 'product', ...p as Map, if (p['id'] == 1) 'short': '12 برو أسود'},
      ],
    };
    for (final (w, text) in [(320.0, 1.0), (360.0, 1.4), (393.0, 1.0), (440.0, 1.0), (820.0, 1.0), (1180.0, 1.0)]) {
      await _show(t, raw, size: Size(w, 900), text: text);
      await t.pump(const Duration(milliseconds: 50));
      expect(find.text('12 برو أسود'), findsOneWidget);
      expect(_circle(1), findsNothing);
      expect(_circle(2), findsOneWidget);
      final step = t.getCenter(find.text('12 برو أسود')).dx - t.getCenter(_circle(2)).dx;
      expect(step, inInclusiveRange(80, 105));
      expect(((w - 8) / step) % 1, closeTo(.5, .01), reason: '$w');
      expect(t.takeException(), isNull);
    }
    await t.tap(find.text('12 برو أسود'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(_in('$_long 1'), findsOneWidget);
  });

  testWidgets('ينتقل لحاله بعد المدة، وبعد الأخير يغلق، والمشاهد يُحفظ', (t) async {
    await _show(t, _data(n: 2, seconds: 4));
    await _open(t);
    expect(_in('$_long 1'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 3800));
    expect(_in('$_long 1'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 300));
    await t.pump();
    expect(_in('$_long 2'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 4100));
    await _closed(t);
    expect((await SharedPreferences.getInstance()).getStringList('stories_seen_v1'), ['1', '2']);
  });

  testWidgets('اللمس: يسار التالي ويمين السابق (وبالإنجليزي العكس)، والضغط المطوّل يوقف فقط', (t) async {
    for (final en in [false, true]) {
      L.en = en;
      await _show(t, _data());
      final next = Offset(en ? 330 : 60, 350), back = Offset(en ? 60 : 330, 350);
      await _open(t);
      await t.tapAt(next);
      await t.pump();
      expect(_in('$_long 2'), findsOneWidget);
      await t.tapAt(back);
      await t.pump();
      expect(_in('$_long 1'), findsOneWidget);
      final g = await t.startGesture(next);
      await t.pump(const Duration(seconds: 20));
      expect(_in('$_long 1'), findsOneWidget, reason: 'متوقف والإصبع عليه');
      await g.up();
      await t.pump();
      expect(_in('$_long 1'), findsOneWidget, reason: 'رفع الإصبع بعد ضغط مطوّل لا ينتقل');
      await t.pump(const Duration(milliseconds: 6100));
      await t.pump();
      expect(_in('$_long 2'), findsOneWidget, reason: 'يكمل بعد رفع الإصبع');
      await t.tap(find.byIcon(Icons.close_rounded));
      await _closed(t);
    }
  });

  testWidgets('الجوال بالعرض: كل المكان الفارغ جهة الكرت ينقل للتالي، ويمين الصورة السابق، والأزرار كما هي', (t) async {
    for (final size in const [Size(844, 390), Size(667, 375), Size(1180, 820)]) {
      for (final en in [false, true]) {
        L.en = en;
        await _show(t, _data(), size: size);
        double x(double v) => en ? size.width - v : v;
        final name = find.descendant(of: _viewer, matching: find.text('$_long 1'));
        for (final p in [
          (WidgetTester _) => Offset(x(6), size.height * .6),
          (WidgetTester _) => Offset(x(size.width * .25), size.height - 6),
          (WidgetTester _) => Offset(x(size.width * .6), size.height * .6),
          (WidgetTester t) => t.getCenter(name),
        ]) {
          await _open(t);
          await t.tapAt(p(t));
          await t.pump();
          expect(_in('$_long 2'), findsOneWidget, reason: '$size $en');
          await t.tapAt(Offset(x(size.width * .92), size.height * .6));
          await t.pump();
          expect(_in('$_long 1'), findsOneWidget, reason: 'السابق $size $en');
          await t.tap(find.byIcon(Icons.close_rounded));
          await _closed(t);
        }
        await _open(t);
        await t.tap(find.descendant(of: _viewer, matching: find.byType(AmazonButton)));
        await t.pump();
        expect(_in('$_long 1'), findsOneWidget, reason: 'زر السلة لا ينقل');
        expect(_cart.count, 1);
        await t.pump(const Duration(seconds: 2));
        await t.tap(find.byIcon(Icons.close_rounded));
        await _closed(t);
      }
    }
  });

  testWidgets('السحب لتحت: القصير يرجع والطويل يغلق', (t) async {
    await _show(t, _data());
    await _open(t);
    await t.dragFrom(const Offset(200, 300), const Offset(0, 70));
    await t.pump(const Duration(milliseconds: 400));
    expect(_viewer, findsOneWidget);
    expect(_in('$_long 1'), findsOneWidget);
    await t.dragFrom(const Offset(200, 300), const Offset(0, 200));
    await _closed(t);
  });

  testWidgets('أضف للسلة: تنضاف قطعة وحدة بضغطتين سريعتين، والوقت ينتظر، والنفاد يوضّح', (t) async {
    await _show(t, _data(stock: 1));
    await _open(t);
    await t.pump(const Duration(milliseconds: 5000));
    await t.tap(find.text('أضف للسلة'));
    await t.pump();
    expect(_cart.count, 1);
    expect(_in('تمت الإضافة'), findsOneWidget);
    await t.tap(find.text('تمت الإضافة'));
    expect(_cart.count, 1);
    await t.pump(const Duration(milliseconds: 1400));
    expect(_in('$_long 1'), findsOneWidget, reason: 'لا ينتقل قبل ما يشوف التأكيد');
    await t.pump(const Duration(milliseconds: 200));
    await t.tap(find.text('أضف للسلة'));
    await t.pump();
    expect(_in('لا توجد كمية إضافية متوفرة'), findsOneWidget);
    expect(_cart.count, 1);
    await t.pump(const Duration(milliseconds: 1600));
    await t.tap(find.byIcon(Icons.close_rounded));
    await _closed(t);
  });

  testWidgets('رؤية المنتج بالكامل ثم الرجوع: نفس المنتج ويكمل', (t) async {
    await _show(t, _data());
    await _open(t, 2);
    await t.tap(find.text('رؤية المنتج بالكامل'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.byType(ProductScreen), findsOneWidget);
    await t.pump(const Duration(seconds: 15));
    t.state<NavigatorState>(find.byType(Navigator).first).pop();
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.byType(ProductScreen), findsNothing);
    expect(_in('$_long 2'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 6100));
    await t.pump();
    expect(_in('$_long 3'), findsOneWidget);
    await t.tap(find.byIcon(Icons.close_rounded));
    await _closed(t);
  });

  testWidgets('تقليل الحركة: المدة تبقى كما هي', (t) async {
    await _show(t, _data(), still: true);
    await _open(t);
    await t.pump(const Duration(milliseconds: 5000));
    expect(_in('$_long 1'), findsOneWidget);
    await t.tap(find.byIcon(Icons.close_rounded));
    await _closed(t);
  });

  testWidgets('كل المقاسات: لا شيء يطلع برّا، والأزرار والصورة ظاهرة', (t) async {
    for (final size in const [
      Size(320, 568), Size(360, 640), Size(393, 852), Size(844, 390), Size(667, 375), //
      Size(820, 1180), Size(1180, 820), Size(1376, 1032), Size(780, 800),
    ]) {
      for (final (text, en, dark) in [(1.0, false, false), (1.6, false, true), (1.6, true, false)]) {
        L.en = en;
        AppColors.dark = dark;
        await _show(t, _data(n: 20), size: size, text: text);
        expect(t.takeException(), isNull, reason: 'rail $size $text');
        await _open(t);
        expect(t.takeException(), isNull, reason: 'viewer $size $text');
        final see = t.getRect(find.byType(AmazonButton));
        expect(
          see.bottom + 60 <= size.height && see.left >= 0 && see.right <= size.width,
          isTrue,
          reason: '$size $see',
        );
        // فاتح دائماً: الكلام غامق حتى في الليلي
        for (final x in t.widgetList<RichText>(find.descendant(of: _viewer, matching: find.byType(RichText)))) {
          final color = x.text.style?.color;
          if (x.text.toPlainText().contains(RegExp('رؤية|View full|ملك|King|$_long'))) {
            expect(color, const Color(0xFF0F1111), reason: x.text.toPlainText());
          }
        }
        final photo = t.getSize(find.descendant(of: _viewer, matching: find.byType(NetImage)));
        expect(photo.height, greaterThan(90), reason: '$size $text $photo');
        await t.tap(find.byIcon(Icons.close_rounded));
        await _closed(t);
      }
    }
  });

  testWidgets('القسم دائرة واحدة باسمه: تفتح أول منتج، والخطوط بعدد الكل، ثم التالية، والحلقة تهدأ بعد كل منتجاته', (
    t,
  ) async {
    Map<String, dynamic> p(int i) => {'type': 'product', ...(_data(n: 30)['products'] as List)[i - 1] as Map};
    final raw = {
      ..._data(n: 30), // النسخ الأقدم تقرأ هذي
      'circles': [
        {...p(1), 'short': 'أول'},
        {...p(2), 'short': 'ثاني'},
        {
          'type': 'category',
          'id': 'c5',
          'name': 'سوار ساعة أبل',
          'name_en': 'Apple Watch band',
          'products': [for (var i = 3; i <= 22; i++) p(i)],
        },
        {'type': 'category', 'id': 'c6', 'name': 'فاضي', 'products': <Object>[]},
        {
          'type': 'category',
          'id': 'c7',
          'name': 'سوار بورودو',
          'products': [p(23), p(24)],
        },
        {'type': 'شي جديد', 'id': 'x'},
      ],
    };
    final bars = find.descendant(of: _viewer, matching: find.byType(FractionallySizedBox));
    List<double?> fill() => [for (final b in t.widgetList<FractionallySizedBox>(bars)) b.widthFactor];
    Finder name(String s) => find.descendant(of: find.byType(ProductStories), matching: find.text(s));
    for (final w in [320.0, 393.0, 820.0]) {
      SharedPreferences.setMockInitialValues({});
      await _show(t, raw, size: Size(w, w * 1.9));
      expect(find.descendant(of: find.byType(ProductStories), matching: find.byType(Text)), findsNWidgets(4));
      await t.tap(name('سوار ساعة أبل'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      await t.pump();
      expect(_in('$_long 3'), findsOneWidget);
      expect(bars, findsNWidgets(24)); // خط لكل ستوري في كل الدوائر
      final line = find.ancestor(of: bars.at(23), matching: find.byType(ClipRRect)).first;
      expect(t.getSize(line).width, greaterThan(8), reason: '$w');
      expect(t.getRect(line).left, greaterThanOrEqualTo(11.9), reason: '$w');

      Future<void> next() async {
        await t.tapAt(Offset(w * .2, w * .7));
        await t.pump();
      }

      await next();
      expect(fill().take(5), [1, 1, 1, 0, 0]); // اللي قبل القسم معبّى
      for (var i = 0; i < 18; i++) {
        await next();
      }
      expect(_in('$_long 22'), findsOneWidget);
      await next(); // بعد آخر منتج: القسم التالي بخطوطه
      expect(_in('$_long 23'), findsOneWidget);
      expect(fill().where((f) => f == 1).length, 22);
      await t.tapAt(Offset(w * .8, w * .7)); // السابق يرجع لآخر منتج في القسم قبله
      await t.pump();
      expect(_in('$_long 22'), findsOneWidget);
      expect(fill().where((f) => f == 1).length, 21);
      await next();
      await t.tap(find.byIcon(Icons.close_rounded));
      await _closed(t);
      expect(_viewer, findsNothing);
      expect(t.takeException(), isNull, reason: '$w');

      // شاف كل منتجات الأول وواحد من الثاني
      FontWeight? weight(String s) => t.widget<Text>(name(s)).style?.fontWeight;
      expect(weight('سوار ساعة أبل'), FontWeight.w500);
      expect(weight('سوار بورودو'), FontWeight.w600);

      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 2));
    }
    // أكثر عدد: 100 خط تدخل في أصغر جوال بدون خروج
    await _show(t, _data(n: 100), size: const Size(320, 640));
    await _open(t);
    expect(bars, findsNWidgets(100));
    final last = find.ancestor(of: bars.at(99), matching: find.byType(ClipRRect)).first;
    expect(t.getSize(last).width, greaterThan(1.9));
    expect(t.getRect(last).left, greaterThanOrEqualTo(11.9));
    expect(t.takeException(), isNull);
    await t.tap(find.byIcon(Icons.close_rounded));
    await _closed(t);
    L.en = true;
    await _show(t, raw);
    expect(name('Apple Watch band'), findsOneWidget);
    expect(name('سوار بورودو'), findsOneWidget);
  });

  testWidgets('الإغلاق عند منتج بعيد: الصف يتحرك حتى تظهر دائرته', (t) async {
    await _show(t, _data(n: 12));
    await _open(t);
    for (var i = 0; i < 9; i++) {
      await t.tapAt(const Offset(60, 350));
      await t.pump();
    }
    await t.tap(find.byIcon(Icons.close_rounded));
    await _closed(t);
    final r = t.getRect(_circle(10));
    expect(r.left >= 0 && r.right <= 393, isTrue, reason: '$r');
  });

  testWidgets('السحب للإغلاق: يبدأ يصغر من أول لحظة بدون تعليق', (t) async {
    await _show(t, _data());
    await _open(t);
    double left() {
      final clip = t.widget<ClipPath>(find.ancestor(of: _viewer, matching: find.byType(ClipPath)).first);
      return clip.clipper!.getClip(const Size(393, 852)).getBounds().width;
    }

    double top() => t.getTopLeft(find.descendant(of: _viewer, matching: find.byType(SafeArea)).first).dy;

    final full = left();
    final g = await t.startGesture(const Offset(200, 300));
    for (var i = 1; i <= 10; i++) {
      await g.moveBy(const Offset(0, 16), timeStamp: Duration(milliseconds: 16 * i));
      await t.pump(const Duration(milliseconds: 16));
    }
    final y = top();
    await g.up(timeStamp: const Duration(milliseconds: 170));
    await t.pump();
    final seen = <double>[];
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 17));
      seen.add(left() / full);
    }
    expect(seen[1], lessThan(.9), reason: 'بعد 34ms لازم يبان أنه يصغر: $seen');
    for (var i = 1; i < seen.length; i++) {
      expect(seen[i], lessThan(seen[i - 1]));
    }
    expect(top(), lessThan(y * .5), reason: 'يرجع لدائرته ولا يختفي تحتها');
    await _closed(t);
  });

  testWidgets('صورة بقسم: زر «زيارة» فقط، يفتح القسم داخل التطبيق ثم يكمل بعد الرجوع', (t) async {
    await _show(t, _mixed());
    expect(find.text('نوع جديد'), findsNothing);
    expect(find.text('بدون رابط'), findsNothing);
    await t.tap(find.text('عروض الشتاء'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await t.pump();
    expect(_in('زيارة'), findsOneWidget);
    expect(_in('أضف للسلة'), findsNothing);
    expect(_in('رؤية المنتج بالكامل'), findsNothing);
    await t.tap(_in('زيارة'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    final page = t.widget<ListingScreen>(find.byType(ListingScreen));
    expect((page.kind, page.slug), (ListingKind.category, 'audio'));
    await t.pump(const Duration(seconds: 15));
    t.state<NavigatorState>(find.byType(Navigator).first).pop();
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(_in('زيارة'), findsOneWidget, reason: 'نفس الصورة بعد الرجوع');
    await t.pump(const Duration(milliseconds: 6100));
    await t.pump();
    expect(_in('أضف للسلة'), findsOneWidget, reason: 'التالي منتج');
    await t.tap(find.byIcon(Icons.close_rounded));
    await _closed(t);
    expect((await SharedPreferences.getInstance()).getStringList('stories_seen_v1'), ['sabc1234', '1']);
  });

  testWidgets('الصورة: تعبّي الشاشة الطولية والزر فوقها، وبدون قص بالعرض، ولا شيء يطلع برّا', (t) async {
    for (final size in const [
      Size(320, 568), Size(360, 640), Size(393, 852), Size(844, 390), Size(667, 375), //
      Size(820, 1180), Size(1180, 820), Size(1376, 1032), Size(780, 800),
    ]) {
      for (final (w, h) in [(1080, 1920), (900, 500), (0, 0), (100, 3000), (3000, 100)]) {
        await _show(
          t,
          _mixed(w: w, h: h),
          size: size,
          text: 1.6,
        );
        await t.tap(find.text('عروض الشتاء'));
        await t.pump();
        await t.pump(const Duration(milliseconds: 400));
        await t.pump(const Duration(milliseconds: 400));
        expect(t.takeException(), isNull, reason: '$size $w×$h');
        final see = t.getRect(find.byType(AmazonButton));
        final photo = t.getRect(find.descendant(of: _viewer, matching: find.byType(NetImage)));
        expect(see.bottom <= size.height && see.left >= 0 && see.right <= size.width, isTrue, reason: '$size $see');
        expect(photo.left >= 0 && photo.right <= size.width && photo.height > 5, isTrue, reason: '$size $photo');
        final full = size.width <= size.height * .8;
        if (full) {
          expect(photo, Offset.zero & size, reason: 'الشاشة كلها');
          expect(size.height - see.bottom, greaterThanOrEqualTo(24), reason: 'مرفوع شوي');
        } else {
          expect(photo.overlaps(see), isFalse, reason: '$size $photo $see');
        }
        if (w > 0 && !full) expect(photo.width / photo.height, closeTo(w / h, w / h * .02), reason: '$size');
        await t.tap(find.byIcon(Icons.close_rounded));
        await _closed(t);
      }
    }
  });

  test('الصورة كاملة بدون قص أبداً، بعرض الشاشة أو طولها كامل', () {
    for (final box in const [Size(393, 852), Size(430, 932), Size(360, 800), Size(360, 640), Size(820, 1180)]) {
      for (final img in const [
        Size(1080, 1920),
        Size(1080, 2340),
        Size(1080, 1600),
        Size(800, 800),
        Size(900, 500),
        Size(100, 900),
      ]) {
        final r = FillPhoto.place(img, box, head: 131, foot: 100);
        expect(r.left >= -.01 && r.top >= 131 - .01, isTrue, reason: '$box $img $r');
        expect(r.right <= box.width + .01 && r.bottom <= box.height + .01, isTrue, reason: '$box $img $r');
        expect(
          (r.width - box.width).abs() < .01 || (r.height - box.height + 131).abs() < .01,
          isTrue,
          reason: '$box $img $r',
        );
        expect(r.width / r.height, closeTo(img.width / img.height, .001));
      }
    }
    // صورة ستوري عادية على آيفون: تبدأ تحت الاسم والخطوط
    expect(FillPhoto.place(const Size(1080, 1920), const Size(393, 852), head: 131, foot: 100).top, 131);
    // مربعة: بنص المسافة بين الاسم والزر
    final q = FillPhoto.place(const Size(800, 800), const Size(393, 852), head: 131, foot: 100);
    expect(q.top - 131, closeTo(852 - 100 - q.bottom, .01));
  });

  testWidgets('لون الاسم فوق الصورة: يعرف الغامقة من الفاتحة حسب أولها فقط', (t) async {
    for (final (top, bottom, dark) in const [
      (Color(0xFF131921), Colors.white, true),
      (Colors.white, Colors.black, false),
      (Color(0x00000000), Color(0x00000000), false), // شفافة = على أبيض
    ]) {
      bool? told;
      await t.runAsync(() async {
        final rec = ui.PictureRecorder();
        Canvas(rec)
          ..drawRect(const Rect.fromLTWH(0, 0, 90, 40), Paint()..color = top)
          ..drawRect(const Rect.fromLTWH(0, 40, 90, 120), Paint()..color = bottom);
        final img = await rec.endRecording().toImage(90, 160);
        final png = (await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
        final provider = MemoryImage(png);
        await t.pumpWidget(
          Center(
            child: SizedBox(
              width: 360,
              height: 640,
              child: FillPhoto(provider, key: UniqueKey(), head: 100, onHead: (d) => told = d),
            ),
          ),
        );
        await precacheImage(provider, t.element(find.byType(FillPhoto)));
        for (var i = 0; i < 20 && told == null; i++) {
          await t.pump();
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
      });
      expect(told, dark, reason: '$top');
    }
  });
}
