import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:topad/core/i18n.dart';
import 'package:topad/core/models.dart';
import 'package:topad/core/theme.dart';
import 'package:topad/widgets/brand_cats.dart';
import 'package:topad/widgets/common.dart';

/// أقسام العلامة أعلى صفحتها (1.0.22)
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
  tearDown(() {
    AppFont.style.value = 0;
    AppColors.dark = false;
    L.en = false;
  });

  final cats = [
    for (var i = 1; i <= 12; i++)
      Category(id: i, slug: 'c$i', name: 'قسم $i', image: i == 2 ? '' : 'https://x.test/$i.webp', count: i),
  ];
  int? picked;

  Future<void> show(WidgetTester t, {double width = 393, double scale = 1, List<Category>? list}) async {
    picked = null;
    t.view
      ..physicalSize = Size(width, 700)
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
          body: StatefulBuilder(
            builder: (_, set) => ListView(
              children: [
                BrandCats(cats: list ?? cats, total: 78, selected: picked, onSelect: (v) => set(() => picked = v)),
                const SizedBox(height: 2000),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // بدون pumpAndSettle: دائرة تحميل الصور لا تتوقف
  Future<void> settle(WidgetTester t) async {
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
  }

  Finder tile(String name) => find.ancestor(of: find.text(name), matching: find.byType(InkWell));

  testWidgets('الاسم والعدد، والاختيار والرجوع لـ«الكل»', (t) async {
    await show(t);
    expect(find.text('الكل'), findsOneWidget);
    expect(find.text('78 منتجاً'), findsOneWidget);
    expect(find.text('منتج واحد'), findsOneWidget);
    expect(t.getSize(find.byType(BrandCats)).height, 68); // بدون فراغات زائدة
    await t.tap(find.text('قسم 1'));
    await settle(t);
    expect(picked, 1);
    await t.tap(find.text('قسم 1')); // الضغط على المختار يرجع «الكل»
    await settle(t);
    expect(picked, isNull);
    await t.tap(find.text('قسم 1'));
    await settle(t);
    await t.tap(find.text('الكل'));
    await settle(t);
    expect(picked, isNull);
  });

  testWidgets('المختار ينتقل لوسط الشريط والصفحة ثابتة', (t) async {
    await show(t);
    final top = t.getTopLeft(find.byType(BrandCats));
    await t.drag(find.byType(BrandCats), const Offset(250, 0));
    await settle(t);
    final name = find.text('قسم 4');
    await t.tap(name);
    await settle(t);
    expect(picked, 4);
    expect(t.getCenter(tile('قسم 4')).dx, closeTo(196.5, 1));
    expect(t.getTopLeft(find.byType(BrandCats)), top);
  });

  testWidgets('خفيف: يبني الظاهر فقط، والصور بأصغر حجم في الذاكرة', (t) async {
    await show(
      t,
      list: [
        for (var i = 1; i <= 60; i++)
          Category(id: i, slug: 'c$i', name: 'قسم $i', image: 'https://x.test/$i.webp', count: 3),
      ],
    );
    final photos = t.widgetList<NetImage>(find.byType(NetImage)).toList();
    expect(photos.length, lessThan(15));
    expect(photos.every((p) => p.decode == NetImage.thumb), isTrue);
  });

  testWidgets('كل المقاسات والخطوط والوضعين واللغتين بدون تجاوز', (t) async {
    for (final width in [320.0, 393.0, 820.0]) {
      for (final scale in [1.0, 1.5, 2.0]) {
        for (final dark in [false, true]) {
          for (final en in [false, true]) {
            for (final font in [0, 2]) {
              AppColors.dark = dark;
              L.en = en;
              AppFont.style.value = font;
              await show(t, width: width, scale: scale);
              expect(find.text(en ? 'All' : 'الكل'), findsOneWidget);
              expect(t.takeException(), isNull, reason: '$width $scale $dark $en $font');
            }
          }
        }
      }
    }
  });
}
