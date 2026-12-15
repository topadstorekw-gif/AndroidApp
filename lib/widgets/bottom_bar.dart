import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import 'fly_to_cart.dart';
import 'nav_designs.dart';

class BottomItem {
  const BottomItem(this.icon, this.selectedIcon, this.label, {this.badge = 0, this.cart = false});

  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final int badge;

  /// السلة: العدد يُكتب داخل أيقونة السلة (مثل أمازون)
  final bool cart;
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
    builder: (context, v, _) => v == 0 ? _classic(context) : NavDesigns.build(v, items, index, onTap),
  );

  Widget _classic(BuildContext context) {
    // بدون خلفية خلف الكبسولة (طلب المالك): الصفحة تظهر خلفها — Scaffold في main.dart بـ extendBody
    return Material(
      type: MaterialType.transparency,
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 8),
        child: Container(
          height: 64,
          margin: const EdgeInsets.fromLTRB(12, 4, 12, 0),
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
                  child: _Tab(item: items[i], selected: i == index, onTap: () => onTap(i)),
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
                      key: CartFly.tabKey,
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
