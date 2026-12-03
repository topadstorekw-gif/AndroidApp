import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';

class BottomItem {
  const BottomItem(this.icon, this.selectedIcon, this.label, {this.badge = 0});

  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final int badge;
}

/// الشريط السفلي: أيقونات صغيرة مرتبة، وخط برتقالي فوق التبويب المختار
class AppBottomBar extends StatelessWidget {
  const AppBottomBar({super.key, required this.items, required this.index, required this.onTap});

  final List<BottomItem> items;
  final int index;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFE3E6E6), width: 0.8)),
        boxShadow: [BoxShadow(color: Color(0x0F000000), blurRadius: 8, offset: Offset(0, -2))],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 56,
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++) Expanded(child: _tab(items[i], i == index, () => onTap(i))),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tab(BottomItem item, bool selected, VoidCallback onTap) {
    final color = selected ? AppColors.nav : const Color(0xFF8A8F94);
    return Semantics(
      selected: selected,
      button: true,
      label: item.label,
      child: InkResponse(
        onTap: onTap,
        highlightShape: BoxShape.rectangle,
        containedInkWell: true,
        child: Stack(
          alignment: Alignment.topCenter,
          children: [
            // الخط فوق التبويب المختار
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
              height: 3,
              width: selected ? 28 : 0,
              decoration: const BoxDecoration(
                color: AppColors.orange,
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(3)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 9),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Badge(
                    isLabelVisible: item.badge > 0,
                    label: Text(
                      item.badge > 99 ? '99+' : '${item.badge}',
                      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
                    ),
                    backgroundColor: AppColors.orange,
                    textColor: AppColors.text,
                    offset: const Offset(8, -5),
                    child: Icon(selected ? item.selectedIcon : item.icon, size: 22, color: color),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    item.label,
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.2,
                      color: color,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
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
