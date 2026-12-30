import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:topad/core/i18n.dart';
import 'package:topad/core/models.dart';
import 'package:topad/core/theme.dart';
import 'package:topad/widgets/app_gate.dart';
import 'package:topad/widgets/brand_card.dart';
import 'package:topad/widgets/common.dart';

/// أشكال بطاقة العلامة 0–4 في صفحة المنتج (1.0.20)
Map<String, dynamic> _item(int i) => {
  'id': i,
  'slug': 'p$i',
  'name': 'منتج باسم طويل من العلامة رقم $i',
  'price': 125.5,
  'stock': 3,
  'image': 'https://x.test/$i.webp',
};

ProductDetail _product({
  int count = 19,
  int items = 3,
  String color = '#d0040e',
  String? name,
  String? logo,
  bool old = false,
}) => ProductDetail.fromJson({
  'id': 1,
  'slug': 'x',
  'name': 'س',
  'price': 1,
  'stock': 1,
  'brand': {
    'name': 'RedMagic',
    'name_ar': name ?? 'ريد ماجيك',
    'slug': 'redmagic',
    'logo': logo ?? 'https://x.test/logo.webp',
    // خادم أقدم من بطاقة العلامة، أو علامة مخفية: بدون هذه الحقول
    if (!old) ...{
      'color': color,
      'count': count,
      'products': [for (var i = 0; i < items; i++) _item(i)],
    },
  },
});

void main() {
  setUpAll(() async {
    for (final f in ['Cairo', 'IBMPlexSansArabic']) {
      final font = FontLoader(f);
      for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
        font.addFont(File('assets/fonts/$f-$w.ttf').readAsBytes().then(ByteData.sublistView));
      }
      await font.load();
    }
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() {
    BrandDesigns.style.value = 0;
    AppFont.style.value = 0;
    AppColors.dark = false;
    L.en = false;
  });

  Future<void> show(WidgetTester t, ProductDetail p, {double width = 393, double scale = 1}) async {
    t.view
      ..physicalSize = Size(width, 800)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        theme: buildTheme(),
        builder: (context, app) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
          child: Directionality(textDirection: L.en ? TextDirection.ltr : TextDirection.rtl, child: app!),
        ),
        home: Scaffold(
          body: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [BrandCard(product: p)],
          ),
        ),
      ),
    );
    await t.pump();
  }

  testWidgets('كل الأشكال على كل المقاسات: فاتح وليلي، عربي وإنجليزي، خط مكبّر، وبيانات ناقصة، بدون فائض', (t) async {
    final data = {
      'كامل': _product(items: 10),
      'منتج واحد': _product(count: 1, items: 0),
      'خادم قديم': _product(old: true),
      'اسم طويل وبدون شعار': _product(name: 'علامة تجارية باسم طويل جداً للاختبار فقط', logo: '', count: 1250),
    };
    for (var s = 0; s < BrandDesigns.count; s++) {
      BrandDesigns.style.value = s;
      for (final w in [320.0, 360.0, 393.0, 430.0, 820.0, 1180.0]) {
        for (final scale in [1.0, 1.6]) {
          for (final en in [false, true]) {
            for (final e in data.entries) {
              L.en = en;
              AppColors.dark = scale > 1;
              AppFont.style.value = 2;
              await show(t, e.value, width: w, scale: scale);
              expect(t.takeException(), isNull, reason: '$s $w $scale en=$en ${e.key}');
              expect(find.text(e.value.brandName!), findsOneWidget);
              expect(find.text(tr('تصفح جميع منتجات هذه العلامة التجارية')), findsOneWidget, reason: '$s ${e.key}');
            }
          }
        }
      }
    }
  });

  testWidgets('السهم يأشر لليسار بالعربي ولليمين بالإنجليزي', (t) async {
    for (final s in [0, 1, 3, 4]) {
      BrandDesigns.style.value = s;
      for (final en in [false, true]) {
        L.en = en;
        await show(t, _product());
        // الأيقونة تأشر لليمين وتنقلب مع العربي (Icon يقلبها إذا كان matchTextDirection)
        final icon = find.byIcon(Icons.chevron_right_rounded);
        expect(icon, findsOneWidget, reason: '$s');
        expect(find.byIcon(Icons.chevron_left_rounded), findsNothing);
        expect(t.widget<Icon>(icon).icon!.matchTextDirection, isTrue);
        final flipped = find
            .descendant(of: icon, matching: find.byType(Transform))
            .evaluate()
            .any((e) => (e.widget as Transform).transform.entry(0, 0) == -1);
        expect(flipped, !en, reason: '$s en=$en');
        // والسهم آخر البطاقة
        expect(t.getCenter(icon).dx, en ? greaterThan(250) : lessThan(150));
      }
    }
  });

  testWidgets('الشكل 1: الباقي = العدد ناقص الصور الظاهرة، وصور أقل على الجوال الصغير', (t) async {
    BrandDesigns.style.value = 1;
    await show(t, _product());
    expect(find.text('19 منتجاً'), findsOneWidget);
    expect(find.text('+16'), findsOneWidget);
    expect(find.byType(NetImage), findsNWidgets(4));
    await show(t, _product(), width: 320);
    expect(find.text('+18'), findsOneWidget);
    await show(t, _product(), width: 360);
    expect(find.text('+17'), findsOneWidget);
    await show(t, _product(), width: 320, scale: 1.6); // لا مكان: الاسم والعدد والسهم فقط
    expect(find.textContaining('+'), findsNothing);
    await show(t, _product(count: 3, items: 2));
    expect(find.text('+1'), findsOneWidget);
    await show(t, _product(count: 1, items: 0));
    expect(find.textContaining('+'), findsNothing);
  });

  testWidgets('الشكل 4: المنتجات القريبة فقط تنبني، وصورها بنفس نسخة البطاقات', (t) async {
    BrandDesigns.style.value = 4;
    await show(t, _product(items: 10));
    final items = find.byType(NetImage, skipOffstage: false).evaluate().map((e) => e.widget as NetImage).toList();
    expect(items.length, lessThan(9));
    expect(items.where((i) => i.width == null).every((i) => i.decode == NetImage.card), isTrue);
    expect(
      t.widgetList<CachedNetworkImage>(find.byType(CachedNetworkImage)).every((i) => (i.memCacheWidth ?? 9999) <= 800),
      isTrue,
    );
    // تمرير الشريط لا يفتح منتجاً، ويظهر آخره
    await t.drag(find.byType(ListView).last, const Offset(900, 0));
    await t.pump(const Duration(seconds: 2));
    await t.pump(const Duration(seconds: 2));
    expect(find.textContaining('رقم 9'), findsOneWidget);
    expect(find.byType(BrandCard), findsOneWidget);
  });

  testWidgets('أكبر خط في الآيفون: يبقى مكان لاسم العلامة في كل الأشكال', (t) async {
    for (var s = 0; s < BrandDesigns.count; s++) {
      BrandDesigns.style.value = s;
      await show(t, _product(items: 10), width: 320, scale: 3.1);
      expect(t.takeException(), isNull, reason: '$s');
      final box = t.renderObject<RenderBox>(find.text('ريد ماجيك'));
      expect(box.constraints.maxWidth, greaterThan(70), reason: '$s');
    }
  });

  test('صيغة العدد', () {
    expect([1, 2, 3, 10, 11, 19, 99, 100, 101, 103, 111].map(BrandCard.countText), [
      'منتج واحد',
      'منتجان',
      '3 منتجات',
      '10 منتجات',
      '11 منتجاً',
      '19 منتجاً',
      '99 منتجاً',
      '100 منتج',
      '101 منتج',
      '103 منتجات',
      '111 منتجاً',
    ]);
    L.en = true;
    expect([1, 2, 19].map(BrandCard.countText), ['1 product', '2 products', '19 products']);
  });

  test('الشكل 3: الكلام واضح فوق كل لون', () {
    for (final c in ['#d0040e', '#00befb', '#fff100', '#000000', '#ffffff', '#30cb2e', '#0575fe', '#808080', '', 'x']) {
      final (bg, fg) = BrandCard.colors(c);
      final a = bg.computeLuminance() + 0.05, b = fg.computeLuminance() + 0.05;
      expect(a > b ? a / b : b / a, greaterThan(4.4), reason: c);
    }
  });

  test('الشكل من لوحة التحكم، ونفس عدد الخيارات (AppManageController brand_style 0–4)', () {
    expect(BrandDesigns.count, 5);
    applyStoreLook({
      'app': {'brand_style': 3},
    });
    expect(BrandDesigns.style.value, 3);
    applyStoreLook({'app': <String, dynamic>{}}); // خادم قديم: يبقى كما هو
    expect(BrandDesigns.style.value, 3);
    applyStoreLook({
      'app': {'brand_style': 9},
    });
    expect(BrandDesigns.style.value, 4);
  });
}
