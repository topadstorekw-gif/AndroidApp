import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// صورة المنتج وهي راجعة لبطاقتها: بياضها يذوب في البطاقة كلما قربت منها (1.0.35)، فلا يطلع مربع أبيض
/// فوق البلاطة الرمادية والقلب وعلامة «جديد». بعيداً عن البطاقة تبقى كما هي (فوق صفحة داكنة الضرب يعتّمها).
class PhotoMelt extends SingleChildRenderObjectWidget {
  const PhotoMelt(this.flight, {super.key, required Widget super.child});

  /// 0 = على البطاقة، و1 = على صفحة المنتج
  final Animation<double> flight;

  /// لـ [Hero.flightShuttleBuilder]: نفس الصورة الافتراضية (صورة الوجهة) مع الذوبان
  static Widget shuttle(BuildContext _, Animation<double> a, HeroFlightDirection _, BuildContext _, BuildContext to) =>
      PhotoMelt(a, child: (to.widget as Hero).child);

  @override
  RenderPhotoMelt createRenderObject(BuildContext context) => RenderPhotoMelt(flight);

  @override
  void updateRenderObject(BuildContext context, RenderPhotoMelt renderObject) => renderObject.flight = flight;
}

class RenderPhotoMelt extends RenderProxyBox {
  RenderPhotoMelt(this._flight);

  Animation<double> _flight;
  set flight(Animation<double> v) {
    if (v == _flight) return;
    if (attached) {
      _flight.removeListener(markNeedsPaint);
      v.addListener(markNeedsPaint);
    }
    _flight = v;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _flight.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _flight.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final own = ((_flight.value - 0.2) / 0.3).clamp(0.0, 1.0); // كم يبقى من الصورة العادية
    // needsCompositing: داخلها طبقة مستقلة (دائرة تحميل مثلاً)، ولا تنرسم داخل saveLayer
    // isDismissed: رجعت ثم انفتح المنتج قبل ما تخلص الحركة، فالحركة القديمة واقفة على 0 والصورة طايرة للصفحة
    if (child == null || own == 1 || _flight.isDismissed || needsCompositing) return super.paint(context, offset);
    final area = offset & size;
    context.canvas.saveLayer(area, Paint()..blendMode = BlendMode.multiply);
    context.paintChild(child!, offset);
    context.canvas.restore();
    if (own > 0) {
      context.canvas.saveLayer(area, Paint()..color = Color.fromRGBO(0, 0, 0, own));
      context.paintChild(child!, offset);
      context.canvas.restore();
    }
  }
}
