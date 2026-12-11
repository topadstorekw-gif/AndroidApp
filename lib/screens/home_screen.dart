import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/i18n.dart';
import '../core/links.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import '../widgets/home_slider.dart';
import '../widgets/product_card.dart';
import '../widgets/tiles.dart';
import '../widgets/voice_search.dart';
import 'brands_screen.dart';
import 'favorites_screen.dart';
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
      ),
      body: AsyncLoader<HomeData>(
        load: _load,
        builder: (context, data, reload) {
          final sections = toList(data.home['sections']);
          final hero = data.home['hero'] is Map ? Map<String, dynamic>.from(data.home['hero'] as Map) : null;
          final slider = HomeSlider.maybe(data.home['slider']);
          // بلوكات «بطاقات الأقسام» المتتالية تُدمج في صف واحد (مثل الموقع)
          final blocks = <Map<String, dynamic>>[];
          for (final s in sections) {
            final prev = blocks.isEmpty ? null : blocks.last;
            if (s['type'] == 'categories' && prev != null && prev['type'] == 'categories') {
              prev['cards'] = [...toList(prev['cards']), ...toList(s['cards'])];
            } else {
              blocks.add(s['type'] == 'categories' ? {...s, 'cards': toList(s['cards'])} : s);
            }
          }
          return RefreshIndicator(
            color: AppColors.orange,
            onRefresh: reload,
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                ?slider,
                for (final (i, s) in blocks.indexed) ...[
                  _section(context, s, hero, data.brands),
                  // «شاهدتها مؤخراً» بعد أول قسم (أو أعلى الصفحة إن لم توجد أقسام)
                  if (i == 0) const RecentStrip(),
                ],
                if (blocks.isEmpty) const RecentStrip(),
              ],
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
        return CategoryCardsRow(
          cards: cards,
          tileBuilder: (it) => _CardTile(item: it),
        );
      case 'products':
        final products = toList(s['products']).map(Product.fromJson).toList();
        if (products.isEmpty) return const SizedBox.shrink();
        final link = s['link'] as String?;
        return Container(
          color: AppColors.card,
          margin: const EdgeInsets.only(top: 8),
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
          color: AppColors.card,
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionHeader(
                title: toS(s['title']).isEmpty ? tr('العلامات التجارية') : toS(s['title']),
                onMore: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BrandsScreen())),
              ),
              FourGrid(
                aspect: 0.8,
                children: [
                  for (final b in list.take(8))
                    BrandGridTile(brand: b, onTap: () => openListing(context, ListingKind.brand, b.slug)),
                ],
              ),
            ],
          ),
        );
    }
    return const SizedBox.shrink();
  }
}

class _SearchBox extends StatelessWidget {
  const _SearchBox({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.card,
    borderRadius: BorderRadius.circular(8),
    child: InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: SizedBox(
        height: 42,
        child: Row(
          children: [
            const SizedBox(width: 12),
            Icon(Icons.search, color: AppColors.muted),
            const SizedBox(width: 8),
            Expanded(
              child: Text(tr('ابحث عن منتج…'), style: TextStyle(color: AppColors.muted, fontSize: 15)),
            ),
            // البحث الصوتي 🎤
            VoiceSearchButton(
              color: AppColors.icon,
              onText: (t) => openSearch(context, query: t),
            ),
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
        gradient: LinearGradient(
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

/// قسم داخل بطاقة الأقسام: صورة في مربع بإطار خفيف واسم تحته (مثل الموقع)
class _CardTile extends StatelessWidget {
  const _CardTile({required this.item});
  final Map<String, dynamic> item;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: () => openLink(context, toS(item['link'])),
    borderRadius: BorderRadius.circular(4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AspectRatio(
          aspectRatio: 1,
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: AppColors.border),
              borderRadius: BorderRadius.circular(4),
            ),
            padding: const EdgeInsets.all(6),
            child: NetImage(toS(item['image'])),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          toS(item['name']),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 11.5, height: 1.35),
        ),
      ],
    ),
  );
}
