import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/auth.dart';
import '../core/i18n.dart';
import '../core/links.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/brands_mosaic.dart';
import '../widgets/brands_posters.dart';
import '../widgets/brands_wide.dart';
import '../widgets/bundle_box.dart';
import '../widgets/category_tabs.dart';
import '../widgets/category_tiles.dart';
import '../widgets/common.dart';
import '../widgets/deals_box.dart';
import '../widgets/home_slider.dart';
import '../widgets/product_week.dart';
import '../widgets/product_card.dart';
import '../widgets/ship_bar.dart';
import '../widgets/tiles.dart';
import '../widgets/voice_search.dart';
import 'brands_screen.dart';
import 'listing_screen.dart';
import 'search_screen.dart';

class HomeData {
  HomeData(this.home, this.brands);
  final Map<String, dynamic> home;
  final List<Brand> brands;
}

/// الصفحة الرئيسية: نفس الأقسام المرتبة من لوحة التحكم
/// الرأس فاتح بتدرّج ناعم فيه ترحيب ومربع بحث كبسولة؛ عند النزول يختفي الترحيب ويبقى البحث فقط
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _collapsed = false;

  static Future<HomeData> _load() async {
    final results = await Future.wait([Api.instance.get('home'), Api.instance.get('brands')]);
    return HomeData(results[0], toList(results[1]['brands']).map(Brand.fromJson).toList());
  }

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        body: Column(
          children: [
            _Header(collapsed: _collapsed),
            Expanded(
              child: NotificationListener<ScrollNotification>(
                onNotification: (n) {
                  if (n.depth == 0 && n.metrics.axis == Axis.vertical) {
                    final c = n.metrics.pixels > 24;
                    if (c != _collapsed) setState(() => _collapsed = c);
                  }
                  return false;
                },
                child: AsyncLoader<HomeData>(
                  skeleton: true,
                  load: _load,
                  builder: (context, data, reload) {
                    final sections = toList(data.home['sections']);
                    final hero = data.home['hero'] is Map ? Map<String, dynamic>.from(data.home['hero'] as Map) : null;
                    final slider = HomeSlider.maybe(data.home['slider']);
                    final week = ProductWeekCard.maybe(data.home['product_week']); // «منتج الأسبوع» من اللوحة
                    // بلوكات «بطاقات الأقسام» المتتالية تُدمج في صف واحد (مثل الموقع)
                    final blocks = <Map<String, dynamic>>[];
                    for (final s in sections) {
                      final prev = blocks.isEmpty ? null : blocks.last;
                      // «بطاقات عريضة» (style tiles) بلوك مستقل لا يُدمج مع غيره (مثل الموقع)
                      if (s['type'] == 'categories' &&
                          s['style'] != 'tiles' &&
                          prev != null &&
                          prev['type'] == 'categories' &&
                          prev['style'] != 'tiles') {
                        prev['cards'] = [...toList(prev['cards']), ...toList(s['cards'])];
                      } else {
                        blocks.add(s['type'] == 'categories' ? {...s, 'cards': toList(s['cards'])} : s);
                      }
                    }
                    var n = 0;
                    return RefreshIndicator(
                      color: AppColors.orange,
                      onRefresh: reload,
                      child: ListView(
                        scrollCacheExtent: const ScrollCacheExtent.pixels(
                          900,
                        ), // الأقسام اللي تحت تتحمل صورها قبل ما توصلها الشاشة
                        padding: EdgeInsets.only(bottom: 24 + MediaQuery.paddingOf(context).bottom),
                        children: [
                          // شريط الشحن (تشغيل/إيقاف من لوحة التحكم ← واجهة المتجر)
                          ValueListenableBuilder<bool>(
                            valueListenable: ShipBar.enabled,
                            builder: (context, on, _) => on ? const ShipBar() : const SizedBox.shrink(),
                          ),
                          if (slider != null) ...[const SizedBox(height: 10), slider],
                          ?week,
                          // الأقسام تظهر بحركة ناعمة من تحت
                          for (final s in blocks)
                            Reveal(delay: 60 * (n++).clamp(0, 4), child: _section(context, s, hero, data.brands)),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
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
        if (s['style'] == 'tiles') return CategoryTiles(cards: cards);
        return CategoryCardsRow(
          cards: cards,
          tileBuilder: (it) => _CardTile(item: it),
        );
      case 'products':
        final products = toList(s['products']).map(Product.fromJson).toList();
        if (products.isEmpty) return const SizedBox.shrink();
        final link = s['link'] as String?;
        // خلفية بيضاء لأقسام المنتجات (طلب المالك 0.11.21)، وبطاقات المنتجات بإطار رمادي
        return Container(
          color: AppColors.card,
          margin: const EdgeInsets.only(top: 14),
          padding: const EdgeInsets.only(bottom: 14),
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
      case 'deals':
        // بوكس العروض (من لوحة التحكم ← واجهة المتجر)
        return DealsBox(section: s);
      case 'bundle':
        // «كمّل جهازك»: جهاز وكمالياته
        return BundleBox(section: s);
      case 'tabs':
        // منتجات الأقسام بتبويبات (المفتاح برقم القسم: التبويب المختار ما ينتقل لقسم ثاني لو تغيّر الترتيب)
        return CategoryTabs(key: ValueKey('tabs-${s['id']}'), section: s);
      case 'brands':
        // المحددة من لوحة التحكم ← واجهة المتجر ← العلامات التجارية، بترتيبها (الخادم القديم: أول 8)
        final withLogo = brands.where((b) => b.logo.isNotEmpty);
        final list = (brands.any((b) => b.home != null) ? withLogo.where((b) => b.home ?? false) : withLogo.take(8))
            .toList();
        if (list.isEmpty) return const SizedBox.shrink();
        final title = toS(s['title']).isEmpty ? tr('العلامات التجارية') : toS(s['title']);
        void more() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BrandsScreen()));
        void open(Brand b) => openListing(context, ListingKind.brand, b.slug);
        // شكل القسم من لوحة التحكم (نفس شكل الموقع)؛ غير معروف أو خادم قديم = الشكل الحالي
        switch (s['style']) {
          case 'posters':
            return BrandsPosters(title: title, brands: list, onMore: more, onTap: open);
          case 'mosaic':
            return BrandsMosaic(title: title, brands: list, onMore: more, onTap: open);
          case 'wide':
            return BrandsWide(title: title, brands: list, onMore: more, onTap: open);
        }
        // العلامات على خلفية بيضاء (الشكل القديم، اختيار المالك)
        return Container(
          color: AppColors.card,
          margin: const EdgeInsets.only(top: 14),
          padding: const EdgeInsets.only(bottom: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionHeader(title: title, onMore: more),
              FourGrid(
                aspect: 0.8,
                children: [for (final b in list) BrandGridTile(brand: b, onTap: () => open(b))],
              ),
            ],
          ),
        );
    }
    return const SizedBox.shrink();
  }
}

/// رأس الرئيسية: تدرّج من الأبيض إلى الرمادي الفاتح، ترحيب شخصي بجانب الشعار، ومربع بحث كبسولة بظل خفيف
class _Header extends StatelessWidget {
  const _Header({required this.collapsed});
  final bool collapsed;

  String _greeting(Customer? c) {
    final h = DateTime.now().hour;
    final first = (c?.name ?? '').trim().split(RegExp(r'\s+')).first;
    if (first.isEmpty) return tr('أهلاً بك في ملك المستقبل 👋');
    return h >= 4 && h < 12 ? tr('صباح الخير يا {0} 👋', [first]) : tr('مساء الخير يا {0} 👋', [first]);
  }

  @override
  Widget build(BuildContext context) {
    final customer = context.select<Auth, Customer?>((a) => a.customer);
    final dark = AppColors.dark;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: dark ? [AppColors.card, AppColors.page] : const [Colors.white, Color(0xFFEEF0F2)],
        ),
        boxShadow: collapsed ? const [BoxShadow(color: Color(0x14000000), blurRadius: 10, offset: Offset(0, 3))] : null,
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AnimatedSize(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 200),
                  opacity: collapsed ? 0 : 1,
                  child: collapsed
                      ? const SizedBox(width: double.infinity)
                      : Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            children: [
                              Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(10),
                                  boxShadow: const [
                                    BoxShadow(color: Color(0x1A000000), blurRadius: 8, offset: Offset(0, 2)),
                                  ],
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: Image.asset('assets/logo.png', width: 38, height: 38),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _greeting(customer),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 16.5,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.text,
                                      ),
                                    ),
                                    Text(
                                      tr('وش ودك تتسوق اليوم؟'),
                                      maxLines: 1,
                                      style: TextStyle(fontSize: 12.5, color: AppColors.muted, height: 1.3),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                ),
              ),
              _SearchBox(onTap: () => openSearch(context)),
            ],
          ),
        ),
      ),
    );
  }
}

class _SearchBox extends StatelessWidget {
  const _SearchBox({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(26),
      boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 12, offset: Offset(0, 4))],
    ),
    child: Material(
      color: AppColors.card,
      shape: StadiumBorder(side: BorderSide(color: AppColors.dark ? AppColors.border : const Color(0xFFE6E8EB))),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: SizedBox(
          height: 46,
          child: Row(
            children: [
              const SizedBox(width: 16),
              Icon(Icons.search_rounded, color: AppColors.muted, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(tr('ابحث عن منتج…'), style: TextStyle(color: AppColors.muted, fontSize: 15)),
              ),
              // البحث الصوتي 🎤
              VoiceSearchButton(
                color: AppColors.icon,
                onText: (t) => openSearch(context, query: t),
              ),
              const SizedBox(width: 4),
            ],
          ),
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
  Widget build(BuildContext context) {
    // الاسم بارتفاع ثابت سطرين وفي الوسط، حتى تبقى الصفوف متوازنة لو اسم طويل التف (0.11.37)
    const fs = 12.5, lh = 1.3;
    final nameH = MediaQuery.textScalerOf(context).scale(fs) * lh * 2 + 2;
    return InkWell(
      onTap: () => openLink(context, toS(item['link'])),
      borderRadius: BorderRadius.circular(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white, // صور الأقسام على أبيض حتى في الليلي
                border: Border.all(color: AppColors.dark ? Colors.transparent : const Color(0xFFECEEF0)),
                borderRadius: BorderRadius.circular(14),
              ),
              padding: const EdgeInsets.all(8),
              child: ClipRRect(borderRadius: BorderRadius.circular(8), child: NetImage(toS(item['image']))),
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: nameH,
            child: Text(
              toS(item['name']),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: fs, height: lh, fontWeight: FontWeight.w700, color: AppColors.text),
            ),
          ),
        ],
      ),
    );
  }
}
