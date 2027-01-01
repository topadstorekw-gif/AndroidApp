import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/api.dart';
import '../core/auth.dart';
import '../core/cart.dart';
import '../core/config.dart';
import '../core/i18n.dart';
import '../core/library.dart';
import '../core/links.dart';
import '../core/models.dart';
import '../core/push.dart';
import '../core/store_settings.dart';
import '../core/theme.dart';
import '../widgets/card_designs.dart';
import '../widgets/bottom_bar.dart';
import '../widgets/brand_card.dart';
import '../widgets/cart_popup.dart';
import '../widgets/common.dart';
import '../widgets/favorite_button.dart';
import '../widgets/fly_to_cart.dart';
import '../widgets/image_viewer.dart';
import '../widgets/option_cards.dart';
import '../widgets/forms.dart';
import '../widgets/product_card.dart';
import '../widgets/product_icons.dart';
import '../widgets/product_styles.dart';
import '../widgets/questions.dart';
import '../widgets/reviews.dart';
import '../widgets/spec_table.dart';
import '../widgets/super_product.dart';
import '../widgets/warranty.dart';
import 'cart_screen.dart';
import 'listing_screen.dart';

part 'product_designs.dart';

void openProduct(BuildContext context, String slug, {Product? preview, bool writeReview = false, Object? heroTag}) {
  if (slug.isEmpty) return;
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => ProductScreen(slug: slug, preview: preview, writeReview: writeReview, heroTag: heroTag),
    ),
  );
}

/// الجوال بالعرض: الارتفاع قليل، فأزرار الشراء أنحف حتى يبان المحتوى
bool _shortScreen(BuildContext context) {
  final s = MediaQuery.sizeOf(context);
  return s.height < 500 && s.width > s.height;
}

const _slimButton = 40.0;

class ProductScreen extends StatefulWidget {
  const ProductScreen({super.key, required this.slug, this.preview, this.writeReview = false, this.heroTag});

  final String slug;
  final Product? preview;

  /// صورة البطاقة تنتقل لأول صورة في المعرض (Hero)
  final Object? heroTag;

  /// قادم من «قيّم المنتج» في طلباتي
  final bool writeReview;

  @override
  State<ProductScreen> createState() => _ProductScreenState();
}

class _ProductScreenState extends State<ProductScreen> with SingleTickerProviderStateMixin {
  ProductDetail? _p;
  List<Map<String, dynamic>> _blocks = [];
  String? _error;
  int _qty = 1;
  // الصورة الحالية والشريط العلوي يسمعهما الجزء اللي يتغيّر فقط، حتى لا تنبني الصفحة كلها أثناء السحب (1.0.19)
  final _imageAt = ValueNotifier<int>(0);
  int get _image => _imageAt.value;
  set _image(int i) => _imageAt.value = i;

  /// نسبة عرض/ارتفاع الصورة الأولى: المعرض يأخذ شكل الصورة بدل مربع ثابت (حتى لا يبقى فراغ أبيض)
  double _ratio = 1;
  final _reviewsKey = GlobalKey();
  double? _rateAvg;
  int? _rateCount;
  bool _scrolled = false;
  final _compactOn = ValueNotifier<bool>(false); // بعد النزول تحت الصورة: اسم المنتج وسعره في الشريط العلوي
  set _compact(bool v) => _compactOn.value = v;

  /// «أضف للسلة»: الزر يهتز والمنتج يطير لأيقونة السلة أعلى الصفحة
  final _addKey = GlobalKey();
  final _cartKey = GlobalKey();
  late final _shake = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));
  // المعرض + شريط الصور المصغّرة تحته (0.11.43)
  final _pages = PageController();
  final _thumbs = ScrollController();
  static const _thumbSize = 58.0, _thumbGap = 8.0;

  // الأشكال 1–3 (product_designs.dart)
  final _addInline = GlobalKey(); // «أضف للسلة» داخل البطاقة (الشكل 3)
  final _inlineBuy = GlobalKey();
  final _pdAnchor = GlobalKey(); // مكان التقييمات
  bool _inlineSeen = true;
  String _tab = 'desc';
  final _open = {'desc', 'specs'};
  bool _asks = false; // قسم الأسئلة مفعّل
  int _askCount = 0;

  void _update(VoidCallback fn) => setState(fn);

  // الصور والقائمة تبقى مكانها عند لف الجهاز، وتبدأ من جديد عند تغيير الشكل
  GlobalKey _pagerKey = GlobalKey(), _listKey = GlobalKey();

  void _styleChanged() {
    if (!mounted) return;
    setState(() {
      _pagerKey = GlobalKey();
      _listKey = GlobalKey();
      _image = 0;
      _compact = false;
      _inlineSeen = true;
    });
  }

  /// ينزل لبداية قسم التقييمات تحت الشريط العلوي مباشرة (الأشكال 1–3)
  void _scrollToAnchor() {
    final c = mounted ? _pdAnchor.currentContext : null;
    final box = c?.findRenderObject();
    if (c == null || box == null || !box.attached) return;
    final pos = Scrollable.of(c).position;
    final under = ProductDesigns.style.value == 1 && !_pdWide(context)
        ? MediaQuery.viewPaddingOf(context).top + _PdBar.height
        : 0;
    final to = RenderAbstractViewport.of(box).getOffsetToReveal(box, 0).offset - under - 10;
    pos.animateTo(
      to.clamp(pos.minScrollExtent, pos.maxScrollExtent),
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    ProductDesigns.style.removeListener(_styleChanged);
    BrandDesigns.style.removeListener(_brandChanged);
    _shake.dispose();
    _imageAt.dispose();
    _compactOn.dispose();
    _pages.dispose();
    _thumbs.dispose();
    super.dispose();
  }

  /// يبقي المصغّرة النشطة في وسط الشريط
  void _showThumb(int i) {
    if (!_thumbs.hasClients) return;
    final pos = _thumbs.position;
    final v3 = ProductDesigns.style.value == 3;
    final size = v3 ? _thumb3 : _thumbSize;
    final target = (v3 ? 0 : 12) + i * (size + _thumbGap) - (pos.viewportDimension - size) / 2;
    _thumbs.animateTo(
      target.clamp(0.0, pos.maxScrollExtent),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  /// رقم واتساب المتجر (settings/public.whatsapp) لزر «اسأل عن المنتج»
  String? _whatsapp = toS(StoreSettings.cached?['whatsapp']).isEmpty ? null : toS(StoreSettings.cached?['whatsapp']);

  void _toReviews() {
    final style = ProductDesigns.style.value;
    if (style > 0) {
      if (!mounted) return;
      final opening = !_open.contains('reviews');
      // الأشكال 1–3: نفتح قسم/تبويب التقييمات ثم ننزل له (تحت الشريط العلوي)
      setState(() {
        _tab = 'reviews';
        _open.add('reviews');
      });
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToAnchor());
      // قسم «التقييمات» يفتح بحركة: نضبط المكان بعد ما يكتمل طوله
      if (opening && style == 1) Future.delayed(const Duration(milliseconds: 300), _scrollToAnchor);
      return;
    }
    final c = _reviewsKey.currentContext;
    if (c != null) Scrollable.ensureVisible(c, duration: const Duration(milliseconds: 400), curve: Curves.easeOutCubic);
  }

  @override
  void initState() {
    super.initState();
    ProductDesigns.style.addListener(_styleChanged);
    BrandDesigns.style.addListener(_brandChanged);
    _load();
  }

  /// الأشكال 1–3: البطاقة تأخذ مكان الشعار الصغير. الأساسي تبني فيه البطاقة نفسها فقط
  void _brandChanged() {
    if (mounted && ProductDesigns.style.value != 0) setState(() {});
  }

  void _retry() {
    setState(() => _error = null);
    _load();
  }

  Future<void> _load() async {
    final shown = _p != null;
    try {
      final d = await Api.instance.get('products/${Uri.encodeComponent(widget.slug)}');
      var p = ProductDetail.fromJson(Map<String, dynamic>.from(d['product'] as Map));
      if (!mounted) return;
      // سحب الصفحة للتحديث: يبقى الخيار الذي اختاره العميل؛ وأول مرة: اللون الذي اختاره من البطاقة
      final chosen = _p?.options?.current.id ?? widget.preview?.pick;
      if (chosen != null) p = p.choose(chosen);
      setState(() {
        _p = p;
        _qty = _fitQty(p);
        _error = null;
      });
      context.read<Library>().viewed(p.toProduct()); // «شاهدتها مؤخراً»
      _measure(p.images.isEmpty ? '' : p.images.first);
      _preloadNear(p.images, _image);
      StoreSettings.get()
          .then((st) {
            final w = toS(st['whatsapp']);
            if (mounted && w != (_whatsapp ?? '')) setState(() => _whatsapp = w.isEmpty ? null : w);
          })
          .catchError((_) {});
      try {
        final b = await Api.instance.get('products/${p.id}/blocks');
        if (mounted) setState(() => _blocks = toList(b['blocks']));
      } catch (_) {}
    } catch (e) {
      if (!mounted) return;
      // فشل سحب الصفحة للتحديث: المنتج يبقى كما هو، والعميل يعرف إنه ما تحدّث
      if (shown) return toast(context, e.toString());
      setState(() => _error = e.toString());
    }
  }

  int _fitQty(ProductDetail p) => _qty.clamp(1, p.isPreorder ? 10 : p.stock.clamp(1, 99));

  /// اختيار لون أو رام: الصور والسعر والتوفر والرمز تتغير في مكانها، والمعرض يبدأ من أول صورة للخيار
  void _choose(OptionVariant v) {
    final p = _p;
    if (p == null || p.options?.current.id == v.id) return;
    HapticFeedback.selectionClick();
    final next = p.choose(v.id);
    final same = next.images.join('|') == p.images.join('|');
    setState(() {
      _p = next;
      _qty = _fitQty(next);
      if (!same) _image = 0;
    });
    if (same) return;
    if (_pages.hasClients) _pages.jumpToPage(0);
    if (_thumbs.hasClients) _thumbs.jumpTo(0);
    _preloadNear(next.images, 0);
  }

  Widget _options(ProductDetail p, {double bleed = 0}) => OptionCards(product: p, onPick: _choose, bleed: bleed);

  void _measure(String path) {
    final url = Api.img(path);
    if (url.isEmpty) return;
    // نسخة البطاقة إذا جاهزة: نفس الشكل، ونعرفه من أول لحظة
    final size = photoReady(url, NetImage.card) ? NetImage.card : null;
    final stream = photoOf(url, size).resolve(ImageConfiguration.empty);
    late final ImageStreamListener l;
    l = ImageStreamListener((info, _) {
      final r = (info.image.width / info.image.height).clamp(0.8, 1.8).toDouble();
      stream.removeListener(l);
      info.dispose(); // النسخة هذي لنا: بدونها تبقى الصورة الكبيرة في الذاكرة
      if (mounted && r != _ratio) setState(() => _ratio = r);
    }, onError: (_, _) => stream.removeListener(l));
    stream.addListener(l);
  }

  @override
  Widget build(BuildContext context) {
    final style = ProductDesigns.style.value;
    if (style > 0) return _pdScaffold(context, style); // الأشكال 1–3 من لوحة التحكم
    final p = _p;
    return Scaffold(
      backgroundColor: AppColors.card,
      // المحتوى يمر خلف أزرار الشراء والشريط السفلي العائمين: بدون مستطيل رمادي/أبيض تحتهما (0.11.42)
      extendBody: true,
      appBar: AppBar(
        titleSpacing: 0,
        title: p == null
            ? null
            : ValueListenableBuilder<bool>(
                valueListenable: _compactOn,
                builder: (_, compact, _) => AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  transitionBuilder: (c, a) => FadeTransition(
                    opacity: a,
                    child: SlideTransition(
                      position: Tween(begin: const Offset(0, 0.4), end: Offset.zero).animate(a),
                      child: c,
                    ),
                  ),
                  child: !compact
                      ? const SizedBox.shrink()
                      : Row(
                          key: const ValueKey('bar'),
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                color: Colors.white,
                                width: 36,
                                height: 36,
                                child: p.images.isEmpty ? null : NetImage(p.images.first, width: 36, height: 36),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    p.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                                  ),
                                  Text(
                                    kwd(p.price),
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.dark ? AppColors.accent : AppColors.text,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                ),
              ),
        actions: [
          if (p != null)
            Builder(
              builder: (ctx) => IconButton(
                tooltip: tr('مشاركة المنتج'),
                icon: const Icon(Icons.share_outlined),
                onPressed: () => shareProduct(ctx, p.toProduct()),
              ),
            ),
          KeyedSubtree(
            key: _cartKey,
            child: const CartBump(child: CartAction()),
          ),
        ],
      ),
      body: p == null
          ? (_error == null
                ? (widget.preview != null ? _loadingPreview(widget.preview!) : const LoadingView())
                : ErrorView(message: _error!, onRetry: _retry))
          : NotificationListener<ScrollNotification>(
              onNotification: (n) {
                NavAutoHide.onScroll(n); // الشريط السفلي يختفي أثناء النزول (0.11.56)
                if (n.depth == 0) {
                  final c = n.metrics.pixels > _galleryHeight() * 0.85;
                  _compact = c;
                }
                return false;
              },
              child: _BarGap(
                child: RefreshIndicator(color: AppColors.orange, onRefresh: _load, child: _content(p)),
              ),
            ),
      // أزرار الشراء فوق الشريط السفلي (الشريط يبقى ظاهراً في صفحة المنتج — طلب المالك)
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (p != null)
            // لما ينزل الشريط السفلي (0.11.56) تنزل أزرار الشراء مكانه وتبتعد عن حافة الجوال السفلية
            ValueListenableBuilder<bool>(
              valueListenable: NavAutoHide.hidden,
              builder: (context, hidden, child) => AnimatedPadding(
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                padding: EdgeInsets.only(bottom: hidden ? MediaQuery.paddingOf(context).bottom + 8 : 0),
                child: child,
              ),
              child: _bottomBar(p),
            ),
          const ShellNavBar(collapse: true),
        ],
      ),
    );
  }

  Widget _content(ProductDetail p) {
    // مسافة الشريط السفلي آخر القائمة (_BarSpace)
    return Builder(
      builder: (context) {
        final two = _twoColumns(context);
        final gallery = KeyedSubtree(key: _pagerKey, child: _gallery(p)); // نفس المعرض وصورته عند لف الجهاز
        return ListView(
          padding: EdgeInsets.zero,
          // كل الأقسام تُبنى مسبقاً حتى يعمل الانتقال للتقييمات من النجوم أعلى الصفحة
          scrollCacheExtent: const ScrollCacheExtent.pixels(50000),
          children: [
            if (two) _columns(context, gallery, _info(p, two: true)) else _page(context, gallery),
            // نفس عدد العناصر في الشكلين: ما تحتها (التقييمات والأسئلة) يبقى كما هو عند لف الجهاز
            if (two)
              const SizedBox.shrink()
            else
              _page(context, Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 0), child: _info(p))),
            for (final w in _sections(p)) _page(context, w),
            const _BarSpace(),
          ],
        );
      },
    );
  }

  /// آيباد بالعرض: الصورة في جهة والاسم والسعر والخيارات في الجهة الثانية (مثل الأشكال 1–3)
  static bool _twoColumns(BuildContext context) {
    final s = MediaQuery.sizeOf(context);
    return s.width >= 1000 && s.width > s.height;
  }

  static double _colSide(BuildContext context) => wideSide(context, 1120, 20);
  static const _colGap = 24.0;
  static double _colWidth(BuildContext context) =>
      (MediaQuery.sizeOf(context).width - 2 * _colSide(context) - _colGap) / 2;

  Widget _columns(BuildContext context, Widget gallery, Widget info) => Padding(
    padding: EdgeInsets.fromLTRB(_colSide(context), 14, _colSide(context), 0),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: gallery),
        const SizedBox(width: _colGap),
        Expanded(child: info),
      ],
    ),
  );

  /// الآيباد: الصفحة بعرض 820 في الوسط (على الجوال كما هي)
  Widget _page(BuildContext context, Widget child) => Padding(
    padding: EdgeInsets.symmetric(horizontal: wideSide(context, 820)),
    child: child,
  );

  /// الاسم والسعر والتوفر والخيارات والمزايا والكمية
  Widget _info(ProductDetail p, {bool two = false}) {
    final hasBrand = p.brandName != null && p.brandName!.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (hasBrand && !two) BrandCard(product: p),
        Text(p.name, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, height: 1.45)),
        if (p.nameEn.isNotEmpty && !L.en) ...[
          const SizedBox(height: 4),
          Text(
            p.nameEn,
            textDirection: TextDirection.ltr,
            style: TextStyle(fontSize: 13, color: AppColors.muted),
          ),
        ],
        if (p.hasReviews) ...[
          const SizedBox(height: 4),
          RatingLine(average: _rateAvg ?? p.ratingAvg!, count: _rateCount ?? p.ratingCount, onTap: _toReviews),
        ],
        const SizedBox(height: 12),
        Row(
          children: [
            if (p.onSale)
              Container(
                margin: const EdgeInsetsDirectional.only(end: 8),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: AppColors.sale, borderRadius: BorderRadius.circular(4)),
                child: Text(
                  '-${p.discountPercent}%',
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                ),
              ),
            Expanded(
              child: PriceView(price: p.price, old: p.old, size: 24),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _stockLine(p),
        const SizedBox(height: 14),
        if (p.options != null) ...[_options(p, bleed: two ? 0 : 16), const SizedBox(height: 16)],
        // العمودان: السعر والخيارات أولاً حتى تظهر بدون نزول، ثم بطاقة العلامة
        if (hasBrand && two) BrandCard(product: p),
        _Perks(warranty: p.warrantyMonths != null),
        if (p.warrantyMonths != null) ...[const SizedBox(height: 10), WarrantyCard(months: p.warrantyMonths!)],
        if (_whatsapp != null) ...[const SizedBox(height: 10), _WhatsAppButton(number: _whatsapp!, product: p)],
        if (p.shortDescription.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(p.shortDescription, style: const TextStyle(fontSize: 15, height: 1.5)),
        ],
        if (p.highlights.isNotEmpty) ...[
          const SizedBox(height: 14),
          for (final h in p.highlights)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: EdgeInsets.only(top: 3),
                    child: Icon(Icons.check_circle, size: 17, color: AppColors.green),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(h, style: const TextStyle(fontSize: 14.5, height: 1.4))),
                ],
              ),
            ),
        ],
        // الكمية ورمز المنتج في صف واحد متوازن (0.11.40): الكمية جهة البداية، والرمز شارة خفيفة جهة النهاية
        if (p.canBuy || p.sku.isNotEmpty) ...[
          const SizedBox(height: 14),
          Row(
            children: [
              if (p.canBuy) ...[
                Text(
                  tr('الكمية'),
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5, color: AppColors.text),
                ),
                const SizedBox(width: 10),
                QtyStepper(
                  value: _qty,
                  max: p.isPreorder ? 10 : p.stock.clamp(1, 99),
                  onChanged: (v) => setState(() => _qty = v),
                ),
                const SizedBox(width: 12),
              ],
              if (p.sku.isNotEmpty)
                Expanded(
                  child: Align(
                    alignment: p.canBuy ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
                    child: _SkuChip(sku: p.sku),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }

  /// الأقسام تحت معلومات المنتج
  List<Widget> _sections(ProductDetail p) => [
    // «المنتج الخارق»: بلوكات العرض الفخمة تحت معلومات المنتج (مثل الموقع)
    if (p.superContent != null) ...[const SizedBox(height: 16), SuperProductView(data: p.superContent!)],
    if (p.description.trim().isNotEmpty) ...[
      const _Divider(),
      Padding(
        padding: EdgeInsets.fromLTRB(16, 4, 16, 0),
        child: Text(tr('الوصف'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
      ),
      Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 0), child: _html(p.description)),
    ],
    if (p.specs.isNotEmpty) ...[
      const _Divider(),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
        child: SpecTable(specs: p.specs, brandName: p.brandName, brandLogo: p.brandLogo),
      ),
    ],
    if (p.hasReviews) ...[
      const _Divider(),
      ReviewsSection(
        key: _reviewsKey,
        productId: p.id,
        openForm: widget.writeReview && !_scrolled, // مرة واحدة حتى لو تغيّر الشكل
        onSummary: (avg, count) {
          if (widget.writeReview && !_scrolled) {
            _scrolled = true;
            WidgetsBinding.instance.addPostFrameCallback((_) => _toReviews());
          }
          // نفس الأرقام الظاهرة أعلى الصفحة: لا داعي نبنيها من جديد
          if (mounted && (avg != (_rateAvg ?? p.ratingAvg) || count != (_rateCount ?? p.ratingCount))) {
            setState(() {
              _rateAvg = avg;
              _rateCount = count;
            });
          }
        },
      ),
    ],
    QuestionsSection(productId: p.id),
    for (final b in _blocks)
      if (toList(b['products']).isNotEmpty)
        Container(
          // خلفية بيضاء لـ«من نفس القسم» و«الأكثر مبيعاً» و«يشترون أيضاً» (طلب المالك 0.11.19)
          // مسافات أقل بين «يشترون أيضاً» و«الأكثر مبيعاً» و«من نفس القسم» (طلب المالك 0.11.29)
          decoration: psPanel(toS(b['style'])).box,
          margin: const EdgeInsets.only(top: 2),
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _BlockTitle(toS(b['title']), color: psPanel(toS(b['style'])).title),
              ProductBlockItems(b),
            ],
          ),
        ),
  ];

  /// وصف HTML من لوحة التحكم؛ [custom] للأشكال 1–3 (قوائم بأيقونات)
  Widget _html(String html, {TextStyle? style, Widget? Function(dom.Element e)? custom}) => HtmlWidget(
    html,
    baseUrl: Uri.parse('${AppConfig.baseUrl}/'),
    textStyle: style ?? const TextStyle(fontSize: 15, height: 1.6),
    // ألوان الخلفية البيضاء المنسوخة من مواقع أخرى لا تلزم في التطبيق
    customStylesBuilder: (e) => e.attributes.containsKey('style') ? {'background-color': 'transparent'} : null,
    // صور الوصف: بعرض الشاشة ومحفوظة في الجهاز، والضغط عليها يكبّرها
    customWidgetBuilder: (e) {
      if (e.localName != 'img') return custom?.call(e);
      final src = e.attributes['src'] ?? '';
      if (src.isEmpty) return null;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: GestureDetector(
          onTap: () => _zoom([src], 0),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: NetImage(src, fit: BoxFit.fitWidth, width: double.infinity),
          ),
        ),
      );
    },
    onTapUrl: (url) {
      openLink(context, url);
      return true;
    },
  );

  /// المعرض بعرض الشاشة على أبيض (حتى في الليلي)، وعدّاد «1/5» بدل النقاط؛ أول صورة تستقبل صورة البطاقة (Hero)
  /// ارتفاع المعرض حسب نسبة الصورة الأولى؛ على الشاشات الكبيرة (الآيباد) لا يتجاوز 55% من ارتفاع الشاشة
  double _galleryHeight() {
    final size = MediaQuery.sizeOf(context);
    if (_twoColumns(context)) return math.min(_colWidth(context) / _ratio, size.height * 0.55);
    final w = size.width - 2 * wideSide(context, 820);
    final h = w / _ratio;
    return size.width >= 600 ? math.min(h, size.height * 0.55) : h;
  }

  /// الصورة التالية والسابقة تتحمل قبل ما يسحب العميل
  void _preloadNear(List<String> images, int i) {
    for (final k in [i + 1, i - 1]) {
      if (k >= 0 && k < images.length) preloadImage(context, images[k]);
    }
  }

  Widget _gallery(ProductDetail p) {
    final images = p.images.isEmpty ? [''] : p.images;
    final two = _twoColumns(context);
    return AnimatedSize(
      duration: const Duration(milliseconds: 200),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // نفس العناصر في الشكلين حتى يبقى المعرض على صورته عند لف الجهاز
          ClipRRect(
            borderRadius: two ? BorderRadius.circular(14) : BorderRadius.zero,
            clipBehavior: two ? Clip.antiAlias : Clip.none,
            child: Container(
              color: Colors.white,
              height: _galleryHeight(),
              child: SizedBox.expand(
                child: Stack(
                  children: [
                    PageView.builder(
                      controller: _pages,
                      itemCount: images.length,
                      onPageChanged: (i) {
                        _image = i;
                        _showThumb(i);
                        _preloadNear(images, i);
                      },
                      itemBuilder: (_, i) {
                        Widget img = NetImage(images[i], under: i == 0 ? NetImage.card : NetImage.thumb);
                        if (i == 0 && widget.heroTag != null) img = Hero(tag: widget.heroTag!, child: img);
                        return GestureDetector(
                          onTap: () => _zoom(images, i, gallery: true),
                          child: Padding(padding: const EdgeInsets.fromLTRB(10, 10, 10, 10), child: img),
                        );
                      },
                    ),
                    PositionedDirectional(top: 14, start: 14, child: NewBadge(p.id, big: true)),
                    PositionedDirectional(top: 12, end: 12, child: FavoriteButton(product: p.toProduct(), size: 42)),
                    if (images.length > 1)
                      PositionedDirectional(
                        bottom: 12,
                        start: 14,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xB30F1111),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: ValueListenableBuilder<int>(
                            valueListenable: _imageAt,
                            builder: (_, i, _) => Text(
                              '${i.clamp(0, images.length - 1) + 1}/${images.length}',
                              textDirection: TextDirection.ltr,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                height: 1.2,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          // شريط الصور المصغّرة: يظهر فقط لو أكثر من صورة؛ الضغط ينقل للصورة، والنشطة بإطار برتقالي
          if (images.length > 1)
            Container(
              color: AppColors.card,
              height: _thumbSize + 20,
              child: ListView.separated(
                controller: _thumbs,
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                itemCount: images.length,
                separatorBuilder: (_, _) => const SizedBox(width: _thumbGap),
                itemBuilder: (_, i) => ValueListenableBuilder<int>(
                  valueListenable: _imageAt,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: NetImage(images[i], decode: NetImage.thumb),
                  ),
                  builder: (_, cur, photo) {
                    final on = i == cur.clamp(0, images.length - 1);
                    return Semantics(
                      button: true,
                      selected: on,
                      label: tr('صورة {0}', [i + 1]),
                      child: GestureDetector(
                        onTap: () => _pages.animateToPage(
                          i,
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeOutCubic,
                        ),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          width: _thumbSize,
                          height: _thumbSize,
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: Colors.white, // الصور على أبيض حتى في الليلي
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: on
                                  ? AppColors.orange
                                  : (AppColors.dark ? AppColors.border : const Color(0xFFE6E8EB)),
                              width: on ? 2 : 1,
                            ),
                            boxShadow: on
                                ? [BoxShadow(color: AppColors.orange.withValues(alpha: 0.25), blurRadius: 8)]
                                : null,
                          ),
                          child: AnimatedOpacity(
                            duration: const Duration(milliseconds: 180),
                            opacity: on ? 1 : 0.7,
                            child: photo,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// أثناء التحميل: صورة البطاقة نفسها (تكمل حركة Hero) وهيكل خفيف تحتها
  Widget _loadingPreview(Product pv) {
    Widget img = NetImage(pv.image, under: NetImage.card);
    if (widget.heroTag != null) img = Hero(tag: widget.heroTag!, child: img);
    final photo = Stack(
      children: [
        Positioned.fill(
          child: Padding(padding: const EdgeInsets.all(10), child: img),
        ),
        if (ProductDesigns.style.value == 0)
          PositionedDirectional(top: 14, start: 14, child: NewBadge(pv.id, created: pv.created, big: true)),
      ],
    );
    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(pv.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, height: 1.45)),
        const SizedBox(height: 10),
        PriceView(price: pv.price, old: pv.old, size: 24),
        const SizedBox(height: 16),
        const Shimmer(child: SkeletonBox(height: 14, width: 180)),
        const SizedBox(height: 8),
        const Shimmer(child: SkeletonBox(height: 14, width: 120)),
      ],
    );
    if (_twoColumns(context)) {
      return ListView(
        physics: const NeverScrollableScrollPhysics(),
        children: [
          _columns(
            context,
            Container(
              height: _galleryHeight(),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
              child: photo,
            ),
            info,
          ),
        ],
      );
    }
    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      children: [
        Container(
          color: Colors.white,
          child: AspectRatio(aspectRatio: 1, child: photo),
        ),
        Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 0), child: info),
      ],
    );
  }

  /// شاشة التكبير (0.11.48): عند الإغلاق يرجع المعرض لآخر صورة شوهدت (فقط لصور المعرض نفسه)
  Future<void> _zoom(List<String> images, int start, {bool gallery = false}) async {
    final last = await openImageViewer(context, images, start: start);
    if (!mounted || !gallery || last == null || last == _image || !_pages.hasClients) return;
    _pages.jumpToPage(last);
  }

  Widget _stockLine(ProductDetail p) {
    if (p.isPreorder) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr('متاح للحجز المسبق'),
            style: TextStyle(color: AppColors.warn, fontWeight: FontWeight.w800, fontSize: 15),
          ),
          Text(
            p.preorderNote.isEmpty ? tr('اطلبه الآن ونشحنه لك أول ما يتوفر.') : p.preorderNote,
            style: TextStyle(color: AppColors.muted, fontSize: 13),
          ),
        ],
      );
    }
    if (!p.inStock) {
      return Text(
        tr('نفدت الكمية حالياً'),
        style: TextStyle(color: AppColors.sale, fontWeight: FontWeight.w700, fontSize: 15),
      );
    }
    // «متبقي N قطع» فقط إذا كانت العبارة شغّالة في إعدادات المتجر (low_stock)
    final low = CardDesigns.lowStock.value;
    if (low > 0 && p.stock <= low) {
      return Text(
        p.stock == 1 ? tr('متبقي قطعة واحدة فقط — اطلب الآن') : tr('متبقي {0} قطع فقط', [p.stock]),
        style: TextStyle(color: AppColors.sale, fontWeight: FontWeight.w700),
      );
    }
    return Text(
      tr('متوفر'),
      style: TextStyle(color: AppColors.green, fontWeight: FontWeight.w700, fontSize: 15),
    );
  }

  /// شريط الشراء العائم (تصميم 1، اعتمده المالك): كبسولة بيضاء بظل فوق الصفحة،
  /// «أضف للسلة» أصفر بتدرّج و«اشترِ الآن» داكن بلون شريط المتجر
  Widget _bottomBar(ProductDetail p) {
    final short = _shortScreen(context);
    final height = short ? _slimButton : 48.0;
    final side = short ? wideSide(context, 480, 12) : wideSide(context, 820, 12);
    // العمودان: الأزرار تحت عمود المعلومات ولا تغطي الصور
    final two = _twoColumns(context);
    return SafeArea(
      top: false,
      bottom: false, // مسافة أسفل الشاشة يأخذها الشريط السفلي تحته
      child: Container(
        margin: EdgeInsetsDirectional.fromSTEB(
          two ? _colSide(context) + _colWidth(context) + _colGap : side,
          short ? 2 : 6,
          two ? _colSide(context) : side,
          short ? 2 : 4,
        ),
        padding: EdgeInsets.all(short ? 4 : 6),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(30),
          boxShadow: const [BoxShadow(color: Color(0x29000000), blurRadius: 18, offset: Offset(0, 6))],
        ),
        child: p.canBuy
            ? Row(
                children: [
                  Expanded(
                    key: _addKey,
                    child: AnimatedBuilder(
                      animation: _shake,
                      builder: (_, child) => Transform.translate(
                        offset: Offset(math.sin(_shake.value * math.pi * 6) * 6 * (1 - _shake.value), 0),
                        child: child,
                      ),
                      child: _ActionButton(
                        icon: p.isPreorder ? Icons.event_available_outlined : Icons.add_shopping_cart_rounded,
                        label: p.isPreorder ? tr('احجز الآن') : tr('أضف للسلة'),
                        colors: const [Color(0xFFFFE34F), Color(0xFFFFD814)],
                        fg: const Color(0xFF0F1111),
                        height: height,
                        onTap: () => _add(p, buyNow: false),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _ActionButton(
                      icon: Icons.bolt_rounded,
                      label: p.isPreorder ? tr('احجز واطلب') : tr('اشترِ الآن'),
                      colors: const [Color(0xFF2A3442), Color(0xFF131921)],
                      fg: Colors.white,
                      height: height,
                      onTap: () => _add(p, buyNow: true),
                    ),
                  ),
                ],
              )
            : !p.allGone
            // لون نافد وغيره متوفر: مثل الموقع، الزر معطّل حتى يختار لوناً متوفراً
            ? _ActionButton(
                icon: Icons.block_rounded,
                label: tr('غير متوفر'),
                colors: AppColors.dark
                    ? const [Color(0xFF2A313A), Color(0xFF2A313A)]
                    : const [Color(0xFFE9ECEE), Color(0xFFE9ECEE)],
                fg: AppColors.muted,
                height: height,
                onTap: null,
              )
            : _ActionButton(
                icon: Icons.notifications_active_outlined,
                label: tr('أعلمني عند التوفر'),
                colors: const [Color(0xFF2A3442), Color(0xFF131921)],
                fg: Colors.white,
                height: height,
                onTap: () => _notify(p),
              ),
      ),
    );
  }

  void _add(ProductDetail p, {required bool buyNow, GlobalKey? from}) {
    final cart = context.read<Cart>();
    final item = p.toCart();
    final added = cart.add(item, _qty);
    if (added > 0) HapticFeedback.lightImpact(); // اهتزاز خفيف عند الإضافة
    if (buyNow) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CartScreen()));
      return;
    }
    if (added > 0) {
      _shake.forward(from: 0);
      final btn = (from ?? _addKey).currentContext;
      if (btn != null) CartFly.fly(btn, p.images.isEmpty ? '' : p.images.first, to: _cartKey);
      CartPopup.show(context, product: item, qty: added);
    } else {
      toast(context, tr('لديك كل الكمية المتوفرة في السلة'));
    }
  }

  Future<void> _notify(ProductDetail p) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (_) => _NotifySheet(product: p, email: context.read<Auth>().customer?.email ?? ''),
    );
  }
}

/// «أعلمني عند التوفر»: إشعار على الجوال (إن كانت الإشعارات مفعّلة) أو بريد إلكتروني
class _NotifySheet extends StatefulWidget {
  const _NotifySheet({required this.product, required this.email});
  final ProductDetail product;
  final String email;

  @override
  State<_NotifySheet> createState() => _NotifySheetState();
}

class _NotifySheetState extends State<_NotifySheet> {
  late final _email = TextEditingController(text: widget.email);
  String? _busy;
  String? _error;
  String? _done;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send(String via) async {
    if (via == 'email' && !validEmail(_email.text)) {
      setState(() => _error = tr('اكتب بريداً إلكترونياً صحيحاً'));
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = via;
      _error = null;
    });
    try {
      final r = via == 'push'
          ? await Api.instance.post('app/stock-alert', {'token': Push.token, 'product_id': widget.product.id})
          : await Api.instance.post('products/${widget.product.id}/notify', {'email': _email.text.trim()});
      if (mounted) setState(() => _done = toS(r['message']));
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canPush = Push.token != null;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 18, 20, 18 + MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.notifications_active_outlined, color: AppColors.orange),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(tr('أعلمني عند التوفر'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                ),
                IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
              ],
            ),
            Text(
              widget.product.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: AppColors.muted, height: 1.4),
            ),
            const SizedBox(height: 14),
            if (_done != null) ...[
              FormMessage(_done, success: true),
              FilledButton(onPressed: () => Navigator.pop(context), child: Text(tr('تمام'))),
            ] else ...[
              FormMessage(_error),
              if (canPush) ...[
                BusyButton(label: tr('🔔 إشعار على جوالي'), busy: _busy == 'push', onPressed: () => _send('push')),
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Row(
                    children: [
                      Expanded(child: Divider()),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: 10),
                        child: Text(tr('أو بالبريد'), style: TextStyle(color: AppColors.muted)),
                      ),
                      Expanded(child: Divider()),
                    ],
                  ),
                ),
              ],
              AppField(
                controller: _email,
                label: tr('البريد الإلكتروني'),
                hint: 'name@email.com',
                keyboard: TextInputType.emailAddress,
                ltr: true,
              ),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  foregroundColor: AppColors.text,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: _busy != null ? null : () => _send('email'),
                child: _busy == 'email'
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(tr('أرسل لي بريداً')),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// مشاركة رابط المنتج (واتساب، رسائل…)؛ الرابط يفتح المنتج في التطبيق لمن عنده (أندرويد)
Future<void> shareProduct(BuildContext context, Product p) async {
  final box = context.findRenderObject() as RenderBox?;
  final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
  final url = '${AppConfig.baseUrl}/p/${Uri.encodeComponent(p.slug)}';
  await SharePlus.instance.share(
    ShareParams(text: '${p.name}\n${kwd(p.price)}\n$url', subject: p.name, sharePositionOrigin: origin),
  );
}

void _askOnWhatsApp(String number, ProductDetail p) {
  final url = '${AppConfig.baseUrl}/p/${Uri.encodeComponent(p.slug)}';
  final text = tr('مرحباً، أستفسر عن هذا المنتج:\n{0}\n{1}', [p.toCart().name, url]);
  openExternal('https://wa.me/$number?text=${Uri.encodeComponent(text)}');
}

/// «اسأل عن المنتج على واتساب» مع اسم المنتج ورابطه جاهزين في الرسالة (نفس الرابط والرسالة).
/// التصميم (1.0.17، اختيار المالك): توأم بطاقة الضمان فوقه، بأخضر واتساب وزر «راسلنا»؛ عند الضغط تصغر قليلاً.
class _WhatsAppButton extends StatefulWidget {
  const _WhatsAppButton({required this.number, required this.product});
  final String number;
  final ProductDetail product;

  @override
  State<_WhatsAppButton> createState() => _WhatsAppButtonState();
}

class _WhatsAppButtonState extends State<_WhatsAppButton> {
  bool _down = false;

  void _open() => _askOnWhatsApp(widget.number, widget.product);

  void _press(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.dark;
    return Semantics(
      button: true,
      label: tr('اسأل عن المنتج على واتساب'),
      excludeSemantics: true,
      onTap: _open,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _press(true),
        onTapCancel: () => _press(false),
        onTapUp: (_) => _press(false),
        onTap: () {
          HapticFeedback.selectionClick();
          _open();
        },
        child: AnimatedScale(
          scale: _down ? 0.98 : 1,
          duration: const Duration(milliseconds: 110),
          curve: Curves.easeOut,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              border: Border.all(color: dark ? const Color(0xFF24603A) : const Color(0xFFBFE8C9)),
              borderRadius: BorderRadius.circular(14),
              gradient: LinearGradient(
                begin: AlignmentDirectional.centerStart,
                end: AlignmentDirectional.centerEnd,
                colors: [dark ? const Color(0xFF10291A) : const Color(0xFFEEFBF1), AppColors.card],
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFF2FD566), Color(0xFF17A34A)],
                    ),
                    boxShadow: [BoxShadow(color: Color(0x4017A34A), blurRadius: 8, offset: Offset(0, 3))],
                  ),
                  child: const WhatsAppLogo(size: 26),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr('اسأل عن المنتج على واتساب'),
                        style: TextStyle(
                          fontSize: 16,
                          height: 1.35,
                          fontWeight: FontWeight.w800,
                          color: AppColors.text,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        tr('فريقنا يرد عليك بأسرع وقت'),
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.4,
                          color: dark ? const Color(0xFFA7B3B0) : const Color(0xFF475050),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(color: const Color(0xFF0E8345), borderRadius: BorderRadius.circular(99)),
                  child: Text(
                    tr('راسلنا'),
                    style: const TextStyle(fontSize: 13, height: 1.2, fontWeight: FontWeight.w800, color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// شعار واتساب مرسوم (فقاعة بطرف وسماعة) — لا توجد أيقونة واتساب في Material
class WhatsAppLogo extends StatelessWidget {
  const WhatsAppLogo({super.key, this.size = 24, this.color = Colors.white});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: CustomPaint(
      painter: _WaPainter(color),
      child: Center(
        child: Padding(
          padding: EdgeInsets.only(bottom: size * 0.02),
          child: Icon(Icons.phone, size: size * 0.5, color: color),
        ),
      ),
    ),
  );
}

class _WaPainter extends CustomPainter {
  _WaPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width;
    final stroke = w * 0.085;
    final c = Offset(w * 0.52, w * 0.48);
    final r = w * 0.40;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    // الدائرة مفتوحة من أسفل اليسار حيث يخرج طرف الفقاعة
    canvas.drawArc(Rect.fromCircle(center: c, radius: r), 2.35, 5.6, false, paint);
    final tail = Path()
      ..moveTo(c.dx + r * math.cos(2.35), c.dy + r * math.sin(2.35))
      ..lineTo(w * 0.06, w * 0.95)
      ..lineTo(c.dx + r * math.cos(1.95), c.dy + r * math.sin(1.95));
    canvas.drawPath(
      tail,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_WaPainter old) => old.color != color;
}

/// عنوان «من نفس القسم» و«الأكثر مبيعاً» بخط أصفر بجانبه (مثل عناوين الرئيسية)
class _BlockTitle extends StatelessWidget {
  const _BlockTitle(this.title, {this.color});
  final String title;
  final Color? color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
    child: Row(
      children: [
        Container(
          width: 4,
          height: 22,
          decoration: BoxDecoration(color: const Color(0xFFFFC107), borderRadius: BorderRadius.circular(2)),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, height: 1.3, color: color),
          ),
        ),
      ],
    ),
  );
}

/// زر صفحة المنتج: كبسولة بتدرّج لوني، أيقونة + نص
/// مزايا الشراء بأيقونات تحت السعر: الضمان، التوصيل، الدفع عند الاستلام، أصلي 100%
class _Perks extends StatelessWidget {
  const _Perks({required this.warranty});
  final bool warranty;

  @override
  Widget build(BuildContext context) {
    final items = [
      if (warranty) (Icons.verified_user_rounded, tr('ضمان المتجر'), const Color(0xFF067D62)),
      (Icons.local_shipping_rounded, tr('توصيل سريع'), const Color(0xFF0066C0)),
      (Icons.payments_rounded, tr('الدفع عند الاستلام'), const Color(0xFFE77600)),
      (Icons.workspace_premium_rounded, tr('أصلي 100%'), const Color(0xFFB8860B)),
    ];
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      decoration: BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(14)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (icon, label, color) in items)
            Expanded(
              child: Column(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: AppColors.dark ? 0.22 : 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, size: 20, color: AppColors.dark ? Color.lerp(color, Colors.white, 0.35) : color),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, height: 1.3, color: AppColors.text),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.icon,
    required this.label,
    required this.colors,
    required this.fg,
    required this.height,
    required this.onTap,
  });

  final double height;
  final IconData icon;
  final String label;
  final List<Color> colors;
  final Color fg;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    shape: const StadiumBorder(),
    clipBehavior: Clip.antiAlias,
    child: Ink(
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: colors),
      ),
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: height,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 20, color: fg),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: fg, height: 1.3),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Divider extends StatelessWidget {
  const _Divider();
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(vertical: 12),
    child: Divider(thickness: 6, color: AppColors.page),
  );
}

/// زر + و − للكمية
class QtyStepper extends StatelessWidget {
  const QtyStepper({super.key, required this.value, required this.max, required this.onChanged});

  final int value;
  final int max;
  final ValueChanged<int> onChanged;

  // نفس شكل عدّاد السلة وترتيبه («+» ثم الرقم ثم «−»)، بمقاس أكبر قليلاً (0.11.40)
  Widget _btn(IconData icon, String tip, VoidCallback? onTap, Color color) => Tooltip(
    message: tip,
    child: InkResponse(
      onTap: onTap,
      radius: 22,
      child: SizedBox(
        width: 38,
        height: 38,
        child: Icon(icon, size: 19, color: onTap == null ? color.withValues(alpha: 0.3) : color),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final atMin = value <= 1;
    return Container(
      height: 40,
      decoration: BoxDecoration(
        color: AppColors.soft,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _btn(Icons.add_rounded, tr('زيادة'), value < max ? () => onChanged(value + 1) : null, AppColors.text),
          Container(
            constraints: const BoxConstraints(minWidth: 30),
            height: 26,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(8)),
            child: Text(
              '$value',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.text, height: 1.1),
            ),
          ),
          _btn(Icons.remove_rounded, tr('إنقاص'), atMin ? null : () => onChanged(value - 1), AppColors.text),
        ],
      ),
    );
  }
}

/// «رمز المنتج» شارة خفيفة: أيقونة + عنوان صغير + الرمز عريض؛ الضغط عليها كلها ينسخ الرمز (0.11.41)
class _SkuChip extends StatelessWidget {
  const _SkuChip({required this.sku});

  final String sku;

  @override
  Widget build(BuildContext context) => Copyable(
    text: sku,
    builder: (context, copied) {
      final ok = AppColors.dark ? const Color(0xFF6EE7A8) : const Color(0xFF12A150);
      return AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsetsDirectional.fromSTEB(10, 6, 10, 6),
        decoration: BoxDecoration(
          color: copied ? ok.withValues(alpha: AppColors.dark ? 0.14 : 0.08) : AppColors.soft,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: copied ? ok.withValues(alpha: 0.4) : AppColors.border.withValues(alpha: 0.7)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.qr_code_2_rounded, size: 18, color: AppColors.muted),
            const SizedBox(width: 6),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    copied ? tr('تم النسخ') : tr('رمز المنتج'),
                    style: TextStyle(
                      fontSize: 10.5,
                      height: 1.2,
                      color: copied ? ok : AppColors.muted,
                      fontWeight: copied ? FontWeight.w700 : FontWeight.w400,
                    ),
                  ),
                  Text(
                    sku,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textDirection: TextDirection.ltr,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.text,
                      height: 1.25,
                      letterSpacing: 0.3,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: Icon(
                copied ? Icons.check_circle_rounded : Icons.copy_rounded,
                key: ValueKey(copied),
                size: copied ? 17 : 15,
                color: copied ? ok : AppColors.muted,
              ),
            ),
          ],
        ),
      );
    },
  );
}

/// «🛡 ضمان N شهر» تحت حالة التوفر (مثل الموقع)

/// منتجات قسم تحت المنتج: الشكل والعرض (متحرك أو شبكة) من لوحة التحكم ← صفحة المنتج، نفس الموقع
class ProductBlockItems extends StatelessWidget {
  const ProductBlockItems(this.block, {super.key});

  final Map<String, dynamic> block;

  @override
  Widget build(BuildContext context) {
    final products = toList(block['products']).map(Product.fromJson).toList();
    final style = toS(block['style']);
    final grid = toS(block['layout']) == 'grid';
    if (StyledProducts.has(style)) return StyledProducts(style: style, grid: grid, products: products);
    return grid ? ProductGrid(products: products, shrink: true) : ProductStrip(products: products);
  }
}

/// الشريط السفلي ينزل ويطلع أثناء التمرير فتتغيّر المسافة تحته كل لحظة: تصل لآخر القائمة وحده (_BarSpace)،
/// وباقي صفحة المنتج لا تنبني معها (1.0.19)
class _BarGap extends StatelessWidget {
  const _BarGap({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return _BarGapScope(
      gap: mq.padding.bottom,
      child: MediaQuery(
        data: mq.copyWith(padding: mq.padding.copyWith(bottom: 0)),
        child: child,
      ),
    );
  }
}

class _BarGapScope extends InheritedWidget {
  const _BarGapScope({required this.gap, required super.child});
  final double gap;

  @override
  bool updateShouldNotify(_BarGapScope old) => old.gap != gap;
}

class _BarSpace extends StatelessWidget {
  const _BarSpace();

  @override
  Widget build(BuildContext context) => SizedBox(
    key: const ValueKey('bar-space'),
    height: 24 + (context.dependOnInheritedWidgetOfExactType<_BarGapScope>()?.gap ?? 0),
  );
}
