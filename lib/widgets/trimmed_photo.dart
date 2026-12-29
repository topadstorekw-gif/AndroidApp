import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// صورة المنتج في البطاقة بدون الفراغ الأبيض الزائد حوله (1.0.10): بعض ملفات الصور فيها المنتج صغير وسط بياض كبير،
/// فيبدو أصغر من غيره. نعرف مكان المنتج مرة واحدة لكل صورة، ثم نكبّر العرض عليه فقط: الملف نفسه لا يتغير،
/// ولا تُحفظ نسخة ثانية في الذاكرة. الخلفية الملوّنة أو الصورة الممتلئة أو أي خطأ = الصورة كما هي.
class TrimmedPhoto extends StatefulWidget {
  const TrimmedPhoto(this.image, {super.key, this.toFull, this.round = false});

  final ImageProvider image;

  /// حركة الانتقال لصفحة المنتج: 0 = مثل البطاقة، و1 = الصورة كاملة مثل صفحة المنتج
  final Animation<double>? toFull;

  /// داخل دائرة: المنتج بأكبر حجم بدون ما تنقص أطرافه
  final bool round;

  static const _full = Rect.fromLTRB(0, 0, 1, 1);

  /// مكان المنتج في كل صورة (نسب من 0 إلى 1)
  static final _boxes = <ImageProvider, Rect>{};

  /// عرض كل صورة ÷ طولها
  static final _ratio = <ImageProvider, double>{};
  static final _busy = <ImageProvider, Future<void>>{};

  /// أكبر ضلع لنسخة الفحص الصغيرة (سريعة مهما كبرت الصورة)
  static const _probe = 200;

  static Future<void> _measure(ImageProvider image) async {
    var box = _full;
    try {
      final info = await _first(image);
      _ratio[image] = info.image.width / info.image.height;
      try {
        box = await _find(info.image).timeout(const Duration(seconds: 2)) ?? _full;
      } finally {
        info.dispose();
      }
    } catch (_) {}
    _boxes[image] = box;
    _busy.remove(image)?.ignore();
  }

  static Future<ImageInfo> _first(ImageProvider image) {
    final done = Completer<ImageInfo>();
    final stream = image.resolve(ImageConfiguration.empty);
    late final ImageStreamListener l;
    l = ImageStreamListener(
      (info, _) {
        done.isCompleted ? info.dispose() : done.complete(info);
        stream.removeListener(l);
      },
      onError: (e, s) {
        if (!done.isCompleted) done.completeError(e, s);
        stream.removeListener(l);
      },
    );
    stream.addListener(l);
    return done.future;
  }

  static Future<Rect?> _find(ui.Image img) async {
    final k = math.min(1.0, _probe / math.max(img.width, img.height));
    final w = math.max(1, (img.width * k).round());
    final h = math.max(1, (img.height * k).round());
    final rec = ui.PictureRecorder();
    ui.Canvas(rec).drawImageRect(
      img,
      Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
      Paint()..filterQuality = FilterQuality.medium,
    );
    final pic = rec.endRecording();
    final small = await pic.toImage(w, h);
    pic.dispose();
    final bytes = await small.toByteData();
    small.dispose();
    return bytes == null ? null : contentBox(bytes.buffer.asUint8List(), w, h);
  }

  /// مكان المنتج مع هامش صغير، أو null إذا لا داعي للقص.
  /// [rgba]: بكسلات الصورة، 4 بايت لكل بكسل (اللون مضروب في الشفافية).
  @visibleForTesting
  static Rect? contentBox(Uint8List rgba, int w, int h) {
    // اللون فوق أبيض: الشفاف = أبيض
    int over(int i, int c) => rgba[i + c] + 255 - rgba[i + 3];
    final corners = [0, w - 1, (h - 1) * w, h * w - 1];
    final bg = [0, 0, 0];
    for (var c = 0; c < 3; c++) {
      final v = [for (final p in corners) over(p * 4, c)];
      final lo = v.reduce(math.min), hi = v.reduce(math.max);
      // خلفية غير بيضاء (أو متدرجة): كما هي
      if (lo < 245 || hi - lo > 3) return null;
      bg[c] = (lo + hi) ~/ 2;
    }
    // الفرق عن الخلفية: 4 فقط، حتى لا يُقص الزجاج الشفاف (حمايات الشاشة) ولا المنتج الأبيض
    const faint = 4;
    var l = w, t = h, r = -1, b = -1;
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final i = (y * w + x) * 4;
        if ((over(i, 0) - bg[0]).abs() <= faint &&
            (over(i, 1) - bg[1]).abs() <= faint &&
            (over(i, 2) - bg[2]).abs() <= faint) {
          continue;
        }
        if (x < l) l = x;
        if (x > r) r = x;
        if (y < t) t = y;
        if (y > b) b = y;
      }
    }
    if (r < 0) return null; // كلها خلفية
    // هامش 3%، والقص لا ينزل عن 45% من ضلع الصورة حتى لا تتغبّش
    final m = 0.03 * math.max(r + 1 - l, b + 1 - t) + 1;
    var box = Rect.fromLTRB(l - m, t - m, r + 1 + m, b + 1 + m);
    final grow = 0.45 * math.max(w, h) - box.longestSide;
    if (grow > 0) box = box.inflate(grow / 2);
    box = box.intersect(Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()));
    // المنتج مالي الصورة تقريباً: لا فائدة من القص
    if (box.width >= 0.95 * w && box.height >= 0.95 * h) return null;
    return Rect.fromLTRB(box.left / w, box.top / h, box.right / w, box.bottom / h);
  }

  @override
  State<TrimmedPhoto> createState() => _TrimmedPhotoState();
}

class _TrimmedPhotoState extends State<TrimmedPhoto> {
  @override
  void initState() {
    super.initState();
    _measure();
  }

  @override
  void didUpdateWidget(TrimmedPhoto old) {
    super.didUpdateWidget(old);
    if (old.image != widget.image) _measure();
  }

  void _measure() {
    final image = widget.image;
    if (TrimmedPhoto._boxes.containsKey(image)) return;
    (TrimmedPhoto._busy[image] ??= TrimmedPhoto._measure(image)).whenComplete(() {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final box = TrimmedPhoto._boxes[widget.image];
    // أول مرة فقط، أجزاء من الثانية (الصورة نفسها تكون تحمّلت)
    if (box == null) return const SizedBox.expand();
    final photo = Image(image: widget.image, gaplessPlayback: true);
    final full = widget.toFull;
    if (widget.round) {
      final w = box.width * (TrimmedPhoto._ratio[widget.image] ?? 1), h = box.height;
      final k = 1.04 / math.sqrt(w * w + h * h); // القطر على قطر الدائرة، وشوي زيادة لأن الهامش أبيض
      return Center(
        child: FractionallySizedBox(
          widthFactor: math.min(1, w * k),
          heightFactor: math.min(1, h * k),
          child: _show(photo, box),
        ),
      );
    }
    if (full == null) return _show(photo, box);
    return AnimatedBuilder(
      animation: full,
      child: photo,
      builder: (_, child) => _show(child!, Rect.lerp(box, TrimmedPhoto._full, full.value.clamp(0.0, 1.0))!),
    );
  }

  /// الجزء [box] من الصورة، بأكبر حجم يسعه المكان
  Widget _show(Widget photo, Rect box) => SizedBox.expand(
    child: FittedBox(
      child: ClipRect(
        child: Align(
          alignment: Alignment(_at(box.left, box.width), _at(box.top, box.height)),
          widthFactor: box.width,
          heightFactor: box.height,
          child: photo,
        ),
      ),
    ),
  );

  static double _at(double start, double size) => size >= 1 ? 0 : 2 * start / (1 - size) - 1;
}
