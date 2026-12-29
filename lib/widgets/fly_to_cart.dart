import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import 'common.dart';

/// حركة «المنتج يطير للسلة»: صورة صغيرة تنطلق من الزر وتطير بقوس إلى أيقونة السلة ثم تختفي
class CartFly {
  CartFly._();

  /// أيقونة السلة في الشريط السفلي (تبويب السلة)
  static final tabKey = GlobalKey(debugLabel: 'cart-tab');

  /// يزيد مع كل وصول، فتنبض أيقونة السلة
  static final landed = ValueNotifier<int>(0);

  /// [from] سياق الزر الذي ضُغط، و[to] مفتاح أيقونة السلة (الافتراضي تبويب السلة إن كان ظاهراً في الصفحة الحالية)
  static void fly(BuildContext from, String image, {GlobalKey? to}) {
    final target = to ?? tabKey;
    final overlay = Overlay.maybeOf(from, rootOverlay: true);
    final fromBox = from.findRenderObject();
    final toCtx = target.currentContext;
    final toBox = toCtx?.findRenderObject();
    if (overlay == null || fromBox is! RenderBox || toBox is! RenderBox || !fromBox.attached || !toBox.attached) {
      return;
    }
    // تبويب السلة تحت صفحة مفتوحة فوقه: لا نطير لمكان مخفي
    if (to == null && ModalRoute.of(toCtx!)?.isCurrent == false) return;
    final ob = overlay.context.findRenderObject() as RenderBox?;
    final start = fromBox.localToGlobal(fromBox.size.center(Offset.zero), ancestor: ob);
    final end = toBox.localToGlobal(toBox.size.center(Offset.zero), ancestor: ob);
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _Flyer(
        image: image,
        start: start,
        end: end,
        onDone: () {
          entry.remove();
          landed.value++;
        },
      ),
    );
    overlay.insert(entry);
  }
}

class _Flyer extends StatefulWidget {
  const _Flyer({required this.image, required this.start, required this.end, required this.onDone});

  final String image;
  final Offset start;
  final Offset end;
  final VoidCallback onDone;

  @override
  State<_Flyer> createState() => _FlyerState();
}

class _FlyerState extends State<_Flyer> with SingleTickerProviderStateMixin {
  late final _size = smallSize(widget.image);
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 720))
    ..forward().whenComplete(widget.onDone);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedBuilder(
      animation: _c,
      builder: (_, _) {
        final t = Curves.easeInOutCubic.transform(_c.value);
        // قوس: يرتفع في النصف الأول ثم ينزل للسلة
        final lift = -90 * (1 - (2 * t - 1) * (2 * t - 1));
        final p = Offset.lerp(widget.start, widget.end, t)! + Offset(0, lift);
        final size = 64 - 40 * t;
        return Stack(
          children: [
            Positioned(
              left: p.dx - size / 2,
              top: p.dy - size / 2,
              child: Opacity(
                opacity: _c.value > 0.88 ? (1 - _c.value) / 0.12 : 1,
                child: Container(
                  width: size,
                  height: size,
                  padding: EdgeInsets.all(size * 0.1),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.accent, width: 2),
                    boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 10, offset: Offset(0, 4))],
                  ),
                  child: ClipOval(child: NetImage(widget.image, decode: _size)),
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}

/// ينبض عند وصول منتج للسلة
class CartBump extends StatelessWidget {
  const CartBump({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
    valueListenable: CartFly.landed,
    builder: (_, n, child) => TweenAnimationBuilder<double>(
      key: ValueKey(n),
      tween: Tween(begin: n == 0 ? 1 : 1.35, end: 1),
      duration: const Duration(milliseconds: 420),
      curve: Curves.elasticOut,
      builder: (_, s, child) => Transform.scale(scale: s, child: child),
      child: child,
    ),
    child: child,
  );
}
