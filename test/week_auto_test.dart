import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:topad/core/i18n.dart';
import 'package:topad/core/theme.dart';
import 'package:topad/widgets/product_week_hero.dart';

const _long =
    'شاحن جداري ريد ماجيك سداسي المنافذ بقوة 80 واط مع كيبل تايب سي أصلي متوافق مع كل الأجهزة والهواتف الحديثة';

Map<String, dynamic> _week({int n = 3, Object? auto = 3, String? ends, bool long = false}) {
  final list = [
    for (var i = 1; i <= n; i++)
      {
        'id': i,
        'slug': 'p$i',
        'name': long ? '$_long $i' : 'منتج $i',
        'price': long ? 1360.5 : 10,
        'old': long ? 1500 : null,
        'stock': 5,
        'image': '',
      },
  ];
  return {
    'title': 'منتج الأسبوع',
    'note': long ? 'أقل سعر في الكويت مع ضمان سنتين وتوصيل مجاني لكل المناطق' : '',
    'style': 'hero',
    'autoplay': ?auto,
    'ends_at': ends,
    'product': list.first,
    'products': list,
  };
}

/// قائمة مثل الرئيسية داخل تطبيق كامل (نفس الشجرة عند التكرار، فتبقى الحالة)
Future<void> _show(
  WidgetTester t,
  Size size,
  Map<String, dynamic> data, {
  bool still = false,
  bool reader = false,
  double text = 1,
  int tab = 0,
}) async {
  t.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: buildTheme(),
      builder: (context, app) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(disableAnimations: still, accessibleNavigation: reader, textScaler: TextScaler.linear(text)),
        child: Directionality(textDirection: L.en ? TextDirection.ltr : TextDirection.rtl, child: app!),
      ),
      home: Scaffold(
        body: IndexedStack(
          index: tab,
          children: [
            ListView(
              children: [
                ProductWeekHero(data: data),
                for (var i = 0; i < 12; i++) const SizedBox(height: 600),
              ],
            ),
            const SizedBox.expand(),
          ],
        ),
      ),
    ),
  );
  await t.pump();
}

double _page(WidgetTester t) => t.widget<PageView>(find.byType(PageView)).controller!.page!;

/// يمشي ثانية ثانية ثم تخلص حركة التقليب
Future<void> _sec(WidgetTester t, int n) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(seconds: 1));
  }
}

Future<void> _anim(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 300));
  await t.pump(const Duration(milliseconds: 300));
}

/// البطاقات الظاهرة فعلاً في الشاشة
List<Rect> _cards(WidgetTester t, double w) => [
  for (final e in find.descendant(of: find.byType(PageView), matching: find.byType(ClipRRect)).evaluate())
    t.getRect(find.byWidget(e.widget)),
].where((r) => r.right > 0.5 && r.left < w - 0.5).toList();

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
  tearDown(() {
    L.en = false;
    AppColors.dark = false;
  });

  testWidgets('بطاقة واحدة بعرض الصفحة في الجوال والآيباد، وثلاث من 1200', (t) async {
    for (final w in [360.0, 393.0, 700.0, 820.0, 1024.0, 1180.0]) {
      for (final n in [2, 3]) {
        await _show(t, Size(w, 1100), _week(n: n));
        final c = _cards(t, w);
        expect(c, hasLength(1), reason: '$w/$n');
        expect(c.single.left, 12, reason: '$w/$n');
        expect(c.single.right, w - 12, reason: '$w/$n');
        expect(c.single.height, lessThan(430), reason: '$w/$n');
      }
    }
    await _show(t, const Size(1280, 900), _week(n: 5));
    expect(_cards(t, 1280), hasLength(3));
    // بطاقتان جنب بعض بدون سحب
    await _show(t, const Size(1280, 900), _week(n: 2));
    expect(find.byType(PageView), findsNothing);
  });

  testWidgets('تتغير كل N ثواني وترجع للأولى، بدون اهتزاز', (t) async {
    var haptics = 0;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      if (c.method == 'HapticFeedback.vibrate') haptics++;
      return null;
    });
    await _show(t, const Size(393, 852), _week());
    await _sec(t, 2);
    expect(_page(t), 0);
    for (final p in [1.0, 2.0, 0.0, 1.0]) {
      await _sec(t, 1);
      await _anim(t);
      expect(_page(t), p);
      await t.pump(const Duration(milliseconds: 1400));
    }
    expect(haptics, 0);
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null);
  });

  testWidgets('موقّف: 0 أو بدون قيمة أو منتج واحد أو بدون حركة أو قارئ الشاشة أو ثلاث بطاقات', (t) async {
    Future<void> stays(String why, {bool pages = true}) async {
      await _sec(t, 12);
      await _anim(t);
      if (pages) expect(_page(t), 0, reason: why);
      await t.pumpWidget(const SizedBox());
    }

    await _show(t, const Size(393, 852), _week(auto: 0));
    await stays('0');
    await _show(t, const Size(393, 852), _week(auto: null));
    await stays('بدون قيمة');
    await _show(t, const Size(393, 852), _week(n: 1));
    expect(find.byType(PageView), findsNothing);
    await stays('واحد', pages: false);
    await _show(t, const Size(393, 852), _week(), still: true);
    await stays('بدون حركة');
    await _show(t, const Size(393, 852), _week(), reader: true);
    await stays('قارئ الشاشة');
    await _show(t, const Size(1280, 900), _week(n: 5));
    await stays('ثلاث بطاقات');
  });

  testWidgets('القيمة تنحصر بين 2 و30 ثانية', (t) async {
    await _show(t, const Size(393, 852), _week(auto: 1));
    await _sec(t, 1);
    await _anim(t);
    expect(_page(t), 0);
    await _sec(t, 1);
    await _anim(t);
    expect(_page(t), 1);
    await t.pumpWidget(const SizedBox());
    await _show(t, const Size(393, 852), _week(auto: 900));
    await _sec(t, 30);
    await _anim(t);
    expect(_page(t), 1);
  });

  testWidgets('يوقف مع الإصبع ويرجع بعد 1.5 ثانية من رفعه', (t) async {
    await _show(t, const Size(820, 1180), _week());
    await _sec(t, 2);
    final g = await t.startGesture(t.getCenter(find.byType(PageView)));
    await _sec(t, 9);
    expect(_page(t), 0);
    await g.moveBy(const Offset(0, 40)); // تمرير الصفحة لا يفتح المنتج
    await g.up();
    await t.pump(const Duration(milliseconds: 1500));
    await _sec(t, 2);
    await _anim(t);
    expect(_page(t), 0);
    await t.pump(const Duration(milliseconds: 500));
    await _anim(t);
    expect(_page(t), 1);
  });

  testWidgets('الضغط على نقطة يبدأ العد من جديد', (t) async {
    await _show(t, const Size(393, 852), _week());
    await _sec(t, 2);
    await t.tap(find.bySemanticsLabel('3'));
    await _anim(t);
    expect(_page(t), 2);
    await _sec(t, 1);
    await _anim(t);
    expect(_page(t), 2);
    await _sec(t, 1);
    await _anim(t);
    await _anim(t);
    expect(_page(t), 0);
  });

  testWidgets('يوقف خارج الشاشة وتحت صفحة ثانية وفي تبويب ثاني والخلفية، ويبقى على نفس البطاقة', (t) async {
    await _show(t, const Size(393, 852), _week());
    await _sec(t, 3);
    await _anim(t);
    expect(_page(t), 1);

    final list = t.state<ScrollableState>(find.byType(Scrollable).first).position;
    for (final y in [260.0, 5000.0]) {
      list.jumpTo(y); // أكثر من نصفها طالع، ثم بعيد (القائمة تبقيها حية)
      await _sec(t, 8);
      list.jumpTo(0);
      await t.pump();
      expect(_page(t), 1, reason: '$y');
    }

    final nav = t.state<NavigatorState>(find.byType(Navigator));
    nav.push(DialogRoute<void>(context: nav.context, builder: (_) => const Text('نافذة')));
    await _sec(t, 8);
    expect(_page(t), 1);
    nav.pop();
    await t.pump(const Duration(milliseconds: 400));
    expect(_page(t), 1);

    await _show(t, const Size(393, 852), _week(), tab: 1);
    await _sec(t, 8);
    await _show(t, const Size(393, 852), _week());
    expect(_page(t), 1);

    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await _sec(t, 8);
    expect(_page(t), 1);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await _sec(t, 3);
    await _anim(t);
    expect(_page(t), 2);
  });

  testWidgets('تدوير الشاشة يبقي نفس المنتج', (t) async {
    await _show(t, const Size(820, 1180), _week(auto: 0));
    await t.fling(find.byType(PageView), const Offset(400, 0), 1500);
    await _anim(t);
    await _anim(t);
    expect(_page(t), 1);
    await _show(t, const Size(1180, 820), _week(auto: 0));
    expect(_page(t), 1);
    expect(_cards(t, 1180).single.width, 1180 - 24);
  });

  testWidgets('لا يبقى مؤقت بعد الإزالة، ونهاية العرض توقفه', (t) async {
    final soon = DateTime.now().add(const Duration(days: 1)).toUtc().toIso8601String();
    await _show(t, const Size(393, 852), _week(ends: soon));
    final g = await t.startGesture(t.getCenter(find.byType(PageView)));
    await g.moveBy(const Offset(0, 40));
    await g.up();
    await t.pumpWidget(const SizedBox()); // المؤقتات الباقية تُسقط الاختبار
    final past = DateTime.now().subtract(const Duration(days: 1)).toUtc().toIso8601String();
    await _show(t, const Size(393, 852), _week(ends: past));
    expect(find.byType(PageView), findsNothing);
  });

  testWidgets('المنتجات تقل بعد التحديث: يكمل ولا يعلّق على صفحة ما عادت موجودة', (t) async {
    await _show(t, const Size(393, 852), _week(n: 5));
    await t.tap(find.bySemanticsLabel('5'));
    await _anim(t);
    expect(_page(t), 4);
    await _show(t, const Size(393, 852), _week());
    await _anim(t);
    expect(_page(t), 2);
    await _sec(t, 3);
    await _anim(t);
    await _anim(t);
    expect(_page(t), 0);
  });

  testWidgets('تدوير لعرض البطاقتين والرجوع: نفس المنتج والتغيير يكمل', (t) async {
    await _show(t, const Size(1024, 1366), _week(n: 2));
    await _sec(t, 3);
    await _anim(t);
    expect(_page(t), 1);
    await _show(t, const Size(1366, 1024), _week(n: 2));
    expect(find.byType(PageView), findsNothing);
    await _sec(t, 5);
    await _show(t, const Size(1024, 1366), _week(n: 2));
    expect(_page(t), 1);
    await _sec(t, 3);
    await _anim(t);
    await _anim(t);
    expect(_page(t), 0);
  });

  testWidgets('عرض جديد بعد انتهاء الأول: التغيير التلقائي يرجع', (t) async {
    // العد على الوقت الحقيقي: العرض ينتهي فعلاً وهو معروض
    await _show(
      t,
      const Size(393, 852),
      _week(ends: DateTime.now().add(const Duration(milliseconds: 300)).toUtc().toIso8601String()),
    );
    expect(find.byType(PageView), findsOneWidget);
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    await _sec(t, 1);
    expect(find.byType(PageView), findsNothing);
    await _show(
      t,
      const Size(393, 852),
      _week(ends: DateTime.now().add(const Duration(days: 1)).toUtc().toIso8601String()),
    );
    await _sec(t, 3);
    await _anim(t);
    expect(_page(t), 1);
  });

  testWidgets('كل المقاسات والخط الكبير واللغتين بدون تجاوز', (t) async {
    final ends = DateTime.now().add(const Duration(days: 12)).toUtc().toIso8601String();
    for (final size in const [
      Size(360, 740),
      Size(393, 852),
      Size(430, 932),
      Size(768, 1024),
      Size(820, 1180),
      Size(852, 393),
      Size(1024, 1366),
      Size(1180, 820),
      Size(1280, 900),
    ]) {
      for (final text in [1.0, 1.6]) {
        for (final en in [false, true]) {
          for (final n in [1, 2, 5]) {
            L.en = en;
            AppColors.dark = en;
            await _show(
              t,
              size,
              _week(n: n, long: true, ends: ends),
              text: text,
            );
            expect(t.takeException(), isNull, reason: '$size $text $en $n');
            await t.pumpWidget(const SizedBox());
          }
        }
      }
    }
  });
}
