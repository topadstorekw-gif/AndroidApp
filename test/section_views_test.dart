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
import 'package:topad/screens/product_screen.dart';
import 'package:topad/widgets/card_designs.dart';
import 'package:topad/widgets/product_card.dart';
import 'package:topad/widgets/product_styles.dart';
import 'package:topad/widgets/product_views.dart';
import 'package:topad/widgets/product_views_more.dart';

/// طرق عرض أقسام الرئيسية في الموقع (HomeSectionController::LAYOUTS)
const views = ['carousel', 'grid', 'featured', 'list', 'spot', ...more];
const more = ['circles', 'bento', 'band'];
const sizes = [
  Size(360, 740),
  Size(393, 852),
  Size(430, 932),
  Size(600, 960),
  Size(768, 1024),
  Size(820, 1180),
  Size(852, 393),
  Size(1024, 1366),
  Size(1280, 900),
];
const long =
    'شاحن جداري ريد ماجيك سداسي المنافذ بقوة 80 واط مع كيبل تايب سي أصلي متوافق مع كل الأجهزة والهواتف الحديثة';

Product product(int id, {String? name, double price = 10, double? old, int stock = 50, bool pre = false}) => Product(
  id: id,
  slug: 'p$id',
  name: name ?? 'منتج $id',
  nameEn: name == null ? '' : 'Wall charger six ports 80W with original USB-C cable for all modern phones and devices',
  price: price,
  old: old,
  stock: stock,
  preorder: pre,
  image: '',
);

/// كل الحالات مختلطة: اسم طويل وخصم وقطع قليلة، نافد، حجز مسبق، عادي، خصم فقط
List<Product> mixed(int n) => [
  for (var i = 0; i < n; i++)
    switch (i % 5) {
      0 => product(i + 1, name: long, price: 1234.5, old: 1999.75, stock: 2),
      1 => product(i + 1, name: long, old: 20, stock: 0),
      2 => product(i + 1, name: long, price: 88.888, old: 99, stock: 0, pre: true),
      3 => product(i + 1),
      _ => product(i + 1, name: long, price: 24.5, old: 32),
    },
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

Widget view(String v, List<Product> l) => ProductViews(key: UniqueKey(), view: v, products: l);

Finder add(int id) => find.byWidgetPredicate((w) => w is PsAdd && w.p.id == id);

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
  });

  for (final v in views) {
    testWidgets('$v: كل المقاسات والأعداد، فاتح وداكن، عربي وإنجليزي، والخط المكبّر', (t) async {
      for (final size in sizes) {
        for (final n in [1, 2, 3, 4, 5, 6, 7, 8, 12]) {
          for (final (dark, en, text) in [(false, false, 1.0), (true, true, 1.3), (true, false, 1.6)]) {
            AppColors.dark = dark;
            L.en = en;
            await show(t, size, view(v, mixed(n)), text: text);
            expect(t.takeException(), isNull, reason: '$v $size n=$n dark=$dark en=$en text=$text');
          }
        }
      }
    });
  }

  testWidgets('كل طريقة لها شكلها، والمجهولة شبكة، والفارغ لا شيء', (t) async {
    for (final (v, type) in [
      ('circles', CirclesView),
      ('bento', BentoView),
      ('band', BandView),
      ('xyz', ProductGrid),
    ]) {
      await show(t, sizes[1], view(v, mixed(4)));
      expect(find.byType(type), findsOneWidget, reason: v);
      await show(t, sizes[1], view(v, const []));
      expect(find.byType(type), findsNothing, reason: v);
    }
  });

  for (final v in more) {
    testWidgets('$v: زر الإضافة يضيف المنتج نفسه، والنافد معطّل، ومساحة اللمس 44', (t) async {
      for (final size in [const Size(393, 1600), const Size(820, 1600)]) {
        for (final en in [false, true]) {
          L.en = en;
          final list = [product(1), product(2, stock: 0, pre: true), product(3, stock: 0), product(4), product(5)];
          for (final p in list) {
            // أول القسم، وفي الفسيفساء مربعاً صغيراً أيضاً
            for (final l in [
              [p, product(99), product(98)],
              if (v == 'bento') [product(99), product(98), p, product(97), product(96), product(95)],
            ]) {
              cart = Cart();
              await show(t, size, view(v, l));
              expect(add(p.id), findsOneWidget);
              expect(t.getSize(add(p.id)).shortestSide, greaterThanOrEqualTo(44));
              await t.tap(add(p.id));
              await t.pump();
              expect(cart.items.map((i) => i.id), p.canBuy ? [p.id] : isEmpty, reason: '$v ${p.id}');
              await done(t);
              // النافد: زره معطّل، والضغط عليه مثل الضغط على البطاقة (يفتح المنتج)
              if (p.canBuy) expect(find.byType(ProductScreen), findsNothing);
              await t.pumpWidget(const SizedBox.shrink());
            }
          }
        }
      }
    });

    testWidgets('$v: الضغط على البطاقة يفتح المنتج نفسه', (t) async {
      await show(t, const Size(393, 1600), view(v, mixed(3)));
      final card = find.byWidgetPredicate((w) => w is PsCard && w.product.id == 2);
      await t.tapAt(t.getTopRight(card) + const Offset(-60, 60));
      await t.pump();
      await t.pump(const Duration(milliseconds: 50));
      expect(t.widget<ProductScreen>(find.byType(ProductScreen, skipOffstage: false)).slug, 'p2');
      await t.pumpWidget(const SizedBox.shrink());
      await done(t);
    });

    testWidgets('$v: كل المنتجات تظهر (الصفوف بالسحب)', (t) async {
      for (final size in [const Size(393, 852), const Size(820, 1180)]) {
        await show(t, size, view(v, [for (var i = 1; i <= 12; i++) product(i)]));
        if (v == 'bento') {
          for (var i = 1; i <= 12; i++) {
            expect(find.text('منتج $i'), findsOneWidget, reason: '$i');
          }
        } else {
          await t.scrollUntilVisible(find.text('منتج 12'), 200, scrollable: find.byType(Scrollable).last);
          await t.pumpAndSettle();
          // الأخير كامل داخل الشاشة
          final pos = t.state<ScrollableState>(find.byType(Scrollable).last).position;
          pos.jumpTo(pos.maxScrollExtent);
          await t.pump();
          final box = t.getRect(find.byWidgetPredicate((w) => w is PsCard && w.product.id == 12));
          expect(box.left, inInclusiveRange(0, 40));
        }
      }
    });
  }

  testWidgets('الفسيفساء تملأ عرضها بأي عدد وبدون تداخل', (t) async {
    for (final size in [const Size(393, 3000), const Size(820, 3000)]) {
      for (var n = 1; n <= 12; n++) {
        await show(t, size, view('bento', mixed(n)));
        final tiles = [
          for (var i = 1; i <= n; i++) t.getRect(find.byWidgetPredicate((w) => w is PsCard && w.product.id == i)),
        ];
        for (final (i, a) in tiles.indexed) {
          for (final b in tiles.skip(i + 1)) {
            expect(a.overlaps(b), isFalse, reason: 'n=$n $a $b');
          }
        }
        // مجموع المساحات مع المسافات = المساحة كلها تقريباً (لا فراغ مكان بطاقة)
        final all = tiles.reduce((a, b) => a.expandToInclude(b));
        final used = tiles.fold(0.0, (s, r) => s + r.width * r.height);
        expect(all.width, closeTo(size.width - 20, 1));
        expect(used / (all.width * all.height), greaterThan(0.93), reason: '$size n=$n');
      }
    }
  });

  test('الشريط فقط يلوّن القسم كله، في الوضعين', () {
    for (final d in [false, true]) {
      AppColors.dark = d;
      expect(viewPanel('band').box.gradient, isNotNull);
      expect(viewPanel('band').title, Colors.white);
      for (final v in views.where((v) => v != 'band')) {
        expect(viewPanel(v).box.color, AppColors.card, reason: v);
        expect(viewPanel(v).title, isNull);
      }
    }
  });
}
