import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:topad/core/i18n.dart';
import 'package:topad/core/theme.dart';
import 'package:topad/widgets/category_squares.dart';
import 'package:topad/widgets/category_strip.dart';

/// «مربعات صغيرة» (1.0.38): الصفوف والأعمدة والنقاط مثل المتجر (HomeSectionController::boxLay)
List<Map<String, dynamic>> _cards(int n) => [
  {
    'items': [
      for (var i = 0; i < n; i++)
        {
          'name': i == 2 ? 'ملحقات وإكسسوارات أجهزة الألعاب المحمولة' : 'قسم $i',
          'image': i == 1 ? '' : 'https://x.test/$i.webp',
          'link': '/c/x$i',
        },
    ],
  },
];

void main() {
  setUpAll(() async {
    final font = FontLoader('IBMPlexSansArabic');
    for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      font.addFont(File('assets/fonts/IBMPlexSansArabic-$w.ttf').readAsBytes().then(ByteData.sublistView));
    }
    await font.load();
  });
  tearDown(() {
    AppColors.dark = false;
    AppFont.style.value = 0;
    L.en = false;
  });

  Future<void> show(
    WidgetTester t, {
    int n = 18,
    int rows = 2,
    bool grid = false,
    String box = 'round',
    String head = 'تسوّق حسب القسم',
    double width = 393,
    double scale = 1,
  }) async {
    t.view
      ..physicalSize = Size(width, 1400)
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
            children: [
              CategoryStrip(
                style: CategoryStrip.squares,
                cards: _cards(n),
                head: head,
                grid: grid,
                box: box,
                rows: rows,
              ),
            ],
          ),
        ),
      ),
    );
    await t.pump();
  }

  List<Rect> rects(WidgetTester t) => [
    for (var i = 0; i < 40; i++)
      if (find.text('قسم $i').evaluate().isNotEmpty) t.getRect(find.text('قسم $i')),
  ];

  testWidgets('كل الصناديق والمقاسات: فاتح وليلي، عربي وإنجليزي، خط مكبّر، بدون فائض', (t) async {
    AppFont.style.value = 2;
    for (final w in [320.0, 375.0, 430.0, 700.0, 820.0, 1180.0]) {
      for (final (grid, rows) in [(false, 1), (false, 2), (false, 4), (true, 2), (true, 0)]) {
        for (final (box, head, scale) in [
          ('round', 'تسوّق حسب القسم', 1.0),
          ('bar', 'تسوّق حسب القسم', 1.6),
          ('plain', '', 1.6),
          ('tint', 'عنوان طويل جداً جداً لا يتسع في سطر واحد على الجوال الصغير', 1.0),
          ('classic', '', 1.0),
          ('wide', 'تسوّق حسب القسم', 1.6),
        ]) {
          AppColors.dark = scale > 1;
          L.en = box == 'tint';
          await show(t, rows: rows, grid: grid, box: box, head: head, width: w, scale: scale);
          expect(t.takeException(), isNull, reason: '$w $grid $rows $box $scale');
        }
      }
    }
  });

  testWidgets('متحرك: الصفوف بالعدد المختار، والنقاط تتبع السحب لآخر قسم', (t) async {
    for (final rows in [1, 2, 4]) {
      await show(t, rows: rows);
      final right = [
        for (final r in rects(t))
          if (r.center.dx > 393 - 110) r.top,
      ];
      expect(right, hasLength(rows == 4 ? 3 : rows), reason: 'أول عمود (الثالث اسمه الطويل)');
      final dots = t.widget<SquaresDots>(find.byType(SquaresDots));
      expect(dots.index, 0);
      final p = t.state<ScrollableState>(find.byType(Scrollable).last).position;
      p.jumpTo(p.maxScrollExtent);
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(t.widget<SquaresDots>(find.byType(SquaresDots)).index, dots.count - 1);
      expect(find.text('قسم 17'), findsOneWidget);
    }
    // كل الأقسام ظاهرة: بدون نقاط. و«كل الأقسام» مع المتحرك = صفين
    await show(t, n: 6);
    expect(find.byType(SquaresDots), findsNothing);
    await show(t, rows: 0);
    expect(find.byType(SquaresDots), findsOneWidget);
  });

  testWidgets('بدون صندوق مختار: بطاقة مدوّرة بألوان المعاينة المعتمدة، والمختار يبقى', (t) async {
    BoxDecoration deco() =>
        t
                .widget<Container>(
                  find.descendant(of: find.byType(CategoryStrip), matching: find.byType(Container)).first,
                )
                .decoration!
            as BoxDecoration;
    for (final box in ['classic', '', 'round']) {
      await show(t, box: box);
      expect(deco().color, const Color(0xFFFBFCFD), reason: box);
      expect(deco().borderRadius, BorderRadius.circular(16));
      expect(t.getRect(find.byType(CategorySquares)).width, 393 - 22); // 10 من كل طرف والإطار
    }
    await show(t, box: 'wide'); // «بعرض الشاشة»
    expect(deco().color, const Color(0xFFFBFCFD));
    expect(deco().borderRadius, isNull);
    expect(t.getRect(find.byType(CategorySquares)).width, 393);
    await show(t, box: 'plain');
    expect(deco().border, isNull);
    await show(t, box: 'tint');
    expect(deco().borderRadius, BorderRadius.circular(20));
  });

  testWidgets('ثابت: 3 للجوال الصغير و4 و6 و8 و11، وما زاد عن الصفوف لا يظهر', (t) async {
    for (final (w, n, count) in [(320.0, 3, 30), (393.0, 4, 30), (700.0, 6, 30), (820.0, 8, 30), (1180.0, 11, 30)]) {
      await show(t, n: count, rows: 2, grid: true, width: w, head: '');
      expect(find.text('قسم ${2 * n - 1}'), findsOneWidget, reason: '$w');
      expect(find.text('قسم ${2 * n}'), findsNothing, reason: '$w');
      expect(find.text('عرض الكل'), findsOneWidget); // حتى بدون عنوان
      final first = t.getRect(find.text('قسم 0')),
          last = t.getRect(find.text(n == 3 ? 'ملحقات وإكسسوارات أجهزة الألعاب المحمولة' : 'قسم ${n - 1}'));
      expect((first.center.dx - w / 2 + last.center.dx - w / 2).abs(), lessThan(2), reason: 'السطر ممتلئ $w');
    }
    await show(t, n: 30, rows: 0, grid: true, head: '');
    expect(find.text('قسم 29'), findsOneWidget);
  });

  testWidgets('نفس أعمدة المتجر لكل عدد أقسام', (t) async {
    // مثال المتجر (HomeStripTest): 20 قسم بصفين = 10 أعمدة ← 8 على الآيباد و10 على الكمبيوتر
    expect(CategorySquares.fixedCols(820, 10), 8);
    expect(CategorySquares.fixedCols(1200, 10), 10);
    expect(CategorySquares.fixedCols(1200, 3), 8);
    expect(
      jsonEncode([
        for (final w in [320.0, 390.0, 700.0, 820.0, 1200.0]) CategorySquares.swipeCols(w, 20),
      ]),
      '[3.3,3.45,6.4,8.4,11.5]',
    );
  });
}
