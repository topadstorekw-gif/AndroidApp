import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import '../core/theme.dart';
import 'common.dart';

/// شبكة بأربعة أعمدة (أو أكثر في الشاشات العريضة)
class FourGrid extends StatelessWidget {
  const FourGrid({
    super.key,
    required this.children,
    this.aspect = 0.74,
    this.padding,
    this.under = BrandGridTile.under,
  });

  final List<Widget> children;

  /// ارتفاع ما تحت مربع الصورة (المسافة والاسم): الخانة لا تقل عنه مهما ضاقت الشاشة أو كبر الخط
  final double Function(BuildContext context) under;
  final double aspect;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    return GridView(
      gridDelegate: _TileGrid(
        crossAxisCount: w >= 1100 ? 8 : (w >= 700 ? 6 : 4), // الآيباد الأفقي 8 (0.11.49)
        mainAxisSpacing: 10,
        crossAxisSpacing: 8,
        childAspectRatio: aspect,
        under: under(context),
      ),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: padding ?? const EdgeInsets.symmetric(horizontal: 12),
      children: children,
    );
  }
}

/// ارتفاع الخانة من [childAspectRatio]، وإذا ما يكفي: المربع والاسم كاملاً
class _TileGrid extends SliverGridDelegateWithFixedCrossAxisCount {
  const _TileGrid({
    required super.crossAxisCount,
    super.mainAxisSpacing,
    super.crossAxisSpacing,
    super.childAspectRatio,
    required this.under,
  });

  final double under;

  @override
  SliverGridLayout getLayout(SliverConstraints c) {
    final w = math.max(0.0, c.crossAxisExtent - crossAxisSpacing * (crossAxisCount - 1)) / crossAxisCount;
    return SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: crossAxisCount,
      mainAxisSpacing: mainAxisSpacing,
      crossAxisSpacing: crossAxisSpacing,
      mainAxisExtent: math.max(w / childAspectRatio, w + under),
    ).getLayout(c);
  }

  @override
  bool shouldRelayout(_TileGrid old) => old.under != under || super.shouldRelayout(old);
}

/// ارتفاع [lines] سطر بهذا الخط وبتكبير خط الجوال
double _textHeight(BuildContext context, TextStyle style, int lines) {
  final t = TextPainter(
    text: TextSpan(text: List.filled(lines, 'س').join('\n'), style: DefaultTextStyle.of(context).style.merge(style)),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
  )..layout();
  final h = t.height;
  t.dispose();
  return h.ceilToDouble();
}

/// حجم الخط حتى لا تنقسم كلمة طويلة على سطرين في خانة ضيقة («إكسسوارات» على 320). لا يصغر أكثر من الربع
double _wordFit(BuildContext context, String name, TextStyle style, double width) {
  final t = TextPainter(
    text: TextSpan(
      text: name.trim().replaceAll(RegExp(r'\s+'), '\n'),
      style: DefaultTextStyle.of(context).style.merge(style),
    ),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
  )..layout();
  final word = t.width;
  t.dispose();
  final size = style.fontSize!;
  return word <= width ? size : math.max(size * .75, size * (width - .5) / word);
}

/// قسم: صورة في مربع فاتح واسم تحته
class CategoryTile extends StatelessWidget {
  const CategoryTile({super.key, required this.name, required this.image, required this.onTap});

  final String name;
  final String image;
  final VoidCallback onTap;

  static const _name = TextStyle(fontSize: 13, height: 1.3, fontWeight: FontWeight.w600);

  /// الاسم سطرين والمسافة فوقه (FourGrid.under)
  static double under(BuildContext context) => 6 + _textHeight(context, _name, 2);

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(10),
    child: Column(
      children: [
        AspectRatio(
          aspectRatio: 1,
          child: Container(
            // مربع أبيض (طلب المالك) بإطار خفيف مثل مربعات العلامات — أبيض حتى في الليلي مثل صور المنتجات
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            padding: const EdgeInsets.all(6),
            child: NetImage(image, decode: NetImage.logo),
          ),
        ),
        const SizedBox(height: 6),
        LayoutBuilder(
          builder: (context, c) => Text(
            name,
            maxLines: 2,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: _name.copyWith(fontSize: _wordFit(context, name, _name, c.maxWidth)),
          ),
        ),
      ],
    ),
  );
}

/// علامة تجارية: الشعار في مربع بإطار خفيف، والاسم تحته
class BrandGridTile extends StatelessWidget {
  const BrandGridTile({super.key, required this.brand, required this.onTap});

  final Brand brand;
  final VoidCallback onTap;

  static const _name = TextStyle(fontSize: 11.5, height: 1.3, fontWeight: FontWeight.w500);

  /// الاسم سطر والمسافة فوقه (FourGrid.under)
  static double under(BuildContext context) => 5 + _textHeight(context, _name, 1);

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(10),
    child: Column(
      children: [
        AspectRatio(
          aspectRatio: 1,
          // الشعار يملأ المربع كله بدون حشوة بيضاء حوله
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            alignment: Alignment.center,
            child: brand.logo.isEmpty
                ? Text(
                    brand.name,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: AppColors.onAccent),
                  )
                : NetImage(
                    brand.logo,
                    decode: NetImage.logo,
                    fit: BoxFit.cover,
                    width: double.infinity,
                    height: double.infinity,
                  ),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          brand.nameAr.isEmpty ? brand.name : brand.nameAr,
          maxLines: 1,
          textAlign: TextAlign.center,
          overflow: TextOverflow.ellipsis,
          style: _name,
        ),
      ],
    ),
  );
}
