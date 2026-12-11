import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import '../widgets/tiles.dart';
import 'brands_screen.dart';
import 'listing_screen.dart';

/// كل الأقسام
class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(tr('الأقسام'))),
    body: AsyncLoader<List<Category>>(
      load: () async => toList((await Api.instance.get('categories'))['categories']).map(Category.fromJson).toList(),
      builder: (context, cats, reload) => RefreshIndicator(
        color: AppColors.orange,
        onRefresh: reload,
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            _Shortcut(
              icon: Icons.local_offer_outlined,
              title: tr('العروض والتخفيضات'),
              onTap: () => openListing(context, ListingKind.deals, ''),
            ),
            const SizedBox(height: 8),
            _Shortcut(
              icon: Icons.verified_outlined,
              title: tr('كل العلامات التجارية'),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BrandsScreen())),
            ),
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: FourGrid(children: [for (final c in cats) _CategoryTile(category: c)]),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Shortcut extends StatelessWidget {
  const _Shortcut({required this.icon, required this.title, required this.onTap});
  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      leading: Icon(icon, color: AppColors.orange),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      trailing: Icon(L.en ? Icons.chevron_right : Icons.chevron_left),
      onTap: onTap,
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
  Widget build(BuildContext context) =>
      CategoryTile(name: category.name, image: category.image, onTap: () => _open(context));
}
