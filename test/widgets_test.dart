import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:topad/core/i18n.dart';
import 'package:topad/core/models.dart';
import 'package:topad/widgets/brands_mosaic.dart';
import 'package:topad/widgets/brands_posters.dart';
import 'package:topad/widgets/brands_wide.dart';
import 'package:topad/widgets/category_tiles.dart';
import 'package:topad/widgets/ship_bar.dart';
import 'package:topad/widgets/spec_table.dart';

/// جوال صغير، آيفون، آيفون دو مقفول/مفتوح، آيباد 13 بالطول والعرض
const sizes = [Size(340, 700), Size(393, 852), Size(466, 678), Size(951, 669), Size(1032, 1376), Size(1376, 1032)];

List<Brand> brands(int n) => [
  for (var i = 0; i < n; i++)
    Brand(
      slug: 'b$i',
      name: 'Brand $i',
      nameAr: i == 1 ? 'علامة تجارية باسم طويل جداً' : 'علامة $i',
      logo: '',
      count: i,
      color: '#1f8a4c',
    ),
];

/// أي خروج عن حدود الشاشة (overflow) يفشل الاختبار تلقائياً
Future<void> show(WidgetTester t, Size size, Widget child) async {
  t.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: ThemeData(fontFamily: 'Cairo'),
      home: Directionality(
        textDirection: L.en ? TextDirection.ltr : TextDirection.rtl,
        child: Scaffold(body: SingleChildScrollView(child: child)),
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
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => L.en = false);

  final styles = <String, Widget Function(List<Brand>, ValueChanged<Brand>, VoidCallback)>{
    'posters': (b, tap, more) => BrandsPosters(title: 'العلامات', brands: b, onMore: more, onTap: tap),
    'mosaic': (b, tap, more) => BrandsMosaic(title: 'العلامات', brands: b, onMore: more, onTap: tap),
    'wide': (b, tap, more) => BrandsWide(title: 'العلامات', brands: b, onMore: more, onTap: tap),
  };
  for (final MapEntry(key: name, value: build) in styles.entries) {
    testWidgets('شكل العلامات $name على كل المقاسات', (t) async {
      for (final size in sizes) {
        for (final n in [1, 2, 5, 12]) {
          await show(t, size, build(brands(n), (_) {}, () {}));
          expect(t.takeException(), isNull, reason: '$size, $n علامة');
          expect(find.text('العلامات'), findsOneWidget);
        }
      }
    });

    testWidgets('شكل العلامات $name: الضغط يفتح العلامة الصحيحة', (t) async {
      Brand? opened;
      await show(t, const Size(393, 852), build(brands(5), (b) => opened = b, () {}));
      await t.tap(find.textContaining('علامة 0').first);
      await t.pumpAndSettle();
      expect(opened?.slug, 'b0');
    });
  }

  testWidgets('بطاقات الأقسام العريضة على كل المقاسات', (t) async {
    final cards = [
      {
        'items': [
          for (var i = 0; i < 5; i++)
            {'name': 'قسم رقم $i', 'image': '', 'link': '/c/$i', 'sub': i.isEven ? 'جملة' : null},
        ],
      },
    ];
    for (final size in sizes) {
      await show(t, size, CategoryTiles(cards: cards));
      expect(t.takeException(), isNull, reason: '$size');
    }
  });

  testWidgets('جدول المواصفات يعرض القيم والعلامة، ويختفي إذا فاضي', (t) async {
    for (final size in sizes) {
      await show(
        t,
        size,
        SpecTable(specs: [Spec('الوزن', '250g', ''), Spec('المادة', 'نص طويل ' * 12, '')], brandName: 'PIVA'),
      );
      expect(t.takeException(), isNull, reason: '$size');
      expect(find.text('250g'), findsOneWidget);
      expect(find.text('PIVA'), findsOneWidget);
    }
    await show(t, sizes.first, const SpecTable(specs: []));
    expect(find.byType(Text), findsNothing);
  });

  testWidgets('شريط الشحن على كل المقاسات وباللغتين', (t) async {
    for (final en in [false, true]) {
      L.en = en;
      for (final size in sizes) {
        await show(t, size, const ShipBar());
        await t.pump(const Duration(seconds: 4));
        expect(t.takeException(), isNull, reason: '$size en=$en');
      }
    }
    await t.pumpWidget(const SizedBox());
  });
}
