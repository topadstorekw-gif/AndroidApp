import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';

/// شاشة البداية: شعار توباد يظهر بحركة بسيطة (تكبير ناعم + ظهور) لثانية تقريباً ثم تتلاشى فوق التطبيق
class SplashOverlay extends StatefulWidget {
  const SplashOverlay({super.key, required this.child});
  final Widget child;

  @override
  State<SplashOverlay> createState() => _SplashOverlayState();
}

class _SplashOverlayState extends State<SplashOverlay> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1350));
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _c.forward().whenComplete(() {
      if (mounted) setState(() => _done = true);
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  double _seg(double t, double a, double b, [Curve c = Curves.linear]) =>
      c.transform(((t - a) / (b - a)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    // التطبيق يبقى في نفس مكانه بعد ما تختفي: لو تغيّر مكانه تنبني الرئيسية كلها من جديد
    return Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        if (!_done)
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _c,
              builder: (_, _) {
                final t = _c.value;
                final logoIn = _seg(t, 0, 0.45, Curves.easeOutBack);
                final out = _seg(t, 0.75, 1, Curves.easeIn);
                return IgnorePointer(
                  ignoring: t > 0.75,
                  child: Opacity(
                    opacity: 1 - out,
                    child: ColoredBox(
                      color: AppColors.card,
                      child: Center(
                        child: Transform.scale(
                          scale: (0.7 + 0.3 * logoIn) * (1 + 0.08 * out),
                          child: Opacity(
                            opacity: _seg(t, 0, 0.3),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 96,
                                  height: 96,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(24),
                                    boxShadow: const [
                                      BoxShadow(color: Color(0x26000000), blurRadius: 24, offset: Offset(0, 10)),
                                    ],
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: Image.asset('assets/logo.png', fit: BoxFit.cover),
                                ),
                                const SizedBox(height: 18),
                                // خط أصفر صغير يتمدد تحت الشعار
                                Container(
                                  width: 46 * _seg(t, 0.25, 0.6, Curves.easeOutCubic),
                                  height: 4,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFFC107),
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}
