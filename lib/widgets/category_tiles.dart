import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/links.dart';
import '../core/models.dart';
import '../core/theme.dart';
import 'common.dart';

/// «بطاقات عريضة» لبطاقات الأقسام في الرئيسية (1.0.2) — نفس الموقع (matjari home.js tilesHtml و css .ctl-*):
/// بلوك style = tiles: كل أقسام البطاقات تُعرض بطاقات أفقية (بدون عنوان البطاقة و«عرض المزيد»)، عمودان على الجوال،
/// 3 من 600، 4 من 900، 5 من 1440. كل بطاقة 547×206: الصورة يمين، الاسم بخط أصفر يسار، جملة اختيارية (sub) وزر سهم أصفر.
/// المقاسات بنسبة من عرض البطاقة (cq = 1% منه) مثل container units في الموقع.
/// الليلي مثل الموقع (css/dark.css ‏.acr.ctl-on): بطاقة رمادية داكنة واسم أبيض، والصورة كما هي بزوايا ناعمة وظل.
class CategoryTiles extends StatelessWidget {
  const CategoryTiles({super.key, required this.cards});

  final List<Map<String, dynamic>> cards;

  @override
  Widget build(BuildContext context) {
    final items = [for (final c in cards) ...toList(c['items'])];
    if (items.isEmpty) return const SizedBox.shrink();
    final w = MediaQuery.sizeOf(context).width;
    final cols = w >= 1440 ? 5 : (w >= 900 ? 4 : (w >= 600 ? 3 : 2));
    final gap = w >= 900 ? 16.0 : (w >= 600 ? 14.0 : 9.0);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 0),
      child: LayoutBuilder(
        builder: (context, c) {
          final tw = (c.maxWidth - gap * (cols - 1)) / cols;
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final it in items)
                SizedBox(
                  width: tw,
                  child: _Tile(item: it, width: tw),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _Tile extends StatefulWidget {
  const _Tile({required this.item, required this.width});

  final Map<String, dynamic> item;
  final double width;

  @override
  State<_Tile> createState() => _TileState();
}

class _TileState extends State<_Tile> {
  bool _down = false;

  // التدرّج الرمادي جهة الصورة: linear-gradient(112deg, transparent 0 50%, #f0f0f4 60%, #dcdde2 100%) فوق #fdfdfe
  static LinearGradient _bg(double w, double h, bool dark) {
    const a = 112 * math.pi / 180;
    final dx = math.sin(a), dy = -math.cos(a); // اتجاه CSS (0 = للأعلى) بإحداثيات الشاشة
    final len = (w * dx).abs() + (h * dy).abs();
    final ex = dx * len / w, ey = dy * len / h; // نصف الطول بوحدات Alignment
    return LinearGradient(
      begin: Alignment(-ex, -ey),
      end: Alignment(ex, ey),
      colors: dark
          ? const [Color(0xFF24272D), Color(0xFF24272D), Color(0xFF2B2F36), Color(0xFF353941)]
          : const [Color(0xFFFDFDFE), Color(0xFFFDFDFE), Color(0xFFF0F0F4), Color(0xFFDCDDE2)],
      stops: const [0, 0.5, 0.6, 1],
    );
  }

  @override
  Widget build(BuildContext context) {
    final it = widget.item;
    final w = widget.width;
    final h = w * 206 / 547;
    final cq = w / 100;
    final name = toS(it['name']);
    final sub = toS(it['sub']);
    final img = toS(it['thumb']).isNotEmpty ? toS(it['thumb']) : toS(it['image']);
    final dark = AppColors.dark;
    final radius = BorderRadius.all(Radius.elliptical(w * 0.109, h * 0.29));
    return GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: () => openLink(context, toS(it['link'])),
      child: AnimatedScale(
        scale: _down ? 0.97 : 1,
        duration: const Duration(milliseconds: 120),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: _bg(w, h, dark),
            borderRadius: radius,
            border: Border.all(color: dark ? const Color(0xFF33363D) : const Color(0xFFECECF0)),
            boxShadow: dark
                ? const [BoxShadow(color: Color(0x66000000), blurRadius: 16, offset: Offset(0, 6))]
                : const [BoxShadow(color: Color(0x1214161E), blurRadius: 12, offset: Offset(0, 4))],
          ),
          // الأماكن ثابتة يمين/يسار مثل الموقع (left/right وليس بداية/نهاية)
          child: SizedBox(
            width: w,
            height: h,
            child: MediaQuery.withNoTextScaling(
              child: Stack(
                children: [
                  if (img.isNotEmpty)
                    Positioned(
                      top: 3.2 * cq,
                      bottom: 1.5 * cq,
                      right: 5 * cq,
                      width: 35 * cq,
                      // مثل mix-blend-mode: multiply في الموقع: الخلفية البيضاء للصورة تذوب في الرمادي
                      // (اللون يُمزج مع بكسلات الصورة نفسها فقط — لا ColorFiltered، راجع 0.11.25)
                      child: dark
                          // الليلي: الصورة كما هي بزوايا 1.6cq وظل (mix-blend: normal في الموقع)
                          ? Center(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(1.6 * cq),
                                  boxShadow: const [
                                    BoxShadow(color: Color(0x40000000), blurRadius: 8, offset: Offset(0, 4)),
                                  ],
                                ),
                                child: ClipRRect(borderRadius: BorderRadius.circular(1.6 * cq), child: NetImage(img)),
                              ),
                            )
                          : NetImage(img, color: const Color(0xFFE8E8EC), colorBlendMode: BlendMode.modulate),
                    ),
                  Positioned(
                    top: 7.4 * cq,
                    left: 6 * cq,
                    height: 8.2 * cq,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: 54 * cq),
                      child: Row(
                        textDirection: TextDirection.ltr,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 1.1 * cq,
                            decoration: BoxDecoration(
                              color: const Color(0xFFEFC94C),
                              borderRadius: BorderRadius.circular(cq),
                            ),
                          ),
                          SizedBox(width: 3.5 * cq),
                          // الاسم الطويل يصغر قليلاً بدل ما ينقص (خط التطبيق أعرض من خط الموقع)
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                name,
                                maxLines: 1,
                                softWrap: false,
                                style: TextStyle(
                                  fontSize: 6.3 * cq,
                                  fontWeight: FontWeight.w900,
                                  height: 1.2,
                                  color: dark ? const Color(0xFFF5F6F8) : const Color(0xFF0D0D0F),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (sub.isNotEmpty)
                    Positioned(
                      top: 17 * cq,
                      left: 10.6 * cq,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: 48 * cq),
                        child: Text(
                          sub,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 3.9 * cq,
                            fontWeight: FontWeight.w500,
                            height: 1.4,
                            color: dark ? const Color(0xFFB4B8BF) : const Color(0xFF3D3D42),
                          ),
                        ),
                      ),
                    ),
                  Positioned(
                    top: 24.2 * cq,
                    left: 4.9 * cq,
                    width: 10.6 * cq,
                    height: 10.6 * cq,
                    child: DecoratedBox(
                      decoration: const BoxDecoration(color: Color(0xFFF5C84C), shape: BoxShape.circle),
                      child: CustomPaint(painter: _Chevron()),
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
}

/// السهم «›» داخل الدائرة الصفراء (path M9 5l7 7-7 7 بخط 3.6 من 24، بحجم 42% من الدائرة)
class _Chevron extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width * 0.42 / 24;
    final o = Offset(size.width * 0.29, size.height * 0.29);
    final path = Path()
      ..moveTo(o.dx + 9 * s, o.dy + 5 * s)
      ..lineTo(o.dx + 16 * s, o.dy + 12 * s)
      ..lineTo(o.dx + 9 * s, o.dy + 19 * s);
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF111111)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.6 * s
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_Chevron old) => false;
}
