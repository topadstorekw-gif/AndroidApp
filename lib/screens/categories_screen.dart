import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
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
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(tr('الأقسام'))),
    body: AsyncLoader<(List<Category>, List<Brand>)>(
      load: _load,
      builder: (context, data, reload) {
        final (cats, brands) = data;
        final wide = MediaQuery.sizeOf(context).width >= 700;
        return RefreshIndicator(
          color: AppColors.orange,
          onRefresh: reload,
          child: ListView(
            padding: const EdgeInsets.only(bottom: 20),
            children: [
              _Title(tr('أقسام المتجر')),
              // 4 أقسام في كل سطر (طلب المالك)
              _Grid(
                columns: wide ? 6 : 4,
                aspect: 0.74,
                children: [for (final c in cats) _CategoryTile(category: c)],
              ),
              if (brands.isNotEmpty) ...[
                _Title(tr('تسوق حسب العلامة التجارية')),
                _Grid(
                  columns: wide ? 5 : 3,
                  aspect: 0.82,
                  children: [for (final b in brands) _BrandCard(brand: b)],
                ),
              ],
            ],
          ),
        );
      },
    ),
  );
}

/// عنوان على خلفية المتجر الرمادية مع خط برتقالي (مثل الرئيسية)
class _Title extends StatelessWidget {
  const _Title(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
    child: Row(
      children: [
        Container(
          width: 4,
          height: 18,
          decoration: BoxDecoration(color: AppColors.orange, borderRadius: BorderRadius.circular(2)),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        ),
      ],
    ),
  );
}

class _Grid extends StatelessWidget {
  const _Grid({required this.columns, required this.aspect, required this.children});
  final int columns;
  final double aspect;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => GridView.count(
    crossAxisCount: columns,
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    padding: const EdgeInsets.symmetric(horizontal: 12),
    mainAxisSpacing: 10,
    crossAxisSpacing: 8,
    childAspectRatio: aspect,
    children: children,
  );
}

/// بطاقة بيضاء بزوايا ناعمة وظل خفيف
class _CardBox extends StatelessWidget {
  const _CardBox({required this.onTap, required this.child, this.radius = 14});
  final VoidCallback onTap;
  final Widget child;
  final double radius;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.card,
    borderRadius: BorderRadius.circular(radius),
    elevation: 1.5,
    shadowColor: const Color(0x22000000),
    clipBehavior: Clip.antiAlias,
    child: InkWell(onTap: onTap, child: child),
  );
}

class _BrandCard extends StatelessWidget {
  const _BrandCard({required this.brand});
  final Brand brand;

  @override
  Widget build(BuildContext context) => _CardBox(
    onTap: () => openListing(context, ListingKind.brand, brand.slug),
    child: Column(
      children: [
        Expanded(
          child: Container(
            width: double.infinity,
            color: Colors.white,
            alignment: Alignment.center,
            child: brand.logo.isEmpty
                ? Text(
                    brand.name,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: Color(0xFF0F1111)),
                  )
                : NetImage(brand.logo, fit: BoxFit.cover, width: double.infinity, height: double.infinity),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
          child: Text(
            brand.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
        ),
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
  Widget build(BuildContext context) => _CardBox(
    onTap: () => _open(context),
    radius: 14,
    child: Padding(
      padding: const EdgeInsets.all(5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Container(
              // صور الأقسام على خلفية بيضاء (حتى في الوضع الليلي)
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
              clipBehavior: Clip.antiAlias,
              child: NetImage(category.image, fit: BoxFit.cover),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 6, 2, 3),
            child: Text(
              category.name,
              maxLines: 1,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, height: 1.25),
            ),
          ),
        ],
      ),
    ),
  );
}
