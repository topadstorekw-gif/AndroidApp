import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/cart.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import 'checkout_screen.dart';
import 'product_screen.dart';

/// أيقونة السلة مع عدد المنتجات (في أعلى الصفحات)
class CartAction extends StatelessWidget {
  const CartAction({super.key});

  @override
  Widget build(BuildContext context) {
    final count = context.select<Cart, int>((c) => c.count);
    return IconButton(
      tooltip: 'السلة',
      onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CartScreen())),
      icon: Badge(
        isLabelVisible: count > 0,
        label: Text('$count'),
        backgroundColor: AppColors.orange,
        textColor: AppColors.text,
        child: const Icon(Icons.shopping_cart_outlined),
      ),
    );
  }
}

class CartScreen extends StatelessWidget {
  const CartScreen({super.key, this.inTab = false});

  /// داخل تبويب السلة (بدون زر رجوع)
  final bool inTab;

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<Cart>();
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !inTab,
        title: Text(cart.isEmpty ? 'سلة المشتريات' : 'سلة المشتريات (${cart.count})'),
      ),
      body: cart.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.shopping_cart_outlined, size: 72, color: Color(0xFFB0B5B5)),
                    const SizedBox(height: 12),
                    const Text('سلتك فارغة', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 6),
                    const Text('تصفّح المنتجات وأضف ما يعجبك.', style: TextStyle(color: AppColors.muted)),
                    if (!inTab) ...[
                      const SizedBox(height: 16),
                      FilledButton(
                        style: FilledButton.styleFrom(minimumSize: const Size(180, 46)),
                        onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
                        child: const Text('متابعة التسوق'),
                      ),
                    ],
                  ],
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(10),
              itemCount: cart.items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, i) => _CartRow(item: cart.items[i]),
            ),
      bottomNavigationBar: cart.isEmpty
          ? null
          : SafeArea(
              child: Container(
                color: Colors.white,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        const Text('المجموع الفرعي', style: TextStyle(fontSize: 16)),
                        const Spacer(),
                        Text(kwd(cart.subtotal), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        'التوصيل يُحسب في الخطوة التالية',
                        style: TextStyle(color: AppColors.muted, fontSize: 12.5),
                      ),
                    ),
                    const SizedBox(height: 10),
                    FilledButton(
                      onPressed: () =>
                          Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CheckoutScreen())),
                      child: const Text('إتمام الطلب'),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

class _CartRow extends StatelessWidget {
  const _CartRow({required this.item});
  final CartItem item;

  @override
  Widget build(BuildContext context) {
    final cart = context.read<Cart>();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: () => openProduct(context, item.slug),
              child: SizedBox(width: 88, height: 88, child: NetImage(item.image)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(height: 1.35)),
                  const SizedBox(height: 6),
                  PriceView(price: item.price, old: item.old, size: 16),
                  if (item.stock > 0 && item.stock <= 5)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        'المتوفر ${item.stock} فقط',
                        style: const TextStyle(color: AppColors.sale, fontSize: 12.5),
                      ),
                    ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      QtyStepper(
                        value: item.qty,
                        max: item.stock <= 0 ? 99 : item.stock.clamp(1, 99),
                        onChanged: (v) => cart.setQty(item.id, v),
                        onRemove: () => cart.remove(item.id),
                      ),
                      const Spacer(),
                      Text(kwd(item.total), style: const TextStyle(fontWeight: FontWeight.w800)),
                    ],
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
