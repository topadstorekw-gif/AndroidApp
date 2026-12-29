import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:topad/core/i18n.dart';
import 'package:topad/core/models.dart';
import 'package:topad/screens/categories_designs.dart';

/// التصميم 2 لصفحة الأقسام (1.0.17): العلامات شبكة 4 بالسطر وأكثر على الآيباد، والصورة قريبة من الاسم
void main() {
  // خط التطبيق الحقيقي: خط الاختبار الافتراضي عريض جداً فيعطي فائضاً غير حقيقي
  setUpAll(() async {
    final font = FontLoader('IBMPlexSansArabic');
    for (final w in ['Regular', 'Bold']) {
      font.addFont(File('assets/fonts/IBMPlexSansArabic-$w.ttf').readAsBytes().then(ByteData.sublistView));
    }
    await font.load();
  });
  final cats = [
    for (final n in ['مراوح تبريد', 'سماعات', 'أجهزة تابلت جيمنج وملحقاتها الأصلية'])
      Category(id: 1, slug: n, name: n, image: ''),
  ];
  final brands = [for (var i = 0; i < 25; i++) Brand(slug: '$i', name: 'B$i', nameAr: 'ع$i', logo: '', count: 1)];

  Future<void> page(WidgetTester t, Size size, {double text = 1, bool en = false}) async {
    L.en = en;
    t.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    await t.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        theme: ThemeData(fontFamily: 'IBMPlexSansArabic'),
        builder: (c, w) => MediaQuery(
          data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(text)),
          child: Directionality(textDirection: en ? TextDirection.ltr : TextDirection.rtl, child: w!),
        ),
        home: Scaffold(body: Builder(builder: (c) => CategoryDesigns.build(c, 2, cats, brands))),
      ),
    );
  }

  testWidgets('العلامات 4 بالسطر على كل الجوالات، وأكثر على العريض، بدون فائض', (t) async {
    addTearDown(() {
      t.view.reset();
      L.en = false;
    });
    for (final (w, n) in [(320.0, 4), (360.0, 4), (393.0, 4), (440.0, 4), (820.0, 8), (1180.0, 12)]) {
      for (final text in [1.0, 1.4]) {
        for (final en in [false, true]) {
          await page(t, Size(w, 4000), text: text, en: en);
          expect(t.takeException(), isNull, reason: '$w $text');
          final y = t.getTopLeft(find.text(en ? 'B0' : 'ع0').last).dy;
          final row = [
            for (var i = 0; i < 25; i++)
              if ((t.getTopLeft(find.text(en ? 'B$i' : 'ع$i').last).dy - y).abs() < 1) i,
          ];
          expect(row.length, n, reason: '$w $text en=$en');
        }
      }
    }
  });

  testWidgets('الصورة تبدأ تحت الاسم مباشرة حتى مع الاسم الطويل', (t) async {
    addTearDown(t.view.reset);
    for (final w in [320.0, 393.0, 440.0, 820.0]) {
      await page(t, Size(w, 4000));
      for (final c in cats) {
        final name = t.getRect(find.text(c.name));
        final stack = find.ancestor(of: find.text(c.name), matching: find.byType(Stack)).first;
        final pic = t.getRect(find.descendant(of: stack, matching: find.byType(ClipRect)).first);
        expect(pic.top - name.bottom, inInclusiveRange(0, 24), reason: '$w ${c.name}');
      }
    }
  });
}
