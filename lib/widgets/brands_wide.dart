import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import '../core/models.dart';
import '../core/theme.dart';
import 'common.dart';

/// العلامات التجارية: بطاقات عريضة بلون كل علامة
/// (شكل القسم من لوحة التحكم ← واجهة المتجر ← العلامات التجارية)
class BrandsWide extends StatelessWidget {
  const BrandsWide({super.key, required this.title, required this.brands, required this.onMore, required this.onTap});

  final String title;
  final VoidCallback onMore;

  final List<Brand> brands;
  final void Function(Brand) onTap;

  @override
  Widget build(BuildContext context) {
    if (brands.isEmpty) return const SizedBox.shrink();
    final w = MediaQuery.sizeOf(context).width;
    final cols = w >= 760 ? 4 : (w >= 600 ? 3 : 2);
    final gap = w >= 600 ? 12.0 : 10.0;
    final side = wideSide(context, 1200, 12);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.25,
      child: Container(
        margin: const EdgeInsets.only(top: 14),
        color: AppColors.card,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionHeader(title: title, onMore: onMore),
            Padding(
              padding: EdgeInsets.fromLTRB(side, 10, side, 18),
              child: Column(
                children: [
                  for (var i = 0; i < brands.length; i += cols) ...[
                    if (i > 0) SizedBox(height: gap),
                    // الصف الأخير الناقص يتمدد على كامل العرض
                    Row(
                      children: [
                        for (var j = i; j < math.min(i + cols, brands.length); j++) ...[
                          if (j > i) SizedBox(width: gap),
                          Expanded(
                            child: _BrandCard(brand: brands[j], onTap: () => onTap(brands[j])),
                          ),
                        ],
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// قوة لون العلامة جهة الشعار في الليلي
const _darkEnd = 0.32;

/// لون العلامة بعد تهدئته: الفاقع يخف، والأسود والرمادي يصيران رمادياً مزرقاً
Color _calm(String hex) {
  final h = hex.trim().replaceFirst('#', '');
  final v = h.length == 6 ? int.tryParse(h, radix: 16) : null;
  if (v == null) return const Color(0xFF8A94A6);
  final hsl = HSLColor.fromColor(Color(0xFF000000 | v));
  if (hsl.saturation < 0.12 || hsl.lightness < 0.08 || hsl.lightness > 0.94) return const Color(0xFF667085);
  var c = hsl.withSaturation(hsl.saturation.clamp(0.0, 0.72)).withLightness(hsl.lightness.clamp(0.40, 0.54));
  // الليلي: الأصفر والأخضر الفاقع يغمقان حتى يبقى العدد الرمادي مقروءاً فوقهما
  if (AppColors.dark) {
    while (c.lightness > 0.2 && Color.lerp(AppColors.card, c.toColor(), _darkEnd)!.computeLuminance() > 0.045) {
      c = c.withLightness(c.lightness - 0.02);
    }
  }
  return c.toColor();
}

class _BrandCard extends StatefulWidget {
  const _BrandCard({required this.brand, required this.onTap});

  final Brand brand;
  final VoidCallback onTap;

  @override
  State<_BrandCard> createState() => _BrandCardState();
}

class _BrandCardState extends State<_BrandCard> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final b = widget.brand;
    final dark = AppColors.dark;
    final base = _calm(b.color);
    Color tint(double t) => Color.lerp(AppColors.card, base, t)!;
    final name = (b.nameAr.trim().isEmpty ? b.name : b.nameAr).trim();

    final title = Text(
      name,
      maxLines: name.contains(' ') ? 2 : 1,
      softWrap: name.contains(' '),
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, height: 1.4, color: AppColors.text),
    );

    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _down ? 0.97 : 1,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          child: Container(
            height: 88,
            padding: const EdgeInsetsDirectional.fromSTEB(14, 0, 13, 0),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: AlignmentDirectional.centerStart,
                end: AlignmentDirectional.centerEnd,
                colors: dark ? [tint(0.10), tint(0.16), tint(_darkEnd)] : [tint(0.06), tint(0.10), tint(0.24)],
                stops: const [0, 0.42, 1],
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: tint(dark ? 0.28 : 0.17)),
            ),
            child: LayoutBuilder(
              builder: (context, c) {
                final logo = c.maxWidth < 135 ? 50.0 : 60.0;
                return Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // الكلمة الواحدة الطويلة تصغر قليلاً (حتى 72%) وبعدها تنقص بنقاط حتى تبقى مقروءة
                          if (name.contains(' '))
                            title
                          else
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: AlignmentDirectional.centerStart,
                              child: ConstrainedBox(
                                constraints: BoxConstraints(maxWidth: math.max(0, c.maxWidth - logo - 10) / 0.72),
                                child: title,
                              ),
                            ),
                          if (b.count > 0) ...[
                            const SizedBox(height: 1),
                            Text(
                              tr('{0} منتج', [b.count]),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                height: 1.3,
                                color: Color.lerp(AppColors.muted, AppColors.text, 0.2),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    _Logo(brand: b, name: name, size: logo, base: base),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// الشعار كما هو: مربع بزوايا ناعمة وظل خفيف
class _Logo extends StatelessWidget {
  const _Logo({required this.brand, required this.name, required this.size, required this.base});

  final Brand brand;
  final String name;
  final double size;
  final Color base;

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.dark;
    final radius = BorderRadius.circular(size * 0.25);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Color.lerp(AppColors.card, base, dark ? 0.40 : 0.16),
        borderRadius: radius,
        boxShadow: [
          BoxShadow(color: Color(dark ? 0x52000000 : 0x2414161E), blurRadius: 10, offset: const Offset(0, 4)),
        ],
      ),
      // خط رفيع يحدد الشعار إذا كان لونه قريباً من لون البطاقة
      foregroundDecoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(color: Color(dark ? 0x24FFFFFF : 0x0F000000)),
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: brand.logo.isEmpty
            ? Center(
                child: Text(
                  name.isEmpty ? '' : name.characters.first,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    height: 1.2,
                    color: Color.lerp(base, AppColors.text, 0.6),
                  ),
                ),
              )
            : ColoredBox(
                color: Colors.white, // الشعارات الشفافة (ابل) تبقى واضحة في الليلي
                child: NetImage(brand.logo, decode: NetImage.logo, fit: BoxFit.cover, width: size, height: size),
              ),
      ),
    );
  }
}
