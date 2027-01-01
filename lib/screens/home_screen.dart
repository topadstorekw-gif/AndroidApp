import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/auth.dart';
import '../core/i18n.dart';
import '../core/inbox.dart';
import '../core/links.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/bottom_bar.dart';
import '../widgets/app_gate.dart';
import '../widgets/brands_mosaic.dart';
import '../widgets/brands_posters.dart';
import '../widgets/brands_wide.dart';
import '../widgets/bundle_box.dart';
import '../widgets/category_tabs.dart';
import '../widgets/category_strip.dart';
import '../widgets/category_tiles.dart';
import '../widgets/common.dart';
import '../widgets/deals_box.dart';
import '../widgets/home_slider.dart';
import '../widgets/product_stories.dart';
import '../widgets/product_week.dart';
import '../widgets/product_card.dart';
import '../widgets/product_styles.dart';
import '../widgets/product_views.dart';
import '../widgets/product_views_more.dart';
import '../widgets/ship_bar.dart';
import '../widgets/tiles.dart';
import '../widgets/voice_search.dart';
import 'brands_screen.dart';
import 'listing_screen.dart';
import 'notifications_screen.dart';
import 'search_screen.dart';

class HomeData {
  HomeData(this.home, this.brands);
  final Map<String, dynamic> home;
  final List<Brand> brands;
}

/// أقسام الرئيسية بترتيب «واجهة المتجر» (نفس الموقع):
/// - «منتج الأسبوع» في مكانه {type: week}: at = كم قسماً قبله (0 أو خادم قديم = لا يُضاف، ويبقى أول الصفحة تحت السلايدر)
/// - بلوكات «بطاقات الأقسام» المتتالية تُدمج في صف واحد، وشكل كل بلوك (style) يبقى على بطاقاته؛ «بطاقات عريضة» (tiles) و«شريط الأقسام» (strip*) بلوك مستقل
List<Map<String, dynamic>> homeBlocks(Map<String, dynamic> home, {required bool week}) {
  final sections = toList(home['sections']);
  final at = week ? toI(toMap(home['product_week'])['at']).clamp(0, sections.length) : 0;
  if (at > 0) sections.insert(at, {'type': 'week'});
  final blocks = <Map<String, dynamic>>[];
  for (final s in sections) {
    if (s['type'] != 'categories') {
      blocks.add(s);
      continue;
    }
    final cards = [
      for (final c in toList(s['cards'])) {...c, 'style': s['style']},
    ];
    final prev = blocks.lastOrNull;
    if (prev != null && prev['type'] == 'categories' && !_alone(prev['style']) && !_alone(s['style'])) {
      prev['cards'] = [...toList(prev['cards']), ...cards];
    } else {
      blocks.add({...s, 'cards': cards});
    }
  }
  return blocks;
}

bool _alone(Object? style) => style == 'tiles' || CategoryStrip.styles.contains(style);

/// مفتاح لكل قسم من نوعه ورقمه (وبدون رقم: تكراره): لو تغيّر الترتيب بعد التحديث تبقى معه حالته (مكان التمرير والتبويب المختار)
List<Key> homeKeys(List<Map<String, dynamic>> blocks) {
  final seen = <String, int>{};
  return [
    for (final s in blocks)
      () {
        final id = '${s['type']}-${s['id']}';
        return ValueKey('$id-${seen[id] = (seen[id] ?? 0) + 1}');
      }(),
  ];
}

/// الصفحة الرئيسية: نفس الأقسام المرتبة من لوحة التحكم
/// الرأس فاتح بتدرّج ناعم فيه ترحيب ومربع بحث كبسولة؛ عند النزول يطلع الترحيب مع الصفحة ويبقى البحث طافياً فوقها
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  /// كم نزلت الصفحة: الرأس وحده يسمعها ويتحرك معها نقطة بنقطة (بدون إعادة بناء الأقسام ولا تغيير مكانها)
  final _y = ValueNotifier<double>(0);

  Object? _madeFor;
  List<Widget> _made = const [];

  /// حركة دخول الأقسام لأول فتح فقط: بعدها القسم اللي توصله الشاشة يكون جاهزاً (كان يدخل باهتاً مع التمرير السريع)
  Timer? _settle;
  bool _settled = false;

  /// داخل قائمة الرئيسية: منه نعرف مكانها (القائمة بدون متحكم خاص حتى يبقى الضغط على شريط الساعة في الآيفون يرفعها)
  BuildContext? _list;

  @override
  void initState() {
    super.initState();
    homeTopRequests.addListener(_toTop);
  }

  /// ضغطتين على «الرئيسية»: ترتفع لأولها بنعومة. إذا كان العميل نازلاً كثيراً تبدأ من قريب حتى لا تمر على كل الأقسام
  void _toTop() {
    final list = _list;
    if (!mounted || list == null || !list.mounted) return;
    final p = Scrollable.maybeOf(list)?.position;
    if (p == null || p.pixels <= p.minScrollExtent) return;
    NavAutoHide.show();
    if (MediaQuery.disableAnimationsOf(context)) return p.jumpTo(p.minScrollExtent);
    final near = p.minScrollExtent + p.viewportDimension * 2;
    if (p.pixels > near) p.jumpTo(near);
    p.animateTo(p.minScrollExtent, duration: const Duration(milliseconds: 550), curve: Curves.easeOutCubic);
  }

  @override
  void dispose() {
    homeTopRequests.removeListener(_toTop);
    _settle?.cancel();
    _y.dispose();
    super.dispose();
  }

  bool _onScroll(Notification n) {
    // الثانية: مكان الصفحة تغيّر بدون سحب (رجوع لمكانها أو محتوى أقصر بعد التحديث)
    final m = switch (n) {
      ScrollNotification(depth: 0) => n.metrics,
      ScrollMetricsNotification(depth: 0) => n.metrics,
      _ => null,
    };
    if (m != null && m.axis == Axis.vertical) {
      _y.value = m.pixels;
      _list = switch (n) {
        ScrollNotification() => n.context,
        ScrollMetricsNotification() => n.context,
        _ => _list,
      };
    }
    return false;
  }

  static Map<String, dynamic> _brands = const {}; // آخر علامات وصلت

  static Future<HomeData> _load() async {
    // سحب الصفحة للتحديث يحدّث إعدادات المتجر أيضاً (شريط الشحن، شكل البطاقات…) بدون انتظارها
    refreshStoreLook();
    if (Inbox.instance.loaded) Inbox.instance.load(); // عدد الجرس
    final results = await Future.wait([
      Api.instance.get('home'),
      // فشل العلامات وحدها لا يوقف الرئيسية، ويبقى آخر ما وصل منها
      Api.instance.get('brands').then((r) => _brands = r).catchError((Object _) => _brands),
    ]);
    return HomeData(results[0], toList(results[1]['brands']).map(Brand.fromJson).toList());
  }

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.dark;
    final head = _HeadSize.of(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        body: Stack(
          children: [
            Positioned.fill(
              child: NotificationListener<Notification>(
                onNotification: _onScroll,
                child: AsyncLoader<HomeData>(
                  skeleton: true,
                  top: head.full,
                  load: _load,
                  builder: (context, data, reload) {
                    return RefreshIndicator(
                      color: AppColors.orange,
                      onRefresh: reload,
                      edgeOffset: head.full,
                      child: ListView(
                        scrollCacheExtent: const ScrollCacheExtent.pixels(
                          900,
                        ), // الأقسام اللي تحت تتحمل صورها قبل ما توصلها الشاشة
                        padding: EdgeInsets.only(top: head.full, bottom: 24 + MediaQuery.paddingOf(context).bottom),
                        children: _sections(context, data),
                      ),
                    );
                  },
                ),
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: _Header(y: _y, size: head),
            ),
          ],
        ),
      ),
    );
  }

  /// نفس القائمة ما دامت البيانات والألوان واللغة والخط كما هي: الكيبورد والشريط السفلي يغيّران المسافات
  /// حول الصفحة فقط، فلا تنبني الأقسام كلها من جديد (1.0.19). أي شيء تقرؤه الأقسام وقت بنائها لازم يكون في المفتاح.
  List<Widget> _sections(BuildContext context, HomeData data) {
    final key = (data, AppColors.dark, L.en, AppFont.style.value);
    if (key == _madeFor) return _made;
    _settle ??= Timer(const Duration(milliseconds: 800), () => _settled = true);
    _madeFor = key;
    return _made = _build(context, data);
  }

  List<Widget> _build(BuildContext context, HomeData data) {
    final hero = data.home['hero'] is Map ? Map<String, dynamic>.from(data.home['hero'] as Map) : null;
    final stories = ProductStories.maybe(data.home['stories']);
    final slider = HomeSlider.maybe(data.home['slider']);
    final rawWeek = data.home['product_week']; // «منتج الأسبوع» من اللوحة
    final weekCard = ProductWeekCard.maybe(rawWeek);
    // البطاقة العادية تقرأ منتجاتها وعدّادها مرة واحدة: بيانات جديدة = بطاقة جديدة (والصفراء تحدّث نفسها)
    final week = weekCard == null
        ? null
        : KeyedSubtree(key: ValueKey(weekCard is ProductWeekCard ? 'week $rawWeek' : 'week'), child: weekCard);
    final blocks = homeBlocks(data.home, week: week != null);
    final keys = homeKeys(blocks);
    final weekFirst = !blocks.any((s) => s['type'] == 'week');
    return [
      // ستوري المنتجات تحت البحث (لوحة التحكم ← التطبيق: تحكم وإحصاءات)
      if (stories != null) KeyedSubtree(key: const ValueKey('stories'), child: stories),
      // شريط الشحن (تشغيل/إيقاف من لوحة التحكم ← واجهة المتجر)
      ValueListenableBuilder<bool>(
        valueListenable: ShipBar.enabled,
        builder: (context, on, _) => on ? const ShipBar() : const SizedBox.shrink(),
      ),
      if (slider != null)
        Padding(key: const ValueKey('slider'), padding: const EdgeInsets.only(top: 10), child: slider),
      if (weekFirst) ?week,
      // الأقسام تظهر بحركة ناعمة من تحت
      for (final (i, s) in blocks.indexed)
        Reveal(
          key: keys[i],
          delay: 60 * i.clamp(0, 4),
          skip: () => _settled,
          child: s['type'] == 'week' ? week! : _section(context, s, hero, data.brands),
        ),
    ];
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
        if (CategoryStrip.styles.contains(s['style'])) {
          return CategoryStrip(
            style: toS(s['style']),
            cards: cards,
            head: toS(s['head']),
            grid: s['view'] == 'grid',
            box: toS(s['box']),
            rows: s['rows'] is num ? (s['rows'] as num).toInt() : 2,
          );
        }
        return CategoryCardsRow(
          cards: cards,
          tileBuilder: (it, lines) => _CardTile(item: it, lines: lines),
        );
      case 'products':
        final products = toList(s['products']).map(Product.fromJson).toList();
        if (products.isEmpty) return const SizedBox.shrink();
        final link = s['link'] as String?;
        // طريقة العرض (view، والخادم القديم layout) وشكل البطاقة (style): كلاهما من لوحة التحكم مثل الموقع
        final view = toS(s['view'] ?? s['layout']);
        final style = toS(s['style']);
        final cards = view.isEmpty || view == 'carousel' || view == 'grid'; // الشكل للصف والشبكة فقط
        final styled = cards && StyledProducts.has(style);
        final panel = cards ? psPanel(styled ? style : null) : viewPanel(view);
        // خلفية بيضاء لأقسام المنتجات (طلب المالك 0.11.21)، وبطاقات المنتجات بإطار رمادي
        return Container(
          decoration: panel.box,
          margin: const EdgeInsets.only(top: 14),
          padding: const EdgeInsets.only(bottom: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionHeader(
                title: toS(s['title']),
                onMore: link == null || link.isEmpty ? null : () => openLink(context, link),
                color: panel.title,
                moreColor: panel.more,
              ),
              if (styled)
                StyledProducts(style: style, grid: view == 'grid', products: products)
              else if (!cards)
                ProductViews(view: view, products: products)
              else if (view == 'grid')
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

/// مقاسات رأس الرئيسية: ثابتة ومحسوبة قبل الرسم حتى يبدأ المحتوى تحته بالضبط
class _HeadSize {
  const _HeadSize(this.safe, this.hello);

  factory _HeadSize.of(BuildContext context) {
    final ts = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: maxText);
    final text = ts.scale(16.5) * _Header.titleLine + ts.scale(12.5) * _Header.subLine;
    return _HeadSize(MediaQuery.paddingOf(context).top, math.max(38, text.ceilToDouble() + 1));
  }

  static const maxText = 1.3, gap = 10.0, box = 48.0, boxSmall = 44.0, end = 6.0;

  /// ارتفاع شريط الساعة، وارتفاع سطر الترحيب
  final double safe, hello;

  double get start => safe + 6;

  /// كم يطلع البحث قبل ما يثبت فوق
  double get travel => hello + gap;
  double get full => start + travel + box + end;
}

/// رأس الرئيسية: ترحيب شخصي بجانب الشعار ومربع بحث كبسولة. يتحرك مع الصفحة نفسها نقطة بنقطة:
/// الترحيب يطلع معها ويخف، والبحث يثبت فوق ويطفو لحاله فوق المنتجات (اعتمده المالك، 1.0.17)
class _Header extends StatelessWidget {
  const _Header({required this.y, required this.size});
  final ValueNotifier<double> y;
  final _HeadSize size;

  static const titleLine = 1.45, subLine = 1.35;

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
    final side = MediaQuery.paddingOf(context);
    final left = 14 + side.left, right = 14 + side.right;
    final back = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: dark ? [AppColors.card, AppColors.page] : const [Colors.white, Color(0xFFEEF0F2)],
        ),
      ),
    );
    final hello = RepaintBoundary(
      child: Row(
        children: [
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              boxShadow: const [BoxShadow(color: Color(0x1A000000), blurRadius: 8, offset: Offset(0, 2))],
            ),
            clipBehavior: Clip.antiAlias,
            child: Image.asset('assets/logo.png', width: 38, height: 38),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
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
                    height: titleLine,
                  ),
                ),
                Text(
                  tr('وش ودك تتسوق اليوم؟'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: AppColors.muted, height: subLine),
                ),
              ],
            ),
          ),
          const SizedBox(width: InboxBell.size + 8), // مكان الجرس
        ],
      ),
    );
    const bell = RepaintBoundary(child: InboxBell());
    final ltr = Directionality.of(context) == TextDirection.ltr;
    final search = _SearchBox(onTap: () => openSearch(context));
    final page = AppColors.page;
    final veil = size.start + _HeadSize.boxSmall + _HeadSize.end;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: _HeadSize.maxText,
      child: SizedBox(
        height: size.full,
        child: AnimatedBuilder(
          animation: y,
          builder: (context, _) {
            final down = math.max(0.0, y.value);
            final up = math.min(down, size.travel), t = up / size.travel;
            return Stack(
              children: [
                // خلفية الرأس تطلع مع الصفحة، فلا يبقى شريط أبيض خلف البحث (طلب المالك)
                if (down < size.full)
                  Positioned(
                    top: -down,
                    left: 0,
                    right: 0,
                    height: size.full,
                    child: IgnorePointer(child: back),
                  ),
                // خلف الساعة لون الصفحة، ويتلاشى خلف مربع البحث
                if (t > 0)
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: veil,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            stops: [0, size.safe / veil, 1],
                            colors: [
                              page.withValues(alpha: t),
                              page.withValues(alpha: t),
                              page.withValues(alpha: 0),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                if (t < 1)
                  Positioned(
                    top: size.start - up,
                    left: left,
                    right: right,
                    height: size.hello,
                    child: IgnorePointer(
                      child: Opacity(opacity: (1 - t * 1.5).clamp(0, 1), child: hello),
                    ),
                  ),
                // جرس الإشعارات يسار الترحيب (يمين بالإنجليزي)، ويختفي معه
                if (t < .6)
                  PositionedDirectional(
                    top: size.start - up + (size.hello - InboxBell.size) / 2,
                    end: ltr ? right : left,
                    child: Opacity(opacity: (1 - t * 1.5).clamp(0, 1), child: bell),
                  ),
                Positioned(
                  top: size.start + size.travel - up,
                  left: left,
                  right: right,
                  height: _HeadSize.box - (_HeadSize.box - _HeadSize.boxSmall) * t,
                  child: search,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// مربع البحث «الناعم»: بدون خط واضح، يحدده ظل خفيف (اختيار المالك)
class _SearchBox extends StatelessWidget {
  const _SearchBox({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.dark;
    final ink = dark ? const Color(0xFFE8EAED) : const Color(0xFF0F1111);
    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: const StadiumBorder(),
        shadows: [
          BoxShadow(color: Color(dark ? 0x66000000 : 0x120F1111), blurRadius: 3, offset: const Offset(0, 1)),
          BoxShadow(color: Color(dark ? 0x66000000 : 0x1F0F1111), blurRadius: 20, offset: const Offset(0, 6)),
        ],
      ),
      child: Material(
        color: AppColors.card,
        shape: StadiumBorder(side: BorderSide(color: Color(dark ? 0x1FFFFFFF : 0x120F1111))),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Row(
            children: [
              const SizedBox(width: 15),
              Icon(Icons.search_rounded, color: ink, size: 24),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  tr('ابحث في ملك المستقبل'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: dark ? AppColors.muted : const Color(0xFF565959), fontSize: 15.5),
                ),
              ),
              // البحث الصوتي 🎤
              VoiceSearchButton(
                color: ink,
                onText: (t) => openSearch(context, query: t),
              ),
              const SizedBox(width: 4),
            ],
          ),
        ),
      ),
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
                image: photoOf(Api.img(image)), // محفوظة في الجهاز مثل باقي الصور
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
  const _CardTile({required this.item, required this.lines});
  final Map<String, dynamic> item;
  final int lines;

  @override
  Widget build(BuildContext context) {
    // الاسم بارتفاع أسطر صفه وفي الوسط، حتى تبقى الصفوف متوازنة لو اسم طويل التف (0.11.37)
    const fs = 12.5, lh = 1.3;
    final nameH = MediaQuery.textScalerOf(context).scale(fs) * lh * lines + 2;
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
              maxLines: lines,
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
