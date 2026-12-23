import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:topad/core/cart.dart';
import 'package:topad/core/library.dart';
import 'package:topad/core/theme.dart';
import 'package:topad/screens/product_screen.dart';
import 'package:topad/widgets/category_card_styles.dart';
import 'package:topad/widgets/category_tabs.dart';
import 'package:topad/widgets/common.dart';
import 'package:topad/widgets/product_card.dart';
import 'package:topad/widgets/product_styles.dart';
import 'package:topad/widgets/product_views.dart';

/// كل خيار شكل في «واجهة المتجر» (matjari HomeSectionController) له مقابل في التطبيق.
/// أضفت شكلاً في المتجر؟ أضفه هنا وفي التطبيق معاً.
const _cards = ['classic', 'soft', 'circles', 'dark', 'pastel', 'feature', 'tiles'];
const _products = [
  'classic', 'clean', 'circle', 'fab', 'dark', 'tag', 'band', 'row', 'tall', 'shelf', 'mini', //
  'polaroid', 'ovbtn', 'orange', 'navy', 'top', 'price', 'overlay', 'sticker', 'pastel', 'line',
];
const _tabViews = ['carousel', 'grid', 'featured', 'list', 'spot'];

Map<String, dynamic> _p(int i) => {
  'id': i,
  'slug': 'p$i',
  'name': 'منتج $i',
  'price': 5.5,
  'stock': 4,
  'image': 'https://x.test/$i.webp',
};

Future<void> _show(WidgetTester t, Widget child) async {
  t.view
    ..physicalSize = const Size(393, 1600)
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
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(body: SingleChildScrollView(child: child)),
        ),
      ),
    ),
  );
  await t.pump(const Duration(milliseconds: 400));
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('أشكال بطاقات الأقسام وبطاقات المنتجات كلها موجودة', () {
    expect(categoryCardStyles, _cards.toSet().difference({'classic', 'tiles'}));
    for (final s in _products) {
      expect(StyledProducts.has(s), s != 'classic', reason: s);
    }
  });

  testWidgets('كل طريقة عرض للتبويبات توصل كما هي، وغير المعروفة = الشبكة', (t) async {
    for (final v in [..._tabViews, 'bento', 'band', '']) {
      await _show(
        t,
        CategoryTabs(
          key: UniqueKey(),
          section: {
            'title': 'ت',
            'view': v,
            'tabs': [
              {
                'id': 1,
                'name': 'أ',
                'products': [for (var i = 1; i < 5; i++) _p(i)],
              },
              {
                'id': 2,
                'name': 'ب',
                'products': [_p(9)],
              },
            ],
          },
        ),
      );
      expect(t.widget<ProductViews>(find.byType(ProductViews)).view, _tabViews.contains(v) ? v : 'grid', reason: v);
    }
  });

  testWidgets('التبويبات بشكل البطاقات المختار مع المتحرك والشبكة فقط، ويتبدل مع التبويب وعند تغييره من المتجر', (t) async {
    Map<String, dynamic> section(String view, String? style) => {
      'title': 'ت',
      'view': view,
      'style': ?style,
      'tabs': [
        for (final (i, n) in ['أ', 'ب'].indexed)
          {
            'id': i + 1,
            'name': n,
            'link': '/c/c$i',
            'products': [for (var k = 1; k < 5; k++) _p(i * 10 + k)],
          },
      ],
    };
    BoxDecoration box() =>
        t
                .widget<Container>(find.descendant(of: find.byType(CategoryTabs), matching: find.byType(Container)).first)
                .decoration!
            as BoxDecoration;
    const key = ValueKey('tabs');
    for (final view in ['carousel', 'grid']) {
      for (final s in _products) {
        await _show(t, CategoryTabs(key: key, section: section(view, s)));
        if (s == 'classic') {
          expect(find.byType(StyledProducts), findsNothing);
          expect(t.widget<ProductViews>(find.byType(ProductViews)).view, view);
        } else {
          final w = t.widget<StyledProducts>(find.byType(StyledProducts));
          expect((w.style, w.grid, w.products.length), (s, view == 'grid', 4));
        }
        expect(box().gradient, s == 'dark' ? isNotNull : isNull, reason: s);
        expect(t.widgetList<PillChip>(find.byType(PillChip)).every((c) => c.onNavy == (s == 'dark')), isTrue);
        await t.tap(find.widgetWithText(PillChip, 'ب'));
        await t.pump(const Duration(milliseconds: 400));
        expect(find.text('منتج 11'), findsOneWidget, reason: '$view $s');
        await t.tap(find.widgetWithText(PillChip, 'أ'));
        await t.pump(const Duration(milliseconds: 400));
        expect(t.takeException(), isNull, reason: '$view $s');
      }
      // خادم قديم (بدون style) أو شكل غير معروف = العادي
      for (final s in [null, '', 'xyz']) {
        await _show(t, CategoryTabs(key: key, section: section(view, s)));
        expect(find.byType(StyledProducts), findsNothing, reason: '$s');
      }
    }
    // طرق العرض الأخرى لها تصميمها الخاص
    for (final view in ['featured', 'list', 'spot']) {
      await _show(t, CategoryTabs(key: key, section: section(view, 'dark')));
      expect(find.byType(StyledProducts), findsNothing, reason: view);
      expect(box().gradient, isNull);
    }
  });

  testWidgets('صفوف صفحة المنتج: متحرك أو شبكة، بالشكل المختار', (t) async {
    for (final layout in ['scroll', 'grid']) {
      final products = [for (var i = 1; i < 5; i++) _p(i)];
      await _show(t, ProductBlockItems({'layout': layout, 'style': 'classic', 'products': products}));
      expect(find.byType(layout == 'grid' ? ProductGrid : ProductStrip), findsOneWidget, reason: layout);
      await _show(t, ProductBlockItems({'layout': layout, 'style': 'navy', 'products': products}));
      expect(t.widget<StyledProducts>(find.byType(StyledProducts)).grid, layout == 'grid');
      expect(t.takeException(), isNull);
    }
  });
}
