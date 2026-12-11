import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/cart.dart';
import '../core/discount.dart';
import '../core/i18n.dart';
import '../core/local_store.dart';
import '../core/models.dart';
import '../core/store_settings.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import '../widgets/discount_widgets.dart';
import 'checkout_screen.dart';
import 'product_screen.dart';

/// أيقونة السلة مع عدد المنتجات (في أعلى الصفحات)
class CartAction extends StatelessWidget {
  const CartAction({super.key});

  @override
  Widget build(BuildContext context) {
    final count = context.select<Cart, int>((c) => c.count);
    return IconButton(
      tooltip: tr('السلة'),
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

class CartScreen extends StatefulWidget {
  const CartScreen({super.key, this.inTab = false});

  /// داخل تبويب السلة (بدون زر رجوع)
  final bool inTab;

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  final _discount = DiscountState(StoreSettings.couponsEnabled(StoreSettings.cached));
  DeliveryNoticeData? _notice = DeliveryNoticeData.from(StoreSettings.cached);
  String _country = 'KW';
  late final Cart _cart;

  @override
  void initState() {
    super.initState();
    _cart = context.read<Cart>();
    _cart.addListener(_cartChanged);
    _discount.addListener(_changed);
    _load();
  }

  @override
  void dispose() {
    _cart.removeListener(_cartChanged);
    _discount.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  /// الحد الأدنى للطلب لدولة الشحن (من settings/public.min_order)
  double _minOrder = 0;

  void _cartChanged() => _discount.refresh(_cart, country: _country);

  Future<void> _load({bool fresh = false}) async {
    final saved = toS((await LocalStore.address())['country']);
    if (saved.isNotEmpty) _country = saved;
    _discount.refresh(_cart, country: _country, now: true);
    try {
      final s = await StoreSettings.get(fresh: fresh);
      if (!mounted) return;
      setState(() {
        _notice = DeliveryNoticeData.from(s);
        _minOrder = s['min_order'] is Map ? toD((s['min_order'] as Map)[_country]) : 0;
        _discount.codesEnabled = StoreSettings.couponsEnabled(s);
      });
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<Cart>();
    final inTab = widget.inTab;
    final discount = _discount.amount(cart.subtotal);
    final notice = DeliveryNotice(data: _notice, country: _country, cart: true, onExpired: () => _load(fresh: true));
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !inTab,
        title: Text(cart.isEmpty ? tr('سلة المشتريات') : tr('سلة المشتريات ({0})', [cart.count])),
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
                    Text(tr('سلتك فارغة'), style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    Text(tr('تصفّح المنتجات وأضف ما يعجبك.'), style: TextStyle(color: AppColors.muted)),
                    if (!inTab) ...[
                      const SizedBox(height: 16),
                      FilledButton(
                        style: FilledButton.styleFrom(minimumSize: const Size(180, 46)),
                        onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
                        child: Text(tr('متابعة التسوق')),
                      ),
                    ],
                  ],
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(10),
              children: [
                notice,
                for (final item in cart.items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _CartRow(item: item),
                  ),
                if (_minOrder > 0 && cart.subtotal + 0.0005 < _minOrder)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: MinOrderNote(min: _minOrder, subtotal: cart.subtotal),
                  ),
                if (_discount.codesEnabled)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: CouponBox(discount: _discount, country: _country),
                    ),
                  ),
              ],
            ),
      bottomNavigationBar: cart.isEmpty
          ? null
          : SafeArea(
              child: Container(
                color: AppColors.card,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    OfferLine(discount: _discount),
                    if (discount > 0)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          children: [
                            Text(tr('الخصم'), style: TextStyle(color: AppColors.success)),
                            const Spacer(),
                            Text(
                              '− ${kwd(discount)}',
                              style: TextStyle(color: AppColors.success, fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                      ),
                    Row(
                      children: [
                        Text(
                          discount > 0 ? tr('المجموع بعد الخصم') : tr('المجموع الفرعي'),
                          style: const TextStyle(fontSize: 16),
                        ),
                        const Spacer(),
                        if (discount > 0) ...[
                          Text(
                            kwd(cart.subtotal),
                            style: TextStyle(
                              color: AppColors.muted,
                              decoration: TextDecoration.lineThrough,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                        Text(
                          kwd(cart.subtotal - discount),
                          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        _discount.freeShipping
                            ? tr('التوصيل مجاني لهذا الطلب 🎉')
                            : tr('التوصيل يُحسب في الخطوة التالية'),
                        style: TextStyle(
                          color: _discount.freeShipping ? AppColors.success : AppColors.muted,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    FilledButton(
                      onPressed: () =>
                          Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CheckoutScreen())),
                      child: Text(tr('إتمام الطلب')),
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
                  if (item.preorder)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        tr('حجز مسبق — يُشحن عند توفره'),
                        style: TextStyle(color: AppColors.warn, fontSize: 12.5, fontWeight: FontWeight.w600),
                      ),
                    ),
                  if (!item.preorder && item.stock > 0 && item.stock <= 5)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        tr('المتوفر {0} فقط', [item.stock]),
                        style: TextStyle(color: AppColors.sale, fontSize: 12.5),
                      ),
                    ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      QtyStepper(
                        value: item.qty,
                        max: item.preorder ? 10 : (item.stock <= 0 ? 99 : item.stock.clamp(1, 99)),
                        onChanged: (v) => cart.setQty(item.id, v),
                        onRemove: () => cart.remove(item.id),
                      ),
                      const Spacer(),
                      Text(kwd(item.total), style: const TextStyle(fontWeight: FontWeight.w700)),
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
