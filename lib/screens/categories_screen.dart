import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import '../widgets/tiles.dart';
import 'categories_designs.dart';
import 'listing_screen.dart';

/// كل الأقسام، وتحتها «تسوق حسب العلامة التجارية» (العروض صارت في الشريط السفلي)
class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key});

  static Future<(List<Category>, List<Brand>)> _load() async {
    final r = await Future.wait([
      Api.instance.get('categories'),
      Api.instance.get('brands').catchError((Object _) => <String, dynamic>{}),
    ]);
    return (
      toList(r[0]['categories']).map(Category.fromJson).toList(),
      toList(r[1]['brands']).map(Brand.fromJson).toList(),
    );
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
    valueListenable: CategoryDesigns.style,
    builder: (context, v, _) => _page(context, v),
  );

  Widget _page(BuildContext context, int v) => Scaffold(
    // خلفية بيضاء لصفحة الأقسام (طلب المالك)؛ والتصاميم الجديدة لكل واحد خلفيته
    backgroundColor: v == 0 ? AppColors.card : CategoryDesigns.background(v),
    appBar: AppBar(title: Text(tr('الأقسام'))),
    body: AsyncLoader<(List<Category>, List<Brand>)>(
      load: _load,
      builder: (context, data, reload) {
        final (cats, brands) = data;
        // شكل الصفحة من لوحة التحكم ← التطبيق (1–6)
        if (v != 0) return CategoryDesigns.build(context, v, cats, brands, onRefresh: reload);
        return RefreshIndicator(
          color: AppColors.orange,
          onRefresh: reload,
          child: ListView(
            padding: EdgeInsets.fromLTRB(12, 12, 12, 12 + MediaQuery.paddingOf(context).bottom),
            children: [
              _Section(
                title: tr('أقسام المتجر'),
                child: FourGrid(
                  aspect: 0.68,
                  under: CategoryTile.under,
                  children: [for (final c in cats) _CategoryTile(category: c)],
                ),
              ),
              if (brands.isNotEmpty) ...[
                const SizedBox(height: 12),
                _Section(
                  title: tr('تسوق حسب العلامة التجارية'),
                  child: FourGrid(
                    aspect: 0.78,
                    children: [
                      for (final b in brands)
                        BrandGridTile(brand: b, onTap: () => openListing(context, ListingKind.brand, b.slug)),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    ),
  );
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            child: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          ),
          child,
        ],
      ),
    ),
  );
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({required this.category});
  final Category category;

  void _open(BuildContext context) {
    if (category.children.isEmpty) {
      openListing(context, ListingKind.category, category.slug, title: category.name);
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              title: Text(tr('كل {0}', [category.name]), style: const TextStyle(fontWeight: FontWeight.w700)),
              onTap: () {
                Navigator.pop(sheet);
                openListing(context, ListingKind.category, category.slug, title: category.name);
              },
            ),
            for (final c in category.children)
              ListTile(
                leading: SizedBox(width: 40, height: 40, child: NetImage(c.image, decode: NetImage.thumb)),
                title: Text(c.name),
                onTap: () {
                  Navigator.pop(sheet);
                  openListing(context, ListingKind.category, c.slug, title: c.name);
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) =>
      CategoryTile(name: category.name, image: category.image, onTap: () => _open(context));
}
