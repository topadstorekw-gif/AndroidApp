import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/i18n.dart';
import '../core/library.dart';
import '../core/models.dart';
import '../core/theme.dart';
import 'common.dart';

/// زر القلب ❤️ (المفضلة) على بطاقة المنتج وصفحته
class FavoriteButton extends StatelessWidget {
  const FavoriteButton({super.key, required this.product, this.size = 34});

  final Product product;
  final double size;

  @override
  Widget build(BuildContext context) {
    final on = context.select<Library, bool>((l) => l.isFavorite(product.id));
    return Semantics(
      button: true,
      label: on ? tr('إزالة من المفضلة') : tr('أضف للمفضلة'),
      child: SizedBox(
        width: size,
        height: size,
        child: Material(
          color: Colors.white.withValues(alpha: 0.92),
          shape: const CircleBorder(),
          elevation: 1.5,
          shadowColor: const Color(0x33000000),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () {
              final added = context.read<Library>().toggleFavorite(product);
              toast(context, added ? tr('أُضيف إلى المفضلة ❤️') : tr('أُزيل من المفضلة'));
            },
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
              child: Icon(
                on ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                key: ValueKey(on),
                size: size * 0.56,
                color: on ? const Color(0xFFE0245E) : AppColors.muted,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
