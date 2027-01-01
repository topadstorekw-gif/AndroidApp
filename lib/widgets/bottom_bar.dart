import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/cart.dart';
import '../core/i18n.dart';
import '../core/theme.dart';
import 'fly_to_cart.dart';
import 'nav_designs.dart';

class BottomItem {
  const BottomItem(this.icon, this.selectedIcon, this.label, {this.badge = 0, this.cart = false, this.flyKey});

  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final int badge;

  /// السلة: العدد يُكتب داخل أيقونة السلة (مثل أمازون)
  final bool cart;

  /// مفتاح أيقونة السلة (هدف طيران المنتج). الافتراضي مفتاح شريط الشاشة الرئيسية؛ نسخة الشريط في صفحة المنتج لها مفتاح خاص
  final GlobalKey? flyKey;
}

/// التبويب المختار في الشاشة الرئيسية — الشريط داخل صفحة المنتج يقرأه ويغيّره
final shellTab = ValueNotifier<int>(0);

/// طلب رفع الرئيسية لأولها (تسمعه HomeScreen)
final homeTopRequests = ValueNotifier<int>(0);

/// بين ضغطتين على «الرئيسية»
const _twice = Duration(milliseconds: 500);
DateTime? _homeTap;

/// الضغط على تبويب في الشريط: يفتحه، وضغطتين ورا بعض على «الرئيسية» ترفعها لأولها (طلب المالك، 1.0.34)
void tapShellTab(int i, {DateTime? now}) {
  now ??= DateTime.now();
  final last = _homeTap;
  final twice = i == 0 && last != null && now.difference(last).abs() <= _twice;
  _homeTap = i == 0 && !twice ? now : null;
  shellTab.value = i;
  if (twice) homeTopRequests.value++;
}

/// تبويبات الشريط: الرئيسية، الأقسام، التخفيضات (بالوسط)، السلة، حسابي
List<BottomItem> shellItems(int cartCount, {GlobalKey? flyKey}) => [
  BottomItem(Icons.home_outlined, Icons.home_rounded, tr('الرئيسية')),
  BottomItem(Icons.grid_view_outlined, Icons.grid_view_rounded, tr('الأقسام')),
  BottomItem(Icons.local_offer_outlined, Icons.local_offer_rounded, tr('التخفيضات')),
  BottomItem(
    Icons.shopping_cart_outlined,
    Icons.shopping_cart_rounded,
    tr('السلة'),
    badge: cartCount,
    cart: true,
    flyKey: flyKey,
  ),
  BottomItem(Icons.person_outline_rounded, Icons.person_rounded, tr('حسابي')),
];

/// الشريط السفلي داخل صفحة تُفتح فوق التبويبات (صفحة المنتج) حتى لا يختفي: نفس الشكل المختار من اللوحة،
/// والضغط على أي تبويب يرجع للشاشة الرئيسية على هذا التبويب
class ShellNavBar extends StatefulWidget {
  const ShellNavBar({super.key, this.collapse = false});

  /// صفحة المنتج: عند الإخفاء تنزل أزرار الشراء مكان الشريط
  final bool collapse;

  @override
  State<ShellNavBar> createState() => _ShellNavBarState();
}

class _ShellNavBarState extends State<ShellNavBar> {
  final _flyKey = GlobalKey(debugLabel: 'cart-tab-inner');

  @override
  void initState() {
    super.initState();
    NavAutoHide.showLater(); // كل صفحة جديدة تبدأ والشريط ظاهر
  }

  @override
  void dispose() {
    NavAutoHide.showLater(); // والرجوع للصفحة السابقة كذلك
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final count = context.select<Cart, int>((c) => c.count);
    return AutoHideNav(
      collapse: widget.collapse,
      child: ValueListenableBuilder<int>(
        valueListenable: shellTab,
        builder: (context, tab, _) => AppBottomBar(
          index: tab,
          items: shellItems(count, flyKey: _flyKey),
          onTap: (i) {
            Navigator.of(context).popUntil((r) => r.isFirst);
            tapShellTab(i);
          },
        ),
      ),
    );
  }
}

/// الشريط السفلي يختفي أثناء النزول في الصفحة ويرجع أول ما يطلع العميل لفوق أو يوصل لأول الصفحة (0.11.56)
class NavAutoHide {
  NavAutoHide._();

  static final hidden = ValueNotifier<bool>(false);
  static double _acc = 0;

  static void show() {
    _acc = 0;
    hidden.value = false;
  }

  /// بعد انتهاء الإطار الحالي (من initState/dispose لا يجوز تغيير القيمة مباشرة)
  static void showLater() => WidgetsBinding.instance.addPostFrameCallback((_) => show());

  /// يُستدعى من NotificationListener للقائمة الرئيسية في الصفحة (التمرير العمودي فقط)
  static void onScroll(ScrollNotification n) {
    if (n is! ScrollUpdateNotification || n.depth != 0 || n.metrics.axis != Axis.vertical) return;
    final m = n.metrics;
    if (m.pixels <= m.minScrollExtent + 4) return show();
    // الارتداد بعد آخر الصفحة لا يحسب، والصفحات القصيرة لا يختفي فيها الشريط
    if (m.pixels > m.maxScrollExtent || m.maxScrollExtent - m.minScrollExtent < 120) return;
    final d = n.scrollDelta ?? 0;
    if (d == 0) return;
    if ((d > 0) != (_acc > 0)) _acc = 0;
    _acc += d;
    if (_acc > 24) {
      hidden.value = true;
    } else if (_acc < -24) {
      hidden.value = false;
    }
  }
}

/// ينزّل الشريط لتحت عند الإخفاء. `collapse`: يأخذ مكانه معه (صفحة المنتج: أزرار الشراء تنزل مكانه)،
/// وبدونه ينزل فقط والمحتوى خلفه كما هو
class AutoHideNav extends StatelessWidget {
  const AutoHideNav({super.key, required this.child, this.collapse = false});

  final Widget child;
  final bool collapse;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: NavAutoHide.hidden,
    builder: (context, hidden, child) => TweenAnimationBuilder<double>(
      tween: Tween(end: hidden ? 1 : 0),
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      child: child,
      builder: (context, t, child) => IgnorePointer(
        ignoring: t > 0.5,
        child: collapse
            ? ClipRect(
                child: Align(alignment: Alignment.topCenter, heightFactor: 1 - t, child: child),
              )
            : FractionalTranslation(translation: Offset(0, t * 1.15), child: child),
      ),
    ),
    child: child,
  );
}

/// الشريط السفلي العائم: كبسولة بظل ترتفع عن أسفل الشاشة، والتبويب المختار أيقونته داخل كبسولة صفراء متدرّجة
/// (الأيقونات رفيعة، والمختار يتعبّى لونه)
class AppBottomBar extends StatelessWidget {
  const AppBottomBar({super.key, required this.items, required this.index, required this.onTap});

  final List<BottomItem> items;
  final int index;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
    valueListenable: NavDesigns.style,
    builder: (context, v, _) => switch (v) {
      0 => _classic(context),
      // 7 = أمازون العائم: نفس الكبسولة البيضاء لكن التبويبات بأسلوب شريط أمازون
      7 => MediaQuery.withClampedTextScaling(maxScaleFactor: 1.1, child: _classic(context, amazon: true)),
      _ => NavDesigns.build(v, items, index, onTap),
    },
  );

  Widget _classic(BuildContext context, {bool amazon = false}) {
    // بدون خلفية خلف الكبسولة (طلب المالك): الصفحة تظهر خلفها — Scaffold في main.dart بـ extendBody
    return Material(
      type: MaterialType.transparency,
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 8),
        child: Container(
          height: 64,
          margin: const EdgeInsets.fromLTRB(12, 4, 12, 0),
          // أمازون: خط المختار في أعلى الكبسولة يُقص مع زواياها
          clipBehavior: amazon ? Clip.antiAlias : Clip.none,
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(32),
            border: Border.all(color: AppColors.dark ? AppColors.border : const Color(0xFFEDEFF1)),
            boxShadow: const [
              BoxShadow(color: Color(0x1F000000), blurRadius: 22, offset: Offset(0, 8)),
              BoxShadow(color: Color(0x0D000000), blurRadius: 4, offset: Offset(0, 1)),
            ],
          ),
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: amazon
                      ? _AmazonTab(item: items[i], selected: i == index, onTap: () => onTap(i))
                      : _Tab(item: items[i], selected: i == index, onTap: () => onTap(i)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({required this.item, required this.selected, required this.onTap});

  final BottomItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF0F1111);
    final color = selected ? (AppColors.dark ? AppColors.accent : ink) : AppColors.muted;
    final icon = Icon(selected ? item.selectedIcon : item.icon, size: 23, color: selected ? ink : color);
    return Semantics(
      selected: selected,
      button: true,
      label: item.label,
      child: InkResponse(
        onTap: onTap,
        radius: 32,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              width: selected ? 48 : 34,
              height: 30,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: selected ? const LinearGradient(colors: [Color(0xFFFFE066), Color(0xFFFFC107)]) : null,
                boxShadow: selected
                    ? const [BoxShadow(color: Color(0x40FFB300), blurRadius: 8, offset: Offset(0, 3))]
                    : null,
              ),
              alignment: Alignment.center,
              child: item.cart
                  ? KeyedSubtree(
                      key: item.flyKey ?? CartFly.tabKey,
                      child: CartBump(
                        child: _CartIcon(icon: icon, count: item.badge),
                      ),
                    )
                  : icon,
            ),
            const SizedBox(height: 3),
            Text(
              item.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                height: 1.2,
                color: color,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// تبويب بأسلوب أمازون: أيقونة واسم، والمختار بلون أمازون (فيروزي) مع خط قصير في أعلى الكبسولة،
/// وعدد السلة رقم برتقالي داخل/فوق السلة مثل تطبيق أمازون
class _AmazonTab extends StatelessWidget {
  const _AmazonTab({required this.item, required this.selected, required this.onTap});

  final BottomItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final active = AppColors.link;
    final color = selected ? active : AppColors.text;
    final icon = Icon(selected ? item.selectedIcon : item.icon, size: 25, color: color);
    return Semantics(
      selected: selected,
      button: true,
      label: item.label,
      child: InkResponse(
        onTap: onTap,
        containedInkWell: true,
        highlightShape: BoxShape.rectangle,
        child: Stack(
          alignment: Alignment.topCenter,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              width: selected ? 38 : 0,
              height: 3.5,
              decoration: BoxDecoration(
                color: active,
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(3)),
              ),
            ),
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (item.cart)
                    KeyedSubtree(
                      key: item.flyKey ?? CartFly.tabKey,
                      child: CartBump(
                        child: _AmazonCart(icon: icon, count: item.badge),
                      ),
                    )
                  else
                    SizedBox(
                      height: 28,
                      child: Align(alignment: Alignment.bottomCenter, child: icon),
                    ),
                  const SizedBox(height: 2),
                  Text(
                    item.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.5,
                      height: 1.2,
                      color: color,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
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

/// سلة أمازون: الرقم البرتقالي فوق السلة في وسطها، مع نبضة عند تغيّر العدد
class _AmazonCart extends StatelessWidget {
  const _AmazonCart({required this.icon, required this.count});

  final Widget icon;
  final int count;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 34,
    height: 28,
    child: Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        Positioned(bottom: 0, child: icon),
        if (count > 0)
          Positioned(
            top: -6,
            child: TweenAnimationBuilder<double>(
              key: ValueKey(count),
              tween: Tween(begin: 1.6, end: 1),
              duration: const Duration(milliseconds: 380),
              curve: Curves.elasticOut,
              builder: (_, s, child) => Transform.scale(scale: s, child: child),
              child: Text(
                count > 99 ? '99+' : '$count',
                style: const TextStyle(
                  color: Color(0xFFE77600),
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// أيقونة السلة والعدد فوق السلة باللون البرتقالي، مع نبضة عند تغيّر العدد
class _CartIcon extends StatelessWidget {
  const _CartIcon({required this.icon, required this.count});

  final Widget icon;
  final int count;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 34,
    height: 28,
    child: Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        Positioned(bottom: 0, child: icon),
        if (count > 0)
          PositionedDirectional(
            top: -7,
            end: -7,
            child: TweenAnimationBuilder<double>(
              key: ValueKey(count),
              tween: Tween(begin: 1.6, end: 1),
              duration: const Duration(milliseconds: 380),
              curve: Curves.elasticOut,
              builder: (_, s, child) => Transform.scale(scale: s, child: child),
              child: Container(
                constraints: const BoxConstraints(minWidth: 17),
                height: 17,
                padding: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFE77600),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: AppColors.card, width: 1.5),
                ),
                alignment: Alignment.center,
                child: Text(
                  count > 99 ? '99+' : '$count',
                  style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800, height: 1.1),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}
