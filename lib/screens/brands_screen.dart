import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import 'listing_screen.dart';

/// كل العلامات التجارية (0.11.38): بطاقات بيضاء ناعمة، الشعار داخلها بمسافة أمان، الاسم ثم عدد المنتجات أخف؛
/// 3 في السطر على الجوال (4 على الأعرض)، والسطر الأخير الناقص في الوسط حتى تبدو الشبكة متزنة
class BrandsScreen extends StatelessWidget {
  const BrandsScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(tr('العلامات التجارية'))),
    body: AsyncLoader<List<Brand>>(
      load: () async => toList((await Api.instance.get('brands'))['brands']).map(Brand.fromJson).toList(),
      builder: (context, brands, reload) => RefreshIndicator(
        onRefresh: reload,
        child: ListView(
          padding: EdgeInsets.fromLTRB(14, 16, 14, 16 + MediaQuery.paddingOf(context).bottom),
          children: [
            LayoutBuilder(
              builder: (context, c) {
                final cols = c.maxWidth >= 1000 ? 6 : (c.maxWidth >= 760 ? 5 : (c.maxWidth >= 560 ? 4 : 3));
                const gap = 12.0;
                final w = ((c.maxWidth - gap * (cols - 1)) / cols).floorToDouble();
                return Wrap(
                  alignment: WrapAlignment.center,
                  spacing: gap,
                  runSpacing: 14,
                  children: [
                    for (final b in brands)
                      SizedBox(
                        width: w,
                        child: _BrandCard(brand: b, onTap: () => openListing(context, ListingKind.brand, b.slug)),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    ),
  );
}

class _BrandCard extends StatelessWidget {
  const _BrandCard({required this.brand, required this.onTap});

  final Brand brand;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.dark;
    final name = brand.nameAr.isEmpty ? brand.name : brand.nameAr;
    return Material(
      color: AppColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: AppColors.border.withValues(alpha: dark ? 0.9 : 0.55)),
      ),
      shadowColor: const Color(0x22000000),
      elevation: dark ? 0 : 1.5,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
          child: Column(
            children: [
              // الشعار داخل البطاقة بمسافة أمان حوله: الألوان القوية تصير مربعاً أصغر داخل إطار أبيض فتهدأ الشبكة
              AspectRatio(
                aspectRatio: 1,
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: Colors.white, // الشعارات على أبيض حتى في الليلي
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: dark ? Colors.transparent : const Color(0xFFECEEF0)),
                  ),
                  alignment: Alignment.center,
                  child: brand.logo.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.all(8),
                          child: Text(
                            name,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: Color(0xFF131921)),
                          ),
                        )
                      : Padding(
                          padding: const EdgeInsets.all(7),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: NetImage(
                              brand.logo,
                              fit: BoxFit.cover,
                              width: double.infinity,
                              height: double.infinity,
                            ),
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 9),
              Text(
                name,
                maxLines: 1,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13.5, height: 1.25, fontWeight: FontWeight.w800, color: AppColors.text),
              ),
              const SizedBox(height: 2),
              Text(
                tr('{0} منتج', [brand.count]),
                maxLines: 1,
                style: TextStyle(fontSize: 11.5, height: 1.25, fontWeight: FontWeight.w500, color: AppColors.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
