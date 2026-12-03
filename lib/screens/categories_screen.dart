import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import 'brands_screen.dart';
import 'listing_screen.dart';

/// كل الأقسام
class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('الأقسام')),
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
              title: 'العروض والتخفيضات',
              onTap: () => openListing(context, ListingKind.deals, ''),
            ),
            const SizedBox(height: 8),
            _Shortcut(
              icon: Icons.verified_outlined,
              title: 'كل العلامات التجارية',
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BrandsScreen())),
            ),
            const SizedBox(height: 14),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 180,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 0.82,
              ),
              itemCount: cats.length,
              itemBuilder: (_, i) => _CategoryTile(category: cats[i]),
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
      trailing: const Icon(Icons.chevron_left),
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
              title: Text('كل ${category.name}', style: const TextStyle(fontWeight: FontWeight.w800)),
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
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => _open(context),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          children: [
            Expanded(child: NetImage(category.image)),
            const SizedBox(height: 8),
            Text(
              category.name,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
            ),
          ],
        ),
      ),
    ),
  );
}
