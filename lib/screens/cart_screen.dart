import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/cart.dart';
import '../core/discount.dart';
import '../core/i18n.dart';
import '../core/local_store.dart';
import '../core/models.dart';
import '../core/store_settings.dart';
import '../core/theme.dart';
import '../widgets/bottom_bar.dart';
import '../widgets/share_list.dart';
import '../widgets/common.dart';
import '../widgets/discount_widgets.dart';
import '../widgets/empty_picks.dart';
import '../widgets/keyboard.dart';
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
        textColor: AppColors.onAccent,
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

  /// ترتيب تبويب السلة في الشريط السفلي (`shellItems`)
  static const _tab = 3;

  /// لف الآيباد يغيّر مكان الخانة: الكود المكتوب يبقى
  final _couponKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _cart = context.read<Cart>();
    _cart.addListener(_cartChanged);
    _discount.addListener(_changed);
    if (widget.inTab) shellTab.addListener(_shown);
    _load();
  }

  @override
  void dispose() {
    shellTab.removeListener(_shown);
    _cart.removeListener(_cartChanged);
    _discount.dispose();
    super.dispose();
  }

  /// التبويب يبقى مفتوحاً طول ما التطبيق شغّال: نعيد قراءة الدولة والحد الأدنى والخصم كل ما رجع له العميل
  void _shown() {
    if (shellTab.value == _tab) _load();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  /// الحد الأدنى للطلب لدولة الشحن (من settings/public.min_order)
  double _minOrder = 0;

  void _cartChanged() => _discount.refresh(_cart, country: _country);

  Future<void> _load({bool fresh = false}) async {
    final saved = toS((await LocalStore.address())['country']);
    if (!mounted) return;
    if (saved.isNotEmpty && saved != _country) setState(() => _country = saved);
    _discount.refresh(_cart, country: _country, now: true, force: true);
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
    final size = MediaQuery.sizeOf(context);
    final two = twoColumns(context);
    final slim = !two && size.height < 500 && size.width > size.height;
    final notice = DeliveryNotice(data: _notice, country: _country, cart: true, onExpired: () => _load(fresh: true));
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !inTab,
        title: Text(cart.isEmpty ? tr('سلة المشتريات') : tr('سلة المشتريات ({0})', [cart.count])),
        actions: [
          if (!cart.isEmpty) ShareListButton(tooltip: tr('شارك السلة'), onShare: (c) => shareCart(c, cart.items)),
        ],
      ),
      body: cart.isEmpty
          // السلة الفارغة: الرسالة و«الأكثر مبيعاً» تحتها (0.11.56)
          ? EmptyWithBestSellers(
              empty: EmptyState(
                icon: Icons.shopping_cart_outlined,
                title: tr('سلتك فارغة'),
                message: tr('تصفّح المنتجات وأضف ما يعجبك.'),
                action: tr('تسوق الآن'),
                onAction: () => inTab ? openHomeTab(context) : Navigator.of(context).popUntil((r) => r.isFirst),
              ),
            )
          : TapToHideKeyboard(child: two ? _twoColumns(cart, notice) : _list(cart, notice, slim: slim)),
      bottomNavigationBar: cart.isEmpty || two
          ? null
          // ملخص السلة (0.11.32): لوحة بزوايا علوية وظل خفيف، وداخلها صندوق فاتح يربط «المجموع الفرعي» بقيمته
          // وملاحظة التوصيل بأيقونة، ثم زر «إتمام الطلب» بعرض كامل
          : DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.card,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
                boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 16, offset: Offset(0, -4))],
              ),
              child: slim
                  ? _slimBar(cart)
                  : SafeArea(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(wideSide(context, 760, 14), 12, wideSide(context, 760, 14), 10),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [..._summary(cart), const SizedBox(height: 10), _checkoutButton()],
                        ),
                      ),
                    ),
            ),
    );
  }

  /// زر أمازون الأصفر (0.11.47) — نفس «تأكيد الطلب» و«تسجيل الدخول»
  Widget _checkoutButton({double height = 50}) => AmazonButton(
    height: height,
    label: tr('إتمام الطلب'),
    trailingIcon: Icons.arrow_forward_rounded,
    onTap: _checkout,
  );

  Future<void> _checkout() async {
    hideKeyboard();
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const CheckoutScreen()));
    // قد تتغير الدولة أو الكود أو الأسعار من صفحة الدفع
    if (mounted) _load();
  }

  /// [slim]: الملخص الكامل آخر المنتجات، لأن الشريط السفلي سطر واحد
  Widget _list(Cart cart, Widget notice, {bool slim = false}) => ListView(
    padding: EdgeInsets.fromLTRB(
      wideSide(context, 760, 10),
      10,
      wideSide(context, 760, 10),
      10 + MediaQuery.paddingOf(context).bottom,
    ),
    children: [
      notice,
      ..._rows(cart),
      if (_belowMin(cart)) Padding(padding: const EdgeInsets.only(bottom: 8), child: _minNote(cart)),
      if (_discount.codesEnabled) _couponCard(),
      if (slim) ...[const SizedBox(height: 8), ..._summary(cart)],
    ],
  );

  List<Widget> _rows(Cart cart) => [
    for (final item in cart.items)
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: _CartRow(item: item),
      ),
  ];

  bool _belowMin(Cart cart) => _minOrder > 0 && cart.subtotal + 0.0005 < _minOrder;

  Widget _minNote(Cart cart) => MinOrderNote(min: _minOrder, subtotal: cart.subtotal);

  Widget _couponCard() => Card(
    key: _couponKey,
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: CouponBox(discount: _discount, country: _country),
    ),
  );

  /// الآيباد بالعرض: المنتجات جهة البداية، والكود والملخص والزر بجانبها
  Widget _twoColumns(Cart cart, Widget notice) {
    final side = wideSide(context, 1120, 20);
    final bottom = 14 + MediaQuery.paddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: side),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: ListView(
              padding: EdgeInsets.only(top: 14, bottom: bottom),
              children: [notice, ..._rows(cart)],
            ),
          ),
          const SizedBox(width: 20),
          SizedBox(
            width: 380,
            child: Padding(
              padding: EdgeInsets.only(top: 14, bottom: bottom),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Flexible(
                    child: SingleChildScrollView(
                      primary: false,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_discount.codesEnabled) _couponCard(),
                          if (_belowMin(cart)) _minNote(cart),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(16)),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _summary(cart)),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _checkoutButton(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// الجوال بالعرض: سطر واحد (المجموع والزر) حتى تبان المنتجات
  Widget _slimBar(Cart cart) {
    final discount = _discount.amount(cart.subtotal);
    final safe = MediaQuery.paddingOf(context);
    final side = wideSide(context, 760, 14);
    return Padding(
      padding: EdgeInsets.fromLTRB(max(side, safe.left + 8), 8, max(side, safe.right + 8), safe.bottom + 6),
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    discount > 0 ? tr('المجموع بعد الخصم') : tr('المجموع الفرعي'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13.5, color: AppColors.muted, fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(width: 10),
                Text(kwd(cart.subtotal - discount), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              ],
            ),
          ),
          const SizedBox(width: 14),
          SizedBox(width: 230, child: _checkoutButton(height: 42)),
        ],
      ),
    );
  }

  /// العرض التلقائي، وصندوق المجموع وملاحظة التوصيل
  List<Widget> _summary(Cart cart) {
    final discount = _discount.amount(cart.subtotal);
    return [
      OfferLine(discount: _discount),
      Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        decoration: BoxDecoration(
          color: AppColors.soft,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (discount > 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    Text(tr('الخصم'), style: TextStyle(color: AppColors.success, fontSize: 13.5)),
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
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: AppColors.text),
                ),
                const Spacer(),
                if (discount > 0) ...[
                  Text(
                    kwd(cart.subtotal),
                    style: TextStyle(color: AppColors.muted, decoration: TextDecoration.lineThrough, fontSize: 12.5),
                  ),
                  const SizedBox(width: 6),
                ],
                Text(kwd(cart.subtotal - discount), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
              ],
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Divider(height: 1, thickness: 1, color: AppColors.border.withValues(alpha: 0.7)),
            ),
            Row(
              children: [
                Icon(
                  _discount.freeShipping ? Icons.celebration_outlined : Icons.local_shipping_outlined,
                  size: 17,
                  color: _discount.freeShipping ? AppColors.success : AppColors.muted,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _discount.freeShipping ? tr('التوصيل مجاني لهذا الطلب 🎉') : tr('التوصيل يُحسب في الخطوة التالية'),
                    style: TextStyle(
                      color: _discount.freeShipping ? AppColors.success : AppColors.muted,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ];
  }
}

/// بطاقة منتج في السلة (0.11.32): أصغر ومرتبة — صورة 72 في مربع أبيض، الاسم سطرين، حالة التوفر سطر صغير،
/// وسطر سفلي فيه سعر الوحدة (والإجمالي إذا الكمية أكثر من 1) جهة البداية، وعدّاد الكمية الصغير بجانبه جهة النهاية (اليسار بالعربي)
class _CartRow extends StatelessWidget {
  const _CartRow({required this.item});
  final CartItem item;

  @override
  Widget build(BuildContext context) {
    final cart = context.read<Cart>();
    final low = !item.preorder && item.stock > 0 && item.stock <= 5;
    return Material(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GestureDetector(
              onTap: () => openProduct(context, item.slug),
              child: Container(
                width: 72,
                height: 72,
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: Colors.white, // صور المنتجات على أبيض حتى في الليلي
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.dark ? Colors.transparent : const Color(0xFFEEF0F2)),
                ),
                child: NetImage(item.image, decode: NetImage.card),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.name,
                    maxLines: item.variantId == null ? 2 : 4, // اللون والرام آخر الاسم: لا ينقصان
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13.5, height: 1.3, fontWeight: FontWeight.w600),
                  ),
                  if (item.preorder)
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(
                        tr('حجز مسبق — يُشحن عند توفره'),
                        style: TextStyle(color: AppColors.warn, fontSize: 11.5, fontWeight: FontWeight.w600),
                      ),
                    ),
                  if (low)
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(
                        tr('المتوفر {0} فقط', [item.stock]),
                        style: TextStyle(color: AppColors.sale, fontSize: 11.5, fontWeight: FontWeight.w600),
                      ),
                    ),
                  const SizedBox(height: 6),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            PriceView(price: item.price, old: item.old, size: 15),
                            if (item.qty > 1)
                              Text(
                                '${tr('الإجمالي')}: ${kwd(item.total)}',
                                style: TextStyle(fontSize: 11.5, color: AppColors.muted, fontWeight: FontWeight.w600),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      _MiniStepper(
                        value: item.qty,
                        max: item.preorder ? 10 : (item.stock <= 0 ? 99 : item.stock.clamp(1, 99)),
                        onChanged: (v) => cart.setQty(item.key, v),
                      ),
                      const SizedBox(width: 6),
                      // زر الحذف ظاهر دائماً مهما كانت الكمية (طلب المالك 0.11.36)
                      _RemoveButton(onTap: () => cart.remove(item.key)),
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

/// عدّاد كمية صغير للسلة: «+» و«−» فقط (لا يقل عن 1)، والحذف زر مستقل بجانبه `_RemoveButton`
class _MiniStepper extends StatelessWidget {
  const _MiniStepper({required this.value, required this.max, required this.onChanged});

  final int value;
  final int max;
  final ValueChanged<int> onChanged;

  Widget _btn(IconData icon, String tip, VoidCallback? onTap, Color color) => Tooltip(
    message: tip,
    child: InkResponse(
      onTap: onTap,
      radius: 18,
      child: SizedBox(
        width: 30,
        height: 30,
        child: Icon(icon, size: 17, color: onTap == null ? color.withValues(alpha: 0.35) : color),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 32,
      decoration: BoxDecoration(
        color: AppColors.soft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _btn(Icons.add_rounded, tr('زيادة'), value < max ? () => onChanged(value + 1) : null, AppColors.text),
          SizedBox(
            width: 22,
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
            ),
          ),
          _btn(Icons.remove_rounded, tr('إنقاص'), value > 1 ? () => onChanged(value - 1) : null, AppColors.text),
        ],
      ),
    );
  }
}

/// زر حذف المنتج من السلة: دائرة 32 حمراء خفيفة بأيقونة سلة المهملات، ظاهر دائماً
class _RemoveButton extends StatelessWidget {
  const _RemoveButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.sale;
    return Tooltip(
      message: tr('حذف'),
      child: Material(
        color: c.withValues(alpha: AppColors.dark ? 0.16 : 0.07),
        shape: CircleBorder(side: BorderSide(color: c.withValues(alpha: 0.28))),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(width: 32, height: 32, child: Icon(Icons.delete_outline_rounded, size: 18, color: c)),
        ),
      ),
    );
  }
}
