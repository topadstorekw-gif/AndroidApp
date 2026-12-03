import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/links.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import '../widgets/product_card.dart';
import 'brands_screen.dart';
import 'listing_screen.dart';
import 'search_screen.dart';

class HomeData {
  HomeData(this.home, this.brands);
  final Map<String, dynamic> home;
  final List<Brand> brands;
}

/// الصفحة الرئيسية: نفس الأقسام المرتبة من لوحة التحكم
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  static Future<HomeData> _load() async {
    final results = await Future.wait([Api.instance.get('home'), Api.instance.get('brands')]);
    return HomeData(results[0], toList(results[1]['brands']).map(Brand.fromJson).toList());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 64,
        titleSpacing: 12,
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Image.asset('assets/logo.png', width: 36, height: 36),
            ),
            const SizedBox(width: 10),
            Expanded(child: _SearchBox(onTap: () => openSearch(context))),
          ],
        ),
        bottom: const PreferredSize(preferredSize: Size.fromHeight(36), child: _DeliveryStrip()),
      ),
      body: AsyncLoader<HomeData>(
        load: _load,
        builder: (context, data, reload) {
          final sections = toList(data.home['sections']);
          final hero = data.home['hero'] is Map ? Map<String, dynamic>.from(data.home['hero'] as Map) : null;
          return RefreshIndicator(
            color: AppColors.orange,
            onRefresh: reload,
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [for (final s in sections) _section(context, s, hero, data.brands)],
            ),
          );
        },
      ),
    );
  }

  Widget _section(BuildContext context, Map<String, dynamic> s, Map<String, dynamic>? hero, List<Brand> brands) {
    switch (s['type']) {
      case 'hero':
        if (hero == null || hero['enabled'] == false) return const SizedBox.shrink();
        return _Hero(hero: hero);
      case 'categories':
        final cards = toList(s['cards']);
        if (cards.isEmpty) return const SizedBox.shrink();
        return Column(children: [for (final c in cards) _CategoryCard(card: c)]);
      case 'products':
        final products = toList(s['products']).map(Product.fromJson).toList();
        if (products.isEmpty) return const SizedBox.shrink();
        final link = s['link'] as String?;
        return Container(
          color: Colors.white,
          margin: const EdgeInsets.only(top: 10),
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionHeader(
                title: toS(s['title']),
                onMore: link == null || link.isEmpty ? null : () => openLink(context, link),
              ),
              if (s['layout'] == 'grid')
                ColoredBox(
                  color: AppColors.page,
                  child: ProductGrid(products: products, shrink: true),
                )
              else
                ProductStrip(products: products),
            ],
          ),
        );
      case 'brands':
        final list = brands.where((b) => b.logo.isNotEmpty).toList();
        if (list.isEmpty) return const SizedBox.shrink();
        return Container(
          color: Colors.white,
          margin: const EdgeInsets.only(top: 10),
          padding: const EdgeInsets.only(bottom: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionHeader(
                title: toS(s['title']).isEmpty ? 'العلامات التجارية' : toS(s['title']),
                onMore: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BrandsScreen())),
              ),
              SizedBox(
                height: 92,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (_, i) => BrandTile(brand: list[i], width: 120),
                ),
              ),
            ],
          ),
        );
    }
    return const SizedBox.shrink();
  }
}

/// شريط صغير تحت البحث (مثل أمازون)
class _DeliveryStrip extends StatelessWidget {
  const _DeliveryStrip();

  @override
  Widget build(BuildContext context) => Container(
    height: 36,
    color: AppColors.nav,
    padding: const EdgeInsets.symmetric(horizontal: 14),
    child: const Row(
      children: [
        Icon(Icons.location_on_outlined, color: Colors.white, size: 18),
        SizedBox(width: 6),
        Text(
          'التوصيل داخل الكويت',
          style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
        ),
        Spacer(),
        Icon(Icons.payments_outlined, color: AppColors.accent, size: 17),
        SizedBox(width: 5),
        Text('الدفع عند الاستلام', style: TextStyle(color: AppColors.accent, fontSize: 12.5)),
      ],
    ),
  );
}

class _SearchBox extends StatelessWidget {
  const _SearchBox({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(8),
    child: InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: const SizedBox(
        height: 42,
        child: Row(
          children: [
            SizedBox(width: 12),
            Icon(Icons.search, color: AppColors.muted),
            SizedBox(width: 8),
            Text('ابحث عن منتج…', style: TextStyle(color: AppColors.muted, fontSize: 15)),
          ],
        ),
      ),
    ),
  );
}

class _Hero extends StatelessWidget {
  const _Hero({required this.hero});
  final Map<String, dynamic> hero;

  @override
  Widget build(BuildContext context) {
    final image = toS(hero['image']);
    final button = toS(hero['button_text']);
    final link = toS(hero['button_link']);
    return Container(
      constraints: const BoxConstraints(minHeight: 190),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.nav, AppColors.header],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        image: image.isEmpty
            ? null
            : DecorationImage(
                image: NetworkImage(Api.img(image)),
                fit: BoxFit.cover,
                colorFilter: ColorFilter.mode(Colors.black.withValues(alpha: 0.45), BlendMode.darken),
              ),
      ),
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            toS(hero['title']),
            style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w700, height: 1.35),
          ),
          if (toS(hero['text']).isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(toS(hero['text']), style: const TextStyle(color: Color(0xFFDDDDDD), fontSize: 14.5, height: 1.5)),
          ],
          if (button.isNotEmpty) ...[
            const SizedBox(height: 16),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(150, 44)),
              onPressed: () => link.isEmpty ? openListing(context, ListingKind.deals, '') : openLink(context, link),
              child: Text(button),
            ),
          ],
        ],
      ),
    );
  }
}

/// بطاقة أقسام (عنوان + أربع صور أقسام)
class _CategoryCard extends StatelessWidget {
  const _CategoryCard({required this.card});
  final Map<String, dynamic> card;

  @override
  Widget build(BuildContext context) {
    final items = toList(card['items']);
    final link = toS(card['link']);
    return Container(
      color: Colors.white,
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(title: toS(card['title']), onMore: link.isEmpty ? null : () => openLink(context, link)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: GridView.count(
              crossAxisCount: items.length >= 4 ? 4 : items.length.clamp(1, 4),
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 0.78,
              children: [
                for (final it in items)
                  InkWell(
                    onTap: () => openLink(context, toS(it['link'])),
                    borderRadius: BorderRadius.circular(8),
                    child: Column(
                      children: [
                        Expanded(
                          child: Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFFF7F8F8),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            padding: const EdgeInsets.all(6),
                            child: NetImage(toS(it['image'])),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          toS(it['name']),
                          maxLines: 2,
                          textAlign: TextAlign.center,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, height: 1.3),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
