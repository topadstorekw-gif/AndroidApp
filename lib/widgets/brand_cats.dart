import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import '../core/models.dart';
import '../core/theme.dart';
import 'brand_card.dart';
import 'common.dart';

/// أقسام العلامة في صفحتها (1.0.22، التصميم 2 اعتمده المالك من معاينة حية): بطاقة فيها صورة القسم واسمه وعدد منتجاته.
/// نفس التصميم في المتجر: .cg-bs في صفحة /b/{slug} — أي تغيير في الشكل يكون في الاثنين.
class BrandCats extends StatelessWidget {
  const BrandCats({super.key, required this.cats, required this.total, required this.selected, required this.onSelect});

  final List<Category> cats;

  /// عدد كل منتجات العلامة (بطاقة «الكل»)
  final int total;
  final int? selected;
  final ValueChanged<int?> onSelect;

  static const _image = 42.0;

  /// المختارة تنتقل لوسط الشريط (الشريط وحده، بدون تحريك الصفحة)
  void _tap(BuildContext tile, int? id) {
    final box = tile.findRenderObject();
    if (box != null) {
      Scrollable.maybeOf(tile)?.position.ensureVisible(
        box,
        alignment: 0.5,
        duration: MediaQuery.disableAnimationsOf(tile) ? Duration.zero : const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
      );
    }
    onSelect(id);
  }

  @override
  Widget build(BuildContext context) {
    final text = MediaQuery.textScalerOf(context);
    final height = max(54.0, text.scale(13.5) * 1.35 + text.scale(11.5) * 1.35 + 10);
    return Container(
      color: AppColors.card,
      height: height + 14,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        itemCount: cats.length + 1,
        separatorBuilder: (_, _) => const SizedBox(width: 7),
        itemBuilder: (_, i) {
          final c = i == 0 ? null : cats[i - 1];
          return Builder(
            key: ValueKey(c?.id ?? 0),
            builder: (tile) => _tile(
              name: c?.name ?? tr('الكل'),
              count: c == null ? total : (c.count ?? 0),
              image: c?.image,
              on: selected == c?.id,
              onTap: () => _tap(tile, selected == c?.id ? null : c?.id),
            ),
          );
        },
      ),
    );
  }

  Widget _tile({
    required String name,
    required int count,
    required String? image,
    required bool on,
    required VoidCallback onTap,
  }) {
    final radius = BorderRadius.circular(13);
    return Semantics(
      button: true,
      selected: on,
      child: Material(
        color: on ? AppColors.infoBg : AppColors.card,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: on ? AppColors.info : AppColors.border, width: on ? 2 : 1),
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsetsDirectional.only(start: 6, end: 13),
            child: Row(
              children: [
                Container(
                  width: _image,
                  height: _image,
                  clipBehavior: Clip.antiAlias,
                  padding: EdgeInsets.all((image ?? '').isEmpty ? 0 : 2),
                  decoration: BoxDecoration(
                    // صورة القسم على أبيض حتى في الليلي
                    color: (image ?? '').isEmpty ? AppColors.soft : Colors.white,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: (image ?? '').isEmpty
                      ? Icon(
                          image == null ? Icons.grid_view_rounded : Icons.category_outlined,
                          size: 21,
                          color: on ? AppColors.info : AppColors.muted,
                        )
                      : NetImage(image!, decode: NetImage.thumb),
                ),
                const SizedBox(width: 8),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.35,
                        fontWeight: FontWeight.w600,
                        color: on ? AppColors.info : AppColors.text,
                      ),
                    ),
                    Text(
                      BrandCard.countText(count),
                      style: TextStyle(fontSize: 11.5, height: 1.35, color: AppColors.muted),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
