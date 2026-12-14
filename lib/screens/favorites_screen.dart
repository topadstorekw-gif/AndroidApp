import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/i18n.dart';
import '../core/library.dart';
import '../widgets/common.dart';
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
          ? EmptyState(
              icon: Icons.favorite_border_rounded,
              title: tr('قائمة المفضلة فارغة'),
              message: tr('اضغط على القلب ♡ في أي منتج ليُحفظ هنا وترجع له بسهولة.'),
              color: const Color(0xFFE0466E),
              action: tr('تسوق الآن'),
              onAction: () {
                Navigator.of(context).popUntil((r) => r.isFirst);
                openHomeTab(context);
              },
            )
          : ProductGrid(products: list),
    );
  }
}
