import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/i18n.dart';
import '../core/library.dart';
import '../widgets/common.dart';
import '../widgets/empty_picks.dart';
import '../widgets/product_card.dart';
import '../widgets/share_list.dart';

/// المفضلة ❤️ (محفوظة في هذا الجهاز)
class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final list = context.watch<Library>().favorites;
    return Scaffold(
      appBar: AppBar(
        title: Text(list.isEmpty ? tr('المفضلة') : tr('المفضلة ({0})', [list.length])),
        actions: [
          if (list.isNotEmpty) ShareListButton(tooltip: tr('شارك المفضلة'), onShare: (c) => shareFavorites(c, list)),
        ],
      ),
      body: list.isEmpty
          // المفضلة الفارغة: الرسالة و«الأكثر مبيعاً» تحتها (0.11.56)
          ? EmptyWithBestSellers(
              empty: EmptyState(
                icon: Icons.favorite_border_rounded,
                title: tr('قائمة المفضلة فارغة'),
                message: tr('اضغط على القلب ♡ في أي منتج ليُحفظ هنا وترجع له بسهولة.'),
                color: const Color(0xFFE0466E),
                action: tr('تسوق الآن'),
                onAction: () {
                  Navigator.of(context).popUntil((r) => r.isFirst);
                  openHomeTab(context);
                },
              ),
            )
          : ProductGrid(products: list),
    );
  }
}
