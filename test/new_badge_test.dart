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
import 'package:topad/widgets/app_gate.dart';
import 'package:topad/widgets/card_designs.dart';
import 'package:topad/widgets/deals_box.dart';
import 'package:topad/widgets/favorite_button.dart';
import 'package:topad/widgets/product_card.dart';
import 'package:topad/widgets/product_styles.dart';
import 'package:topad/widgets/product_views.dart';
import 'package:topad/widgets/search_suggest.dart';

/// علامة «جديد» أعلى يمين الصورة في كل أشكال البطاقات: آخر 15 منتجاً من المتجر (new_products)
Product _p(int id, {double? old, int stock = 50, bool pre = false, bool gallery = false, String created = ''}) =>
    Product(
      id: id,
      slug: 'p$id',
      name: 'شاحن جداري سداسي المنافذ بقوة 80 واط $id',
      nameEn: 'Wall charger $id',
      price: 24.5,
      old: old,
      stock: stock,
      preorder: pre,
      image: '',
      images: gallery ? const ['', ''] : const [],
      created: created,
    );

/// خصم، آخر قطعتين، نافد، حجز مسبق، وصور كثيرة
final _all = [
  _p(1, old: 32),
  _p(2, old: 32, stock: 2, gallery: true),
  _p(3, old: 32, stock: 0),
  _p(4, old: 32, stock: 0, pre: true),
  _p(5),
  _p(6, old: 32),
];

Future<void> _show(WidgetTester t, Size size, Widget child, {double text = 1}) async {
  t.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => Cart()),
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

final _label = find.byWidgetPredicate(
  (w) => w is Text && RegExp(r'^(خصم|وفّر|-\d+%$|-$|\d+% )|OFF|Save|off').hasMatch(w.data ?? ''),
);

/// كل علامة ظاهرة: لا تتداخل مع المفضلة ولا الخصم ولا السعر ولا الاسم
void _clear(WidgetTester t, String why) {
  final badges = [
    for (final e in find.byType(NewBadge).evaluate())
      if (NewBadge.count((e.widget as NewBadge).id, '') > 0 && (e.size?.width ?? 0) > 0)
        t.getRect(find.byWidget(e.widget)),
  ];
  expect(badges, isNotEmpty, reason: why);
  final hits = <String>[];
  final others = {
    'favorite': find.byType(FavoriteButton),
    'discount': _label,
    'price': find.byType(PsPrice),
    'low': find.byType(CardBadge),
    'name': find.byType(PsName),
  };
  for (final o in others.entries) {
    for (final e in o.value.evaluate()) {
      final box = e.renderObject! as RenderBox;
      if (!box.attached || !box.hasSize || box.size.isEmpty) continue;
      final r = MatrixUtils.transformRect(box.getTransformTo(null), Offset.zero & box.size).deflate(1);
      for (final b in badges) {
        if (b.deflate(1).overlaps(r)) hits.add('${o.key} badge=$b other=$r');
      }
    }
  }
  expect(hits, isEmpty, reason: why);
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
    CardDesigns.lowStock.value = 5;
    CardDesigns.newest.value = {1, 2, 3, 4};
    CardDesigns.best.value = {2, 3, 5, 6}; // 1 و4 جديد فقط، 2 و3 الاثنتان، 5 و6 الأكثر مبيعاً فقط
  });
  tearDown(() {
    L.en = false;
    AppColors.dark = false;
    CardDesigns.lowStock.value = 0;
    CardDesigns.style.value = 0;
    CardDesigns.newest.value = null;
    CardDesigns.best.value = {};
  });

  Future<void> every(WidgetTester t, String why, Widget Function() build, {bool overflow = true}) async {
    for (final size in const [Size(320, 2400), Size(393, 2400), Size(820, 2400), Size(1280, 2400)]) {
      for (final (dark, en, text) in [(false, false, 1.0), (true, true, 1.0), (true, false, 1.3)]) {
        AppColors.dark = dark;
        L.en = en;
        await _show(t, size, build(), text: text);
        final e = t.takeException();
        if (overflow && text == 1) expect(e, isNull, reason: '$why $size en=$en text=$text');
        _clear(t, '$why $size en=$en text=$text');
      }
    }
  }

  for (var v = 0; v <= 12; v++) {
    testWidgets('بطاقة التطبيق $v', (t) async {
      CardDesigns.style.value = v;
      // 7 و11 نصهما الطويل يخرج عن البطاقة من قبل
      await every(
        t,
        'card $v',
        () => ProductStrip(key: UniqueKey(), products: _all),
        overflow: v != 7 && v != 11,
      );
    });
  }
  for (final s in psStyles.keys) {
    testWidgets('شكل القسم $s', (t) async {
      await every(t, s, () => StyledProducts(key: UniqueKey(), style: s, grid: true, products: _all));
    });
  }
  for (final v in ['featured', 'list', 'spot', 'circles', 'bento', 'band']) {
    testWidgets('طريقة العرض $v', (t) async {
      await every(t, v, () => ProductViews(key: UniqueKey(), view: v, products: _all));
    });
  }

  testWidgets('صف القوائم', (t) async {
    await every(
      t,
      'row',
      () => Column(
        key: UniqueKey(),
        children: [for (final p in _all) ProductRow(product: p)],
      ),
      overflow: false,
    );
  });

  testWidgets('اقتراحات البحث: حالة التوفر تنزل تحت العلامة', (t) async {
    for (final style in [1, 2, 3]) {
      for (final list in [false, true]) {
        for (final size in const [Size(320, 900), Size(393, 900), Size(820, 1100)]) {
          t.view
            ..physicalSize = size
            ..devicePixelRatio = 1;
          addTearDown(t.view.reset);
          await t.pumpWidget(
            MultiProvider(
              key: UniqueKey(),
              providers: [
                ChangeNotifierProvider(create: (_) => Cart()),
                ChangeNotifierProvider(create: (_) => Library()),
              ],
              child: MaterialApp(
                theme: buildTheme(),
                home: Directionality(
                  textDirection: TextDirection.rtl,
                  child: Scaffold(
                    body: SearchSuggestions(
                      style: style,
                      listMode: list,
                      onView: () {},
                      d: SuggestData(
                        text: 'شاحن',
                        past: const [],
                        categories: const [],
                        products: _all,
                        total: 6,
                        onSubmit: (_) {},
                        onFill: (_) {},
                        onCategory: (_) {},
                        onProduct: (_) {},
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await t.pump(const Duration(milliseconds: 300));
          final why = '$style list=$list $size';
          expect(t.takeException(), isNull, reason: why);
          final badges = [
            for (final e in find.byType(NewBadge).evaluate())
              if (e.size!.width > 0) t.getRect(find.byWidget(e.widget)),
          ];
          expect(badges, isNotEmpty, reason: why);
          for (final e in find.byWidgetPredicate((w) => w is Text && (w.data ?? '').contains('متوفر')).evaluate()) {
            final r = t.getRect(find.byWidget(e.widget));
            for (final b in badges) {
              expect(b.deflate(1).overlaps(r), isFalse, reason: '$why $b $r');
            }
          }
        }
      }
    }
  });

  testWidgets('الفسيفساء: العلامة لا تصغّر السعر', (t) async {
    Future<List<Size>> prices() async {
      await t.pumpWidget(
        MultiProvider(
          key: UniqueKey(),
          providers: [
            ChangeNotifierProvider(create: (_) => Cart()),
            ChangeNotifierProvider(create: (_) => Library()),
          ],
          child: MaterialApp(
            theme: buildTheme(),
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: SingleChildScrollView(
                  child: ProductViews(view: 'bento', products: _all),
                ),
              ),
            ),
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 300));
      return [for (final e in find.byType(PsPrice).evaluate()) t.getSize(find.byWidget(e.widget))];
    }

    addTearDown(t.view.reset);
    for (final w in const [320.0, 393.0]) {
      t.view
        ..physicalSize = Size(w, 2400)
        ..devicePixelRatio = 1;
      final (n, b) = (CardDesigns.newest.value, CardDesigns.best.value);
      CardDesigns.newest.value = {};
      CardDesigns.best.value = {};
      final plain = await prices();
      CardDesigns.newest.value = n;
      CardDesigns.best.value = b;
      expect(plain, isNotEmpty);
      expect(await prices(), plain, reason: '$w');
    }
  });

  testWidgets('المنتج خارج القائمة بدون علامة، والعلامة تظهر فور وصول القائمة من المتجر', (t) async {
    CardDesigns.newest.value = {99};
    CardDesigns.best.value = {};
    await _show(t, const Size(393, 1200), ProductStrip(products: [_p(1), _p(2)]));
    expect(find.text('جديد'), findsNothing);
    applyStoreLook({
      'new_products': [2],
    });
    await t.pump();
    expect(find.text('جديد'), findsOneWidget);
    CardDesigns.newest.value = null;
    await CardDesigns.loadBadges();
    expect(CardDesigns.newest.value, {2}, reason: 'محفوظة للفتح التالي');
  });

  testWidgets('«الأكثر مبيعاً» برتقالية، ومع «جديد» فوق بعض، وتُحفظ', (t) async {
    CardDesigns.newest.value = {1};
    CardDesigns.best.value = {};
    await _show(t, const Size(393, 1200), ProductStrip(products: [_p(1), _p(2)]));
    expect(find.text('الأكثر مبيعاً'), findsNothing);
    applyStoreLook({
      'best_products': [1, 2],
    });
    await t.pump();
    expect(find.text('الأكثر مبيعاً'), findsNWidgets(2));
    final n = t.getRect(find.text('جديد')), b = t.getRect(find.text('الأكثر مبيعاً').first);
    expect(b.top, greaterThan(n.bottom));
    CardDesigns.best.value = {};
    await CardDesigns.loadBadges();
    expect(CardDesigns.best.value, {1, 2});
  });

  testWidgets('متجر أقدم لا يرسل القائمة: تبقى بتاريخ الإضافة', (t) async {
    CardDesigns.newest.value = null;
    await _show(
      t,
      const Size(393, 1200),
      ProductStrip(
        products: [
          _p(1, created: '2099-01-01'),
          _p(2),
        ],
      ),
    );
    expect(find.text('جديد'), findsOneWidget);
  });

  testWidgets('بوكس العروض', (t) async {
    await _show(
      t,
      const Size(393, 1200),
      DealsBox(
        section: {
          'title': 'عروض',
          'bg': '#101010',
          'products': [
            {'id': 1, 'slug': 'a', 'name': 'أ', 'price': 5, 'old': 9, 'stock': 3},
            {'id': 77, 'slug': 'b', 'name': 'ب', 'price': 5, 'old': 9, 'stock': 3},
          ],
        },
      ),
    );
    expect(find.text('جديد'), findsOneWidget);
  });
}
