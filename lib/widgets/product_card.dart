import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/cart.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../screens/product_screen.dart';
import 'cart_popup.dart';
import 'common.dart';

/// بطاقة منتج: الصورة، الاسم، السعر، وزر الإضافة للسلة
class ProductCard extends StatelessWidget {
  const ProductCard({super.key, required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    final p = product;
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Color(0xFFE7E9EC)),
      ),
      child: InkWell(
        onTap: () => openProduct(context, p.slug, preview: p),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 1,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Padding(padding: const EdgeInsets.all(8), child: NetImage(p.image)),
                  ),
                  if (p.onSale)
                    PositionedDirectional(
                      top: 8,
                      start: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(color: AppColors.sale, borderRadius: BorderRadius.circular(4)),
                        child: Text(
                          '-${p.discountPercent}%',
                          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  if (!p.inStock)
                    Positioned.fill(
                      child: Container(
                        color: Colors.white.withValues(alpha: 0.6),
                        alignment: Alignment.center,
                        child: const Text(
                          'نفدت الكمية',
                          style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.sale),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 2, 10, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13.5, height: 1.35),
                    ),
                    const Spacer(),
                    Row(
                      children: [
                        Expanded(
                          child: PriceView(price: p.price, old: p.old, size: 15),
                        ),
                        if (p.inStock) _AddButton(product: p),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddButton extends StatelessWidget {
  const _AddButton({required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    final inCart = context.select<Cart, int>((c) => c.qtyOf(product.id));
    return SizedBox(
      width: 36,
      height: 36,
      child: Material(
        color: inCart > 0 ? AppColors.green : AppColors.accent,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () {
            final added = context.read<Cart>().add(product, 1);
            if (added > 0) {
              CartPopup.show(context, product: product);
            } else {
              toast(context, 'لا توجد كمية إضافية متوفرة');
            }
          },
          child: inCart > 0
              ? Center(
                  child: Text(
                    '$inCart',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                  ),
                )
              : const Icon(Icons.add_shopping_cart, size: 19, color: AppColors.text),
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
      padding: const EdgeInsets.all(10),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: cols,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 0.64,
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
    height: 268,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      itemCount: products.length,
      separatorBuilder: (_, _) => const SizedBox(width: 10),
      itemBuilder: (_, i) => SizedBox(width: 165, child: ProductCard(product: products[i])),
    ),
  );
}
