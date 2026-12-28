import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:topad/core/auth.dart';
import 'package:topad/core/cart.dart';
import 'package:topad/core/i18n.dart';
import 'package:topad/core/library.dart';
import 'package:topad/core/theme.dart';
import 'package:topad/screens/product_screen.dart';
import 'package:topad/widgets/common.dart';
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
}
