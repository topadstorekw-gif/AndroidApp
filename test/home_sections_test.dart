import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:topad/core/cart.dart';
import 'package:topad/core/i18n.dart';
import 'package:topad/core/library.dart';
import 'package:topad/core/theme.dart';
import 'package:topad/widgets/bundle_box.dart';
import 'package:topad/widgets/category_tabs.dart';
import 'package:topad/widgets/common.dart';
import 'package:topad/widgets/product_card.dart';
import 'package:topad/widgets/product_week.dart';
import 'package:topad/widgets/product_week_hero.dart';

const sizes = [
  Size(360, 740),
  Size(393, 852),
  Size(700, 1000),
  Size(768, 1024),
  Size(820, 1180),
  Size(852, 393),
  Size(1024, 1366),
  Size(1280, 900),
];
const long =
    'شاحن جداري ريد ماجيك سداسي المنافذ بقوة 80 واط مع كيبل تايب سي أصلي متوافق مع كل الأجهزة والهواتف الحديثة';

Map<String, dynamic> product(int id, {String? name, num price = 10, num? old, num? special, int stock = 5}) => {
  'id': id,
  'slug': 'p$id',
  'name': name ?? 'منتج $id',
  'name_en': null,
  'price': price,
  'old': old,
  'stock': stock,
  'preorder': false,
  'image': '',
  'special': special,
};

Map<String, dynamic> bundle(List<Map<String, dynamic>> items, {bool main = false}) => {
  'type': 'bundle',
  'id': 1,
  'title': 'كمّل جهازك',
  'subtitle': 'الجهاز وكمالياته بسعر أقل',
  'require_main': main,
  'main': product(100, name: 'الجهاز $long', price: 360),
  'items': items,
};

Map<String, dynamic> tabs({String title = 'تسوّق حسب القسم', int n = 3}) => {
  'type': 'tabs',
  'id': 2,
  'title': title,
  'tabs': [
    for (var i = 0; i < n; i++)
      {
        'id': i + 1,
        'name': 'قسم ${i + 1}',
        'link': i == 1 ? null : '/c/c${i + 1}',
        'products': [for (var k = 0; k < 4; k++) product((i + 1) * 10 + k, name: k == 0 ? 'أول قسم ${i + 1}' : long)],
      },
  ],
};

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
          // قائمة مثل الرئيسية، ومسافة تحتها للنزول والرجوع
          body: ListView(children: [child, for (var i = 0; i < 12; i++) const SizedBox(height: 600)]),
        ),
      ),
    ),
  );
  await t.pump(const Duration(milliseconds: 600));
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
  });

  Map<String, dynamic> week({Object? style = 'hero', int n = 3, String? ends}) => {
    'title': 'منتج الأسبوع',
    'note': 'أقل سعر في الكويت',
    'style': ?style,
    'ends_at': ends,
    'product': product(1),
    'products': [for (var i = 1; i <= n; i++) product(i, name: i == 2 ? long : null, old: i == 2 ? 20 : null)],
  };
  String after(Duration d) => DateTime.now().add(d).toUtc().toIso8601String();

  test('شكل منتج الأسبوع: hero = الأصفر، وغيره أو خادم قديم = الحالي', () {
    expect(ProductWeekCard.maybe(week()), isA<ProductWeekHero>());
    for (final s in ['classic', 'xyz', null, 5]) {
      expect(ProductWeekCard.maybe(week(style: s)), isA<ProductWeekCard>(), reason: '$s');
    }
    expect(ProductWeekCard.maybe(null), isNull);
    expect(ProductWeekCard.maybe({'style': 'hero', 'product': null}), isNull);
  });

  test('الاسم المختصر يحذف الاسم الإنجليزي المكرر فقط', () {
    expect(shortName('ريد ماجيك 12 برو 16 رام RedMagic 12 Pro SubZero 5G'), 'ريد ماجيك 12 برو 16 رام');
    expect(shortName('وصله بيفا العربية GS20 PRO'), 'وصله بيفا العربية GS20 PRO');
    expect(shortName('RedMagic 12 Pro SubZero 5G gaming phone'), 'RedMagic 12 Pro SubZero 5G gaming phone');
  });

  testWidgets('البطاقة الصفراء: العدّاد يمشي وتختفي عند النهاية، والسحب يحرّك النقاط ويبقى بعد النزول', (t) async {
    await show(t, const Size(393, 852), ProductWeekCard.maybe(week(ends: after(const Duration(days: 2))))!);
    expect(find.textContaining('1 يوم'), findsWidgets);
    expect(find.text('أقل سعر في الكويت'), findsWidgets);
    double page() => t.widget<PageView>(find.byType(PageView)).controller!.page!;
    await t.fling(find.byType(PageView), const Offset(300, 0), 1200); // بالعربي: التالي من اليسار
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 600));
    expect(page(), 1);
    await t.drag(find.byType(ListView), const Offset(0, -5000), warnIfMissed: false);
    await t.pump();
    expect(find.byType(PageView), findsNothing);
    await t.drag(find.byType(ListView), const Offset(0, 5000), warnIfMissed: false);
    await t.pump();
    expect(page(), 1);

    await show(t, const Size(393, 852), const SizedBox());
    await show(t, const Size(393, 852), ProductWeekCard.maybe(week(ends: after(const Duration(days: -1))))!);
    expect(find.text('منتج الأسبوع'), findsNothing);
  });

  testWidgets('البطاقة الصفراء: قارئ الشاشة يقرأ كل بطاقة مرة واحدة', (t) async {
    final h = t.ensureSemantics();
    await show(t, const Size(393, 852), ProductWeekCard.maybe(week(n: 1))!);
    final read = find.semantics.byLabel(RegExp('.')).evaluate().map((n) => n.label).join('\n');
    expect('منتج 1'.allMatches(read).length, 1, reason: read);
    h.dispose();
  });

  testWidgets('كمّل جهازك: اسم الزر والمجموع حسب العدد والسعر الخاص', (t) async {
    final items = [for (var i = 1; i <= 5; i++) product(i, price: 12, special: i == 1 ? 9.5 : null)];
    for (final (n, label) in [
      (1, 'أضف للسلة · 9.500 د.ك'),
      (2, 'أضف الاثنين · 21.500 د.ك'),
      (3, 'أضف الثلاثة · 33.500 د.ك'),
      (5, 'أضف الكل · 57.500 د.ك'),
    ]) {
      await show(t, const Size(393, 852), BundleBox(section: bundle(items.take(n).toList())));
      expect(find.text(label), findsOneWidget);
      expect(find.textContaining('عند شراء الجهاز'), findsNothing);
    }
    await show(t, const Size(393, 852), BundleBox(section: bundle(items.take(3).toList(), main: true)));
    expect(find.text('أضف الجهاز مع الكماليات · 393.500 د.ك'), findsOneWidget);
    expect(find.text('السعر الخاص للكماليات عند شراء الجهاز معها'), findsOneWidget);
    // بدون أي سعر خاص: لا يظهر السطر
    await show(t, const Size(393, 852), BundleBox(section: bundle([product(3)], main: true)));
    expect(find.textContaining('عند شراء الجهاز'), findsNothing);
  });

  testWidgets('كمّل جهازك: الإضافة بالسعر العادي، والكل مرة واحدة برسالة واحدة', (t) async {
    final items = [product(1, price: 12, special: 9), product(2, price: 8), product(3, price: 5, stock: 1)];
    await show(t, const Size(393, 852), BundleBox(section: bundle(items)));
    await t.tap(find.byIcon(Icons.add_rounded).first);
    await t.pump();
    expect(cart.items.map((i) => (i.id, i.qty, i.price)), [(1, 1, 12.0)]);
    await t.pump(const Duration(seconds: 6)); // نافذة «تمت الإضافة» تنغلق
    await t.pump(const Duration(seconds: 1));

    await t.tap(find.byType(AmazonButton));
    await t.pump(const Duration(milliseconds: 300));
    expect(cart.items.map((i) => (i.id, i.qty, i.price)), [(1, 2, 12.0), (2, 1, 8.0), (3, 1, 5.0)]);
    expect(find.byType(SnackBar), findsOneWidget);
    // قطعة واحدة فقط بالمخزن: ما تزيد
    await t.tap(find.byType(AmazonButton));
    await t.pump(const Duration(milliseconds: 500));
    expect(cart.qtyOf(3), 1);
    expect(find.text('أضفنا المتوفر للسلة'), findsOneWidget);

    cart.clear();
    await show(t, const Size(393, 852), BundleBox(section: bundle(items, main: true)));
    await t.tap(find.byType(AmazonButton));
    await t.pump(const Duration(milliseconds: 300));
    expect(cart.items.map((i) => i.id), [100, 1, 2, 3]);
    expect(cart.subtotal, 385);
    // الجهاز صار في السلة: الزر للكماليات فقط ولا يضيف جهازاً ثانياً
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('أضف الثلاثة · 22.000 د.ك'), findsOneWidget);
    await t.tap(find.byType(AmazonButton));
    await t.pump(const Duration(milliseconds: 300));
    expect(cart.qtyOf(100), 1);
    expect(cart.qtyOf(1), 2);
  });

  testWidgets('كمّل جهازك: نافذة «تمت الإضافة» بالسعر الذي سيدفعه العميل', (t) async {
    // السعر الخاص يظهر في الصف نفسه مرة، والثانية في النافذة
    final special = find.text('9.000 د.ك');
    Future<void> add(bool main) async {
      cart.clear();
      await show(t, const Size(393, 852), BundleBox(section: bundle([product(1, price: 12, special: 9)], main: main)));
      expect(special, findsOneWidget);
      await t.tap(find.byIcon(Icons.add_rounded));
      await t.pump(const Duration(milliseconds: 600));
    }

    await add(false);
    expect(special, findsNWidgets(2));
    expect(cart.items.single.price, 12); // السلة بالسعر العادي
    await t.pump(const Duration(seconds: 7));
    await add(true); // مشروط والجهاز ليس في السلة
    expect(special, findsOneWidget);
    expect(find.text('12.000 د.ك'), findsOneWidget);
    await t.pump(const Duration(seconds: 7));
  });

  testWidgets('التبويبات: التبديل يغيّر المنتجات والزر، ويبقى المختار بعد النزول والرجوع', (t) async {
    await show(t, const Size(393, 852), CategoryTabs(section: tabs()));
    expect(find.text('تسوّق حسب القسم'), findsOneWidget);
    expect(find.text('أول قسم 1'), findsOneWidget);
    expect(find.text('عرض كل قسم 1'), findsOneWidget);
    await t.tap(find.text('قسم 2'));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('أول قسم 1'), findsNothing);
    expect(find.text('أول قسم 2'), findsOneWidget);
    expect(find.textContaining('عرض كل'), findsNothing); // بدون رابط
    await t.drag(find.byType(ListView), const Offset(0, -5000), warnIfMissed: false);
    await t.pump();
    expect(find.text('أول قسم 2'), findsNothing);
    await t.drag(find.byType(ListView), const Offset(0, 5000), warnIfMissed: false);
    await t.pump();
    expect(find.text('أول قسم 2'), findsOneWidget);

    await show(t, const Size(393, 852), const SizedBox());
    await show(t, const Size(393, 852), CategoryTabs(section: tabs(title: '', n: 1)));
    expect(find.byType(SectionHeader), findsNothing);
    expect(find.byType(PillChip), findsOneWidget);
  });

  testWidgets('بيانات ناقصة: لا يظهر شيء ولا خطأ', (t) async {
    for (final w in <Widget>[
      const BundleBox(section: {'type': 'bundle'}),
      BundleBox(section: bundle(const [])),
      BundleBox(
        section: {
          ...bundle([product(1)]),
          'main': null,
        },
      ),
      const CategoryTabs(section: {'type': 'tabs', 'tabs': 'x'}),
      const CategoryTabs(
        section: {
          'tabs': [
            {'id': 1, 'name': 'فاضي', 'products': []},
          ],
        },
      ),
    ]) {
      await show(t, const Size(393, 852), const SizedBox());
      await show(t, const Size(393, 852), w);
      expect(t.takeException(), isNull);
      expect(find.byType(Text), findsNothing);
      expect(find.byType(ProductCard), findsNothing);
    }
  });

  testWidgets('بدون خروج عن الحدود: كل المقاسات، فاتح وليلي، خط مكبّر، وباللغتين', (t) async {
    for (final dark in [false, true]) {
      AppColors.dark = dark;
      for (final size in sizes) {
        for (final text in [1.0, 1.3, 1.6]) {
          L.en = text == 1.6;
          Future<void> check(String what, Widget w) async {
            await show(t, size, const SizedBox());
            await show(t, size, w, text: text);
            expect(t.takeException(), isNull, reason: '$what $size خط $text ليلي $dark');
          }

          for (final n in [1, 2, 3, 4, 12]) {
            final items = [
              for (var i = 1; i <= n; i++)
                product(
                  i,
                  name: i.isOdd ? long : null,
                  price: 1112,
                  old: i == 2 ? 1500 : null,
                  special: i == 1 ? 9 : null,
                ),
            ];
            await check('كمّل جهازك $n', BundleBox(section: bundle(items, main: n.isEven)));
          }
          for (final n in [1, 2, 3, 5]) {
            await check('منتج الأسبوع $n', ProductWeekCard.maybe(week(n: n, ends: after(const Duration(days: 12))))!);
          }
          await check('التبويبات', CategoryTabs(section: tabs(n: 9)));
          for (final bar in ['photos', 'line', 'folder']) {
            await check('شريط $bar', CategoryTabs(section: {...tabs(n: 9), 'bar': bar}));
          }
        }
      }
    }
    await show(t, sizes.first, const SizedBox());
  });
}
