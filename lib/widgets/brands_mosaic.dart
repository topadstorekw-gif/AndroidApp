import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import '../core/models.dart';
import '../core/theme.dart';
import 'common.dart';

/// «تسوق حسب العلامة التجارية» — فسيفساء بدون تمرير، الأولى بطاقة كبيرة والباقي حولها وتحتها بنفس الترتيب
/// (شكل القسم من لوحة التحكم ← واجهة المتجر ← العلامات التجارية)
class BrandsMosaic extends StatelessWidget {
  const BrandsMosaic({super.key, required this.title, required this.brands, required this.onMore, required this.onTap});

  final String title;
  final VoidCallback onMore;

  final List<Brand> brands;
  final void Function(Brand) onTap;

  static const _gap = 10.0;

  @override
  Widget build(BuildContext context) {
    if (brands.isEmpty) return const SizedBox.shrink();
    return Container(
      color: AppColors.card,
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.only(bottom: 16),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.25,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionHeader(title: title, onMore: onMore),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              child: LayoutBuilder(builder: (context, c) => _mosaic(c.maxWidth)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _mosaic(double w) {
    final wide = w >= 640;
    // الجوال: بطاقتان بجانب الكبيرة، الآيباد: أربع في عمودين
    final top = math.min(brands.length, wide ? 5 : 3);
    final rows = _split(brands.sublist(top), wide ? (w >= 1000 ? 8 : 7) : 3);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _topBlock(w, wide, top),
        for (final r in rows) ...[const SizedBox(height: _gap), _row(r, w)],
      ],
    );
  }

  /// توزيع متساوٍ على الصفوف حتى لا تبقى بطاقة وحيدة أو فراغ في الصف الأخير
  static List<List<Brand>> _split(List<Brand> list, int cols) {
    if (list.isEmpty) return const [];
    final n = (list.length / cols).ceil();
    final base = list.length ~/ n, extra = list.length % n;
    final out = <List<Brand>>[];
    var i = 0;
    for (var r = 0; r < n; r++) {
      final k = base + (r < extra ? 1 : 0);
      out.add(list.sublist(i, i + k));
      i += k;
    }
    return out;
  }

  Widget _topBlock(double w, bool wide, int top) {
    final first = brands.first;
    if (top == 1) {
      return _Press(
        brand: first,
        onTap: onTap,
        child: _FeatureWide(brand: first),
      );
    }
    final side = brands.sublist(1, top);
    final columns = [for (var i = 0; i < side.length; i += 2) side.sublist(i, math.min(i + 2, side.length))];
    return SizedBox(
      height: wide ? 252 : 238,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 54,
            child: _Press(
              brand: first,
              onTap: onTap,
              child: _Feature(brand: first),
            ),
          ),
          for (final col in columns) ...[
            const SizedBox(width: _gap),
            Expanded(
              flex: 46,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < col.length; i++) ...[
                    if (i > 0) const SizedBox(height: _gap),
                    Expanded(
                      child: _Press(
                        brand: col[i],
                        onTap: onTap,
                        child: col.length == 1
                            ? _Stacked(brand: col[i], logo: 104, tinted: true)
                            : _Side(brand: col[i], tinted: true),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _row(List<Brand> list, double w) {
    final cell = (w - _gap * (list.length - 1)) / list.length;
    final flat = cell >= 170; // الخلية العريضة: الشعار بجانب الاسم
    return SizedBox(
      height: flat ? 86 : 116,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < list.length; i++) ...[
            if (i > 0) const SizedBox(width: _gap),
            Expanded(
              child: _Press(
                brand: list[i],
                onTap: onTap,
                child: flat ? _Side(brand: list[i]) : _Stacked(brand: list[i], logo: 60),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

String _nameOf(Brand b) => b.nameAr.trim().isEmpty ? b.name : b.nameAr;

/// اتجاه الاسم نفسه: اللاتيني يُقص من آخره (Extra…) وليس من أوله داخل الواجهة العربية
TextDirection _dirOf(String s) =>
    RegExp(r'[\u0590-\u08FF\uFB1D-\uFEFC]').hasMatch(s) ? TextDirection.rtl : TextDirection.ltr;

/// لون العلامة بعد تهدئته (النيون والأسود)
Color _tone(Brand b) {
  const fallback = Color(0xFF8A94A6);
  final hex = b.color.replaceFirst('#', '');
  final v = hex.length == 6 ? int.tryParse(hex, radix: 16) : null;
  if (v == null) return fallback;
  final h = HSLColor.fromColor(Color(0xFF000000 | v));
  if (h.lightness < 0.08 || h.saturation < 0.08) return fallback;
  return h.withSaturation(math.min(h.saturation, 0.72)).withLightness(h.lightness.clamp(0.42, 0.56)).toColor();
}

Color _tint(Brand b, double light, double night) =>
    Color.lerp(AppColors.card, _tone(b), AppColors.dark ? night : light)!;

BoxDecoration _featureBox(Brand b) => BoxDecoration(
  gradient: LinearGradient(
    begin: AlignmentDirectional.topStart,
    end: AlignmentDirectional.bottomEnd,
    colors: [_tint(b, 0.20, 0.26), _tint(b, 0.08, 0.11)],
  ),
  borderRadius: BorderRadius.circular(20),
  border: Border.all(color: _tint(b, 0.22, 0.30)),
);

BoxDecoration _cellBox(Brand b, bool tinted) => BoxDecoration(
  color: tinted ? _tint(b, 0.075, 0.13) : AppColors.soft,
  borderRadius: BorderRadius.circular(tinted ? 18 : 16),
  border: Border.all(
    color: tinted ? _tint(b, 0.17, 0.24) : Color.lerp(AppColors.card, AppColors.border, AppColors.dark ? 0.9 : 0.6)!,
  ),
);

/// البطاقة الكبيرة: الشعار يأخذ المساحة الباقية فوق الاسم والزر
class _Feature extends StatelessWidget {
  const _Feature({required this.brand});

  final Brand brand;

  @override
  Widget build(BuildContext context) => Container(
    decoration: _featureBox(brand),
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: AspectRatio(aspectRatio: 1, child: _Logo(brand: brand, radius: 18)),
        ),
        const SizedBox(height: 10),
        _Name(brand, size: 17, weight: FontWeight.w800, lines: 1),
        _Count(brand),
        const SizedBox(height: 9),
        const _ShopPill(),
      ],
    ),
  );
}

/// علامة واحدة فقط: بطاقة بعرض الشاشة
class _FeatureWide extends StatelessWidget {
  const _FeatureWide({required this.brand});

  final Brand brand;

  @override
  Widget build(BuildContext context) => Container(
    decoration: _featureBox(brand),
    padding: const EdgeInsets.all(14),
    child: Row(
      children: [
        SizedBox.square(dimension: 116, child: _Logo(brand: brand, radius: 18)),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Name(brand, size: 17, weight: FontWeight.w800),
              _Count(brand),
              const SizedBox(height: 12),
              const _ShopPill(),
            ],
          ),
        ),
      ],
    ),
  );
}

/// بطاقة عريضة: الشعار وبجانبه الاسم
class _Side extends StatelessWidget {
  const _Side({required this.brand, this.tinted = false});

  final Brand brand;
  final bool tinted;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final logo = tinted ? (c.maxWidth * 0.38).clamp(46.0, 80.0) : 60.0;
      return Container(
        decoration: _cellBox(brand, tinted),
        padding: const EdgeInsetsDirectional.only(start: 11, end: 8),
        child: Row(
          children: [
            SizedBox.square(
              dimension: logo,
              child: _Logo(brand: brand, radius: 14),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Name(brand, size: tinted ? 14.5 : 14, weight: FontWeight.w700),
                  _Count(brand),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}

/// خلية: الشعار والاسم تحته
class _Stacked extends StatelessWidget {
  const _Stacked({required this.brand, required this.logo, this.tinted = false});

  final Brand brand;
  final double logo;
  final bool tinted;

  @override
  Widget build(BuildContext context) => Container(
    decoration: _cellBox(brand, tinted),
    padding: const EdgeInsets.symmetric(horizontal: 8),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        SizedBox.square(
          dimension: logo,
          child: _Logo(brand: brand, radius: tinted ? 18 : 14),
        ),
        SizedBox(height: tinted ? 12 : 8),
        _Name(
          brand,
          size: tinted ? 15 : 13,
          weight: tinted ? FontWeight.w700 : FontWeight.w600,
          lines: tinted ? 2 : 1,
          center: true,
        ),
        if (tinted) _Count(brand, center: true),
      ],
    ),
  );
}

class _Logo extends StatelessWidget {
  const _Logo({required this.brand, required this.radius});

  final Brand brand;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(radius)),
    foregroundDecoration: BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: AppColors.dark ? const Color(0x24FFFFFF) : const Color(0x14000000)),
    ),
    alignment: Alignment.center,
    child: brand.logo.isEmpty
        ? Padding(
            padding: const EdgeInsets.all(6),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                brand.name,
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.onAccent),
              ),
            ),
          )
        : NetImage(brand.logo, fit: BoxFit.cover, width: double.infinity, height: double.infinity),
  );
}

class _Name extends StatelessWidget {
  const _Name(this.brand, {required this.size, required this.weight, this.lines = 2, this.center = false});

  final Brand brand;
  final double size;
  final FontWeight weight;
  final int lines;
  final bool center;

  @override
  Widget build(BuildContext context) {
    final name = _nameOf(brand).trim();
    final style = TextStyle(fontSize: size, fontWeight: weight, height: 1.3, color: AppColors.text);
    final dir = _dirOf(name);
    if (lines > 1 && name.contains(' ')) {
      final rtl = Directionality.of(context) == TextDirection.rtl;
      return Text(
        name,
        textDirection: dir,
        maxLines: lines,
        overflow: TextOverflow.ellipsis,
        textAlign: center ? TextAlign.center : (rtl ? TextAlign.right : TextAlign.left),
        style: style,
      );
    }
    // الكلمة الواحدة تصغر قليلاً بدل ما تنقسم على سطرين
    return LayoutBuilder(
      builder: (context, c) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: center ? Alignment.center : AlignmentDirectional.centerStart,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: c.maxWidth * math.max(1, size / 12)),
          child: Text(name, textDirection: dir, maxLines: 1, overflow: TextOverflow.ellipsis, style: style),
        ),
      ),
    );
  }
}

class _Count extends StatelessWidget {
  const _Count(this.brand, {this.center = false});

  final Brand brand;
  final bool center;

  @override
  Widget build(BuildContext context) => brand.count > 0
      // يصغر بدل ما ينقص الرقم
      ? FittedBox(
          fit: BoxFit.scaleDown,
          alignment: center ? Alignment.center : AlignmentDirectional.centerStart,
          child: Text(
            tr('{0} منتج', [brand.count]),
            maxLines: 1,
            style: TextStyle(
              fontSize: 12,
              height: 1.45,
              fontWeight: FontWeight.w500,
              color: Color.lerp(AppColors.muted, AppColors.text, 0.25),
            ),
          ),
        )
      : const SizedBox.shrink();
}

/// كبسولة «تسوّق الآن»: داكنة في النهار وفاتحة في الليل
class _ShopPill extends StatelessWidget {
  const _ShopPill();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsetsDirectional.fromSTEB(13, 6, 10, 6),
    decoration: BoxDecoration(color: AppColors.text, borderRadius: BorderRadius.circular(20)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            tr('تسوّق الآن'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, height: 1.35, fontWeight: FontWeight.w700, color: AppColors.card),
          ),
        ),
        const SizedBox(width: 5),
        Icon(Icons.arrow_forward_rounded, size: 14, color: AppColors.card),
      ],
    ),
  );
}

/// ضغطة خفيفة
class _Press extends StatefulWidget {
  const _Press({required this.brand, required this.onTap, required this.child});

  final Brand brand;
  final void Function(Brand) onTap;
  final Widget child;

  @override
  State<_Press> createState() => _PressState();
}

class _PressState extends State<_Press> {
  bool _down = false;

  void _set(bool v) => setState(() => _down = v);

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _set(true),
      onTapCancel: () => _set(false),
      onTapUp: (_) => _set(false),
      onTap: () => widget.onTap(widget.brand),
      child: AnimatedScale(scale: _down ? 0.97 : 1, duration: const Duration(milliseconds: 120), child: widget.child),
    ),
  );
}
