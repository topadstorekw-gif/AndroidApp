import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/i18n.dart';
import '../core/library.dart';
import '../core/theme.dart';
import '../widgets/product_card.dart';

/// المفضلة ❤️ (محفوظة في هذا الجهاز)
class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final list = context.watch<Library>().favorites;
    return Scaffold(
      appBar: AppBar(title: Text(list.isEmpty ? tr('المفضلة') : tr('المفضلة ({0})', [list.length]))),
      body: list.isEmpty
          ? Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.favorite_border_rounded, size: 72, color: Color(0xFFE0A3B5)),
                    SizedBox(height: 12),
                    Text(tr('قائمة المفضلة فارغة'), style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
                    SizedBox(height: 6),
                    Text(
                      tr('اضغط على القلب ♡ في أي منتج ليُحفظ هنا وترجع له بسهولة.'),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.muted, height: 1.5),
                    ),
                  ],
                ),
              ),
            )
          : ProductGrid(products: list),
    );
  }
}

/// «شاهدتها مؤخراً» في الرئيسية
class RecentStrip extends StatelessWidget {
  const RecentStrip({super.key});

  @override
  Widget build(BuildContext context) {
    final list = context.watch<Library>().recent;
    if (list.isEmpty) return const SizedBox.shrink();
    return Container(
      color: AppColors.card,
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 6, 6),
            child: Row(
              children: [
                Icon(Icons.history_rounded, size: 22, color: AppColors.icon),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(tr('شاهدتها مؤخراً'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                ),
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: AppColors.link),
                  onPressed: () => context.read<Library>().clearRecent(),
                  child: Text(tr('مسح')),
                ),
              ],
            ),
          ),
          ProductStrip(products: list.take(12).toList()),
        ],
      ),
    );
  }
}
