import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/i18n.dart';
import '../core/library.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/account_designs.dart';
import '../widgets/card_designs.dart';
import '../widgets/common.dart';
import '../widgets/empty_picks.dart';
import '../widgets/product_card.dart';
import '../widgets/favorite_button.dart';
import '../widgets/share_list.dart';
import 'product_screen.dart';

/// المفضلة ❤️ (محفوظة في هذا الجهاز)
class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  @override
  void initState() {
    super.initState();
    _refresh(); // الأسعار والتوفر الآن، والمحفوظ ظاهر لين توصل
  }

  Future<void> _refresh() => context.read<Library>().refreshFavorites();

  @override
  Widget build(BuildContext context) {
    final list = context.watch<Library>().favorites;
    final empty = EmptyWithBestSellers(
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
    );
    if (AccountDesigns.on) return _designed(context, list, empty);
    return Scaffold(
      appBar: AppBar(
        title: Text(list.isEmpty ? tr('المفضلة') : tr('المفضلة ({0})', [list.length])),
        actions: [
          if (list.isNotEmpty) ShareListButton(tooltip: tr('شارك المفضلة'), onShare: (c) => shareFavorites(c, list)),
        ],
      ),
      body: list.isEmpty
          // المفضلة الفارغة: الرسالة و«الأكثر مبيعاً» تحتها (0.11.56)
          ? empty
          : RefreshIndicator(
              color: AppColors.orange,
              onRefresh: _refresh,
              child: ProductGrid(products: list),
            ),
    );
  }

  Widget _designed(BuildContext context, List<Product> list, Widget empty) => AcPage(
    width: 960,
    title: Text(list.isEmpty ? tr('المفضلة') : tr('المفضلة ({0})', [list.length])),
    actions: [
      if (list.isNotEmpty) ShareListButton(tooltip: tr('شارك المفضلة'), onShare: (c) => shareFavorites(c, list)),
    ],
    body: list.isEmpty
        ? empty
        : Builder(
            builder: (context) {
              final pad = acInsets(context, width: 960);
              final room = MediaQuery.sizeOf(context).width - pad.left - pad.right - 28;
              final cols = room < 560 ? 2 : (room < 800 ? 3 : 4);
              final rows = (list.length / cols).ceil();
              return RefreshIndicator(
                color: Ac.ink,
                backgroundColor: Ac.yellow,
                onRefresh: _refresh,
                child: ListView.builder(
                  padding: pad + const EdgeInsets.symmetric(horizontal: 14),
                  itemCount: rows,
                  itemBuilder: (_, r) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var i = 0; i < cols; i++) ...[
                            if (i > 0) const SizedBox(width: 10),
                            Expanded(
                              child: r * cols + i < list.length
                                  ? _AcFav(list[r * cols + i], key: ValueKey(list[r * cols + i].id))
                                  : const SizedBox.shrink(),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
  );
}

/// منتج في المفضلة بأشكال «حسابي»: صورة واسم وسعر، والقلب يزيله
class _AcFav extends StatelessWidget {
  const _AcFav(this.p, {super.key});
  final Product p;

  @override
  Widget build(BuildContext context) => AcSurface(
    line: Ac.d != 6,
    onTap: () => openProduct(context, p.slug, preview: p),
    padding: const EdgeInsets.all(10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Stack(
          children: [
            Container(
              width: double.infinity,
              height: 130,
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
              child: NetImage(p.image, decode: NetImage.card),
            ),
            PositionedDirectional(top: 7, start: 7, child: NewBadge.of(p)),
            PositionedDirectional(top: 0, end: 0, child: FavoriteButton(product: p)),
          ],
        ),
        const SizedBox(height: 8),
        tx(p.name, size: 14.5, lines: 2, h: 1.4),
        const SizedBox(height: 3),
        const Spacer(),
        Wrap(
          spacing: 7,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            tx(kwd(p.price), w: w7),
            if (p.onSale)
              Text(
                kwd(p.old!),
                style: TextStyle(fontSize: 13, color: Ac.muted, decoration: TextDecoration.lineThrough),
              ),
          ],
        ),
        const SizedBox(height: 8),
        AcButton(
          p.canBuy || p.options ? tr('أضف للسلة') : tr('نفدت الكمية'),
          height: 42,
          onTap: p.canBuy || p.options ? () => addFromCard(context, p) : null,
        ),
      ],
    ),
  );
}
