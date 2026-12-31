import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/i18n.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../core/touch_feel.dart';
import '../screens/listing_screen.dart';
import '../screens/product_screen.dart';
import 'card_designs.dart';
import 'common.dart';

/// شكل بطاقة العلامة في صفحة المنتج (الشكل الأساسي للصفحة)، من لوحة التحكم ← التطبيق: تحكم وإحصاءات
/// (settings/public.app.brand_style) ويُحفظ في الجهاز:
/// 0 الحالي، 1 صور من منتجاتها، 2 نظيف مع زر، 3 لون العلامة، 4 شريط منتجات (1.0.20، اعتمدها المالك)
class BrandDesigns {
  BrandDesigns._();

  static const count = 5;
  static final style = ValueNotifier<int>(0);
  static const _key = 'brand_style_v1';

  static Future<void> load() async {
    try {
      style.value = ((await SharedPreferences.getInstance()).getInt(_key) ?? 0).clamp(0, count - 1);
    } catch (_) {}
  }

  static void set(int v) {
    v = v.clamp(0, count - 1);
    if (v == style.value) return;
    style.value = v;
    SharedPreferences.getInstance().then((p) => p.setInt(_key, v)).catchError((_) => false);
  }
}

/// العلامة التجارية مع شعارها (تفتح منتجات العلامة).
/// العدد واللون والمنتجات توصل مع المنتج نفسه، فالبطاقة تظهر كاملة من أول لحظة ولا تدفع الصفحة تحتها.
class BrandCard extends StatelessWidget {
  const BrandCard({super.key, required this.product});
  final ProductDetail product;

  String get _name => product.brandName!;
  int get _count => product.brandCount;

  VoidCallback? _open(BuildContext context) =>
      (product.brandSlug ?? '').isEmpty ? null : () => openListing(context, ListingKind.brand, product.brandSlug!);

  /// العدد، وبدون عدد من الخادم: لا شيء (السطر تحت البطاقة يكفي)
  String get _sub => _count == 0 ? '' : countText(_count);

  /// «19 منتجاً» (وفي أقسام العلامة أيضاً: BrandCats)
  static String countText(int n) => switch (n) {
    1 => tr('منتج واحد'),
    2 => tr('منتجان'),
    _ => tr(
      switch (n % 100) {
        >= 3 && <= 10 => '{0} منتجات',
        >= 11 => '{0} منتجاً',
        _ => '{0} منتج',
      },
      [n],
    ),
  };

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: ValueListenableBuilder<int>(
      valueListenable: BrandDesigns.style,
      builder: (context, v, _) => switch (v) {
        1 => _photos(context),
        2 => _button(context),
        3 => _colored(context),
        4 => _strip(context),
        _ => _classic(context),
      },
    ),
  );

  // ===== أجزاء مشتركة =====

  /// السهم لجهة «التالي»: الأيقونة نفسها تنقلب مع العربي، فلا نختار بين يمين ويسار
  static const _arrow = Icons.chevron_right_rounded;

  Widget _logo(double size, double radius, {bool border = true}) {
    final logo = product.brandLogo ?? '';
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: logo.isEmpty ? AppColors.soft : Colors.white,
        borderRadius: BorderRadius.circular(radius),
      ),
      foregroundDecoration: border
          ? BoxDecoration(
              borderRadius: BorderRadius.circular(radius),
              border: Border.all(color: AppColors.border),
            )
          : null,
      child: logo.isEmpty
          ? Icon(Icons.verified_outlined, color: AppColors.muted)
          : NetImage(logo, decode: NetImage.logo, fit: BoxFit.cover, width: size, height: size),
    );
  }

  Widget _texts({Color? color}) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        _name,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5, height: 1.35, color: color ?? AppColors.text),
      ),
      if (_sub.isNotEmpty)
        Text(
          _sub,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 12.5, height: 1.4, color: color?.withValues(alpha: 0.9) ?? AppColors.muted),
        ),
    ],
  );

  /// السطر الأخير في كل الأشكال، والسهم معه (اعتمده المالك 30 ديسمبر، 1.0.23)
  Widget _line({Color? color, Widget? arrow}) => LayoutBuilder(
    builder: (context, c) => Row(
      children: [
        Expanded(
          child: Text(
            tr('تصفح جميع منتجات هذه العلامة التجارية'),
            style: TextStyle(
              fontSize: c.maxWidth < 300 ? 12.5 : 13.5,
              height: 1.5,
              fontWeight: FontWeight.w600,
              color: color ?? AppColors.text,
            ),
          ),
        ),
        const SizedBox(width: 8),
        arrow ?? Icon(_arrow, size: 22, color: color ?? AppColors.text),
      ],
    ),
  );

  /// البطاقة وتحتها خط خفيف ثم السطر (بدون رابط للعلامة: البطاقة وحدها)
  Widget _withLine(BuildContext context, Widget top, {Color? color, Color? line, Widget? arrow}) =>
      _open(context) == null
      ? top
      : Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            top,
            const SizedBox(height: 12),
            Divider(height: 1, thickness: 1, color: line ?? AppColors.border),
            const SizedBox(height: 10),
            _line(color: color, arrow: arrow),
          ],
        );

  Widget _box(BuildContext context, Widget child, {Color? color, Color? line, double pad = 12}) => Material(
    color: color ?? AppColors.card,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: BorderSide(color: line ?? AppColors.border),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: _open(context),
      child: Padding(padding: EdgeInsets.all(pad), child: child),
    ),
  );

  // ===== 0: الحالي =====

  Widget _classic(BuildContext context) {
    final logo = product.brandLogo ?? '';
    return Material(
      color: AppColors.soft,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: _open(context),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              // الشعار يملأ المربع كله بدون حشوة بيضاء حوله
              Container(
                width: 48,
                height: 48,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: AppColors.card,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.border),
                ),
                child: logo.isEmpty
                    ? Icon(Icons.verified_outlined, color: AppColors.muted)
                    : NetImage(logo, decode: NetImage.logo, fit: BoxFit.cover, width: 48, height: 48),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5, height: 1.3)),
                    Text(
                      tr('تصفح جميع منتجات هذه العلامة التجارية'),
                      style: TextStyle(color: AppColors.link, fontSize: 12, height: 1.3),
                    ),
                  ],
                ),
              ),
              Icon(_arrow, color: AppColors.muted),
            ],
          ),
        ),
      ),
    );
  }

  // ===== 1: الشعار والعدد وصور صغيرة من منتجات العلامة، =====

  Widget _photos(BuildContext context) => _box(
    context,
    LayoutBuilder(
      builder: (context, c) {
        const size = 46.0, step = 32.0;
        // المكان للاسم أولاً: صور أقل على الجوال الصغير ومع الخط المكبّر
        final fit =
            (c.maxWidth < 280 ? 1 : (c.maxWidth < 316 ? 2 : 3)) -
            (MediaQuery.textScalerOf(context).scale(10) > 13 ? 1 : 0);
        final pics = product.brandProducts.where((p) => p.image.isNotEmpty).take(fit).toList();
        final more = _count - pics.length;
        final tiles = <Widget>[
          for (final p in pics)
            Container(
              color: Colors.white,
              padding: const EdgeInsets.all(3),
              child: NetImage(p.image, decode: NetImage.thumb),
            ),
          if (pics.isNotEmpty && more > 0)
            Container(
              color: AppColors.text,
              alignment: Alignment.center,
              padding: const EdgeInsets.all(3),
              child: FittedBox(
                child: Text(
                  '+$more',
                  textDirection: TextDirection.ltr,
                  style: TextStyle(color: AppColors.card, fontSize: 13.5, fontWeight: FontWeight.w700),
                ),
              ),
            ),
        ];
        final top = Row(
          children: [
            _logo(52, 26),
            const SizedBox(width: 12),
            Expanded(child: _texts()),
            if (tiles.isNotEmpty) ...[
              const SizedBox(width: 8),
              ExcludeSemantics(
                child: SizedBox(
                  width: size + step * (tiles.length - 1),
                  height: size,
                  child: Stack(
                    children: [
                      for (final (i, t) in tiles.indexed)
                        PositionedDirectional(
                          start: step * i,
                          child: Container(
                            width: size,
                            height: size,
                            clipBehavior: Clip.antiAlias,
                            decoration: BoxDecoration(borderRadius: BorderRadius.circular(12)),
                            foregroundDecoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: t,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        );
        return _withLine(context, top);
      },
    ),
  );

  // ===== 2: نظيف مع زر أصفر =====

  Widget _button(BuildContext context) => _box(
    context,
    _withLine(
      context,
      Row(
        children: [
          _logo(52, 26),
          const SizedBox(width: 12),
          Expanded(child: _texts()),
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.36),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 7),
              decoration: BoxDecoration(color: const Color(0xFFFFD814), borderRadius: BorderRadius.circular(20)),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  tr('تسوّق العلامة'),
                  style: const TextStyle(
                    color: Color(0xFF0F1111),
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    height: 1.45,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  // ===== 3: لون العلامة من لوحة التحكم =====

  /// لون العلامة، ولون الكلام الواضح فوقه (أبيض أو أسود)
  @visibleForTesting
  static (Color, Color) colors(String hex) {
    final h = hex.replaceFirst('#', '');
    final v = h.length == 6 ? int.tryParse(h, radix: 16) : null;
    final bg = v == null ? const Color(0xFF232F3E) : Color(0xFF000000 | v);
    return (bg, 1.05 / (bg.computeLuminance() + 0.05) >= 4.5 ? Colors.white : const Color(0xFF0F1111));
  }

  Widget _colored(BuildContext context) {
    final (bg, fg) = colors(product.brandColor);
    // علامة لونها أسود أو أبيض: حد خفيف حتى تبين فوق الصفحة
    final line = Color.alphaBlend(fg.withValues(alpha: 0.18), bg);
    return _box(
      context,
      _withLine(
        context,
        Row(
          children: [
            _logo(58, 14, border: false),
            const SizedBox(width: 12),
            Expanded(child: _texts(color: fg)),
          ],
        ),
        color: fg,
        line: line,
        arrow: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
          child: Icon(_arrow, size: 20, color: fg == Colors.white ? const Color(0xFF0F1111) : Colors.white),
        ),
      ),
      color: bg,
      line: line,
      pad: 14,
    );
  }

  // ===== 4: منتجات العلامة بأسعارها =====

  Widget _strip(BuildContext context) {
    final items = product.brandProducts;
    final text = MediaQuery.textScalerOf(context);
    return Material(
      color: AppColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: _open(context),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Row(
                children: [
                  _logo(42, 21),
                  const SizedBox(width: 10),
                  Expanded(child: _texts()),
                ],
              ),
            ),
          ),
          if (items.isNotEmpty)
            SizedBox(
              height: _StripItem.size + 6 + text.scale(13) * 1.4 + text.scale(13.5) * 1.4 + 14,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, i) => CalmTap(child: _StripItem(items[i], key: ValueKey(items[i].id))),
              ),
            ),
          if (_open(context) != null)
            InkWell(
              onTap: _open(context),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Divider(height: 1, thickness: 1, color: AppColors.border),
                    Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: _line()),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _StripItem extends StatefulWidget {
  const _StripItem(this.p, {super.key});
  final Product p;

  static const size = 104.0;

  @override
  State<_StripItem> createState() => _StripItemState();
}

class _StripItemState extends State<_StripItem> {
  final _photos = PressPreload(); // صور المنتج تتحمل عند الضغط وليس أثناء السحب

  @override
  void dispose() {
    _photos.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.p;
    return Listener(
      onPointerDown: (e) => _photos.down(e, context, p),
      onPointerMove: _photos.move,
      onPointerUp: (_) => _photos.up(),
      onPointerCancel: (_) => _photos.cancel(),
      child: Semantics(
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => openProduct(context, p.slug, preview: p),
          child: SizedBox(
            width: _StripItem.size,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: _StripItem.size,
                  height: _StripItem.size,
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.white, // الصور على أبيض حتى في الليلي
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      NetImage(p.image, decode: NetImage.card),
                      PositionedDirectional(top: 0, start: 0, child: NewBadge.of(p)),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  p.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, height: 1.4, color: AppColors.text),
                ),
                // السعر يبان كاملاً دائماً: يصغر مع الخط المكبّر ولا ينقص
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    kwd(p.price),
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.4,
                      fontWeight: FontWeight.w700,
                      color: p.onSale ? AppColors.sale : AppColors.text,
                    ),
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
