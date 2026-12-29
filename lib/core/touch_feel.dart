import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

/// إحساس اللمس والتمرير في التطبيق (1.0.10، طلب المالك): التمرير أهدأ على الآيفون،
/// والسحبة القصيرة على بطاقة منتج لا تفتحه بالغلط.

/// تمرير الآيفون أهدأ شوي من الافتراضي، ونهايته ناعمة: يبطّئ بالتدريج وما يوقف فجأة (1.0.17، بلاغ المالك).
/// حركة الإصبع نفسها والارتداد عند الأطراف والسحب للتحديث كما هي. الأندرويد كما هو (اندفاعه أقصر أصلاً).
class CalmScrollBehavior extends MaterialScrollBehavior {
  const CalmScrollBehavior();

  static const _ios = CalmScrollPhysics(parent: RangeMaintainingScrollPhysics());

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      getPlatform(context) == TargetPlatform.iOS ? _ios : super.getScrollPhysics(context);
}

class CalmScrollPhysics extends BouncingScrollPhysics {
  const CalmScrollPhysics({super.parent});

  /// تباطؤ ثابت فوق الاحتكاك العادي (بكسل/ث²): 0 = الافتراضي، و1400 = الأسرع توقفاً في فلاتر.
  /// لا نستخدم ScrollDecelerationRate.fast لأنه يثقّل الشد عند الطرف أيضاً (السحب للتحديث).
  /// كانت 500 (1.0.10) فكانت السحبة الخفيفة توقف فجأة بعد نص ثانية.
  static const _slow = 60.0;

  @override
  CalmScrollPhysics applyTo(ScrollPhysics? ancestor) => CalmScrollPhysics(parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(ScrollMetrics position, double velocity) {
    final t = toleranceFor(position);
    if (position.outOfRange || velocity.abs() < t.velocity) return super.createBallisticSimulation(position, velocity);
    return BouncingScrollSimulation(
      spring: spring,
      position: position.pixels,
      velocity: velocity,
      leadingExtent: position.minScrollExtent,
      trailingExtent: position.maxScrollExtent,
      tolerance: t,
      constantDeceleration: _slow,
    );
  }
}

/// حول بطاقة المنتج: الإصبع إذا تحرك أكثر من 8 بكسل فهو سحب وليس ضغطاً، فلا يفتح المنتج.
/// (فلاتر على الآيفون يسمح بـ 18 بكسل، والأندرويد 8 من النظام نفسه.)
/// يوضع حول البطاقة نفسها وليس حول القائمة، حتى لا تتغير حساسية التمرير ولا الرجوع بالسحب من الطرف.
class CalmTap extends StatelessWidget {
  const CalmTap({super.key, required this.child});

  final Widget child;

  static const slop = 8.0;

  /// داخل البطاقة وفيه تمرير (تقليب الصور): يرجّع حساسية الجهاز الأصلية
  static Widget reset(BuildContext context, {required Widget child}) => MediaQuery(
    data: MediaQuery.of(context).copyWith(gestureSettings: DeviceGestureSettings.fromView(View.of(context))),
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    if ((MediaQuery.gestureSettingsOf(context).touchSlop ?? kTouchSlop) <= slop) return child;
    final mq = MediaQuery.of(context);
    return MediaQuery(
      data: mq.copyWith(gestureSettings: const DeviceGestureSettings(touchSlop: slop)),
      child: child,
    );
  }
}
