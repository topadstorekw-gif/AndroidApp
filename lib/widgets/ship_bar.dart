import 'dart:async';

import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/i18n.dart';

/// شريط الشحن أعلى الرئيسية (1.0.2) — نفس شريط المتجر (matjari App\Services\ShipBar و css .snb-*):
/// 3 بطاقات تتبدل كل 3 ثوانٍ. التصميم الأصلي بعرض 728 وارتفاع 96 (وحدة u)، يصغر على الجوال حتى تدخل البطاقة كاملة،
/// وعلى الشاشات العريضة يتمدد العرض والارتفاع يبقى 96u (u حدها 0.85). الألوان ثابتة في الوضع الليلي مثل الموقع.
/// التشغيل/الإيقاف: لوحة التحكم ← واجهة المتجر (appearance.ship_bar) ← settings/public.app.ship_bar، ويُحفظ في الجهاز.
class ShipBar extends StatefulWidget {
  const ShipBar({super.key});

  static final enabled = ValueNotifier<bool>(true);
  static const _key = 'ship_bar_v1';

  static Future<void> load() async {
    try {
      enabled.value = (await SharedPreferences.getInstance()).getBool(_key) ?? true;
    } catch (_) {}
  }

  static void set(bool on) {
    if (on == enabled.value) return;
    enabled.value = on;
    SharedPreferences.getInstance().then((p) => p.setBool(_key, on)).catchError((_) => false);
  }

  @override
  State<ShipBar> createState() => _ShipBarState();
}

const _y = Color(0xFFFCC72C);
const _ink = Color(0xFF111111);
const _dk = Color(0xFF232324);
const _gr = Color(0xFFE9E9EE);
const _pale = Color(0xFFFDEEB5);
const _sub = Color(0xFF666666);
const _sub2 = Color(0xFFC9C9CC);
const _line = Color(0xFF2A2A2A);
const _line2 = Color(0xFFBDBDBD);

class _ShipBarState extends State<ShipBar> {
  int _i = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 3), (_) {
      // لا يتبدل والصفحة مخفية (تبويب آخر أو صفحة فوقها)
      if (!mounted || !TickerMode.valuesOf(context).enabled || !Visibility.of(context)) return;
      setState(() => _i = (_i + 1) % 3);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      child: LayoutBuilder(
        builder: (context, c) {
          final w = c.maxWidth.clamp(0.0, 1100.0);
          final u = (w / 728).clamp(0.0, 0.85);
          final dw = w / u; // عرض البطاقة بوحدات التصميم
          return Center(
            child: SizedBox(
              width: w,
              height: 96 * u,
              child: FittedBox(
                fit: BoxFit.fill,
                child: SizedBox(
                  width: dw,
                  height: 96,
                  child: MediaQuery.withNoTextScaling(
                    child: AnimatedSwitcher(
                      duration: Duration(milliseconds: still ? 0 : 450),
                      transitionBuilder: (child, a) => FadeTransition(
                        opacity: a,
                        child: SlideTransition(
                          position: Tween(begin: const Offset(0, 10 / 96), end: Offset.zero).animate(a),
                          child: child,
                        ),
                      ),
                      child: SizedBox.expand(key: ValueKey(_i), child: _card(_i)),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _card(int i) => switch (i) {
    0 => _Bar(
      bg: Colors.white,
      panels: const [(120, 42, _gr)],
      side: SizedBox(
        width: 120,
        child: Padding(
          padding: const EdgeInsetsDirectional.only(start: 18),
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(4),
                boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 3, offset: Offset(0, 1))],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: SvgPicture.string(_flags['kw']!, width: 54, height: 30),
              ),
            ),
          ),
        ),
      ),
      main: [
        _txt(tr('الشحن داخل الكويت خلال'), 22, FontWeight.w800, _ink),
        const SizedBox(width: 10),
        _pill(tr('2-3 ساعات'), 24),
      ],
      line: _line,
      icon: SvgPicture.string(_truck, height: 54),
      iconW: 150,
    ),
    1 => _Bar(
      bg: _dk,
      ring: false,
      panels: const [(40, 22, _y)],
      side: Padding(
        padding: const EdgeInsetsDirectional.only(start: 46),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (j, k) in const ['bh', 'om', 'kw', 'qa', 'ae', 'sa'].indexed) ...[
                  if (j > 0) const SizedBox(width: 5),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: SvgPicture.string(_flags[k]!, width: 22, height: 15, fit: BoxFit.fill),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 6),
            _txt(tr('بسرعة وأمان'), 15, FontWeight.w600, _sub2),
          ],
        ),
      ),
      main: [
        _txt(tr('الشحن إلى دول الخليج خلال'), 19, FontWeight.w800, Colors.white),
        const SizedBox(width: 10),
        _pill(tr('3 أيام عمل'), 21),
      ],
      mainPad: 10,
      line: _line2,
      icon: SvgPicture.string(_map, height: 64),
      iconW: 120,
    ),
    _ => _Bar(
      bg: Colors.white,
      panels: const [(176, 60, _pale), (160, 60, _y)],
      side: SizedBox(
        width: 160,
        child: Padding(
          padding: const EdgeInsetsDirectional.only(start: 20),
          child: Align(alignment: AlignmentDirectional.centerEnd, child: SvgPicture.string(_box, height: 64)),
        ),
      ),
      column: true,
      main: [
        _txt(tr('توصيل سريع وآمن لجميع الطلبات'), 24, FontWeight.w900, _ink),
        const SizedBox(height: 4),
        _txt(tr('لداخل الكويت ودول الخليج'), 16, FontWeight.w600, _sub),
      ],
      line: _line,
      icon: SvgPicture.string(_shield, height: 64),
      iconW: 150,
    ),
  };

  static Widget _txt(String s, double size, FontWeight w, Color c) => Text(
    s,
    maxLines: 1,
    softWrap: false,
    style: TextStyle(fontSize: size, fontWeight: w, color: c, height: 1.25),
  );

  static Widget _pill(String s, double size) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(color: _y, borderRadius: BorderRadius.circular(14)),
    child: _txt(s, size, FontWeight.w900, _ink),
  );
}

/// بطاقة واحدة: [الجانب الملوّن | الكلام في الوسط | خط | أيقونة] (الجانب جهة البداية: يمين بالعربي)
class _Bar extends StatelessWidget {
  const _Bar({
    required this.bg,
    required this.panels,
    required this.side,
    required this.main,
    required this.line,
    required this.icon,
    required this.iconW,
    this.ring = true,
    this.column = false,
    this.mainPad = 14,
  });

  final Color bg;

  /// ألواح مائلة من جهة البداية: (العرض، الميل أعلى، اللون) بالترتيب من الخلف للأمام
  final List<(double, double, Color)> panels;
  final Widget side;
  final List<Widget> main;
  final Color line;
  final Widget icon;
  final double iconW;
  final bool ring;
  final bool column;
  final double mainPad;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(22),
        boxShadow: ring ? const [BoxShadow(color: Color(0x12000000), spreadRadius: 1)] : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: CustomPaint(
        painter: _Panels(panels, rtl),
        child: Row(
          children: [
            side,
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: mainPad),
                // لو طال الكلام (الإنجليزي مثلاً) يصغر بدل ما يتقص
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: column
                      ? Column(mainAxisSize: MainAxisSize.min, children: main)
                      : Row(mainAxisSize: MainAxisSize.min, children: main),
                ),
              ),
            ),
            Container(
              width: 2,
              height: 96 * 0.52,
              decoration: BoxDecoration(color: line, borderRadius: BorderRadius.circular(2)),
            ),
            SizedBox(
              width: iconW,
              child: Center(child: icon),
            ),
          ],
        ),
      ),
    );
  }
}

class _Panels extends CustomPainter {
  _Panels(this.panels, this.rtl);

  final List<(double, double, Color)> panels;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    for (final (w, s, c) in panels) {
      // مثل clip-path: polygon(s 0, 100% 0, 100% 100%, 0 100%) على لوح بعرض w ملاصق لجهة البداية
      final x0 = size.width - w; // بداية اللوح من اليسار (بالعربي)
      final pts = [Offset(x0 + s, 0), Offset(size.width, 0), Offset(size.width, size.height), Offset(x0, size.height)];
      final path = Path()..addPolygon([for (final p in pts) rtl ? p : Offset(size.width - p.dx, p.dy)], true);
      canvas.drawPath(path, Paint()..color = c);
    }
  }

  @override
  bool shouldRepaint(_Panels old) => old.rtl != rtl || old.panels != panels;
}

// الرسومات نفسها من المتجر (ShipBar.php)
const _flags = {
  'kw': '<svg viewBox="0 0 36 20"><rect width="36" height="20" fill="#fff"/><rect width="36" height="6.67" fill="#007a3d"/><rect y="13.33" width="36" height="6.67" fill="#ce1126"/><path d="M0 0L9 6.67V13.33L0 20Z" fill="#111"/></svg>',
  'sa': '<svg viewBox="0 0 36 20"><rect width="36" height="20" fill="#006c35"/><rect x="9" y="6" width="18" height="3" rx="1" fill="#fff" opacity=".9"/><path d="M10 13.5H26" stroke="#fff" stroke-width="1.2"/><path d="M24.5 12.3L26.5 13.5L24.5 14.7" fill="none" stroke="#fff" stroke-width="1"/></svg>',
  'ae': '<svg viewBox="0 0 36 20"><rect width="36" height="20" fill="#fff"/><rect width="36" height="6.67" fill="#00732f"/><rect y="13.33" width="36" height="6.67" fill="#111"/><rect width="10" height="20" fill="#ff0000"/></svg>',
  'qa': '<svg viewBox="0 0 36 20"><rect width="36" height="20" fill="#8a1538"/><path d="M0 0H12L15 1.1L12 2.2L15 3.3L12 4.4L15 5.6L12 6.7L15 7.8L12 8.9L15 10L12 11.1L15 12.2L12 13.3L15 14.4L12 15.6L15 16.7L12 17.8L15 18.9L12 20H0Z" fill="#fff"/></svg>',
  'om': '<svg viewBox="0 0 36 20"><rect width="36" height="20" fill="#fff"/><rect y="13.33" width="36" height="6.67" fill="#008000"/><rect width="10" height="20" fill="#db161b"/><rect y="6.67" width="36" height="6.66" fill="#db161b"/></svg>',
  'bh': '<svg viewBox="0 0 36 20"><rect width="36" height="20" fill="#ce1126"/><path d="M0 0H10L14 2L10 4L14 6L10 8L14 10L10 12L14 14L10 16L14 18L10 20H0Z" fill="#fff"/></svg>',
};

const _truck =
    '<svg viewBox="0 0 110 60" fill="none" stroke-linecap="round" stroke-linejoin="round"><g stroke="#fcc72c" stroke-width="4"><path d="M14 12H42"/><path d="M4 24H34"/><path d="M14 36H30"/></g><g stroke="#111" stroke-width="4.5"><path d="M24 12V8H70V46"/><path d="M70 20H88L102 34V46H96"/><path d="M70 34H102"/><path d="M44 46H58"/><path d="M30 46H22"/><circle cx="38" cy="47" r="7"/><circle cx="86" cy="47" r="7"/></g></svg>';
const _map =
    '<svg viewBox="0 0 110 94" fill="none" stroke-linejoin="round" stroke-linecap="round"><path d="M8,22L20,18L34,20L46,18L56,24L60,32L64,38L66,44L68,42L70,38L72,42L71,48L78,50L84,52L88,48L90,44L92,48L90,52L96,56L102,62L100,68L94,72L86,76L76,78L66,82L56,84L46,88L40,90L36,88L32,82L28,74L24,66L20,58L16,48L12,38L8,28Z" stroke="#fff" stroke-width="3.2"/><path d="M57 0c-5.5 0-9.5 4-9.5 9.5 0 7 9.5 15 9.5 15s9.5-8 9.5-15C66.5 4 62.5 0 57 0z" fill="#fcc72c"/><circle cx="57" cy="9.5" r="3.6" fill="#232324"/></svg>';
const _box =
    '<svg viewBox="0 0 110 80" fill="none" stroke-linecap="round" stroke-linejoin="round"><g stroke="#111" stroke-width="4.5"><path d="M4 34H18"/><path d="M8 44H18"/><path d="M4 54H18"/><path d="M60 6L100 20V60L60 76L26 60V20Z"/><path d="M26 20L60 34L100 20"/><path d="M60 34V76"/><path d="M42 13L80 28V40"/></g></svg>';
const _shield =
    '<svg viewBox="0 0 70 80" fill="none" stroke-linecap="round" stroke-linejoin="round"><path d="M35 5L62 15V38C62 56 50 68 35 75C20 68 8 56 8 38V15Z" stroke="#111" stroke-width="5"/><path d="M22 40L32 50L50 30" stroke="#fcc72c" stroke-width="6.5"/></svg>';
