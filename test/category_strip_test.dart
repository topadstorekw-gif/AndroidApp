import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:topad/core/i18n.dart';
import 'package:topad/core/theme.dart';
import 'package:topad/core/touch_feel.dart';
import 'package:topad/widgets/category_strip.dart';

/// «شريط الأقسام» (1.0.24): ثلاثة أشكال تُسحب يمين ويسار
List<Map<String, dynamic>> _cards(int n) => [
  {
    'title': 'لا يظهر',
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

  Future<void> show(WidgetTester t, Widget child, {double width = 393, double scale = 1}) async {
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
        home: Scaffold(body: ListView(children: [child])),
      ),
    );
    await t.pump();
  }

  testWidgets('كل الأشكال على كل المقاسات: فاتح وليلي، عربي وإنجليزي، وخط مكبّر، بدون فائض', (t) async {
    AppFont.style.value = 2;
    for (final s in CategoryStrip.styles) {
      for (final w in [320.0, 360.0, 393.0, 430.0, 820.0, 1180.0]) {
        for (final scale in [1.0, 1.6]) {
          for (final en in [false, true]) {
            L.en = en;
            AppColors.dark = scale > 1;
            await show(
              t,
              CategoryStrip(style: s, cards: _cards(16), head: 'تسوّق حسب القسم'),
              width: w,
              scale: scale,
            );
            expect(t.takeException(), isNull, reason: '$s $w $scale en=$en');
            expect(find.text(tr('تسوّق حسب القسم')), findsOneWidget);
            expect(find.text('لا يظهر'), findsNothing);
          }
        }
      }
    }
  });

  testWidgets('طرف القسم التالي يظهر على الجوال، والسحب يحرّك الشريط لآخره', (t) async {
    for (final s in CategoryStrip.styles) {
      for (final w in [320.0, 375.0, 393.0, 430.0]) {
        await show(
          t,
          CategoryStrip(style: s, cards: _cards(16)),
          width: w,
        );
        final cut = [
          for (var i = 0; i < 16; i++)
            if (find.text('قسم $i').evaluate().isNotEmpty) t.getRect(find.text('قسم $i')).center.dx,
        ];
        expect(cut.first, greaterThan(w / 2), reason: 'يبدأ من اليمين');
        final p = t.state<ScrollableState>(find.byType(Scrollable).last).position;
        expect(p.axis, Axis.horizontal);
        expect(p.maxScrollExtent, greaterThan(0));
        for (var k = 0; k < 14; k++) {
          await t.fling(find.byType(CategoryStrip), const Offset(220, 0), 2600);
          await t.pump();
          await t.pump(const Duration(seconds: 2));
        }
        expect(p.pixels, closeTo(p.maxScrollExtent, 1), reason: '$s $w');
        expect(find.text('قسم 15'), findsOneWidget);
      }
    }
  });

  testWidgets('السحب حر: السحبة القصيرة تبقى مكانها، والسريعة تعدّي أكثر من بطاقتين', (t) async {
    for (final s in CategoryStrip.styles) {
      await show(t, CategoryStrip(style: s, cards: _cards(16)));
      final p = t.state<ScrollableState>(find.byType(Scrollable).last).position;
      await t.timedDrag(find.byType(CategoryStrip), const Offset(50, 0), const Duration(seconds: 1));
      await t.pump(const Duration(seconds: 2));
      expect(p.pixels, inInclusiveRange(20, 60), reason: s);
      final from = p.pixels;
      await t.fling(find.byType(CategoryStrip), const Offset(200, 0), 2500);
      for (var k = 0; k < 40; k++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(p.pixels - from, greaterThan(400), reason: s);
    }
  });

  testWidgets('ثابت: 4 في السطر على الجوال، و6 على الآيباد و4 للصور الكبيرة، وكل الأقسام ظاهرة', (t) async {
    AppFont.style.value = 2;
    for (final s in CategoryStrip.styles.difference({CategoryStrip.squares})) {
      for (final (w, n) in [(320.0, 4), (393.0, 4), (440.0, 4), (820.0, s == 'strip-photo' ? 4 : 6)]) {
        for (final scale in [1.0, 1.6]) {
          await show(
            t,
            CategoryStrip(style: s, cards: _cards(7), grid: true),
            width: w,
            scale: scale,
          );
          expect(t.takeException(), isNull, reason: '$s $w $scale');
          final all = [
            for (final e in find.byType(CalmTap).evaluate()) t.getRect(find.byElementPredicate((x) => identical(x, e))),
          ];
          expect(all, hasLength(7));
          expect(all.where((r) => (r.top - all.first.top).abs() < 1), hasLength(n), reason: '$s $w');
          expect(all.first.right, closeTo(w - 12, 1)); // يبدأ من اليمين
          expect(all[n - 1].left, closeTo(12, 1));
          expect(find.byType(Scrollable), findsOneWidget); // الصفحة فقط
        }
      }
    }
  });

  testWidgets('الصندوق الخارجي: كل الأشكال مع كل الكروت، متحرك وثابت، وبعنوان وبدونه، بدون فائض', (t) async {
    AppFont.style.value = 2;
    for (final b in ['', 'classic', 'جديد', ...CategoryStrip.boxes]) {
      for (final s in CategoryStrip.styles) {
        for (final w in [320.0, 393.0, 820.0]) {
          for (final grid in [false, true]) {
            for (final head in ['', 'تسوّق حسب القسم']) {
              AppColors.dark = head.isEmpty;
              await show(
                t,
                CategoryStrip(style: s, cards: _cards(16), head: head, grid: grid, box: b),
                width: w,
                scale: grid ? 1.6 : 1,
              );
              expect(t.takeException(), isNull, reason: '$b $s $w $grid $head');
              expect(find.text('تسوّق حسب القسم'), head.isEmpty ? findsNothing : findsOneWidget);
            }
          }
        }
      }
    }
  });

  testWidgets('بدون أقسام: لا يظهر شيء، وبدون عنوان: الشريط فقط', (t) async {
    await show(t, CategoryStrip(style: 'strip', cards: _cards(0), head: 'س'));
    expect(find.byType(Text), findsNothing);
    await show(t, CategoryStrip(style: 'strip', cards: _cards(1)));
    expect(find.byType(Text), findsOneWidget);
  });
}
