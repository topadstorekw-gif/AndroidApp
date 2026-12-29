import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// صورة الستوري تعبّي المكان كله بدون فراغ أبيض (طلب المالك):
/// الصورة الطولية تغطي المكان (ينقص من أطرافها القليل)، والأقصر بعرض الشاشة كاملاً ويكمل لون طرفها لفوق وتحت.
class FillPhoto extends StatefulWidget {
  const FillPhoto(this.image, {super.key});

  final ImageProvider image;

  /// أكثر ما ينقص من عرض الصورة حتى تغطي المكان
  static const maxCrop = .2;

  /// مكان رسم الصورة داخل [box] (قد يطلع عنه، والزائد يُقص)
  static Rect place(Size img, Size box) {
    final wide = box.width / img.width, cover = math.max(wide, box.height / img.height);
    final k = wide / cover >= 1 - maxCrop ? cover : wide;
    return Rect.fromCenter(center: box.center(Offset.zero), width: img.width * k, height: img.height * k);
  }

  @override
  State<FillPhoto> createState() => _FillPhotoState();
}

class _FillPhotoState extends State<FillPhoto> {
  ImageStream? _stream;
  late final _listener = ImageStreamListener((info, _) {
    if (!mounted) return info.dispose();
    setState(() {
      _free();
      _info = info;
      _top = _edge(info.image, 0);
      _bottom = _edge(info.image, 1);
    });
  }, onError: (_, _) {});
  ImageInfo? _info;
  ui.Image? _top, _bottom;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  @override
  void didUpdateWidget(FillPhoto old) {
    super.didUpdateWidget(old);
    if (old.image != widget.image) _resolve();
  }

  void _resolve() {
    final s = widget.image.resolve(createLocalImageConfiguration(context));
    if (s.key == _stream?.key) return;
    _stream?.removeListener(_listener);
    _stream = s..addListener(_listener);
  }

  void _free() {
    _info?.dispose();
    _top?.dispose();
    _bottom?.dispose();
    _info = _top = _bottom = null;
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    _free();
    super.dispose();
  }

  /// ألوان طرف الصورة (0 فوق، 1 تحت) في 8 نقاط: تتمدد ناعمة بدون خطوط
  static ui.Image _edge(ui.Image img, double at) {
    final w = img.width, h = math.max(1, (img.height * .012).round());
    // الطرف وحده أولاً: التصغير مباشرة من الصورة يخلط ألوان المنتج البعيد عن الطرف
    final strip = _draw(img, Rect.fromLTWH(0, (img.height - h) * at, w * 1.0, h * 1.0), w, h, FilterQuality.none);
    final out = _draw(strip, Rect.fromLTWH(0, 0, w * 1.0, h * 1.0), 8, 1, FilterQuality.medium);
    strip.dispose();
    return out;
  }

  static ui.Image _draw(ui.Image img, Rect from, int w, int h, FilterQuality q) {
    final rec = ui.PictureRecorder();
    ui.Canvas(rec)
      ..drawColor(Colors.white, BlendMode.src)
      ..drawImageRect(img, from, Rect.fromLTWH(0, 0, w * 1.0, h * 1.0), Paint()..filterQuality = q);
    final pic = rec.endRecording();
    final out = pic.toImageSync(w, h);
    pic.dispose();
    return out;
  }

  @override
  Widget build(BuildContext context) => _info == null
      ? const SizedBox.expand()
      : CustomPaint(size: Size.infinite, painter: _FillPainter(_info!.image, _top!, _bottom!));
}

class _FillPainter extends CustomPainter {
  const _FillPainter(this.image, this.top, this.bottom);

  final ui.Image image, top, bottom;

  @override
  void paint(Canvas canvas, Size size) {
    final src = Offset.zero & Size(image.width.toDouble(), image.height.toDouble());
    final to = FillPhoto.place(src.size, size);
    final paint = Paint()..filterQuality = FilterQuality.medium;
    canvas.clipRect(Offset.zero & size);
    if (to.top > 0) {
      const edge = Rect.fromLTWH(0, 0, 8, 1);
      // نقطة زيادة تحت الصورة حتى لا يبان خط بينهما
      canvas.drawImageRect(top, edge, Rect.fromLTRB(0, 0, size.width, to.top + 1), paint);
      canvas.drawImageRect(bottom, edge, Rect.fromLTRB(0, to.bottom - 1, size.width, size.height), paint);
    }
    canvas.drawImageRect(image, src, to, paint);
  }

  @override
  bool shouldRepaint(_FillPainter old) => old.image != image || old.top != top || old.bottom != bottom;
}
