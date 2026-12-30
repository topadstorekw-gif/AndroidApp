import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/cart.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../screens/cart_screen.dart';
import 'common.dart';

/// نافذة «تمت الإضافة إلى السلة بنجاح» (مثل الموقع):
/// صورة المنتج واسمه وسعره، «متابعة التسوق» و«التوجه للسلة»، وشريط عدّ تنازلي 5 ثوانٍ
/// اللمس المطوّل يوقف العد، والسحب يميناً أو يساراً يغلقها
class CartPopup {
  static OverlayEntry? _entry;

  static void show(BuildContext context, {required Product product, int qty = 1, double? price}) {
    final overlay = Overlay.of(context, rootOverlay: true);
    final navigator = Navigator.of(context, rootNavigator: true);
    final cart = context.read<Cart>();
    _entry?.remove();
    late OverlayEntry entry;
    // المفتاح يُنشأ مرة واحدة: لو أُنشئ داخل builder، كل إعادة بناء للطبقة
    // (مثل الانتقال للسلة على الآيفون) تُظهر النافذة من جديد
    final key = UniqueKey();
    entry = OverlayEntry(
      builder: (_) => _CartPopupView(
        key: key,
        product: product,
        price: price ?? product.price,
        qty: qty,
        cartCount: cart.count,
        onCart: () => navigator.push(MaterialPageRoute(builder: (_) => const CartScreen())),
        onClosed: () {
          if (_entry == entry) _entry = null;
          if (entry.mounted) entry.remove();
        },
      ),
    );
    _entry = entry;
    overlay.insert(entry);
  }
}

class _CartPopupView extends StatefulWidget {
  const _CartPopupView({
    super.key,
    required this.product,
    required this.price,
    required this.qty,
    required this.cartCount,
    required this.onCart,
    required this.onClosed,
  });

  final Product product;
  final double price;
  final int qty;
  final int cartCount;
  final VoidCallback onCart;
  final VoidCallback onClosed;

  @override
  State<_CartPopupView> createState() => _CartPopupViewState();
}

class _CartPopupViewState extends State<_CartPopupView> with TickerProviderStateMixin {
  late final _photo = smallSize(widget.product.image);
  late final _enter = AnimationController(vsync: this, duration: const Duration(milliseconds: 320));
  late final _timer = AnimationController(vsync: this, duration: const Duration(seconds: 5));
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _enter.forward();
    _timer
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) _close();
      })
      ..forward();
  }

  @override
  void dispose() {
    _enter.dispose();
    _timer.dispose();
    super.dispose();
  }

  Future<void> _close() async {
    if (_closing) return;
    _closing = true;
    _timer.stop();
    await _enter.reverse();
    widget.onClosed();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    final top = MediaQuery.paddingOf(context).top + 8;
    final slide = CurvedAnimation(parent: _enter, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
    return Positioned(
      top: top,
      left: 12,
      right: 12,
      child: Directionality(
        textDirection: L.en ? TextDirection.ltr : TextDirection.rtl,
        child: SlideTransition(
          position: Tween(begin: const Offset(0, -1.3), end: Offset.zero).animate(slide),
          child: FadeTransition(
            opacity: slide,
            child: Dismissible(
              key: const ValueKey('cart-pop'),
              direction: DismissDirection.horizontal,
              onDismissed: (_) {
                _closing = true;
                widget.onClosed();
              },
              child: GestureDetector(
                // الإصبع على النافذة يوقف العد
                onTapDown: (_) => _timer.stop(),
                onTapUp: (_) => _timer.forward(),
                onTapCancel: () => _timer.forward(),
                child: Material(
                  color: AppColors.card,
                  elevation: 12,
                  shadowColor: const Color(0x55000000),
                  borderRadius: BorderRadius.circular(16),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 4, 0),
                        child: Row(
                          children: [
                            Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(color: AppColors.green, shape: BoxShape.circle),
                              child: const Icon(Icons.check_rounded, size: 17, color: Colors.white),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                tr('تمت الإضافة إلى السلة بنجاح'),
                                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5, height: 1.3),
                              ),
                            ),
                            IconButton(
                              tooltip: tr('إغلاق'),
                              visualDensity: VisualDensity.compact,
                              icon: Icon(Icons.close_rounded, size: 20, color: AppColors.muted),
                              onPressed: _close,
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
                        child: Row(
                          children: [
                            Container(
                              width: 58,
                              height: 58,
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(10)),
                              child: NetImage(p.image, decode: _photo),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    p.name,
                                    maxLines: p.variantId == null ? 2 : 4,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 13, height: 1.35),
                                  ),
                                  const SizedBox(height: 3),
                                  Row(
                                    children: [
                                      Text(
                                        kwd(widget.price * widget.qty),
                                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, height: 1.3),
                                      ),
                                      if (widget.qty > 1) ...[
                                        const SizedBox(width: 8),
                                        Text(
                                          tr('الكمية: {0}', [widget.qty]),
                                          style: TextStyle(color: AppColors.muted, fontSize: 12, height: 1.3),
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                        child: Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.text,
                                  side: BorderSide(color: AppColors.border),
                                  minimumSize: const Size.fromHeight(40),
                                  shape: const StadiumBorder(),
                                  textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                                ),
                                onPressed: _close,
                                child: Text(tr('متابعة التسوق')),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFFFFD814),
                                  minimumSize: const Size.fromHeight(40),
                                  textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                                ),
                                onPressed: () {
                                  if (_closing) return;
                                  _close();
                                  widget.onCart();
                                },
                                child: Text(tr('التوجه للسلة ({0})', [widget.cartCount])),
                              ),
                            ),
                          ],
                        ),
                      ),
                      // شريط العد التنازلي
                      AnimatedBuilder(
                        animation: _timer,
                        builder: (_, _) => LinearProgressIndicator(
                          value: 1 - _timer.value,
                          minHeight: 3,
                          color: AppColors.orange,
                          backgroundColor: AppColors.soft,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
