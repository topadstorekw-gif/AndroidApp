import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// صورة الستوري كاملة بدون أي قص (طلب المالك): تحت الاسم والخطوط حتى ما تغطي كلامها،
/// بعرض الشاشة كاملاً (والأطول من الباقي بطوله كاملاً)، ولون أطرافها يكمل باقي الشاشة.
class FillPhoto extends StatefulWidget {
  const FillPhoto(this.image, {super.key, this.head = 0, this.foot = 0, this.onHead});

  final ImageProvider image;

  /// ارتفاع ما يطفو فوق أول الصورة (الاسم والخطوط)، و[onHead] يوصله true إذا الصورة تحته غامقة
  final double head;
  final ValueChanged<bool>? onHead;

  /// ارتفاع ما يطفو فوق آخرها (الزر)
  final double foot;

  /// مكان رسم الصورة كاملة داخل [box]
  static Rect place(Size img, Size box, {double head = 0, double foot = 0}) {
    final k = math.min(box.width / img.width, (box.height - head) / img.height);
    final w = img.width * k, h = img.height * k;
    final free = box.height - head - foot - h; // الباقي بين الاسم والزر
    final top = free >= 0 ? head + free / 2 : head;
    return Rect.fromLTWH((box.width - w) / 2, top, w, h);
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
      _edges = [
        for (final (at, sides) in const [(0.0, false), (1.0, false), (0.0, true), (1.0, true)])
          _edge(info.image, at, sides),
      ];
      _told = null;
    });
  }, onError: (_, _) {});
  ImageInfo? _info;

  /// ألوان أطراف الصورة: فوق، تحت، يسار، يمين
  List<ui.Image> _edges = const [];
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
    for (final e in _edges) {
      e.dispose();
    }
    _edges = const [];
    _info = null;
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
            final to = FillPhoto.place(
              Size(img.width * 1.0, img.height * 1.0),
              c.biggest,
              head: widget.head,
              foot: widget.foot,
            );
            final painter = _FillPainter(img, _edges, to);
            _tell(painter, c.biggest);
            return CustomPaint(size: c.biggest, painter: painter);
          },
        );
}

class _FillPainter extends CustomPainter {
  const _FillPainter(this.image, this.edges, this.to);

  final ui.Image image;
  final List<ui.Image> edges;
  final Rect to;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..filterQuality = FilterQuality.medium;
    void band(ui.Image e, Rect at) {
      if (at.width <= 1 || at.height <= 1) return;
      canvas.drawImageRect(e, Rect.fromLTWH(0, 0, e.width * 1.0, e.height * 1.0), at, paint);
    }

    canvas.clipRect(Offset.zero & size);
    // نقطة زيادة تحت الصورة حتى لا يبان خط بينهما
    band(edges[2], Rect.fromLTRB(0, to.top, to.left + 1, to.bottom));
    band(edges[3], Rect.fromLTRB(to.right - 1, to.top, size.width, to.bottom));
    band(edges[0], Rect.fromLTRB(0, 0, size.width, to.top + 1));
    band(edges[1], Rect.fromLTRB(0, to.bottom - 1, size.width, size.height));
    canvas.drawImageRect(image, Offset.zero & Size(image.width * 1.0, image.height * 1.0), to, paint);
  }

  @override
  bool shouldRepaint(_FillPainter old) => old.image != image || old.edges != edges || old.to != to;
}
