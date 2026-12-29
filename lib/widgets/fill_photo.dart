import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// صورة الستوري تعبّي المكان كله بدون فراغ أبيض (طلب المالك):
/// القريبة من شكل المكان تغطيه (ينقص من أطرافها القليل)، والأقصر بعرضه كاملاً ويكمل لون طرفها لفوق وتحت،
/// والأطول بكثير (بوستر الجوال على الآيباد) بطوله كاملاً ويكمل لونها على الجانبين.
class FillPhoto extends StatefulWidget {
  const FillPhoto(this.image, {super.key, this.head = 0, this.onHead});

  final ImageProvider image;

  /// ارتفاع ما يطفو فوق أول الصورة (الاسم والخطوط)، و[onHead] يوصله true إذا الصورة تحته غامقة
  final double head;
  final ValueChanged<bool>? onHead;

  /// أكثر ما ينقص من عرض الصورة ومن طولها (العنوان غالباً فوق) حتى تغطي المكان
  static const cropWidth = .25, cropHeight = .12;

  /// مكان رسم الصورة داخل [box] (قد يطلع عنه، والزائد يُقص)
  static Rect place(Size img, Size box) {
    final x = box.width / img.width, y = box.height / img.height;
    final cover = math.max(x, y), whole = math.min(x, y);
    final k = whole / cover >= 1 - (y > x ? cropWidth : cropHeight) ? cover : whole;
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
      _told = null;
    });
  }, onError: (_, _) {});
  ImageInfo? _info;

  /// ألوان طرفي الصورة: فوق وتحت، أو يسار ويمين إذا كان الفراغ على الجانبين
  ui.Image? _start, _end;
  bool _sides = false;
  Size? _told;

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
    _start?.dispose();
    _end?.dispose();
    _info = _start = _end = null;
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    _free();
    super.dispose();
  }

  /// يقيس إضاءة ما يظهر فعلاً تحت الاسم والخطوط، مرة لكل صورة ومقاس
  Future<void> _tell(_FillPainter painter, Size size) async {
    if (widget.onHead == null || widget.head <= 0 || size.isEmpty || _told == size) return;
    _told = size;
    const w = 24;
    final k = w / size.width, h = math.max(1, (widget.head * k).round());
    final rec = ui.PictureRecorder();
    final canvas = ui.Canvas(rec)
      ..drawColor(Colors.white, BlendMode.src)
      ..scale(k);
    painter.paint(canvas, size);
    final pic = rec.endRecording();
    final small = pic.toImageSync(w, h);
    pic.dispose();
    final tell = widget.onHead!;
    try {
      final px = (await small.toByteData())!.buffer.asUint8List();
      var sum = 0.0;
      for (var i = 0; i < px.length; i += 4) {
        sum += Color.fromARGB(255, px[i], px[i + 1], px[i + 2]).computeLuminance();
      }
      if (mounted && _told == size) tell(sum / (px.length / 4) < .32);
    } catch (_) {
    } finally {
      small.dispose();
    }
  }

  void _edges(bool sides) {
    if (_start != null && _sides == sides) return;
    _start?.dispose();
    _end?.dispose();
    _sides = sides;
    _start = _edge(_info!.image, 0, sides);
    _end = _edge(_info!.image, 1, sides);
  }

  /// ألوان طرف الصورة (0 البداية، 1 النهاية) في 8 نقاط: تتمدد ناعمة بدون خطوط
  static ui.Image _edge(ui.Image img, double at, bool sides) {
    int thin(int n) => math.max(1, (n * .012).round());
    final w = sides ? thin(img.width) : img.width, h = sides ? img.height : thin(img.height);
    // الطرف وحده أولاً: التصغير مباشرة من الصورة يخلط ألوان المنتج البعيد عن الطرف
    final strip = _draw(
      img,
      Rect.fromLTWH((img.width - w) * at, (img.height - h) * at, w * 1.0, h * 1.0),
      w,
      h,
      FilterQuality.none,
    );
    final out = _draw(strip, Rect.fromLTWH(0, 0, w * 1.0, h * 1.0), sides ? 1 : 8, sides ? 8 : 1, FilterQuality.medium);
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
      : LayoutBuilder(
          builder: (_, c) {
            final img = _info!.image;
            final to = FillPhoto.place(Size(img.width * 1.0, img.height * 1.0), c.biggest);
            _edges(to.left > .5);
            final painter = _FillPainter(img, _start!, _end!, to, _sides);
            _tell(painter, c.biggest);
            return CustomPaint(size: c.biggest, painter: painter);
          },
        );
}

class _FillPainter extends CustomPainter {
  const _FillPainter(this.image, this.start, this.end, this.to, this.sides);

  final ui.Image image, start, end;
  final Rect to;
  final bool sides;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    final paint = Paint()..filterQuality = FilterQuality.medium;
    final edge = Rect.fromLTWH(0, 0, start.width * 1.0, start.height * 1.0);
    canvas.clipRect(box);
    // نقطة زيادة تحت الصورة حتى لا يبان خط بينهما
    if (sides) {
      canvas.drawImageRect(start, edge, Rect.fromLTRB(0, 0, to.left + 1, size.height), paint);
      canvas.drawImageRect(end, edge, Rect.fromLTRB(to.right - 1, 0, size.width, size.height), paint);
    } else if (to.top > 0) {
      canvas.drawImageRect(start, edge, Rect.fromLTRB(0, 0, size.width, to.top + 1), paint);
      canvas.drawImageRect(end, edge, Rect.fromLTRB(0, to.bottom - 1, size.width, size.height), paint);
    }
    canvas.drawImageRect(image, Offset.zero & Size(image.width * 1.0, image.height * 1.0), to, paint);
  }

  @override
  bool shouldRepaint(_FillPainter old) =>
      old.image != image || old.start != start || old.end != end || old.to != to || old.sides != sides;
}
