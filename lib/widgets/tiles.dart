import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import '../core/models.dart';
import '../core/theme.dart';
import 'common.dart';

/// شبكة بأربعة أعمدة (أو أكثر في الشاشات العريضة)
class FourGrid extends StatelessWidget {
  const FourGrid({super.key, required this.children, this.aspect = 0.74, this.padding});

  final List<Widget> children;
  final double aspect;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    return GridView.count(
      crossAxisCount: w >= 1100 ? 8 : (w >= 700 ? 6 : 4), // الآيباد الأفقي 8 (0.11.49)
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: padding ?? const EdgeInsets.symmetric(horizontal: 12),
      mainAxisSpacing: 10,
      crossAxisSpacing: 8,
      childAspectRatio: aspect,
      children: children,
    );
  }
}

/// قسم: صورة في مربع فاتح واسم تحته
class CategoryTile extends StatelessWidget {
  const CategoryTile({super.key, required this.name, required this.image, required this.onTap});

  final String name;
  final String image;
  final VoidCallback onTap;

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
            child: NetImage(image),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          name,
          maxLines: 2,
          textAlign: TextAlign.center,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 13, height: 1.3, fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );
}

/// علامة تجارية: الشعار في مربع بإطار خفيف، والاسم تحته
class BrandGridTile extends StatelessWidget {
  const BrandGridTile({super.key, required this.brand, required this.onTap, this.showCount = false});

  final Brand brand;
  final VoidCallback onTap;
  final bool showCount;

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
                : NetImage(brand.logo, fit: BoxFit.cover, width: double.infinity, height: double.infinity),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          brand.nameAr.isEmpty ? brand.name : brand.nameAr,
          maxLines: 1,
          textAlign: TextAlign.center,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 11.5, height: 1.3, fontWeight: FontWeight.w500),
        ),
        if (showCount)
          Text(tr('{0} منتج', [brand.count]), style: TextStyle(fontSize: 10.5, height: 1.2, color: AppColors.muted)),
      ],
    ),
  );
}
