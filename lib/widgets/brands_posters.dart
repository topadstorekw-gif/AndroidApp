import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import '../core/models.dart';
import '../core/theme.dart';
import 'common.dart';

/// العلامات التجارية: بطاقات «بوستر» في صف واحد يُسحب أفقياً
/// (شكل القسم من لوحة التحكم ← واجهة المتجر ← العلامات التجارية)
class BrandsPosters extends StatelessWidget {
  const BrandsPosters({
    super.key,
    required this.title,
    required this.brands,
    required this.onMore,
    required this.onTap,
  });

  final String title;
  final VoidCallback onMore;

  final List<Brand> brands;
  final void Function(Brand) onTap;

  static const _side = 14.0;

  @override
  Widget build(BuildContext context) {
    if (brands.isEmpty) return const SizedBox.shrink();
    return Container(
      color: AppColors.card,
      margin: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(title: title, onMore: onMore),
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.25,
            child: LayoutBuilder(builder: (context, c) => _row(context, c.maxWidth)),
          ),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, double w) {
    final wide = w >= 600;
    final gap = wide ? 14.0 : 12.0;
    final n = brands.length;
    // الجوال: بطاقتان ونصف، والنصف الظاهر يدل على السحب
    var cardW = wide ? 162.0 : ((w - _side - gap * 2) / 2.5).clamp(128.0, 150.0);
    // العدد القليل يتوسّع بدل ما يترك فراغاً كبيراً
    final fill = (w - _side * 2 - gap * (n - 1)) / n;
    if (fill > cardW) cardW = math.min(fill, cardW * 1.9);

    final logo = wide ? 108.0 : 92.0;
    final panelH = logo + (wide ? 26 : 22);
    final nameSize = wide ? 16.0 : 15.0;
    final nameH = (MediaQuery.textScalerOf(context).scale(nameSize) * 1.35).ceilToDouble();
    final cardH = _Poster.chrome + panelH + nameH;

    return SizedBox(
      height: cardH + 28,
      // عرض ثابت لكل عنصر (البطاقة مع الفراغ بعدها): نهاية السحب محسوبة بالضبط
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsetsDirectional.fromSTEB(_side, 8, _side - gap, 20),
        itemExtent: cardW + gap,
        itemCount: n,
        itemBuilder: (_, i) => Padding(
          padding: EdgeInsetsDirectional.only(end: gap),
          child: _Poster(
            key: ValueKey(brands[i].slug),
            brand: brands[i],
            logo: logo,
            panelH: panelH,
            nameSize: nameSize,
            nameH: nameH,
            onTap: () => onTap(brands[i]),
          ),
        ),
      ),
    );
  }
}

class _Poster extends StatefulWidget {
  const _Poster({
    super.key,
    required this.brand,
    required this.logo,
    required this.panelH,
    required this.nameSize,
    required this.nameH,
    required this.onTap,
  });

  final Brand brand;
  final double logo;
  final double panelH;
  final double nameSize;
  final double nameH;
  final VoidCallback onTap;

  static const _inset = 6.0;
  static const _arrow = 28.0;

  /// كل الارتفاع ما عدا اللوحة وسطر الاسم: الإطار والحشوات وصف السهم
  static const chrome = 2 + _inset + 9 + 1 + _arrow + 9;

  @override
  State<_Poster> createState() => _PosterState();
}

class _PosterState extends State<_Poster> {
  bool _down = false;

  /// لون العلامة مهدّأ: الفاقع يخف، والأسود والرمادي يصيران رمادياً مزرقاً
  static Color _tone(String hex) {
    const slate = Color(0xFF8A94A6);
    final m = RegExp(r'^#?([0-9a-fA-F]{6})$').firstMatch(hex.trim());
    if (m == null) return slate;
    final c = Color(0xFF000000 | int.parse(m.group(1)!, radix: 16));
    final spread = math.max(c.r, math.max(c.g, c.b)) - math.min(c.r, math.min(c.g, c.b));
    if (spread < 0.12) return slate;
    final h = HSLColor.fromColor(c);
    return h
        .withSaturation(math.min(h.saturation, 0.78))
        .withLightness(h.lightness.clamp(0.40, 0.52).toDouble())
        .toColor();
  }

  /// اتجاه النص نفسه: الاسم الإنجليزي الطويل ينقص من آخره وليس من جهة اليسار
  static TextDirection _dir(String s) =>
      RegExp(r'[\u0590-\u08FF\uFB1D-\uFEFC]').hasMatch(s) ? TextDirection.rtl : TextDirection.ltr;

  void _press(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.brand;
    final dark = AppColors.dark;
    final tone = _tone(b.color);
    Color tint(double t) => Color.lerp(AppColors.card, tone, t)!;
    final name = b.nameAr.isEmpty ? b.name : b.nameAr;
    final logoRadius = BorderRadius.circular(widget.logo * 0.22);
    // بدون منتجات: الاسم الإنجليزي مكان العدد إذا كان مختلفاً
    final sub = b.count > 0 ? tr('{0} منتج', [b.count]) : (b.name == name ? '' : b.name);

    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _press(true),
        onTapCancel: () => _press(false),
        onTapUp: (_) => _press(false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _down ? 0.97 : 1,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          child: Container(
            decoration: BoxDecoration(
              color: dark ? AppColors.soft : AppColors.card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: dark ? AppColors.border : const Color(0xFFE8EAED)),
              boxShadow: AppShadow.soft,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  height: widget.panelH,
                  margin: const EdgeInsets.fromLTRB(_Poster._inset, _Poster._inset, _Poster._inset, 0),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: dark ? [tint(0.16), tint(0.26)] : [tint(0.08), tint(0.17)],
                    ),
                  ),
                  child: Container(
                    width: widget.logo,
                    height: widget.logo,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: logoRadius,
                      boxShadow: [
                        BoxShadow(
                          color: Color(dark ? 0x4D000000 : 0x1F14161E),
                          blurRadius: 12,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    // خط رفيع يحدد الشعار الأبيض في النهاري والأسود في الليلي
                    foregroundDecoration: BoxDecoration(
                      borderRadius: logoRadius,
                      border: Border.all(color: Color(dark ? 0x29FFFFFF : 0x14000000)),
                    ),
                    child: ClipRRect(
                      borderRadius: logoRadius,
                      child: b.logo.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(8),
                                child: Text(
                                  b.name.isEmpty ? name : b.name,
                                  textDirection: _dir(b.name.isEmpty ? name : b.name),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 14,
                                    height: 1.25,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.onAccent,
                                  ),
                                ),
                              ),
                            )
                          : NetImage(b.logo, fit: BoxFit.cover, width: widget.logo, height: widget.logo),
                    ),
                  ),
                ),
                const SizedBox(height: 9),
                Container(
                  height: widget.nameH,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    name,
                    textDirection: _dir(name),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: widget.nameSize,
                      height: 1.3,
                      fontWeight: FontWeight.w800,
                      color: AppColors.text,
                    ),
                  ),
                ),
                const SizedBox(height: 1),
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: 12, end: 9),
                  child: SizedBox(
                    height: _Poster._arrow,
                    child: Row(
                      children: [
                        Expanded(
                          child: Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: Text(
                              sub,
                              textDirection: _dir(sub),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                height: 1.3,
                                fontWeight: FontWeight.w500,
                                color: AppColors.muted,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          width: _Poster._arrow,
                          height: _Poster._arrow,
                          decoration: BoxDecoration(color: tint(dark ? 0.30 : 0.15), shape: BoxShape.circle),
                          child: Icon(Icons.arrow_forward_rounded, size: 16, color: AppColors.text),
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
    );
  }
}
