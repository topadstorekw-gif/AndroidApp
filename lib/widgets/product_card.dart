import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/cart.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../screens/product_screen.dart';
import 'cart_popup.dart';
import 'common.dart';
import 'favorite_button.dart';

/// بطاقة منتج مصغّرة بأسلوب أمازون: الصورة على مربع رمادي فاتح، عنوان سطرين، نجوم،
/// السعر (العدد كبير والكسر والعملة صغيرة)، وزر «أضف» كبسولة صفراء بجانب السعر
class ProductCard extends StatelessWidget {
  const ProductCard({super.key, required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    final p = product;
    return Material(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openProduct(context, p.slug, preview: p),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Container(
                      color: const Color(0xFFF3F4F4),
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                      child: NetImage(p.image),
                    ),
                  ),
                  if (p.onSale)
                    PositionedDirectional(
                      top: 0,
                      start: 0,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: const BoxDecoration(
                          color: Color(0xFFCC0C39),
                          borderRadius: BorderRadiusDirectional.only(bottomEnd: Radius.circular(6)),
                        ),
                        child: Text(
                          tr('خصم {0}%', ['${p.discountPercent}']),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ),
                  if (p.isPreorder)
                    PositionedDirectional(
                      bottom: 6,
                      start: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(
                          color: const Color(0xFF232F3E),
                          borderRadius: BorderRadius.circular(3),
                        ),
                        child: Text(
                          tr('حجز مسبق'),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            height: 1.4,
                          ),
                        ),
                      ),
                    )
                  else if (!p.inStock)
                    Positioned.fill(
                      child: Container(
                        color: Colors.white.withValues(alpha: 0.6),
                        alignment: Alignment.center,
                        child: Text(
                          tr('نفدت الكمية'),
                          style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFFCC0C39)),
                        ),
                      ),
                    ),
                  PositionedDirectional(top: 2, end: 2, child: FavoriteButton(product: p, size: 28)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    height: 34,
                    child: Text(
                      p.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        height: 1.35,
                        color: AppColors.text,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  // النجوم فقط للمنتج المقيَّم (والمكان محجوز حتى تتساوى البطاقات)
                  if (p.ratingCount > 0)
                    Stars(avg: p.ratingAvg ?? 0, count: p.ratingCount)
                  else
                    const SizedBox(height: 16),
                  const SizedBox(height: 4),
                  SizedBox(
                    height: 36,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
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
    );
  }
}

/// نجوم التقييم (برتقالي أمازون) وعدد التقييمات بلون الرابط
class Stars extends StatelessWidget {
  const Stars({super.key, required this.avg, required this.count, this.size = 13});

  final double avg;
  final int count;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: size + 3,
    child: Row(
      children: [
        for (var i = 1; i <= 5; i++)
          Icon(
            avg >= i - 0.25
                ? Icons.star_rounded
                : (avg >= i - 0.75 ? Icons.star_half_rounded : Icons.star_outline_rounded),
            size: size,
            color: const Color(0xFFFFA41C),
          ),
        const SizedBox(width: 4),
        Text(
          count > 0 ? '$count' : tr('جديد'),
          style: TextStyle(fontSize: size - 1.5, color: AppColors.link, height: 1.1),
        ),
      ],
    ),
  );
}

/// سعر أمازون: الجزء الصحيح كبير، والكسر والعملة صغيرة مرفوعة، والسعر القديم مشطوب تحته
class AmazonPrice extends StatelessWidget {
  const AmazonPrice({super.key, required this.price, this.old, this.size = 18});

  final double price;
  final double? old;
  final double size;

  @override
  Widget build(BuildContext context) {
    final s = price.toStringAsFixed(3).split('.');
    final sale = old != null && old! > price;
    final small = TextStyle(fontSize: size * 0.55, fontWeight: FontWeight.w600, color: AppColors.text, height: 1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            textDirection: TextDirection.ltr,
            children: [
              Text(
                s[0],
                textDirection: TextDirection.ltr,
                style: TextStyle(fontSize: size, fontWeight: FontWeight.w600, color: AppColors.text, height: 1),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Text('.${s[1]}', style: small, textDirection: TextDirection.ltr),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 1, left: 3),
                child: Text(L.en ? 'KWD' : 'د.ك', style: small),
              ),
            ],
          ),
        ),
        if (sale)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              kwd(old!),
              style: TextStyle(
                fontSize: size * 0.58,
                color: AppColors.muted,
                decoration: TextDecoration.lineThrough,
                height: 1.1,
              ),
            ),
          ),
      ],
    );
  }
}

class _CardPrice extends StatelessWidget {
  const _CardPrice({required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: AmazonPrice(price: product.price, old: product.onSale ? product.old : null),
  );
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

class _AddButtonState extends State<_AddButton> with SingleTickerProviderStateMixin {
  static const double _size = 30;
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));
  bool _down = false;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _tap() {
    final added = context.read<Cart>().add(widget.product, 1);
    if (added > 0) {
      _c.forward(from: 0);
      CartPopup.show(context, product: widget.product);
    } else {
      toast(context, tr('لا توجد كمية إضافية متوفرة'));
    }
  }

  @override
  Widget build(BuildContext context) {
    // كبسولة صفراء صغيرة «أضف» بأيقونة السلة؛ بعد الإضافة تتحول لعلامة ✓ خضراء لحظة
    return GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: _tap,
      child: AnimatedScale(
        scale: _down ? 0.92 : 1,
        duration: const Duration(milliseconds: 110),
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final done = _c.isAnimating && _c.value < 0.85;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              height: _size,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: done ? const Color(0xFF067D62) : _yellow,
                borderRadius: BorderRadius.circular(_size / 2),
                border: Border.all(color: done ? const Color(0xFF067D62) : const Color(0xFFFCD200)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    done ? Icons.check_rounded : Icons.add_shopping_cart_rounded,
                    size: 16,
                    color: done ? Colors.white : const Color(0xFF0F1111),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    done ? tr('أُضيف') : tr('أضف'),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      height: 1.1,
                      color: done ? Colors.white : const Color(0xFF0F1111),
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

/// شبكة منتجات بعمودين
class ProductGrid extends StatelessWidget {
  const ProductGrid({super.key, required this.products, this.shrink = false});

  final List<Product> products;
  final bool shrink;

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final cols = w >= 900 ? 4 : (w >= 600 ? 3 : 2);
    return GridView.builder(
      shrinkWrap: shrink,
      physics: shrink ? const NeverScrollableScrollPhysics() : null,
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: cols,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 0.78,
      ),
      itemCount: products.length,
      itemBuilder: (_, i) => ProductCard(product: products[i]),
    );
  }
}

/// صف منتجات أفقي
class ProductStrip extends StatelessWidget {
  const ProductStrip({super.key, required this.products});

  final List<Product> products;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 236,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(8, 2, 8, 8),
      itemCount: products.length,
      separatorBuilder: (_, _) => const SizedBox(width: 8),
      itemBuilder: (_, i) => SizedBox(width: 150, child: ProductCard(product: products[i])),
    ),
  );
}
