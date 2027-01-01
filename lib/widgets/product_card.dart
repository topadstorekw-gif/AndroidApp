import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/cart.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../screens/product_screen.dart';
import 'card_colors.dart';
import 'card_designs.dart';
import 'cart_popup.dart';
import 'common.dart';
import 'favorite_button.dart';
import 'fly_to_cart.dart';
import 'product_styles.dart' show psWidth;

/// بطاقة منتج: الصورة، الاسم، السعر، وزر الإضافة للسلة.
/// الشكل يختاره المالك من لوحة التحكم (`CardDesigns.style`): 0 = التصميم الأساسي B، و1–12 في card_designs.dart.
/// كل الأشكال: تصغر قليلاً عند الضغط، وصورتها تنتقل لصفحة المنتج (Hero)، وشارة «جديد»/«آخر القطع».
class ProductCard extends StatelessWidget {
  const ProductCard({super.key, required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) => ColorPick(product: product, builder: (_, p) => _Card(p));
}

class _Card extends StatefulWidget {
  const _Card(this.product);

  final Product product;

  @override
  State<_Card> createState() => _CardState();
}

class _CardState extends State<_Card> {
  final _tag = Object();
  final _photos = PressPreload();
  bool _down = false;

  @override
  void dispose() {
    _photos.cancel();
    super.dispose();
  }

  void _press(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) => CardScope(
    tag: _tag,
    child: Listener(
      onPointerDown: (e) {
        _press(true);
        _photos.down(e, context, widget.product);
      },
      onPointerMove: _photos.move,
      onPointerUp: (_) {
        _press(false);
        _photos.up();
      },
      onPointerCancel: (_) {
        _press(false);
        _photos.cancel();
      },
      child: AnimatedScale(
        scale: _down ? 0.97 : 1,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: ValueListenableBuilder<int>(
          valueListenable: CardDesigns.style,
          builder: (context, v, _) => v == 0 ? _classic(context) : CardDesigns.build(context, widget.product, v),
        ),
      ),
    ),
  );

  Widget _classic(BuildContext context) {
    final p = widget.product;
    // تصميم B (اعتمده المالك): زوايا ناعمة وظل خفيف، الصورة داخل مربع فاتح،
    // سعر كبير والعملة صغيرة، وزر السلة الأصفر بجانب السعر (يسار بالعربي)
    return Material(
      color: AppColors.card,
      // إطار رمادي خفيف حول البطاقة (طلب المالك 0.11.20)، وأغمق شوي في الليلي
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: AppColors.dark ? const Color(0xFF2D3540) : const Color(0xFFE3E6E6)),
      ),
      elevation: 1.5,
      shadowColor: const Color(0x22000000),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openProduct(context, p.slug, preview: p, heroTag: _tag),
        child: Padding(
          padding: const EdgeInsets.all(7),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Stack(
                  children: [
                    // خلفية بيضاء مثل صور المنتجات نفسها، وتبقى بيضاء في الوضع الليلي
                    Positioned.fill(child: CardImage(p)),
                    if (p.onSale)
                      PositionedDirectional(
                        top: 6,
                        start: 6,
                        child: UnderNew(
                          p,
                          dy: 2,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                            decoration: BoxDecoration(color: AppColors.sale, borderRadius: BorderRadius.circular(20)),
                            child: Text(
                              tr('خصم {0}%', ['${p.discountPercent}']),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                height: 1.2,
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (p.isPreorder)
                      PositionedDirectional(
                        bottom: 6,
                        start: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(color: AppColors.warn, borderRadius: BorderRadius.circular(20)),
                          child: Text(
                            tr('حجز مسبق'),
                            style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
                          ),
                        ),
                      )
                    else if (!p.inStock)
                      Positioned.fill(
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.6),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            tr('نفدت الكمية'),
                            style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFFCC0C39)),
                          ),
                        ),
                      ),
                    PositionedDirectional(top: 4, end: 4, child: FavoriteButton(product: p, size: 30)),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CardColors(p),
                    SizedBox(
                      height: 34,
                      child: Text(
                        p.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, height: 1.35),
                      ),
                    ),
                    const SizedBox(height: 4),
                    SizedBox(
                      height: 40,
                      child: Row(
                        children: [
                          Expanded(child: _CardPrice(product: p)),
                          if (p.canBuy) _AddButton(product: p),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// سعر البطاقة: الرقم كبير والعملة صغيرة، والسعر القديم مشطوب تحته
class _CardPrice extends StatelessWidget {
  const _CardPrice({required this.product, this.reserve = false});

  final Product product;

  /// مكان السعر القديم محجوز إذا الخصم على لون ثاني من المنتج (صف القائمة: ارتفاعه من محتواه)
  final bool reserve;

  @override
  Widget build(BuildContext context) {
    final p = product;
    final color = p.onSale ? AppColors.sale : AppColors.text;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: p.price.toStringAsFixed(3),
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: color, height: 1.1),
                ),
                TextSpan(
                  text: L.en ? ' KWD' : ' د.ك',
                  style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: color),
                ),
              ],
            ),
          ),
        ),
        if (p.onSale || reserve && p.everOnSale)
          Text(
            p.onSale ? kwd(p.old!) : '',
            style: TextStyle(fontSize: 11, color: AppColors.muted, decoration: TextDecoration.lineThrough, height: 1.3),
          ),
      ],
    );
  }
}

/// زر الإضافة للسلة مع حركة: ينضغط الزر، تطير أيقونة السلة للأعلى، تنتشر حلقة حوله،
/// وتظهر علامة ✓ بارتداد ثم يرجع لشكله (اللون نفسه بدون أرقام — طلب المالك)
class _AddButton extends StatefulWidget {
  const _AddButton({required this.product});

  final Product product;

  @override
  State<_AddButton> createState() => _AddButtonState();
}

const _yellow = Color(0xFFFFD814);
const _yellowDark = Color(0xFFF7CA00);

/// أيقونة السلة مع دائرة «+» صغيرة في زاويتها
class _CartGlyph extends StatelessWidget {
  const _CartGlyph();

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 28,
    height: 26,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        const Positioned(
          left: 0,
          bottom: 0,
          child: Icon(Icons.shopping_cart_outlined, size: 23, color: Color(0xFF0F1111)),
        ),
        Positioned(
          right: -1,
          top: -2,
          child: Container(
            width: 13,
            height: 13,
            decoration: BoxDecoration(
              color: const Color(0xFF0F1111),
              shape: BoxShape.circle,
              border: Border.all(color: _yellow, width: 1.5),
            ),
            alignment: Alignment.center,
            child: const Icon(Icons.add_rounded, size: 10, color: _yellow),
          ),
        ),
      ],
    ),
  );
}

class _AddButtonState extends State<_AddButton> with SingleTickerProviderStateMixin {
  static const double _size = 38;
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));
  bool _down = false;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _tap() {
    if (widget.product.options) {
      openProduct(context, widget.product.slug, preview: widget.product); // يختار اللون أولاً
      return;
    }
    final added = context.read<Cart>().add(widget.product, 1);
    if (added > 0) HapticFeedback.lightImpact(); // اهتزاز خفيف عند الإضافة
    if (added > 0) {
      _c.forward(from: 0);
      CartFly.fly(context, widget.product.image);
      CartPopup.show(context, product: widget.product);
    } else {
      toast(context, tr('لا توجد كمية إضافية متوفرة'));
    }
  }

  /// قيمة من 0 إلى 1 داخل جزء من مدة الحركة
  double _seg(double t, double a, double b, [Curve curve = Curves.linear]) =>
      curve.transform(((t - a) / (b - a)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: _tap,
      child: AnimatedScale(
        scale: _down ? 0.86 : 1,
        duration: const Duration(milliseconds: 110),
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final t = _c.value;
            final running = _c.isAnimating;
            // الحلقة تنتشر وتختفي
            final ring = _seg(t, 0, 0.45, Curves.easeOut);
            // أيقونة السلة تطير للأعلى وتختفي
            final fly = _seg(t, 0, 0.3, Curves.easeIn);
            // علامة ✓ تظهر بارتداد ثم تختفي، والسلة ترجع
            final check = running ? _seg(t, 0.2, 0.45, Curves.elasticOut) * (1 - _seg(t, 0.8, 1)) : 0.0;
            final back = running ? _seg(t, 0.8, 1, Curves.easeOutBack) : 1.0;
            // ارتداد الزر نفسه
            final bump = running ? 1 + 0.18 * Curves.easeOut.transform(1 - (_seg(t, 0.15, 0.5) - 0.5).abs() * 2) : 1.0;
            return SizedBox(
              width: _size,
              height: _size,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  if (running && ring < 1)
                    Container(
                      width: _size + 24 * ring,
                      height: _size + 24 * ring,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _yellowDark.withValues(alpha: 1 - ring),
                          width: 3 * (1 - ring) + 0.5,
                        ),
                      ),
                    ),
                  Transform.scale(
                    scale: bump,
                    child: Container(
                      width: _size,
                      height: _size,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        // أصفر أمازون مع تدرّج خفيف وإطار وظل
                        gradient: const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0xFFFFE34F), _yellow],
                        ),
                        border: Border.all(color: _yellowDark),
                        boxShadow: const [BoxShadow(color: Color(0x33B38F00), blurRadius: 8, offset: Offset(0, 3))],
                      ),
                      alignment: Alignment.center,
                      child: Stack(
                        alignment: Alignment.center,
                        clipBehavior: Clip.none,
                        children: [
                          if (running && t < 0.3)
                            Transform.translate(
                              offset: Offset(0, -30 * fly),
                              child: Opacity(
                                opacity: 1 - fly,
                                child: Transform.rotate(angle: -0.5 * fly, child: const _CartGlyph()),
                              ),
                            ),
                          if (check > 0.01)
                            Transform.scale(
                              scale: check,
                              child: const Icon(Icons.check_rounded, size: 26, color: Color(0xFF0F1111)),
                            ),
                          if (!running || t >= 0.8) Transform.scale(scale: back, child: const _CartGlyph()),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// عرض «قائمة» في صفحات الأقسام (0.11.56): صف لكل منتج — الصورة جهة البداية، والاسم أطول (3 أسطر) والعلامة والسعر وزر السلة بجانبها
class ProductRow extends StatelessWidget {
  const ProductRow({super.key, required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) => ColorPick(product: product, builder: (_, p) => _Row(p));
}

class _Row extends StatefulWidget {
  const _Row(this.product);

  final Product product;

  @override
  State<_Row> createState() => _RowState();
}

class _RowState extends State<_Row> {
  final _tag = Object();
  final _photos = PressPreload();
  bool _down = false;

  @override
  void dispose() {
    _photos.cancel();
    super.dispose();
  }

  void _press(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    return CardScope(
      tag: _tag,
      child: Listener(
        onPointerDown: (e) {
          _press(true);
          _photos.down(e, context, p);
        },
        onPointerMove: _photos.move,
        onPointerUp: (_) {
          _press(false);
          _photos.up();
        },
        onPointerCancel: (_) {
          _press(false);
          _photos.cancel();
        },
        child: AnimatedScale(
          scale: _down ? 0.985 : 1,
          duration: const Duration(milliseconds: 120),
          child: Material(
            color: AppColors.card,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: AppColors.dark ? const Color(0xFF2D3540) : const Color(0xFFE3E6E6)),
            ),
            elevation: 1,
            shadowColor: const Color(0x1A000000),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => openProduct(context, p.slug, preview: p, heroTag: _tag),
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 112,
                      height: 112,
                      child: Stack(
                        children: [
                          Positioned.fill(child: CardImage(p, pad: 6)),
                          if (p.onSale)
                            PositionedDirectional(
                              top: 5,
                              start: 5,
                              child: UnderNew(
                                p,
                                dy: 1,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: AppColors.sale,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    tr('خصم {0}%', ['${p.discountPercent}']),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      height: 1.2,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          if (p.isPreorder)
                            PositionedDirectional(
                              bottom: 5,
                              start: 5,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppColors.warn,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  tr('حجز مسبق'),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          PositionedDirectional(top: 2, end: 2, child: FavoriteButton(product: p, size: 28)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 112),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  p.name,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, height: 1.4),
                                ),
                                if (p.brand.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 2),
                                    child: Text(
                                      p.brand,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: AppColors.muted,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                CardColors(p, gap: 0),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Expanded(child: _CardPrice(product: p, reserve: true)),
                                if (p.canBuy)
                                  _AddButton(product: p)
                                else
                                  Text(
                                    tr('نفدت الكمية'),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFFCC0C39),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// طريقة عرض صفحات الأقسام: شبكة أو قائمة — يختارها العميل وتُحفظ في الجهاز (0.11.56)
class ListingView {
  ListingView._();

  static final list = ValueNotifier<bool>(false);
  static bool _loaded = false;

  static Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      list.value = prefs.getBool('listing_list_v1') ?? false;
    } catch (_) {}
  }

  static Future<void> toggle() async {
    list.value = !list.value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('listing_list_v1', list.value);
    } catch (_) {}
  }
}

/// شبكة منتجات بعمودين
class ProductGrid extends StatelessWidget {
  const ProductGrid({super.key, required this.products, this.shrink = false});

  final List<Product> products;
  final bool shrink;

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final cols = productColumns(w);
    return GridView.builder(
      scrollCacheExtent: const ScrollCacheExtent.pixels(900),
      shrinkWrap: shrink,
      physics: shrink ? const NeverScrollableScrollPhysics() : null,
      padding: const EdgeInsets.all(10),
      gridDelegate: CardGrid(columns: cols, products: products),
      itemCount: products.length,
      itemBuilder: (_, i) => ProductCard(product: products[i]),
    );
  }
}

/// صف منتجات أفقي
class ProductStrip extends StatelessWidget {
  const ProductStrip({super.key, required this.products});

  final List<Product> products;

  static const _gap = 10.0;

  /// عرض البطاقة = عرض باقي أشكال البطاقات في الصف (psWidth: 42% من الشاشة، و200 للشاشات الكبيرة)، ولا يقل عن 152
  static double cardWidth(double available) => math.max(152, psWidth(available));

  /// 250 للبطاقة بعرض 152، ويزيد بقدر زيادة العرض: الزيادة كلها لصورة المنتج.
  /// والشكل 2 أطول 8: مسافات السعر المتساوية لا تأخذ من الصورة
  /// و[colors]: فيه منتج له ألوان، فصف الألوان تحت الصورة لا يصغّرها
  static double rowHeight(double available, {bool colors = false}) =>
      250 + cardWidth(available) - 152 + (CardDesigns.style.value == 2 ? 8 : 0) + (colors ? CardColors.extra : 0);

  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder<int>(valueListenable: CardDesigns.style, builder: (_, _, _) => _row());

  Widget _row() => LayoutBuilder(
    builder: (context, c) {
      final card = cardWidth(c.maxWidth);
      return SizedBox(
        height: rowHeight(c.maxWidth, colors: products.any((p) => p.hasColors)),
        // تمرير مضبوط: يقف على بداية بطاقة، والسحب السريع يكمل بنعومة عدة بطاقات.
        // عرض ثابت لكل بطاقة (البطاقة + المسافة) حتى يعرف الصف طوله من البداية ويقف التمرير على البطاقات بدقة
        child: ListView.builder(
          // فلاتر يبقي فيزياء التمرير القديمة: إذا تغيّر العرض (تدوير أو طي) يبدأ الصف من جديد
          key: ValueKey(card),
          scrollDirection: Axis.horizontal,
          scrollCacheExtent: const ScrollCacheExtent.pixels(500), // البطاقات اللي بعدها تتحمل صورها مسبقاً
          physics: CardSnapPhysics(itemExtent: card + _gap),
          padding: const EdgeInsetsDirectional.fromSTEB(10, 2, 0, 6),
          itemExtent: card + _gap,
          itemCount: products.length,
          itemBuilder: (_, i) => Padding(
            padding: const EdgeInsetsDirectional.only(end: _gap),
            child: ProductCard(product: products[i]),
          ),
        ),
      );
    },
  );
}

/// فيزياء صفوف المنتجات: الصف يكمل مع سرعة الإصبع ويهدأ بالتدريج، ويقف على بداية بطاقة.
/// السحبة الخفيفة بطاقة، والمتوسطة 3–4، والقوية لين عرضين للشاشة كحد أقصى (1.0.34؛ كانت بطاقتين كحد أقصى
/// بنابض سريع فيحس العميل أن الصف يمشي منتج منتج). تعمل مع اليمين لليسار لأن الإزاحة تُحسب من بداية الصف.
class CardSnapPhysics extends ScrollPhysics {
  const CardSnapPhysics({required this.itemExtent, super.parent});

  final double itemExtent;

  /// كم يكمل الصف بعد الإفلات: السرعة × هذا الوقت (ثانية). أعلى = ينزلق أكثر
  static const _carry = 0.26;

  /// شكل التباطؤ: أعلى = نهاية أنعم وأطول
  static const _ease = 3.5;

  static final _settle = SpringDescription.withDampingRatio(mass: 1, stiffness: 120, ratio: 1);
  static final _edge = SpringDescription.withDampingRatio(mass: 1, stiffness: 200, ratio: 1);

  /// تغيّر عرض البطاقة (تدوير الجوال أو طيّه) = فيزياء جديدة
  @override
  bool shouldUpdate(CardSnapPhysics old) => itemExtent != old.itemExtent || super.shouldUpdate(old);

  @override
  CardSnapPhysics applyTo(ScrollPhysics? ancestor) =>
      CardSnapPhysics(itemExtent: itemExtent, parent: buildParent(ancestor));

  /// بداية البطاقة الأقرب لمكان وقوف الصف الطبيعي
  double _target(ScrollMetrics p, double velocity, Tolerance t) {
    if (velocity.abs() <= t.velocity) return (p.pixels / itemExtent).roundToDouble() * itemExtent;
    final most = math.max(p.viewportDimension * 2, itemExtent * 2);
    final go = (velocity * _carry).clamp(-most, most);
    var card = ((p.pixels + go) / itemExtent).roundToDouble();
    // لا يرجع عكس السحبة ولا يوقف قبل مكانه بكثير (يحسه العميل تعليقة)
    if ((card * itemExtent - p.pixels) * velocity.sign < go.abs() * 0.6) card += velocity.sign;
    return card * itemExtent;
  }

  @override
  Simulation? createBallisticSimulation(ScrollMetrics position, double velocity) {
    if ((velocity <= 0 && position.pixels <= position.minScrollExtent) ||
        (velocity >= 0 && position.pixels >= position.maxScrollExtent)) {
      return super.createBallisticSimulation(position, velocity);
    }
    final t = toleranceFor(position);
    final free = _target(position, velocity, t);
    final target = free.clamp(position.minScrollExtent, position.maxScrollExtent);
    final distance = target - position.pixels;
    if (distance.abs() < t.distance) return null;
    // يبدأ بسرعة الإصبع نفسها وينتهي عند البطاقة بالضبط
    final time = velocity.abs() <= t.velocity ? double.infinity : _ease * distance / velocity;
    if (time >= 0.4 && time <= 1.2) return _CardGlide(position.pixels, distance, time, _ease, tolerance: t);
    // إفلات بطيء، أو آخر الصف: نابض هادئ بدون ارتداد على البطاقات
    return ScrollSpringSimulation(target == free ? _settle : _edge, position.pixels, target, velocity, tolerance: t);
  }

  @override
  bool get allowImplicitScrolling => false;
}

/// تباطؤ متدرج من سرعة الإصبع إلى الوقوف على مسافة معروفة
class _CardGlide extends Simulation {
  _CardGlide(this.start, this.distance, this.time, this.ease, {super.tolerance});

  final double start, distance, time, ease;

  double _left(double t) => math.max(0, 1 - t / time);

  @override
  double x(double t) => isDone(t) ? start + distance : start + distance * (1 - math.pow(_left(t), ease));

  @override
  double dx(double t) => isDone(t) ? 0 : distance * ease / time * math.pow(_left(t), ease - 1);

  @override
  bool isDone(double t) => distance.abs() * math.pow(_left(t), ease) < tolerance.distance;
}
