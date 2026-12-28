import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:topad/core/i18n.dart';
import 'package:topad/core/models.dart';
import 'package:topad/core/theme.dart';
import 'package:topad/widgets/category_card_styles.dart';
import 'package:topad/widgets/home_slider.dart';

const sizes = [
  Size(360, 740),
  Size(393, 852),
  Size(430, 932),
  Size(600, 900),
  Size(768, 1024),
  Size(820, 1180),
  Size(852, 393),
  Size(1024, 1366),
  Size(1280, 900),
];
const long = 'الوصلات والادبترات ومحولات الشحن السريع Accessories';

Map<String, dynamic> card(String? style, int k, {int n = 4, String? name}) => {
  'title': name ?? 'بطاقة $k',
  'style': style,
  'link': '/h/2/$k',
  'items': [
    for (var i = 0; i < n; i++) {'name': name ?? 'قسم $k$i', 'image': '', 'thumb': '', 'link': '/c/$k-$i'},
  ],
};

/// بديل بلاطة الرئيسية العادية (classic)
Widget tile(Map<String, dynamic> it, int lines) => Column(
  key: ValueKey('classic-${it['link']}'),
  children: [
    const AspectRatio(aspectRatio: 1, child: ColoredBox(color: Colors.white)),
    Text(toS(it['name']), maxLines: 1),
  ],
);

/// أي خروج عن الحدود (overflow) يفشل الاختبار تلقائياً
Future<void> show(WidgetTester t, Size size, Widget child, {double scale = 1}) async {
  t.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: buildTheme(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
        child: Directionality(textDirection: L.en ? TextDirection.ltr : TextDirection.rtl, child: child!),
      ),
      home: Scaffold(
        body: SingleChildScrollView(key: UniqueKey(), child: child),
      ),
    ),
  );
  await t.pump();
}

Future<void> row(WidgetTester t, Size size, List<Map<String, dynamic>> cards, {double scale = 1}) => show(
  t,
  size,
  CategoryCardsRow(cards: cards, tileBuilder: tile),
  scale: scale,
);

Finder styled(int i) => find.byWidgetPredicate((w) => w is StyledCategoryCard && w.index == i);

BoxDecoration box(WidgetTester t, int i) =>
    t.widget<DecoratedBox>(find.descendant(of: styled(i), matching: find.byType(DecoratedBox)).first).decoration
        as BoxDecoration;

/// مربع الصورة/القسم القابل للضغط بالاسم
Rect area(WidgetTester t, String label) => t.getRect(
  find.byWidgetPredicate(
    (w) => w is Semantics && w.properties.label == label && (w.properties.button ?? false),
    skipOffstage: false,
  ),
);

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
  tearDown(() {
    L.en = false;
    AppColors.dark = false;
  });

  testWidgets('كل شكل له علامته: الزر والألوان والتوزيع', (t) async {
    const size = Size(393, 852);
    await row(t, size, [card('dark', 0), card('dark', 1)]);
    expect(find.text('تسوّق الآن'), findsNWidgets(2));
    expect(find.text('عرض المزيد'), findsNothing);
    expect((box(t, 0).gradient! as LinearGradient).colors, const [Color(0xFF232F3E), Color(0xFF131921)]);
    expect(t.widget<Text>(find.text('بطاقة 0')).style!.color, Colors.white);

    await row(t, size, [card('soft', 0), card('soft', 1)]);
    expect(find.text('عرض المزيد'), findsNWidgets(2));
    expect(box(t, 0).color, const Color(0xFFF6F7F7));

    await row(t, size, [card('circles', 0), card('circles', 1)]);
    expect(find.text('الكل'), findsNWidgets(2));
    expect(find.text('عرض المزيد'), findsNothing);
    expect(
      find.byWidgetPredicate(
        (w) => w is Container && w.decoration is BoxDecoration && (w.decoration! as BoxDecoration).gradient != null,
      ),
      findsNWidgets(8),
    );

    await row(t, size, [card('feature', 0), card('feature', 1)]);
    expect(find.text('عرض المزيد'), findsNWidgets(2));
    final big = area(t, 'قسم 00'), small = area(t, 'قسم 01');
    expect(big.width, greaterThan(small.width * 2.8));
    expect(small.top, greaterThan(big.bottom));
    expect(area(t, 'قسم 03').top, small.top); // الثلاثة الصغيرة في سطر واحد
    expect(small.width, greaterThanOrEqualTo(44));
  });

  testWidgets('باستيل: 4 ألوان بالدور حسب المكان في الصف المدموج، ونسخة لليل', (t) async {
    final cards = [for (var i = 0; i < 5; i++) card('pastel', i)];
    await row(t, const Size(393, 852), cards);
    final day = [for (var i = 0; i < 5; i++) box(t, i).color];
    expect(day.take(4).toSet().length, 4);
    expect(day[4], day[0]);
    expect(day[1], const Color(0xFFFFF0E3));
    expect(t.widget<Text>(find.text('بطاقة 1')).style!.color, const Color(0xFFC2410C));
    AppColors.dark = true;
    await row(t, const Size(393, 852), cards);
    expect(box(t, 1).color, const Color(0xFF3A2416));
  });

  testWidgets('classic أو بدون شكل أو شكل غير معروف = بطاقة التطبيق العادية', (t) async {
    final want = <Rect>[];
    for (final style in ['classic', null, 'شكل-جديد']) {
      await row(t, const Size(393, 852), [card(style, 0), card(style, 1, n: 1), card(style, 2)]);
      expect(find.byType(StyledCategoryCard), findsNothing);
      expect(find.byKey(const ValueKey('classic-/c/0-0')), findsOneWidget);
      expect(find.text('عرض المزيد'), findsNWidgets(3));
      final got = [
        for (final k in ['0-0', '0-1', '0-3', '1-0', '2-3']) t.getRect(find.byKey(ValueKey('classic-/c/$k'))),
      ];
      if (want.isEmpty) want.addAll(got);
      expect(got, want);
    }
  });

  testWidgets('بلوكات بأشكال مختلفة في صف واحد: كل بطاقة بشكلها وبنفس الارتفاع', (t) async {
    await row(t, const Size(393, 852), [card('dark', 0), card('classic', 1), card('circles', 2), card('pastel', 3)]);
    expect(find.byType(StyledCategoryCard), findsNWidgets(3));
    expect(find.byKey(const ValueKey('classic-/c/1-0')), findsOneWidget);
    expect(find.text('تسوّق الآن'), findsOneWidget);
    expect(find.text('الكل'), findsOneWidget);
    expect(box(t, 3).color, const Color(0xFFF1EBFF)); // الرابعة في الصف
    // أسفل زر العادية بمستوى أسفل بطاقتها رغم التمدد
    final dark = t.getRect(styled(0)), more = t.getRect(find.text('عرض المزيد').first);
    expect(dark.bottom - more.bottom, inInclusiveRange(10, 40));
  });

  testWidgets('1 إلى 4 أقسام: البطاقتان بنفس الارتفاع والزر تحت، ومربعات الصور لا تتمدد', (t) async {
    for (final style in categoryCardStyles) {
      for (var n = 1; n <= 4; n++) {
        await row(t, const Size(393, 852), [card(style, 0), card(style, 1, n: n)]);
        expect(t.takeException(), isNull, reason: '$style $n');
        final a = t.getRect(styled(0)), b = t.getRect(styled(1));
        expect(b.height, a.height, reason: '$style $n');
        expect(b.top, a.top);
        if (style != 'circles') {
          final word = style == 'dark' ? 'تسوّق الآن' : 'عرض المزيد';
          expect(area(t, '$word: بطاقة 1').bottom, moreOrLessEquals(area(t, '$word: بطاقة 0').bottom, epsilon: 0.01));
          expect(area(t, '$word: بطاقة 1').height, greaterThanOrEqualTo(44));
          final last = area(t, 'قسم 1${n - 1}'), gap = area(t, '$word: بطاقة 1').top - last.bottom;
          if (style == 'feature') {
            // الصورة الكبيرة تكبر مع البطاقة: لا فراغ فوق الزر
            expect(gap, inInclusiveRange(0, 12), reason: '$style $n');
          } else {
            // المربعات على شكلها مهما قلّت الأقسام، وأول سطر على مستوى أول سطر عند الجارة، والفراغ تحتها
            expect(gap, greaterThanOrEqualTo(0), reason: '$style $n');
            final first = area(t, 'قسم 10'), near = area(t, 'قسم 00');
            expect(first.top, moreOrLessEquals(near.top, epsilon: 0.01), reason: '$style $n');
            if (n > 1) {
              expect(first.height, moreOrLessEquals(near.height, epsilon: 0.01), reason: '$style $n');
              expect(last.height, moreOrLessEquals(near.height, epsilon: 0.01), reason: '$style $n');
            } else {
              expect(first.height - first.width, inInclusiveRange(0, 50)); // الصورة مربعة وتحتها الاسم
            }
          }
        } else {
          expect(area(t, 'الكل: بطاقة 1').height, greaterThanOrEqualTo(44));
          expect(area(t, 'الكل: بطاقة 1').width, greaterThanOrEqualTo(44));
        }
      }
    }
    // الوحيد بعرض البطاقة
    await row(t, const Size(393, 852), [card('dark', 0), card('dark', 1, n: 1)]);
    expect(area(t, 'قسم 10').width, greaterThan(area(t, 'قسم 00').width * 2));
  });

  testWidgets('الأعمدة 2 / 3 / 4، والأخيرة لوحدها بعرض كامل وأقسامها في سطر', (t) async {
    final four = [for (var i = 0; i < 4; i++) card('dark', i)];
    int inRow() => [for (var i = 0; i < 4; i++) t.getRect(styled(i)).top].where((y) => y == 14).length;
    await row(t, const Size(393, 852), four);
    expect(inRow(), 2);
    await row(t, const Size(820, 1180), four);
    expect(inRow(), 3);
    expect(t.getRect(styled(3)).width, 820 - 24);
    expect({for (var i = 0; i < 4; i++) area(t, 'قسم 3$i').top}.length, 1);
    await row(t, const Size(1280, 900), four);
    expect(inRow(), 4);
    // قسم واحد في بطاقة عريضة: لوحة بعرضها وليس مربعاً ضخماً
    await row(t, const Size(820, 1180), [...four.take(3), card('dark', 3, n: 1)]);
    expect(area(t, 'قسم 30').width, greaterThan(700));
    expect(t.getRect(styled(3)).height, lessThan(360));
  });

  testWidgets('الضغط يفتح رابط القسم ورابط البطاقة', (t) async {
    for (final style in categoryCardStyles) {
      final opened = <String>[];
      await show(
        t,
        const Size(393, 852),
        Center(
          child: IntrinsicHeight(
            child: SizedBox(
              width: 180,
              child: StyledCategoryCard(card: card(style, 7), index: 0, width: 180, wide: false, onOpen: opened.add),
            ),
          ),
        ),
      );
      for (var i = 0; i < 4; i++) {
        await t.tapAt(area(t, 'قسم 7$i').center);
      }
      final more = switch (style) {
        'dark' => 'تسوّق الآن',
        'circles' => 'الكل',
        _ => 'عرض المزيد',
      };
      await t.tapAt(area(t, '$more: بطاقة 7').center);
      expect(opened, ['/c/7-0', '/c/7-1', '/c/7-2', '/c/7-3', '/h/2/7'], reason: style);
    }
  });

  testWidgets('بطاقة بدون رابط: بدون زر، وبدون أقسام: لا تنهار', (t) async {
    for (final style in categoryCardStyles) {
      await row(t, const Size(360, 740), [
        {...card(style, 0), 'link': null},
        {...card(style, 1), 'link': '', 'items': []},
      ]);
      expect(t.takeException(), isNull, reason: style);
      expect(find.text('تسوّق الآن'), findsNothing);
      expect(find.text('عرض المزيد'), findsNothing);
      expect(find.text('الكل'), findsNothing);
    }
  });

  testWidgets('أسماء من سطر واحد: لا سطر فارغ تحتها، والاسم الطويل يطوّل صفه فقط وفي البطاقتين معاً', (t) async {
    Map<String, dynamic> named(String style, int k, List<String> names) => {
      ...card(style, k),
      'items': [
        for (final n in names) {'name': n, 'image': '', 'thumb': '', 'link': '/c/x'},
      ],
    };
    const right = ['مراوح تبريد', 'سماعات جيمنج', 'كيابل شحن', 'الوصلات'];
    const left = ['هواتف جيمنج', 'تابلت جيمنج', 'بلاكات شحن', 'حمايات شاشه'];
    for (final style in ['soft', 'dark', 'pastel']) {
      // باستيل خطه أعرض: «سماعات جيمنج» تحتاج سطرين فعلاً على عرض 393
      for (final w in [if (style != 'pastel') 393.0, 412.0, 440.0]) {
        final size = Size(w, 956), more = style == 'dark' ? 'تسوّق الآن' : 'عرض المزيد';
        await row(t, size, [named(style, 0, right), named(style, 1, left)]);
        final short = t.getRect(styled(0));
        // من أسفل الكلام نفسه إلى الصف الثاني وإلى الزر
        final text = t.getRect(find.text('مراوح تبريد')), last = t.getRect(find.text('الوصلات'));
        expect(area(t, 'كيابل شحن').top - text.bottom, inInclusiveRange(8, 18), reason: '$style $w');
        expect(area(t, '$more: بطاقة 0').top - last.bottom, inInclusiveRange(5, 18), reason: '$style $w');

        await row(t, size, [
          named(style, 0, [...right.take(3), 'الوصلات والادبترات']),
          named(style, 1, left),
        ]);
        expect(area(t, 'كيابل شحن').top, moreOrLessEquals(area(t, 'بلاكات شحن').top, epsilon: 0.01));
        expect(area(t, 'كيابل شحن').top - t.getRect(find.text('مراوح تبريد')).bottom, lessThan(18));
        expect(t.getRect(styled(0)).height - short.height, inInclusiveRange(14, 18), reason: '$style $w');
        expect(t.getRect(styled(1)).height, t.getRect(styled(0)).height);
      }
    }
    // في الصف الأول: صور الصف الثاني تبقى على مستوى واحد بين البطاقتين
    await row(t, const Size(440, 956), [
      named('soft', 0, ['الوصلات والادبترات', ...right.skip(1)]),
      named('soft', 1, left),
    ]);
    expect(area(t, 'كيابل شحن').top, moreOrLessEquals(area(t, 'بلاكات شحن').top, epsilon: 0.01));
  });

  testWidgets('خط الجوال مكبّر 1.3: عناوين وأسماء المتجر كاملة بدون نقاط ولا كلمة مكسورة', (t) async {
    const names = ['مراوح تبريد', 'سماعات جيمنج', 'الوصلات والادبترات', 'قلفزات وملبوسات'];
    final cards = [
      for (final title in ['أكسسوارات جيمنج', 'هواتف وتابلت جيمنج'])
        {
          ...card(null, 0),
          'title': title,
          'items': [
            for (final n in names) {'name': n, 'image': '', 'thumb': '', 'link': '/c/x'},
          ],
        },
    ];
    for (final style in categoryCardStyles) {
      for (final w in [360.0, 393.0, 600.0]) {
        await row(t, Size(w, 852), [
          for (final c in cards) {...c, 'style': style},
        ], scale: 1.3);
        for (final e in find.byType(RichText).evaluate()) {
          final p = e.renderObject! as RenderParagraph;
          final text = p.text.toPlainText();
          expect(p.didExceedMaxLines, isFalse, reason: '$style $w: $text');
          for (final m in RegExp(r'\S+').allMatches(text)) {
            final boxes = p.getBoxesForSelection(TextSelection(baseOffset: m.start, extentOffset: m.end));
            expect(boxes.map((b) => b.top.round()).toSet().length, 1, reason: '$style $w: ${m[0]}');
          }
        }
      }
    }
  });

  testWidgets('تغيير الشكل من اللوحة ثم التحديث: البطاقات نفسها تتبدل مباشرة', (t) async {
    final style = ValueNotifier('dark');
    addTearDown(style.dispose);
    await show(
      t,
      const Size(393, 852),
      ValueListenableBuilder(
        valueListenable: style,
        builder: (_, s, _) => CategoryCardsRow(cards: [card(s, 0), card(s, 1)], tileBuilder: tile),
      ),
    );
    expect(find.text('تسوّق الآن'), findsNWidgets(2));
    for (final (s, word) in [('circles', 'الكل'), ('classic', 'عرض المزيد'), ('soft', 'عرض المزيد')]) {
      style.value = s;
      await t.pump();
      expect(find.text(word), findsNWidgets(2), reason: s);
      expect(find.text('تسوّق الآن'), findsNothing);
      expect(find.byType(StyledCategoryCard), s == 'classic' ? findsNothing : findsNWidgets(2));
    }
  });

  for (final style in categoryCardStyles) {
    testWidgets('شكل $style على كل المقاسات: نهار/ليل، خط مكبّر، أسماء طويلة، عربي/إنجليزي', (t) async {
      for (final size in sizes) {
        for (final dark in [false, true]) {
          for (final en in [false, true]) {
            for (final scale in [1.0, 1.6]) {
              AppColors.dark = dark;
              L.en = en;
              for (final count in [1, 3, 4, 6]) {
                await row(t, size, [
                  for (var i = 0; i < count; i++) card(style, i, n: 4 - i % 4, name: i.isEven ? long : null),
                ], scale: scale);
                expect(t.takeException(), isNull, reason: '$style $size dark=$dark en=$en x$scale عدد $count');
              }
            }
          }
        }
      }
      expect(find.text({'dark': 'Shop now', 'circles': 'All'}[style] ?? 'Show more'), findsWidgets);
    });
  }
}
