import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'bottom_bar.dart';
import 'fly_to_cart.dart';

/// أشكال الشريط السفلي: 0 = الكبسولة البيضاء (0.11.22)، 1–6 التصاميم الجديدة (بدون خلفية بيضاء)، 7 أمازون العائم (في bottom_bar.dart) — يختارها المالك من لوحة التحكم
class NavDesigns {
  NavDesigns._();

  static final style = ValueNotifier<int>(0);
  static const _key = 'nav_style_v1';

  static Future<void> load() async {
    try {
      style.value = ((await SharedPreferences.getInstance()).getInt(_key) ?? 0).clamp(0, 7);
    } catch (_) {}
  }

  /// من لوحة التحكم ← التطبيق (settings/public.app.nav_style)، ويُحفظ في الجهاز حتى يظهر من أول فتح
  static void set(int v) {
    v = v.clamp(0, 7);
    if (v == style.value) return;
    style.value = v;
    SharedPreferences.getInstance().then((p) => p.setInt(_key, v)).catchError((_) => false);
  }

  /// تكبير خط الجوال من إعدادات الآيفون يُحدّ هنا حتى لا تطلع الأسماء من الشريط
  static Widget build(int v, List<BottomItem> items, int index, ValueChanged<int> onTap) =>
      MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.1,
        child: switch (v) {
          1 => _N1(items, index, onTap),
          2 => _N2(items, index, onTap),
          3 => _N3(items, index, onTap),
          4 => _N4(items, index, onTap),
          5 => _N5(items, index, onTap),
          _ => _N6(items, index, onTap),
        },
      );
}

const _ink = Color(0xFF131921);
const _navy = Color(0xFF232F3E);
const _yellow = Color(0xFFFFD814);
const _amber = Color(0xFFFFC107);
const _orange = Color(0xFFFF9900);

/// أيقونة التبويب، والسلة مع عدد القطع (ويبقى مفتاح طيران المنتج للسلة عليها)
Widget _icon(BottomItem it, bool sel, Color color, {double size = 23, Color ring = _ink, List<Shadow>? glow}) {
  final i = Icon(sel ? it.selectedIcon : it.icon, size: size, color: color, shadows: glow);
  if (!it.cart) return i;
  return KeyedSubtree(
    key: it.flyKey ?? CartFly.tabKey,
    child: CartBump(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          i,
          if (it.badge > 0)
            PositionedDirectional(
              top: -6,
              end: -9,
              child: Container(
                constraints: const BoxConstraints(minWidth: 17),
                height: 17,
                padding: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFE77600),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: ring, width: 1.6),
                ),
                alignment: Alignment.center,
                child: Text(
                  it.badge > 99 ? '99+' : '${it.badge}',
                  style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w800, height: 1.1),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

Widget _tap(BottomItem it, bool sel, VoidCallback onTap, Widget child) => Semantics(
  selected: sel,
  button: true,
  label: it.label,
  child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: child),
);

// ───────────────────────── 1 · الليلي الفاخر: كبسولة كحلية والمختار كبسولة صفراء تتمدد بالاسم
class _N1 extends StatelessWidget {
  const _N1(this.items, this.index, this.onTap);
  final List<BottomItem> items;
  final int index;
  final ValueChanged<int> onTap;

  static const _name = TextStyle(color: _ink, fontSize: 13.5, fontWeight: FontWeight.w800);

  /// نسبة الحشوة حول الأيقونات (1 = كاملة)، وأقصى عرض للاسم: الجوال الصغير تضيق فيه الحشوة حتى تكفي الكبسولة
  (double, double) _fit(BuildContext context, double width) {
    final t = TextPainter(
      text: TextSpan(text: items[index].label, style: DefaultTextStyle.of(context).style.merge(_name)),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final label = t.width.ceilToDouble();
    t.dispose();
    final pads = 30.0 + 22 * (items.length - 1);
    final room = width - 23 * items.length - 7;
    if (label + pads <= room) return (1, double.infinity);
    final k = math.max(0.4, (room - 2 - label) / pads);
    return (k, math.max(0, room - pads * k));
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    minimum: const EdgeInsets.only(bottom: 10),
    child: Container(
      height: 66,
      margin: const EdgeInsets.symmetric(horizontal: 14),
      padding: const EdgeInsets.symmetric(horizontal: 9),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF2B3747), _ink],
        ),
        borderRadius: BorderRadius.circular(33),
        border: Border.all(color: const Color(0x22FFFFFF)),
        boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 26, offset: Offset(0, 12))],
      ),
      child: LayoutBuilder(
        builder: (context, c) {
          final (k, label) = _fit(context, c.maxWidth);
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 0; i < items.length; i++)
                _tap(
                  items[i],
                  i == index,
                  () => onTap(i),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOutCubic,
                    height: 46,
                    padding: EdgeInsets.symmetric(horizontal: (i == index ? 15 : 11) * k),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(23),
                      gradient: i == index ? const LinearGradient(colors: [Color(0xFFFFE47A), _amber]) : null,
                      boxShadow: i == index
                          ? const [BoxShadow(color: Color(0x66FFB300), blurRadius: 14, offset: Offset(0, 4))]
                          : null,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _icon(items[i], i == index, i == index ? _ink : const Color(0xFFB4BCC6), ring: _navy),
                        AnimatedSize(
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeOutCubic,
                          child: i == index
                              ? Padding(
                                  padding: const EdgeInsetsDirectional.only(start: 7),
                                  child: ConstrainedBox(
                                    constraints: BoxConstraints(maxWidth: label),
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(items[i].label, style: _name),
                                    ),
                                  ),
                                )
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    ),
  );
}

// ───────────────────────── 2 · الزجاجي: زجاج داكن شفاف (المحتوى يبان من وراه مغبّش) ونقطة صفراء تحت المختار
class _N2 extends StatelessWidget {
  const _N2(this.items, this.index, this.onTap);
  final List<BottomItem> items;
  final int index;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    minimum: const EdgeInsets.only(bottom: 10),
    child: Container(
      margin: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 24, offset: Offset(0, 10))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            height: 68,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x8C2B3747), Color(0xB3131921)],
              ),
              border: Border.all(color: const Color(0x33FFFFFF)),
            ),
            child: Row(
              children: [
                for (var i = 0; i < items.length; i++)
                  Expanded(
                    child: _tap(
                      items[i],
                      i == index,
                      () => onTap(i),
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _icon(
                            items[i],
                            i == index,
                            i == index ? _amber : const Color(0xE6FFFFFF),
                            size: 24,
                            ring: _navy,
                            glow: i == index ? const [Shadow(color: Color(0x99FFB300), blurRadius: 14)] : null,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            items[i].label,
                            style: TextStyle(
                              color: i == index ? _amber : const Color(0xCCFFFFFF),
                              fontSize: 10.5,
                              fontWeight: i == index ? FontWeight.w800 : FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 4),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 260),
                            width: i == index ? 18 : 0,
                            height: 3,
                            decoration: BoxDecoration(color: _amber, borderRadius: BorderRadius.circular(2)),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

// ───────────────────────── 3 · الزر البارز: شريط كحلي بزوايا علوية، و«التخفيضات» دائرة متدرّجة بارزة في الوسط
class _N3 extends StatelessWidget {
  const _N3(this.items, this.index, this.onTap);
  final List<BottomItem> items;
  final int index;
  final ValueChanged<int> onTap;

  Widget _side(int i) => Expanded(
    child: _tap(
      items[i],
      i == index,
      () => onTap(i),
      Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 260),
            width: i == index ? 22 : 0,
            height: 3,
            margin: const EdgeInsets.only(bottom: 6),
            decoration: BoxDecoration(color: _yellow, borderRadius: BorderRadius.circular(2)),
          ),
          _icon(items[i], i == index, i == index ? _yellow : const Color(0xFFB9C2CC), ring: _navy),
          const SizedBox(height: 3),
          Text(
            items[i].label,
            style: TextStyle(
              color: i == index ? _yellow : const Color(0xFFB9C2CC),
              fontSize: 10.5,
              fontWeight: i == index ? FontWeight.w800 : FontWeight.w500,
            ),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final mid = items.length ~/ 2;
    final sel = index == mid;
    return SizedBox(
      height: 64 + bottom + 26,
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 64 + bottom,
            child: Container(
              padding: EdgeInsets.only(bottom: bottom),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [_navy, _ink],
                ),
                borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
                boxShadow: [BoxShadow(color: Color(0x40000000), blurRadius: 20, offset: Offset(0, -4))],
              ),
              child: Row(
                children: [
                  for (var i = 0; i < mid; i++) _side(i),
                  Expanded(
                    child: _tap(
                      items[mid],
                      sel,
                      () => onTap(mid),
                      Align(
                        alignment: Alignment.bottomCenter,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 9),
                          child: Text(
                            items[mid].label,
                            style: TextStyle(
                              color: sel ? _yellow : const Color(0xFFE6EAEE),
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  for (var i = mid + 1; i < items.length; i++) _side(i),
                ],
              ),
            ),
          ),
          Positioned(
            top: 0,
            child: _tap(
              items[mid],
              sel,
              () => onTap(mid),
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [_yellow, _orange],
                  ),
                  border: Border.all(color: _navy, width: 5),
                  boxShadow: const [BoxShadow(color: Color(0x80FF9900), blurRadius: 18, offset: Offset(0, 6))],
                ),
                alignment: Alignment.center,
                child: Icon(sel ? items[mid].selectedIcon : items[mid].icon, color: _ink, size: 27),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── 4 · الذهبي: كبسولة بتدرّج أصفر→برتقالي (ألوان المتجر) والمختار دائرة كحلية بأيقونة صفراء
class _N4 extends StatelessWidget {
  const _N4(this.items, this.index, this.onTap);
  final List<BottomItem> items;
  final int index;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    minimum: const EdgeInsets.only(bottom: 10),
    child: Container(
      height: 70,
      margin: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: AlignmentDirectional.centerStart,
          end: AlignmentDirectional.centerEnd,
          colors: [Color(0xFFFFDE3B), Color(0xFFFFB01F)],
        ),
        borderRadius: BorderRadius.circular(35),
        boxShadow: const [BoxShadow(color: Color(0x66FF9900), blurRadius: 22, offset: Offset(0, 9))],
      ),
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++)
            Expanded(
              child: _tap(
                items[i],
                i == index,
                () => onTap(i),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 280),
                      curve: Curves.easeOutBack,
                      width: 42,
                      height: 38,
                      decoration: BoxDecoration(
                        color: i == index ? _ink : Colors.transparent,
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: i == index
                            ? const [BoxShadow(color: Color(0x55131921), blurRadius: 10, offset: Offset(0, 4))]
                            : null,
                      ),
                      alignment: Alignment.center,
                      child: _icon(items[i], i == index, i == index ? _yellow : _ink, size: 22, ring: _ink),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      items[i].label,
                      style: TextStyle(
                        color: _ink,
                        fontSize: 10.5,
                        fontWeight: i == index ? FontWeight.w800 : FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

// ───────────────────────── 5 · الموجة: كبسولة داكنة بفتحة منحنية، والمختار يطلع دائرة صفراء فوق الشريط وتتحرك معه
class _N5 extends StatelessWidget {
  const _N5(this.items, this.index, this.onTap);
  final List<BottomItem> items;
  final int index;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth / items.length;
        double xOf(int i) => rtl ? c.maxWidth - (i + 0.5) * w : (i + 0.5) * w;
        return TweenAnimationBuilder<double>(
          tween: Tween(end: xOf(index)),
          duration: const Duration(milliseconds: 380),
          curve: Curves.easeOutCubic,
          builder: (context, x, _) => SizedBox(
            height: 66 + bottom + 24,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: 66 + bottom,
                  child: CustomPaint(
                    painter: _NotchPainter(x),
                    child: Padding(
                      padding: EdgeInsets.only(bottom: bottom),
                      child: Row(
                        children: [
                          for (var i = 0; i < items.length; i++)
                            Expanded(
                              child: _tap(
                                items[i],
                                i == index,
                                () => onTap(i),
                                Column(
                                  mainAxisAlignment: i == index ? MainAxisAlignment.end : MainAxisAlignment.center,
                                  children: [
                                    if (i != index) ...[
                                      _icon(items[i], false, const Color(0xFFA9B3BE), ring: _ink),
                                      const SizedBox(height: 3),
                                    ],
                                    Text(
                                      items[i].label,
                                      style: TextStyle(
                                        color: i == index ? _amber : const Color(0xFFA9B3BE),
                                        fontSize: 10.5,
                                        fontWeight: i == index ? FontWeight.w800 : FontWeight.w500,
                                      ),
                                    ),
                                    if (i == index) const SizedBox(height: 10),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: x - 28,
                  top: 0,
                  child: Container(
                    width: 56,
                    height: 56,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFFFFE066), _orange],
                      ),
                      boxShadow: [BoxShadow(color: Color(0x80FF9900), blurRadius: 16, offset: Offset(0, 6))],
                    ),
                    alignment: Alignment.center,
                    child: _icon(items[index], true, _ink, size: 26, ring: _amber),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _NotchPainter extends CustomPainter {
  _NotchPainter(this.x);
  final double x;

  @override
  void paint(Canvas canvas, Size size) {
    final bar = Path()
      ..addRRect(
        RRect.fromRectAndCorners(
          Offset.zero & size,
          topLeft: const Radius.circular(22),
          topRight: const Radius.circular(22),
        ),
      );
    // فتحة ناعمة حول الدائرة (أعرض من الدائرة بـ 6)
    final notch = Path()..addOval(Rect.fromCircle(center: Offset(x, 4), radius: 34));
    final path = Path.combine(PathOperation.difference, bar, notch);
    canvas.drawShadow(path, Colors.black, 10, false);
    canvas.drawPath(
      path,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF2B3747), _ink],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(_NotchPainter old) => old.x != x;
}

// ───────────────────────── 6 · نيون الجيمنج: شريط داكن ملتصق بالأسفل، خط مضيء متدرّج بالأعلى، والمختار يتوهج
class _N6 extends StatelessWidget {
  const _N6(this.items, this.index, this.onTap);
  final List<BottomItem> items;
  final int index;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final n = items.length;
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF0B0F14),
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        boxShadow: [BoxShadow(color: Color(0x59000000), blurRadius: 18, offset: Offset(0, -4))],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 66,
          child: Stack(
            children: [
              // الخط المضيء بالأعلى
              Positioned(
                top: 0,
                left: 30,
                right: 30,
                height: 1,
                child: Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(colors: [Color(0x00FF9900), Color(0x66FFC107), Color(0x00FF9900)]),
                  ),
                ),
              ),
              // مؤشر المختار المتوهج
              AnimatedAlign(
                duration: const Duration(milliseconds: 320),
                curve: Curves.easeOutCubic,
                alignment: Alignment(((rtl ? n - 1 - index : index) * 2 / (n - 1)) - 1, -1),
                child: FractionallySizedBox(
                  widthFactor: 1 / n,
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: Container(
                      width: 30,
                      height: 4,
                      decoration: BoxDecoration(
                        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(4)),
                        gradient: const LinearGradient(colors: [_yellow, _orange]),
                        boxShadow: const [BoxShadow(color: Color(0xCCFF9900), blurRadius: 14, spreadRadius: 1)],
                      ),
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  for (var i = 0; i < n; i++)
                    Expanded(
                      child: _tap(
                        items[i],
                        i == index,
                        () => onTap(i),
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const SizedBox(height: 4),
                            i == index
                                ? ShaderMask(
                                    shaderCallback: (r) => const LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [Color(0xFFFFE066), _orange],
                                    ).createShader(r),
                                    child: _icon(
                                      items[i],
                                      true,
                                      Colors.white,
                                      size: 25,
                                      ring: const Color(0xFF0B0F14),
                                      glow: const [Shadow(color: Color(0xAAFF9900), blurRadius: 16)],
                                    ),
                                  )
                                : _icon(items[i], false, const Color(0xFF7D8894), ring: const Color(0xFF0B0F14)),
                            const SizedBox(height: 4),
                            Text(
                              items[i].label,
                              style: TextStyle(
                                color: i == index ? _amber : const Color(0xFF7D8894),
                                fontSize: 10.5,
                                fontWeight: i == index ? FontWeight.w800 : FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
