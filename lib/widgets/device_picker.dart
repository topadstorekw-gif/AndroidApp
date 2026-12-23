import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import '../core/models.dart';
import '../core/theme.dart';
import 'common.dart';

/// «شنو جهازك؟» أعلى صفحة القسم (1.0.8): صف مربعات بصورة الجهاز واسمه وأولها «الكل»، والضغط يعرض منتجات الجهاز فقط.
/// الأجهزة وترتيبها من لوحة التحكم (devices في رد القسم، ومعها devices في كل منتج).
class DevicePicker extends StatelessWidget {
  const DevicePicker({super.key, required this.devices, required this.selected, required this.onSelect});

  final List<FitDevice> devices;

  /// رقم الجهاز المختار، null = الكل
  final int? selected;
  final ValueChanged<int?> onSelect;

  void _tap(BuildContext tile, int? id) {
    HapticFeedback.selectionClick();
    onSelect(id == selected ? null : id);
    // المربع المضغوط ينتقل لوسط الصف فيظهر اللي بعده (الصف فقط، بدون تحريك الصفحة)
    final box = tile.findRenderObject();
    if (box == null) return;
    Scrollable.maybeOf(tile)?.position.ensureVisible(
      box,
      alignment: 0.5,
      duration: MediaQuery.disableAnimationsOf(tile) ? Duration.zero : const Duration(milliseconds: 240),
    );
  }

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.all(10),
    padding: const EdgeInsets.symmetric(vertical: 12),
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(14),
      boxShadow: AppShadow.soft,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Semantics(
            header: true,
            child: Text(
              tr('شنو جهازك؟'),
              style: TextStyle(fontSize: 16, height: 1.4, fontWeight: FontWeight.w800, color: AppColors.text),
            ),
          ),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          key: const PageStorageKey('device-picker'), // يرجع لمكانه بعد النزول والطلوع في الصفحة
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 9),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Builder(
                builder: (tile) => _DeviceTile(
                  name: tr('الكل'),
                  icon: Icons.grid_view_rounded,
                  selected: selected == null,
                  onTap: () => _tap(tile, null),
                ),
              ),
              for (final d in devices)
                Builder(
                  key: ValueKey(d.id),
                  builder: (tile) => _DeviceTile(
                    name: d.name,
                    image: d.image,
                    icon: Icons.smartphone_rounded,
                    selected: selected == d.id,
                    onTap: () => _tap(tile, d.id),
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _DeviceTile extends StatelessWidget {
  const _DeviceTile({
    required this.name,
    this.image = '',
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String name;
  final String image;

  /// بدل الصورة إذا ما فيه صورة
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final motion = MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 180);
    // خلفية الصورة فاتحة في الوضعين (بياض الصورة يذوب فيها)، والأيقونة بدون صورة على خلفية هادئة
    final bg = image.isEmpty ? AppColors.soft : (AppColors.dark ? const Color(0xFFD5D9DE) : const Color(0xFFF3F4F6));
    return Semantics(
      button: true,
      selected: selected,
      label: name,
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: 92,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // الإطار البرتقالي حول المربع، ومكانه محجوز لغير المختار حتى لا يتحرك الصف
              AnimatedContainer(
                duration: motion,
                width: 80,
                height: 80,
                padding: const EdgeInsets.all(2.5),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: selected ? AppColors.orange : AppColors.orange.withValues(alpha: 0),
                    width: 2.5,
                  ),
                ),
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: image.isEmpty
                      ? Icon(icon, size: 30, color: selected ? AppColors.text : AppColors.muted)
                      : NetImage(
                          image,
                          width: double.infinity,
                          height: double.infinity,
                          color: bg,
                          colorBlendMode: BlendMode.multiply,
                        ),
                ),
              ),
              const SizedBox(height: 5),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.3,
                  child: Text(
                    name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.35,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                      color: selected ? AppColors.text : AppColors.muted,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
