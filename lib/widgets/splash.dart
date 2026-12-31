import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/theme.dart';

/// أول فتح بعد التثبيت: ما فيه أشكال محفوظة، فشاشة البداية تنتظر أشكال المتجر (بحد أقصى [limit])
/// حتى ما يشوف العميل الشكل القديم ثم يتبدل قدامه. بعدها ما تنتظر أبداً.
class FirstLook {
  FirstLook._();
  static const _key = 'store_look_v1';
  static const limit = Duration(milliseconds: 1500);
  static Completer<void>? _wait;

  static Future<void>? get wait => _wait?.future;

  static Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      if (p.getBool(_key) != true) _wait = Completer<void>();
    } catch (_) {}
  }

  /// [saved] وصلت الأشكال وانحفظت. بدون رد (لا إنترنت) تكمل البداية وتنتظر المرة الجاية
  static void done({bool saved = false}) {
    final w = _wait;
    if (w == null) return;
    if (!w.isCompleted) w.complete();
    if (saved) {
      _wait = null;
      SharedPreferences.getInstance().then((p) => p.setBool(_key, true)).catchError((_) => false);
    }
  }
}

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
    _run();
  }

  Timer? _limit;

  Future<void> _run() async {
    if (FirstLook.wait case final look?) {
      // الشعار ثابت مكانه لين توصل الأشكال أو ينتهي الوقت، ثم يتلاشى كالعادة
      await _c.animateTo(.75);
      if (!mounted) return;
      final late = Completer<void>();
      _limit = Timer(FirstLook.limit, late.complete);
      await Future.any([look, late.future]);
      _limit?.cancel();
      if (!mounted) return;
    }
    await _c.forward();
    if (mounted) setState(() => _done = true);
  }

  @override
  void dispose() {
    _limit?.cancel();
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
