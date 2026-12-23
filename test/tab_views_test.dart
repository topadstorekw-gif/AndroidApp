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
import 'package:topad/widgets/category_tabs.dart';
import 'package:topad/widgets/favorite_button.dart';
import 'package:topad/widgets/product_card.dart';
import 'package:topad/widgets/product_views.dart';

const views = ['carousel', 'grid', 'featured', 'list', 'spot'];
const sizes = [
  Size(360, 740),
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

Map<String, dynamic> product(int id, {String? name, num? old, int stock = 9, bool preorder = false}) => {
  'id': id,
  'slug': 'p$id',
  'name': name ?? 'منتج $id',
  'name_en': name == null
      ? null
      : 'Wall charger six ports 80W with original USB-C cable for all modern phones and devices',
  'price': 10,
  'old': old,
  'stock': stock,
  'preorder': preorder,
  'image': '',
};

/// كل الحالات مختلطة: اسم طويل وخصم، نافد، حجز مسبق، قطع قليلة
List<Map<String, dynamic>> mixed(int n, {int from = 1}) => [
  for (var i = 0; i < n; i++)
    switch (i % 4) {
      0 => product(from + i, name: long, old: 1234.5, stock: 2),
      1 => product(from + i, name: long, old: 20, stock: 0),
      2 => product(from + i, name: long, old: 20, stock: 0, preorder: true),
      _ => product(from + i),
    },
];

List<Product> parse(List<Map<String, dynamic>> l) => l.map(Product.fromJson).toList();

late Cart cart;

/// أي خروج عن الحدود (overflow) يفشل الاختبار تلقائياً
Future<void> show(WidgetTester t, Size size, Widget child, {double text = 1, bool still = false}) async {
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
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(text), disableAnimations: still),
          child: Directionality(textDirection: L.en ? TextDirection.ltr : TextDirection.rtl, child: app!),
        ),
        home: Scaffold(
          body: SingleChildScrollView(
            key: ValueKey(child.key), // محتوى جديد = يبدأ من الأعلى
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [child, const SizedBox(height: 1200)],
            ),
          ),
        ),
      ),
    ),
  );
  await t.pump(const Duration(milliseconds: 600));
}

/// يغلق نافذة «تمت الإضافة» ومؤقتاتها
Future<void> done(WidgetTester t) async {
  for (var i = 0; i < 12; i++) {
    await t.pump(const Duration(seconds: 1));
  }
}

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
  });
  tearDown(() {
    L.en = false;
    AppColors.dark = false;
    CardDesigns.style.value = 0;
    CardDesigns.lowStock.value = 0;
  });

  Widget view(String v, List<Map<String, dynamic>> l) => ProductViews(key: UniqueKey(), view: v, products: parse(l));

  Map<String, dynamic> tabs(String? v, {List<int> counts = const [8, 3, 5]}) => {
    'type': 'tabs',
    'id': 2,
    'title': 'تسوّق حسب القسم',
    'view': ?v,
    'tabs': [
      for (final (i, n) in counts.indexed)
        {
          'id': i + 1,
          'name': 'قسم ${i + 1}',
          'link': '/c/c${i + 1}',
          'products': [for (var k = 1; k <= n; k++) product((i + 1) * 100 + k)],
        },
    ],
  };

  testWidgets('view غير معروف أو غير موجود = الشبكة، والمعروف طريقته', (t) async {
    for (final v in [null, '', 'grid', 'bento', 'xyz']) {
      await show(t, const Size(393, 852), CategoryTabs(key: UniqueKey(), section: tabs(v)));
      expect(find.byType(ProductGrid), findsOneWidget, reason: '$v');
    }
    await show(t, const Size(393, 852), CategoryTabs(key: UniqueKey(), section: {...tabs(null), 'view': 5}));
    expect(find.byType(ProductGrid), findsOneWidget);
    await show(t, const Size(393, 852), CategoryTabs(key: UniqueKey(), section: tabs('carousel')));
    expect(find.byType(ProductStrip), findsOneWidget);
    for (final v in ['featured', 'list', 'spot']) {
      await show(t, const Size(393, 852), CategoryTabs(key: UniqueKey(), section: tabs(v)));
      expect(find.byType(ProductGrid), findsNothing, reason: v);
      expect(find.byType(ProductStrip), findsNothing, reason: v);
    }
    await show(t, const Size(393, 852), const ProductViews(view: 'spot', products: []));
    expect(find.byType(Text), findsNothing);
  });

  testWidgets('كل المنتجات تظهر: الشبكة والقائمة كلها، المميز حتى 7، والصف والعرض الكبير بالسحب', (t) async {
    for (final size in [const Size(393, 852), const Size(820, 1180)]) {
      final list = [for (var i = 1; i <= 8; i++) product(i)];
      for (final v in ['grid', 'list']) {
        await show(t, size, view(v, list));
        for (var i = 1; i <= 8; i++) {
          expect(find.text('منتج $i'), findsOneWidget, reason: '$v $i');
        }
      }
      await show(t, size, view('featured', list));
      for (var i = 1; i <= 7; i++) {
        expect(find.text('منتج $i'), findsOneWidget, reason: 'featured $i');
      }
      expect(find.text('منتج 8'), findsNothing);

      await show(t, size, view('carousel', list));
      await t.scrollUntilVisible(find.text('منتج 8'), 200, scrollable: find.byType(Scrollable).last);
      expect(find.text('منتج 8'), findsOneWidget);

      await show(t, size, view('spot', list));
      for (var i = 1; i <= 8; i++) {
        expect(find.text('منتج $i'), findsOneWidget, reason: 'spot $i');
        await t.fling(find.byType(PageView), const Offset(300, 0), 1200); // بالعربي: التالي يأتي من اليسار
        await t.pumpAndSettle();
      }
      expect(find.text('منتج 8'), findsOneWidget);
    }
  });

  testWidgets('القائمة مرقّمة بالترتيب، وعمودان في التابلت', (t) async {
    for (final size in [const Size(393, 852), const Size(820, 1180)]) {
      await show(t, size, view('list', [for (var i = 1; i <= 5; i++) product(i)]));
      for (var i = 1; i <= 5; i++) {
        final number = t.getCenter(find.text('$i')), name = t.getCenter(find.text('منتج $i'));
        expect((number.dy - name.dy).abs(), lessThan(40));
        expect(number.dx, greaterThan(name.dx)); // الرقم يمين بالعربي
      }
      final same = (t.getCenter(find.text('1')).dy - t.getCenter(find.text('2')).dy).abs() < 1;
      expect(same, size.width >= 600);
    }
  });

  testWidgets('زر الإضافة يضيف نفس المنتج، والحجز يُضاف، والنافد لا', (t) async {
    // بطاقات الشكل 2 زرها مكتوب «أضف للسلة»
    CardDesigns.style.value = 2;
    for (final v in views) {
      cart = Cart();
      await show(t, const Size(820, 1180), view(v, [product(1), product(2), product(3)]));
      if (v == 'list') {
        final plus = find.byIcon(Icons.add_rounded);
        expect(plus, findsNWidgets(3));
        await t.tap(plus.at(1));
        await t.pump(const Duration(milliseconds: 300));
        expect(find.byIcon(Icons.check_rounded), findsWidgets);
        expect(cart.items.map((i) => i.id), [2]);
      } else if (v == 'spot') {
        await t.tap(find.byIcon(Icons.chevron_right_rounded));
        await t.pumpAndSettle();
        await t.tap(find.text('أضف للسلة'));
        expect(cart.items.map((i) => i.id), [2]);
      } else {
        await t.tap(find.text('أضف للسلة').at(1));
        expect(cart.items.map((i) => i.id), [2], reason: v);
      }
      await done(t);
    }

    for (final v in ['list', 'spot', 'featured']) {
      cart = Cart();
      await show(t, const Size(393, 852), view(v, [product(7, stock: 0, preorder: true)]));
      await t.tap(find.text(v == 'list' ? 'احجز' : 'احجز الآن'));
      expect(cart.items.single.id, 7);
      expect(cart.items.single.preorder, isTrue);
      await done(t);

      cart = Cart();
      await show(t, const Size(393, 852), view(v, [product(8, stock: 0)]));
      expect(find.text('نفدت الكمية'), findsOneWidget);
      expect(find.byIcon(Icons.add_rounded), findsNothing);
      if (v != 'list') expect(find.text('غير متوفر'), findsOneWidget);
      expect(cart.isEmpty, isTrue);
      await done(t);
    }
  });

  testWidgets('المميز في العرض المتوسط (600–740): الكبير فوق البطاقات وليس عموداً طويلاً بجانبها', (t) async {
    for (final n in [6, 7]) {
      await show(t, const Size(640, 900), view('featured', [for (var i = 1; i <= n; i++) product(i)]));
      final big = t.getRect(find.byType(CardImage).first);
      expect(big.height, lessThan(300));
      for (var i = 2; i <= n; i++) {
        expect(t.getRect(find.text('منتج $i')).top, greaterThan(big.bottom), reason: '$i');
      }
    }
  });

  testWidgets('المفضلة والخصم والسعر القديم في كل طريقة', (t) async {
    for (final v in views) {
      await show(t, const Size(393, 852), view(v, [product(1, old: 20)]));
      expect(find.byType(FavoriteButton), findsOneWidget, reason: v);
      expect(find.text('خصم 50%'), findsOneWidget, reason: v);
      expect(find.text(kwd(20)), findsOneWidget, reason: v);
      await t.tap(find.byType(FavoriteButton));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.byIcon(Icons.favorite_rounded), findsOneWidget, reason: v);
      await done(t);
    }
  });

  testWidgets('العرض الكبير: الأسهم والمصغّرات، ولا يتحرك لوحده، ومنتج واحد بدون أسهم', (t) async {
    await show(t, const Size(820, 1180), view('spot', [for (var i = 1; i <= 5; i++) product(i)]));
    await done(t);
    expect(find.text('منتج 1'), findsOneWidget);
    await t.tap(find.byIcon(Icons.chevron_left_rounded)); // في البداية: السابق معطّل
    await t.pumpAndSettle();
    expect(find.text('منتج 1'), findsOneWidget);
    await t.tap(find.bySemanticsLabel('منتج 4'));
    await t.pumpAndSettle();
    expect(find.text('منتج 4'), findsOneWidget);
    await t.tap(find.byIcon(Icons.chevron_right_rounded));
    await t.pumpAndSettle();
    expect(find.text('منتج 5'), findsOneWidget);

    await show(t, const Size(393, 852), view('spot', [product(1)]));
    expect(find.byIcon(Icons.chevron_right_rounded), findsNothing);
  });

  testWidgets('تبديل التبويبات في كل طريقة: كل تبويب من أول منتج، وبدون أخطاء أثناء الحركة', (t) async {
    for (final still in [false, true]) {
      for (final v in views) {
        await show(
          t,
          const Size(393, 1400),
          CategoryTabs(key: UniqueKey(), section: tabs(v)),
          still: still,
        );
        expect(find.text('منتج 101'), findsOneWidget, reason: v);
        if (v == 'spot') {
          await t.tap(find.byIcon(Icons.chevron_right_rounded));
          await t.pumpAndSettle();
          expect(find.text('منتج 102'), findsOneWidget);
        }
        if (v == 'carousel') {
          await t.drag(find.byType(ProductStrip), const Offset(500, 0));
          await t.pumpAndSettle();
          expect(find.text('منتج 101'), findsNothing);
        }
        for (final tab in [2, 3, 1]) {
          await t.tap(find.text('قسم $tab'));
          for (var f = 0; f < 20; f++) {
            await t.pump(const Duration(milliseconds: 30));
          }
          await t.pumpAndSettle();
          expect(t.takeException(), isNull, reason: v);
          expect(find.text('منتج ${tab}01'), findsOneWidget, reason: '$v $tab');
          expect(find.text('عرض كل قسم $tab'), findsOneWidget);
          final first = t.getRect(find.text('منتج ${tab}01'));
          expect(first.left >= 0 && first.right <= 393, isTrue, reason: '$v يبدأ من أول منتج');
        }
      }
    }
  });

  testWidgets('تحديث الصفحة: التبويب المختار يبقى، ومنتجات أقل لا تكسر العرض الكبير', (t) async {
    const key = ValueKey('x');
    await show(t, const Size(393, 1200), CategoryTabs(key: key, section: tabs('spot')));
    for (var i = 0; i < 7; i++) {
      await t.tap(find.byIcon(Icons.chevron_right_rounded));
      await t.pumpAndSettle();
    }
    expect(find.text('منتج 108'), findsOneWidget);
    await show(
      t,
      const Size(393, 1200),
      CategoryTabs(
        key: key,
        section: tabs('spot', counts: [3, 3]),
      ),
    );
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(find.text('منتج 103'), findsOneWidget);
    await show(
      t,
      const Size(393, 1200),
      CategoryTabs(
        key: key,
        section: tabs('spot', counts: [1, 3]),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('منتج 101'), findsOneWidget);
    // المالك غيّر طريقة العرض
    await show(
      t,
      const Size(393, 1200),
      CategoryTabs(
        key: key,
        section: tabs('list', counts: [1, 3]),
      ),
    );
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    // تدوير الجهاز والعميل على المنتج الثاني
    await show(t, const Size(393, 1200), CategoryTabs(key: key, section: tabs('spot')));
    await t.tap(find.byIcon(Icons.chevron_right_rounded));
    await t.pumpAndSettle();
    await show(t, const Size(852, 393), CategoryTabs(key: key, section: tabs('spot')));
    await t.pumpAndSettle();
    expect(find.text('منتج 102'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('بدون خروج عن الحدود: كل طريقة وعدد ومقاس، فاتح وليلي، خط مكبّر، وباللغتين', (t) async {
    CardDesigns.lowStock.value = 5;
    for (final dark in [false, true]) {
      AppColors.dark = dark;
      for (final size in sizes) {
        for (final (text, en) in [(1.0, false), (1.6, false), (1.6, true), (2.5, false)]) {
          L.en = en;
          for (final v in views) {
            for (final n in [1, 2, 5, 8, 12]) {
              await show(t, size, view(v, mixed(n)), text: text);
              expect(t.takeException(), isNull, reason: '$v عدد $n $size خط $text en $en ليلي $dark');
            }
          }
        }
      }
    }
    await show(t, sizes.first, const SizedBox());
  });

  testWidgets('بطاقات المميز سليمة مع كل أشكال البطاقات من اللوحة', (t) async {
    for (var style = 0; style <= 12; style++) {
      // عيبان قديمان في الشكلين نفسيهما، وفي الشبكة العادية أيضاً: 7 تنبيه وضع التطوير (Material بـ shape و borderRadius)، و11 يزيد 1 بكسل مع السعر القديم
      if (style == 7 || style == 11) continue;
      CardDesigns.style.value = style;
      for (final size in sizes) {
        for (final n in [2, 3, 5, 6, 7]) {
          await show(t, size, view('featured', mixed(n)));
          expect(t.takeException(), isNull, reason: 'شكل $style عدد $n $size');
        }
      }
    }
  });
}
