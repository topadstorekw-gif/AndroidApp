import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';

class BottomItem {
  const BottomItem(this.icon, this.selectedIcon, this.label, {this.badge = 0, this.cart = false});

  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final int badge;

  /// السلة: العدد يُكتب داخل أيقونة السلة (مثل أمازون)
  final bool cart;
}

/// الشريط السفلي بأسلوب أمازون: خلفية بيضاء وخط علوي رفيع، والتبويب المختار بخط ملوّن أعلاه
class AppBottomBar extends StatelessWidget {
  const AppBottomBar({super.key, required this.items, required this.index, required this.onTap});

  final List<BottomItem> items;
  final int index;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.card,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 58,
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
    final active = AppColors.link;
    final color = selected ? active : AppColors.text;
    final icon = Icon(selected ? item.selectedIcon : item.icon, size: 26, color: color);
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
            // الخط العلوي للتبويب المختار
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              width: selected ? 46 : 0,
              height: 3,
              decoration: BoxDecoration(
                color: active,
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(3)),
              ),
            ),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (item.cart) _CartIcon(icon: icon, count: item.badge) else icon,
                const SizedBox(height: 2),
                Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.2,
                    color: color,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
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
          Positioned(
            top: -7,
            child: TweenAnimationBuilder<double>(
              key: ValueKey(count),
              tween: Tween(begin: 1.6, end: 1),
              duration: const Duration(milliseconds: 380),
              curve: Curves.elasticOut,
              builder: (_, s, child) => Transform.scale(scale: s, child: child),
              child: Text(
                count > 99 ? '99+' : '$count',
                style: TextStyle(color: AppColors.orange, fontSize: 13, fontWeight: FontWeight.w700, height: 1.2),
              ),
            ),
          ),
      ],
    ),
  );
}
