import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:topad/widgets/photo_flight.dart';

/// رجوع صورة المنتج لبطاقتها: لا مربع أبيض فوق البلاطة الرمادية والقلب (1.0.35)
void main() {
  Future<ui.Image> photo() {
    final r = ui.PictureRecorder();
    Canvas(r)
      ..drawRect(const Rect.fromLTWH(0, 0, 100, 100), Paint()..color = const Color(0xFFFFFFFF))
      ..drawRect(const Rect.fromLTWH(30, 30, 40, 40), Paint()..color = const Color(0xFF204080));
    return r.endRecording().toImage(100, 100);
  }

  testWidgets('قرب البطاقة: البياض يأخذ لون البلاطة والقلب يبقى ظاهر، وبعيد عنها الصورة عادية', (t) async {
    t.view
      ..physicalSize = const Size(400, 800)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final img = (await t.runAsync(photo))!;
    final key = GlobalKey(), nav = GlobalKey<NavigatorState>();
    late Animation<double> flight;
    Widget hero() => Hero(
      tag: 'p',
      flightShuttleBuilder: (c, a, d, f, to) {
        flight = a;
        return PhotoMelt.shuttle(c, a, d, f, to);
      },
      child: RawImage(image: img, fit: BoxFit.fill),
    );
    await t.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          navigatorKey: nav,
          home: ColoredBox(
            color: const Color(0xFFF3F4F4),
            child: Stack(
              children: [
                Positioned(left: 100, top: 300, width: 200, height: 200, child: hero()),
                Positioned(
                  left: 100,
                  top: 300,
                  width: 30,
                  height: 30,
                  child: Container(color: const Color(0xFFCC0000)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    nav.currentState!.push(
      PageRouteBuilder<void>(
        opaque: false,
        pageBuilder: (_, _, _) => Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: 400,
            height: 400,
            child: Hero(
              tag: 'p',
              child: RawImage(image: img, fit: BoxFit.fill),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    nav.currentState!.pop();
    await t.pump();
    await t.pump();

    Future<List<int>> at(int x, int y) async {
      final d = (await t.runAsync(() async {
        final shot = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage();
        return shot.toByteData();
      }))!;
      return Uint8List.sublistView(d, (y * 400 + x) * 4, (y * 400 + x) * 4 + 3);
    }

    // أول الرجوع: الصورة عادية ببياضها
    while (flight.value > 0.9) {
      await t.pump(const Duration(milliseconds: 8));
    }
    expect(await at(200, 40), [255, 255, 255]);
    while (flight.value > 0.1) {
      await t.pump(const Duration(milliseconds: 8));
    }
    expect(flight.value, greaterThan(0));
    expect(await at(285, 400), [0xF3, 0xF4, 0xF4], reason: 'البياض = البلاطة');
    expect(await at(115, 315), [0xCC, 0, 0], reason: 'ما فوق البطاقة يبقى ظاهر');
    final mid = await at(200, 400);
    expect(mid[2], closeTo(0x80, 8), reason: 'المنتج نفسه ظاهر');
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });
}
