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
import 'listing_screen.dart';
import 'categories_screen.dart';
import 'search_screen.dart';
import 'track_screen.dart';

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
      // الشريط العلوي بأسلوب أمازون: كحلي، شعار + بحث بارز بزر برتقالي، ثم شريط التنقل السريع وشريط التوصيل
      appBar: AppBar(
        toolbarHeight: 60,
        titleSpacing: 10,
        flexibleSpace: const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF131921), Color(0xFF232F3E)],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
        ),
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Image.asset('assets/logo.png', width: 34, height: 34),
            ),
            const SizedBox(width: 8),
            Expanded(child: _SearchBox(onTap: () => openSearch(context))),
          ],
        ),
        bottom: const PreferredSize(preferredSize: Size.fromHeight(72), child: _NavStrips()),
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
                // البانر وفوقه أول صف من بطاقات الأقسام (مثل واجهة أمازون)
                if (slider != null && blocks.isNotEmpty && blocks.first['type'] == 'categories')
                  Stack(
                    children: [
                      slider,
                      Padding(
                        padding: EdgeInsets.only(top: MediaQuery.sizeOf(context).width / 2 - 34),
                        child: _section(context, blocks.first, hero, data.brands),
                      ),
                    ],
                  )
                else
                  ?slider,
                for (final s
                    in (slider != null && blocks.isNotEmpty && blocks.first['type'] == 'categories'
                        ? blocks.skip(1)
                        : blocks))
                  _section(context, s, hero, data.brands),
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
        // كل قسم منتجات في شريط أبيض بعرض الشاشة (مثل أمازون)
        return Container(
          color: AppColors.card,
          margin: const EdgeInsets.only(top: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionHeader(
                title: toS(s['title']),
                onMore: link == null || link.isEmpty ? null : () => openLink(context, link),
              ),
              if (s['layout'] == 'grid')
                ProductGrid(products: products, shrink: true)
              else
                ProductStrip(products: products),
            ],
          ),
        );
      case 'brands':
        final list = brands.where((b) => b.logo.isNotEmpty).toList();
        if (list.isEmpty) return const SizedBox.shrink();
        // العلامات على خلفية بيضاء (الشكل القديم، اختيار المالك)
        return Container(
          color: AppColors.card,
          margin: const EdgeInsets.only(top: 10),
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
    color: Colors.white,
    borderRadius: BorderRadius.circular(8),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: SizedBox(
        height: 44,
        child: Row(
          children: [
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                tr('ابحث في توباد'),
                style: const TextStyle(color: Color(0xFF6F7373), fontSize: 15, fontWeight: FontWeight.w400),
              ),
            ),
            VoiceSearchButton(
              color: const Color(0xFF565959),
              onText: (t) => openSearch(context, query: t),
            ),
            // زر البحث البرتقالي (أمازون)
            Container(
              width: 50,
              height: 44,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFFFEBD69), Color(0xFFF3A847)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
              child: const Icon(Icons.search_rounded, color: Color(0xFF0F1111), size: 26),
            ),
          ],
        ),
      ),
    ),
  );
}

/// شريط التنقل السريع (☰ الكل، عروض اليوم، أقسام المتجر، العلامات) ثم شريط «التوصيل إلى الكويت» و«تتبع طلبك»
class _NavStrips extends StatefulWidget {
  const _NavStrips();

  @override
  State<_NavStrips> createState() => _NavStripsState();
}

class _NavStripsState extends State<_NavStrips> {
  List<Category> _cats = [];

  @override
  void initState() {
    super.initState();
    Api.instance
        .get('categories')
        .then((r) {
          if (mounted) setState(() => _cats = toList(r['categories']).map(Category.fromJson).toList());
        })
        .catchError((Object _) {});
  }

  @override
  Widget build(BuildContext context) {
    void push(Widget page) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    Widget link(String label, VoidCallback onTap, {IconData? icon, bool bold = false}) => InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[Icon(icon, size: 19, color: Colors.white), const SizedBox(width: 4)],
            Text(
              label,
              style: TextStyle(
                color: Colors.white,
                fontSize: 13.5,
                fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                height: 1.2,
              ),
            ),
          ],
        ),
      ),
    );
    return Column(
      children: [
        Container(
          height: 38,
          color: const Color(0xFF232F3E),
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            children: [
              link(tr('الكل'), () => push(const CategoriesScreen()), icon: Icons.menu_rounded, bold: true),
              link(tr('عروض اليوم'), () => openListing(context, ListingKind.deals, '')),
              for (final c in _cats.take(8))
                link(c.name, () => openListing(context, ListingKind.category, c.slug, title: c.name)),
              link(tr('العلامات التجارية'), () => push(const BrandsScreen())),
            ],
          ),
        ),
        Container(
          height: 34,
          color: const Color(0xFF37475A),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              const Icon(Icons.location_on_outlined, color: Colors.white, size: 19),
              const SizedBox(width: 6),
              Text(tr('التوصيل إلى '), style: const TextStyle(color: Colors.white, fontSize: 13)),
              Text(
                tr('الكويت'),
                style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              InkWell(
                onTap: () => push(const TrackOrderScreen()),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      const Icon(Icons.local_shipping_outlined, color: Color(0xFFFEBD69), size: 17),
                      const SizedBox(width: 5),
                      Text(
                        tr('تتبع طلبك'),
                        style: const TextStyle(color: Color(0xFFFEBD69), fontSize: 12.5, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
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
            decoration: BoxDecoration(color: const Color(0xFFF3F4F4), borderRadius: BorderRadius.circular(6)),
            padding: const EdgeInsets.all(8),
            child: NetImage(toS(item['image'])),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          toS(item['name']),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12, height: 1.35, fontWeight: FontWeight.w500),
        ),
      ],
    ),
  );
}
