import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/cart.dart';
import '../core/config.dart';
import '../core/links.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/cart_popup.dart';
import '../widgets/common.dart';
import '../widgets/product_card.dart';
import '../widgets/reviews.dart';
import 'cart_screen.dart';
import 'listing_screen.dart';

void openProduct(BuildContext context, String slug, {Product? preview, bool writeReview = false}) {
  if (slug.isEmpty) return;
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => ProductScreen(slug: slug, preview: preview, writeReview: writeReview),
    ),
  );
}

class ProductScreen extends StatefulWidget {
  const ProductScreen({super.key, required this.slug, this.preview, this.writeReview = false});

  final String slug;
  final Product? preview;

  /// قادم من «قيّم المنتج» في طلباتي
  final bool writeReview;

  @override
  State<ProductScreen> createState() => _ProductScreenState();
}

class _ProductScreenState extends State<ProductScreen> {
  ProductDetail? _p;
  List<Map<String, dynamic>> _blocks = [];
  String? _error;
  int _qty = 1;
  int _image = 0;
  final _reviewsKey = GlobalKey();
  double? _rateAvg;
  int? _rateCount;
  bool _scrolled = false;

  void _toReviews() {
    final c = _reviewsKey.currentContext;
    if (c != null) Scrollable.ensureVisible(c, duration: const Duration(milliseconds: 400), curve: Curves.easeOutCubic);
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d = await Api.instance.get('products/${Uri.encodeComponent(widget.slug)}');
      final p = ProductDetail.fromJson(Map<String, dynamic>.from(d['product'] as Map));
      if (!mounted) return;
      setState(() {
        _p = p;
        _error = null;
      });
      try {
        final b = await Api.instance.get('products/${p.id}/blocks');
        if (mounted) setState(() => _blocks = toList(b['blocks']));
      } catch (_) {}
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = _p;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(actions: const [CartAction()]),
      body: p == null
          ? (_error == null
                ? const LoadingView()
                : ErrorView(
                    message: _error!,
                    onRetry: () {
                      setState(() => _error = null);
                      _load();
                    },
                  ))
          : RefreshIndicator(color: AppColors.orange, onRefresh: _load, child: _content(p)),
      bottomNavigationBar: p == null ? null : _bottomBar(p),
    );
  }

  Widget _content(ProductDetail p) {
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      // كل الأقسام تُبنى مسبقاً حتى يعمل الانتقال للتقييمات من النجوم أعلى الصفحة
      scrollCacheExtent: const ScrollCacheExtent.pixels(50000),
      children: [
        _gallery(p),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (p.brandName != null && p.brandName!.isNotEmpty) _BrandRow(product: p),
              Text(p.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, height: 1.45)),
              if (p.nameEn.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  p.nameEn,
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(fontSize: 13, color: AppColors.muted),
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
                        const Padding(
                          padding: EdgeInsets.only(top: 3),
                          child: Icon(Icons.check_circle, size: 17, color: AppColors.green),
                        ),
                        const SizedBox(width: 8),
                        Expanded(child: Text(h, style: const TextStyle(fontSize: 14.5, height: 1.4))),
                      ],
                    ),
                  ),
              ],
              if (p.inStock) ...[
                const SizedBox(height: 14),
                Row(
                  children: [
                    const Text('الكمية', style: TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(width: 12),
                    QtyStepper(value: _qty, max: p.stock.clamp(1, 99), onChanged: (v) => setState(() => _qty = v)),
                  ],
                ),
              ],
              if (p.sku.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text('رمز المنتج: ${p.sku}', style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
              ],
            ],
          ),
        ),
        if (p.description.trim().isNotEmpty) ...[
          const _Divider(),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: Text('الوصف', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: HtmlWidget(
              p.description,
              baseUrl: Uri.parse('${AppConfig.baseUrl}/'),
              textStyle: const TextStyle(fontSize: 15, height: 1.6),
              // ألوان الخلفية البيضاء المنسوخة من مواقع أخرى لا تلزم في التطبيق
              customStylesBuilder: (e) =>
                  e.attributes.containsKey('style') ? {'background-color': 'transparent'} : null,
              // صور الوصف: بعرض الشاشة ومحفوظة في الجهاز، والضغط عليها يكبّرها
              customWidgetBuilder: (e) {
                if (e.localName != 'img') return null;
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
            ),
          ),
        ],
        if (p.specs.isNotEmpty) ...[
          const _Divider(),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Text('المواصفات', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Table(
              border: TableBorder.all(color: const Color(0xFFE3E6E6)),
              columnWidths: const {0: FlexColumnWidth(2), 1: FlexColumnWidth(3)},
              children: [
                for (final s in p.specs)
                  TableRow(
                    children: [
                      Container(
                        color: const Color(0xFFF3F3F3),
                        padding: const EdgeInsets.all(10),
                        child: Text(s.key, style: const TextStyle(fontWeight: FontWeight.w700)),
                      ),
                      Padding(padding: const EdgeInsets.all(10), child: Text(s.value)),
                    ],
                  ),
              ],
            ),
          ),
        ],
        if (p.hasReviews) ...[
          const _Divider(),
          ReviewsSection(
            key: _reviewsKey,
            productId: p.id,
            openForm: widget.writeReview,
            onSummary: (avg, count) {
              if (widget.writeReview && !_scrolled) {
                _scrolled = true;
                WidgetsBinding.instance.addPostFrameCallback((_) => _toReviews());
              }
              if (mounted && (avg != _rateAvg || count != _rateCount)) {
                setState(() {
                  _rateAvg = avg;
                  _rateCount = count;
                });
              }
            },
          ),
        ],
        for (final b in _blocks)
          if (toList(b['products']).isNotEmpty)
            Container(
              color: AppColors.page,
              margin: const EdgeInsets.only(top: 14),
              padding: const EdgeInsets.only(bottom: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _BlockTitle(toS(b['title'])),
                  ProductStrip(products: toList(b['products']).map(Product.fromJson).toList()),
                ],
              ),
            ),
      ],
    );
  }

  Widget _gallery(ProductDetail p) {
    final images = p.images.isEmpty ? [''] : p.images;
    return Column(
      children: [
        AspectRatio(
          aspectRatio: 1,
          child: PageView.builder(
            itemCount: images.length,
            onPageChanged: (i) => setState(() => _image = i),
            itemBuilder: (_, i) => GestureDetector(
              onTap: () => _zoom(images, i),
              child: Padding(padding: const EdgeInsets.all(16), child: NetImage(images[i])),
            ),
          ),
        ),
        if (images.length > 1)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < images.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.all(3),
                  width: i == _image ? 18 : 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: i == _image ? AppColors.orange : const Color(0xFFCCCCCC),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
            ],
          ),
      ],
    );
  }

  void _zoom(List<String> images, int start) {
    Navigator.of(context).push(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(backgroundColor: Colors.black),
          body: PageView.builder(
            controller: PageController(initialPage: start),
            itemCount: images.length,
            itemBuilder: (_, i) => InteractiveViewer(maxScale: 4, child: Center(child: NetImage(images[i]))),
          ),
        ),
      ),
    );
  }

  Widget _stockLine(ProductDetail p) {
    if (!p.inStock) {
      return const Text(
        'نفدت الكمية حالياً',
        style: TextStyle(color: AppColors.sale, fontWeight: FontWeight.w700, fontSize: 15),
      );
    }
    if (p.stock <= 5) {
      return Text(
        p.stock == 1 ? 'متبقي قطعة واحدة فقط — اطلب الآن' : 'متبقي ${p.stock} قطع فقط',
        style: const TextStyle(color: AppColors.sale, fontWeight: FontWeight.w700),
      );
    }
    return const Text(
      'متوفر',
      style: TextStyle(color: AppColors.green, fontWeight: FontWeight.w700, fontSize: 15),
    );
  }

  Widget _bottomBar(ProductDetail p) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        boxShadow: [BoxShadow(color: Color(0x14000000), blurRadius: 10, offset: Offset(0, -2))],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          child: p.inStock
              ? Row(
                  children: [
                    Expanded(
                      child: _ActionButton(
                        icon: Icons.add_shopping_cart_rounded,
                        label: 'أضف للسلة',
                        color: const Color(0xFFFFD814),
                        onTap: () => _add(p, buyNow: false),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _ActionButton(
                        icon: Icons.bolt_rounded,
                        label: 'اشترِ الآن',
                        color: const Color(0xFFFFA41C),
                        onTap: () => _add(p, buyNow: true),
                      ),
                    ),
                  ],
                )
              : _ActionButton(
                  icon: Icons.notifications_active_outlined,
                  label: 'أبلغني عند توفره',
                  color: const Color(0xFFF2F4F5),
                  onTap: () => _notify(p),
                ),
        ),
      ),
    );
  }

  void _add(ProductDetail p, {required bool buyNow}) {
    final cart = context.read<Cart>();
    final added = cart.add(p.toProduct(), _qty);
    if (buyNow) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CartScreen()));
      return;
    }
    if (added > 0) {
      CartPopup.show(context, product: p.toProduct(), qty: added);
    } else {
      toast(context, 'لديك كل الكمية المتوفرة في السلة');
    }
  }

  Future<void> _notify(ProductDetail p) async {
    final controller = TextEditingController();
    final email = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('أبلغني عند توفره'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.emailAddress,
          textDirection: TextDirection.ltr,
          decoration: const InputDecoration(hintText: 'بريدك الإلكتروني'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('إلغاء')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(90, 40)),
            onPressed: () => Navigator.pop(d, controller.text.trim()),
            child: const Text('إرسال'),
          ),
        ],
      ),
    );
    if (email == null || email.isEmpty || !mounted) return;
    try {
      final r = await Api.instance.post('products/${p.id}/notify', {'email': email});
      if (mounted) toast(context, toS(r['message']).isEmpty ? 'سنرسل لك بريداً عند توفر المنتج.' : toS(r['message']));
    } catch (e) {
      if (mounted) toast(context, e.toString());
    }
  }
}

/// العلامة التجارية مع شعارها (تفتح منتجات العلامة)
class _BrandRow extends StatelessWidget {
  const _BrandRow({required this.product});
  final ProductDetail product;

  @override
  Widget build(BuildContext context) {
    final p = product;
    final logo = p.brandLogo ?? '';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: const Color(0xFFF7F8F8),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: p.brandSlug == null || p.brandSlug!.isEmpty
              ? null
              : () => openListing(context, ListingKind.brand, p.brandSlug!),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFE7E9EC)),
                  ),
                  child: logo.isEmpty ? const Icon(Icons.verified_outlined, color: AppColors.muted) : NetImage(logo),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.brandName!,
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5, height: 1.3),
                      ),
                      const Text(
                        'تصفّح كل منتجات العلامة',
                        style: TextStyle(color: AppColors.link, fontSize: 12, height: 1.3),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_left_rounded, color: AppColors.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// عنوان «من نفس القسم» و«الأكثر مبيعاً» بخط برتقالي صغير بجانبه
class _BlockTitle extends StatelessWidget {
  const _BlockTitle(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
    child: Row(
      children: [
        Container(
          width: 4,
          height: 18,
          decoration: BoxDecoration(color: AppColors.orange, borderRadius: BorderRadius.circular(2)),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, height: 1.3)),
        ),
      ],
    ),
  );
}

/// زر صفحة المنتج: أيقونة + نص، بارتفاع مريح
class _ActionButton extends StatelessWidget {
  const _ActionButton({required this.icon, required this.label, required this.color, required this.onTap});

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: color,
    borderRadius: BorderRadius.circular(22),
    child: InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: onTap,
      child: SizedBox(
        height: 44,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 19, color: AppColors.text),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: AppColors.text, height: 1.3),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Divider extends StatelessWidget {
  const _Divider();
  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(vertical: 12),
    child: Divider(thickness: 6, color: AppColors.page),
  );
}

/// زر + و − للكمية (مع زر حذف عند أقل كمية إذا وُجد onRemove)
class QtyStepper extends StatelessWidget {
  const QtyStepper({super.key, required this.value, required this.max, required this.onChanged, this.onRemove});

  final int value;
  final int max;
  final ValueChanged<int> onChanged;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final atMin = value <= 1;
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.accent, width: 2),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'زيادة',
            onPressed: value < max ? () => onChanged(value + 1) : null,
            icon: const Icon(Icons.add, size: 20),
          ),
          SizedBox(
            width: 28,
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: atMin && onRemove != null ? 'حذف' : 'إنقاص',
            onPressed: atMin ? onRemove : () => onChanged(value - 1),
            icon: Icon(atMin && onRemove != null ? Icons.delete_outline : Icons.remove, size: 20),
          ),
        ],
      ),
    );
  }
}
