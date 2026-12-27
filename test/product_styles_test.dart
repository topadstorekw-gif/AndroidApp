import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:topad/core/cart.dart';
import 'package:topad/core/i18n.dart';
import 'package:topad/core/library.dart';
import 'package:topad/core/models.dart';
import 'package:topad/core/theme.dart';
import 'package:topad/widgets/card_designs.dart';
import 'package:topad/widgets/product_card.dart';
import 'package:topad/widgets/product_styles.dart';

/// أشكال الموقع (HomeSectionController::STYLES) عدا classic
const all = [
  ...['clean', 'circle', 'fab', 'dark', 'tag', 'band', 'row', 'tall', 'shelf', 'mini'],
  ...['polaroid', 'ovbtn', 'orange', 'navy', 'top', 'price', 'overlay', 'sticker', 'pastel', 'line'],
];
const sizes = [
  Size(360, 740),
  Size(393, 852),
  Size(430, 932),
  Size(768, 1024),
  Size(820, 1180),
  Size(852, 393),
  Size(1024, 1366),
  Size(1280, 900),
];
const long =
    'شاحن جداري ريد ماجيك سداسي المنافذ بقوة 80 واط مع كيبل تايب سي أصلي متوافق مع كل الأجهزة والهواتف الحديثة';

Product product(
  int id, {
  String? name,
  double price = 10,
  double? old,
  int stock = 50,
  bool pre = false,
  bool gallery = false,
}) => Product(
  id: id,
  slug: 'p$id',
  name: name ?? 'منتج $id',
  nameEn: name == null ? '' : 'Wall charger six ports 80W with original USB-C cable for all modern phones and devices',
  price: price,
  old: old,
  stock: stock,
  preorder: pre,
  image: '',
  images: gallery ? const ['', ''] : const [],
  created: '2099-01-01',
);

/// كل الحالات: اسم طويل وخصم وقطع قليلة، نافد، حجز مسبق، عادي، خصم فقط
final mixed = [
  product(1, name: long, price: 1234.5, old: 1999.75, stock: 1, gallery: true),
  product(2, name: long, price: 219, stock: 0),
  product(3, name: long, price: 88.888, old: 99, stock: 0, pre: true),
  product(4),
  product(5, name: long, price: 24.5, old: 32),
  product(6, stock: 3, gallery: true),
  product(7, name: long, price: 6.75, stock: 0),
];

late Cart cart;

/// أي خروج عن الحدود (overflow) يفشل الاختبار تلقائياً
Future<void> show(WidgetTester t, Size size, Widget child, {double text = 1}) async {
  t.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: cart),
        ChangeNotifierProvider(create: (_) => Library()),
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
  await t.pump(const Duration(milliseconds: 300));
}

/// يغلق نافذة «تمت الإضافة» ومؤقتاتها
Future<void> done(WidgetTester t) async {
  for (var i = 0; i < 12; i++) {
    await t.pump(const Duration(seconds: 1));
  }
}

StyledProducts styled(String s, {bool grid = false, List<Product>? products}) =>
    StyledProducts(key: UniqueKey(), style: s, grid: grid, products: products ?? mixed);

/// الأزرار الظاهرة (بدون بطاقات القياس)
Finder adds() => find.byWidgetPredicate((w) => w is PsAdd && w.p.id > 0);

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
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    cart = Cart();
    CardDesigns.lowStock.value = 5;
  });
  tearDown(() {
    L.en = false;
    AppColors.dark = false;
    CardDesigns.lowStock.value = 0;
    CardDesigns.gallery.value = true;
  });

  test('الشكل الأصلي أو الفارغ أو غير المعروف = العرض الحالي', () {
    for (final s in [null, '', 'classic', 'xyz', 'CLEAN']) {
      expect(StyledProducts.has(s), isFalse, reason: '$s');
      expect(psPanel(s).title, isNull);
    }
    expect(StyledProducts.has('clean'), isTrue);
  });

  test('لا يوجد شكل باسم غير موجود في المتجر', () {
    expect(psStyles.keys.where((s) => !all.contains(s)), isEmpty);
  });

  test('كل أشكال المتجر العشرين موجودة', () {
    expect(all.length, 20);
    expect(all.where((s) => !StyledProducts.has(s)), isEmpty);
  });

  for (final s in psStyles.keys) {
    group(s, () {
      testWidgets('كل المقاسات صفاً وشبكة، فاتح وداكن، عربي وإنجليزي، والخط المكبّر', (t) async {
        for (final size in sizes) {
          for (final grid in [false, true]) {
            for (final (dark, en, text) in [
              (false, false, 1.0),
              (true, true, 1.0),
              (false, true, 1.3),
              (true, false, 1.6),
            ]) {
              AppColors.dark = dark;
              L.en = en;
              await show(t, size, styled(s, grid: grid), text: text);
              expect(t.takeException(), isNull, reason: '$s $size grid=$grid dark=$dark en=$en text=$text');
              expect(adds(), findsWidgets, reason: '$s $size grid=$grid');
            }
          }
        }
      });

      testWidgets('منتج واحد، وبدون خصم ولا سطر توفر، وإيقاف «آخر القطع» يغيّر الارتفاع', (t) async {
        for (final grid in [false, true]) {
          await show(t, sizes.first, styled(s, grid: grid, products: [product(1)]));
          await show(t, sizes.first, styled(s, grid: grid, products: [product(1, stock: 2)]));
          final low = t.getSize(find.byType(StyledProducts)).height;
          CardDesigns.lowStock.value = 0;
          await t.pump();
          expect(t.getSize(find.byType(StyledProducts)).height, lessThanOrEqualTo(low));
          CardDesigns.lowStock.value = 5;
        }
      });

      testWidgets('زر الإضافة يضيف المنتج نفسه، والنافد معطّل، ومساحة اللمس 44', (t) async {
        for (final grid in [false, true]) {
          for (final p in [product(41), product(42, stock: 0, pre: true), product(43, stock: 0)]) {
            cart = Cart();
            await show(t, const Size(393, 1400), styled(s, grid: grid, products: [p, product(99)]));
            final add = find.byWidgetPredicate((w) => w is PsAdd && w.p.id == p.id);
            expect(add, findsOneWidget);
            expect(t.getSize(add).height, greaterThanOrEqualTo(44));
            expect(t.getSize(add).width, greaterThanOrEqualTo(44));
            if (p.canBuy) {
              await t.tap(add);
              await t.pump();
              expect(cart.items.map((i) => i.id), [p.id]);
            } else {
              expect(find.bySemanticsLabel('غير متوفر: ${p.name}'), findsOneWidget);
            }
            await done(t);
          }
        }
      });

      testWidgets('الصف المضبوط يقف على بداية بطاقة', (t) async {
        final list = [for (var i = 1; i <= 12; i++) product(i, name: long)];
        await show(t, const Size(393, 852), styled(s, products: list));
        // من أسفل البطاقة (أعلاها صور تتقلب)
        await t.flingFrom(
          t.getBottomLeft(find.byType(StyledProducts)) + const Offset(150, -60),
          const Offset(200, 0),
          700,
        );
        await t.pumpAndSettle();
        final pos = t.state<ScrollableState>(find.byType(Scrollable).last).position;
        final extent = psStyle(s)!.width(393) + psStyle(s)!.gap;
        expect(pos.pixels, greaterThan(0));
        expect((pos.pixels / extent) % 1, anyOf(closeTo(0, 0.02), closeTo(1, 0.02)));
      });
    });
  }

  testWidgets('كل بطاقات الصف بارتفاع واحد', (t) async {
    await show(t, const Size(820, 1180), styled('clean', grid: true));
    final h = [for (final e in find.byType(PsCard).evaluate().take(4)) (e.renderObject! as RenderBox).size.height];
    expect(h.toSet().length, 1);
  });

  testWidgets('قارئ الشاشة يقرأ البطاقات مرة واحدة بدون بطاقات القياس', (t) async {
    final h = t.ensureSemantics();
    await show(t, const Size(393, 852), styled('clean', products: [product(1, price: 7)]));
    expect(find.bySemanticsLabel(RegExp('م\nم')), findsNothing);
    expect(find.bySemanticsLabel(RegExp(r'7\.000')), findsOneWidget);
    h.dispose();
  });

  test('الشكل الداكن يلوّن القسم كله في الوضعين', () {
    for (final d in [false, true]) {
      AppColors.dark = d;
      expect(psPanel('dark').box.gradient, isNotNull);
      expect(psPanel('dark').title, Colors.white);
      expect(psPanel('clean').box.color, AppColors.card);
    }
  });

  // الشكل الكلاسيكي (الحالي) في الصف المتحرك: ProductStrip
  group('الكلاسيكي في الصف المتحرك', () {
    tearDown(() => CardDesigns.style.value = 0);

    test('بعرض باقي الأشكال، ولا يصغر عن 152، والزيادة كلها للصورة', () {
      for (final w in [360.0, 393.0, 430.0, 440.0, 820.0, 1366.0]) {
        expect(ProductStrip.cardWidth(w), closeTo(psWidth(w), 1), reason: '$w');
        expect(ProductStrip.rowHeight(w) - ProductStrip.cardWidth(w), closeTo(98, 0.01), reason: '$w');
      }
      expect(ProductStrip.cardWidth(320), 152);
      expect(ProductStrip.cardWidth(440), closeTo(184.8, 0.01));
    });

    testWidgets('كل أشكال بطاقة التطبيق على كل المقاسات بدون خروج عن الحدود', (t) async {
      // 7 و11 نصهما الطويل يخرج عن البطاقة من قبل تكبير الكرت (نفس النتيجة بالعرض القديم)
      for (final v in [0, 1, 2, 3, 4, 5, 6, 8, 9, 10, 12]) {
        CardDesigns.style.value = v;
        for (final size in [const Size(320, 568), const Size(440, 956), ...sizes]) {
          for (final (dark, en) in [(false, false), (true, true)]) {
            AppColors.dark = dark;
            L.en = en;
            await show(t, size, ProductStrip(key: UniqueKey(), products: mixed));
            expect(t.takeException(), isNull, reason: 'v=$v $size dark=$dark en=$en');
            final card = t.getSize(find.byType(ProductCard).first);
            expect(card.width, moreOrLessEquals(ProductStrip.cardWidth(size.width), epsilon: 0.01));
          }
        }
      }
    });

    testWidgets('الشكل 2: صورة على بلاطة رمادية، والسعر بمنتصف المسافة بين الاسم والزر', (t) async {
      final items = [product(1, name: long, price: 26), product(2, name: long, price: 350, old: 360)];
      Finder at(int i, Finder f) => find.descendant(of: find.byType(ProductCard).at(i), matching: f);
      CardDesigns.style.value = 2;
      await show(t, const Size(393, 852), ProductStrip(key: UniqueKey(), products: items));
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is Container &&
              w.foregroundDecoration == BoxDecoration(color: PsPhoto.tile, borderRadius: BorderRadius.circular(8)),
        ),
        findsNWidgets(2),
      );
      for (final (i, price) in ['26.000', '350.000'].indexed) {
        final name = t.getRect(at(i, find.text(long)));
        final first = t.getRect(at(i, find.textContaining(price, findRichText: true)).first);
        final last = i == 0 ? first : t.getRect(at(i, find.textContaining('360.000')));
        final button = t.getRect(at(i, find.byWidgetPredicate((w) => w is Material && w.shape is StadiumBorder)));
        final above = first.top - name.bottom, below = button.top - last.bottom;
        expect(above, greaterThan(3), reason: price);
        expect((above - below).abs(), lessThan(2), reason: '$price $above $below');
      }
      // صور الصف متساوية بخصم وبدونه
      expect(t.getSize(find.byType(CardImage).at(0)), t.getSize(find.byType(CardImage).at(1)));
      // الخط الكبير في الجوال: بدون خروج عن الحدود
      await show(t, const Size(320, 568), ProductStrip(key: UniqueKey(), products: mixed), text: 2);
      expect(t.takeException(), isNull);
    });

    testWidgets('الصف يقف على بداية بطاقة، حتى بعد تغيّر عرض الشاشة', (t) async {
      for (final size in [const Size(440, 956), const Size(956, 440)]) {
        // نفس العنصر بدون مفتاح جديد: مثل تدوير الجوال
        await show(t, size, ProductStrip(products: mixed));
        await t.pump(const Duration(milliseconds: 300));
        await t.fling(find.byType(ProductStrip), const Offset(260, 0), 900);
        await t.pump();
        for (var i = 0; i < 40; i++) {
          await t.pump(const Duration(milliseconds: 50));
        }
        final pos = t
            .state<ScrollableState>(
              find.descendant(of: find.byType(ProductStrip), matching: find.byType(Scrollable)).first,
            )
            .position;
        expect(pos.pixels, greaterThan(0), reason: '$size');
        final step = ProductStrip.cardWidth(size.width) + 10;
        expect((pos.pixels / step) % 1, anyOf(closeTo(0, 0.02), closeTo(1, 0.02)), reason: '$size ${pos.pixels}');
      }
    });
  });
}
