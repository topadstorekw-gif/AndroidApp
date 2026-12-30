import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:topad/core/i18n.dart';
import 'package:topad/core/theme.dart';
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

  testWidgets('بدون أقسام: لا يظهر شيء، وبدون عنوان: الشريط فقط', (t) async {
    await show(t, CategoryStrip(style: 'strip', cards: _cards(0), head: 'س'));
    expect(find.byType(Text), findsNothing);
    await show(t, CategoryStrip(style: 'strip', cards: _cards(1)));
    expect(find.byType(Text), findsOneWidget);
  });
}
