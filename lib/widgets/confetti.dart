import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// احتفال «تم الطلب» 🎉: قصاصات ملوّنة تنطلق من أعلى الشاشة وتسقط (~3 ثوانٍ) فوق كل شيء، ولا تمنع اللمس.
/// لا تظهر إذا كان «تقليل الحركة» مفعّلاً في الجهاز.
void showConfetti(BuildContext context) {
  if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return;
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  late final OverlayEntry entry;
  entry = OverlayEntry(builder: (_) => _Confetti(onDone: () => entry.remove()));
  overlay.insert(entry);
}

class _Piece {
  _Piece(math.Random r)
    : x = r.nextDouble(),
      vx = (r.nextDouble() - 0.5) * 0.9,
      vy = 0.55 + r.nextDouble() * 0.75,
      spin = (r.nextDouble() - 0.5) * 14,
      sway = r.nextDouble() * math.pi * 2,
      w = 6 + r.nextDouble() * 6,
      h = 9 + r.nextDouble() * 8,
      delay = r.nextDouble() * 0.25,
      round = r.nextInt(4) == 0,
      color = _colors[r.nextInt(_colors.length)];

  static const _colors = [
    Color(0xFFFFD814),
    Color(0xFFFF9F0A),
    Color(0xFF12A150),
    Color(0xFF1E88E5),
    Color(0xFFE0466E),
    Color(0xFF8E44AD),
    Color(0xFF00BFA5),
  ];

  final double x, vx, vy, spin, sway, w, h, delay;
  final bool round;
  final Color color;
}

class _Confetti extends StatefulWidget {
  const _Confetti({required this.onDone});
  final VoidCallback onDone;

  @override
  State<_Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<_Confetti> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 3200))
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) widget.onDone();
    })
    ..forward();
  final _pieces = List.generate(110, (_) => _Piece(math.Random()));

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      child: CustomPaint(size: Size.infinite, painter: _ConfettiPainter(_c, _pieces)),
    ),
  );
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.t, this.pieces) : super(repaint: t);
  final Animation<double> t;
  final List<_Piece> pieces;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (final p in pieces) {
      final k = ((t.value - p.delay) / (1 - p.delay)).clamp(0.0, 1.0);
      if (k <= 0) continue;
      // تنطلق للأعلى قليلاً ثم تسقط بالجاذبية وتتمايل
      final y = -0.08 + (-0.35 * k + 1.6 * k * k) * p.vy;
      final x = p.x + p.vx * k * 0.5 + math.sin(p.sway + k * 9) * 0.025;
      final fade = k > 0.85 ? (1 - k) / 0.15 : 1.0;
      paint.color = p.color.withValues(alpha: fade);
      canvas
        ..save()
        ..translate(x * size.width, y * size.height)
        ..rotate(p.spin * k);
      if (p.round) {
        canvas.drawCircle(Offset.zero, p.w / 2, paint);
      } else {
        // تتقلب: العرض يتغير مثل ورقة تدور
        final flip = math.cos(p.sway + k * 14).abs() * 0.8 + 0.2;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: p.w * flip, height: p.h),
            const Radius.circular(2),
          ),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => false;
}
