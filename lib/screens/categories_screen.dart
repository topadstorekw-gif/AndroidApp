import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import '../widgets/tiles.dart';
import 'brands_screen.dart';
import 'favorites_screen.dart';
import 'listing_screen.dart';
import 'search_screen.dart';
import 'track_screen.dart';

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
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      toolbarHeight: 60,
      titleSpacing: 12,
      flexibleSpace: const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF131921), Color(0xFF232F3E)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
      ),
      title: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => openSearch(context),
          child: SizedBox(
            height: 44,
            child: Row(
              children: [
                const SizedBox(width: 12),
                const Icon(Icons.search_rounded, color: Color(0xFF565959)),
                const SizedBox(width: 8),
                Text(tr('ابحث في الأقسام'), style: const TextStyle(color: Color(0xFF6F7373), fontSize: 15)),
              ],
            ),
          ),
        ),
      ),
    ),
    body: AsyncLoader<(List<Category>, List<Brand>)>(
      load: _load,
      builder: (context, data, reload) {
        final (cats, brands) = data;
        return RefreshIndicator(
          color: AppColors.orange,
          onRefresh: reload,
          child: ListView(
            padding: const EdgeInsets.only(bottom: 16),
            children: [
              // روابط سريعة (كبسولات) مثل أمازون
              Container(
                color: AppColors.card,
                height: 56,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  children: [
                    _Chip(
                      icon: Icons.local_offer_outlined,
                      label: tr('عروض اليوم'),
                      onTap: () => openListing(context, ListingKind.deals, ''),
                    ),
                    _Chip(
                      icon: Icons.verified_outlined,
                      label: tr('العلامات التجارية'),
                      onTap: () => _push(context, const BrandsScreen()),
                    ),
                    _Chip(
                      icon: Icons.favorite_border_rounded,
                      label: tr('المفضلة'),
                      onTap: () => _push(context, const FavoritesScreen()),
                    ),
                    _Chip(
                      icon: Icons.local_shipping_outlined,
                      label: tr('تتبع طلبك'),
                      onTap: () => _push(context, const TrackOrderScreen()),
                    ),
                  ],
                ),
              ),
              _Section(
                title: tr('تسوق حسب القسم'),
                child: GridView.count(
                  crossAxisCount: 3,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 10,
                  childAspectRatio: 0.78,
                  children: [for (final c in cats) _CategoryTile(category: c)],
                ),
              ),
              if (brands.isNotEmpty)
                _Section(
                  title: tr('تسوق حسب العلامة التجارية'),
                  child: FourGrid(
                    aspect: 0.8,
                    children: [
                      for (final b in brands)
                        BrandGridTile(brand: b, onTap: () => openListing(context, ListingKind.brand, b.slug)),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    ),
  );
}

void _push(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(end: 8),
    child: Material(
      color: AppColors.soft,
      shape: StadiumBorder(side: BorderSide(color: AppColors.border)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              Icon(icon, size: 17, color: AppColors.text),
              const SizedBox(width: 6),
              Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    color: AppColors.card,
    margin: const EdgeInsets.only(top: 10),
    padding: const EdgeInsets.only(top: 14, bottom: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        ),
        child,
      ],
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
                leading: SizedBox(width: 40, height: 40, child: NetImage(c.image)),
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
  Widget build(BuildContext context) => InkWell(
    onTap: () => _open(context),
    borderRadius: BorderRadius.circular(8),
    child: Column(
      children: [
        AspectRatio(
          aspectRatio: 1,
          child: Container(
            decoration: BoxDecoration(color: const Color(0xFFF3F4F4), borderRadius: BorderRadius.circular(8)),
            padding: const EdgeInsets.all(12),
            child: NetImage(category.image),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          category.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, height: 1.3),
        ),
        if (category.children.isNotEmpty)
          Text(
            tr('{0} أقسام', [category.children.length]),
            style: TextStyle(fontSize: 11, color: AppColors.muted, height: 1.3),
          ),
      ],
    ),
  );
}
