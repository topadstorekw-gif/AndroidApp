import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../core/cart.dart';
import '../core/config.dart';
import '../core/i18n.dart';
import '../core/models.dart';

String _link(String slug) => '${AppConfig.baseUrl}/p/${Uri.encodeComponent(slug)}';

/// يشارك نص القائمة (واتساب أو أي تطبيق) — origin مطلوب للآيباد
Future<void> _share(BuildContext context, String title, String text) async {
  final box = context.findRenderObject() as RenderBox?;
  final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
  await SharePlus.instance.share(ShareParams(text: text, subject: title, sharePositionOrigin: origin));
}

/// «شارك سلتك»: كل منتج بالكمية والسعر ورابطه، ثم المجموع (بدون خصم العميل)
Future<void> shareCart(BuildContext context, List<CartItem> items) {
  final total = items.fold<double>(0, (a, i) => a + i.total);
  final title = tr('🛒 سلتي من ملك المستقبل');
  final b = StringBuffer('$title\n');
  var i = 0;
  for (final it in items) {
    b
      ..write('\n${++i}) ${it.name}')
      ..write(it.qty > 1 ? ' × ${it.qty}' : '')
      ..write(' — ${kwd(it.total)}\n')
      ..write('${_link(it.slug)}\n');
  }
  b.write('\n${tr('المجموع: {0}', [kwd(total)])}');
  return _share(context, title, b.toString());
}

/// «شارك مفضلتك»: اسم كل منتج وسعره ورابطه
Future<void> shareFavorites(BuildContext context, List<Product> list) {
  final title = tr('❤️ مفضلتي من ملك المستقبل');
  final b = StringBuffer('$title\n');
  var i = 0;
  for (final p in list) {
    b
      ..write('\n${++i}) ${p.name} — ${kwd(p.price)}\n')
      ..write('${_link(p.slug)}\n');
  }
  return _share(context, title, b.toString().trimRight());
}

/// زر المشاركة في شريط العنوان
class ShareListButton extends StatelessWidget {
  const ShareListButton({super.key, required this.tooltip, required this.onShare});

  final String tooltip;
  final Future<void> Function(BuildContext context) onShare;

  @override
  Widget build(BuildContext context) =>
      IconButton(tooltip: tooltip, icon: const Icon(Icons.share_outlined), onPressed: () => onShare(context));
}
