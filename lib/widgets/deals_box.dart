import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import '../core/links.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../screens/product_screen.dart';
import 'common.dart';

/// بوكس العروض في الرئيسية (مثل الموقع): خلفية ملوّنة من لوحة التحكم، ومنتجات مخفّضة في بطاقات تمرّ أفقياً
/// من `/api/home` ← {type: deals, title, bg: #rrggbb, link: /deals|null, products}
class DealsBox extends StatelessWidget {
  const DealsBox({super.key, required this.section});

  final Map<String, dynamic> section;

  static const _defaultBg = Color(0xFFEC6B2C);

  static Color _parse(Object? hex) {
    final s = hex is String ? hex.trim() : '';
    if (!RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(s)) return _defaultBg;
    return Color(0xFF000000 | int.parse(s.substring(1), radix: 16));
  }

  @override
  Widget build(BuildContext context) {
    final products = toList(section['products']).map(Product.fromJson).toList();
    if (products.isEmpty) return const SizedBox.shrink();
    final bg = _parse(section['bg']);
    // نص فاتح على الخلفية الغامقة والعكس (نفس حساب الموقع)
    final fg = bg.computeLuminance() > 0.4 ? const Color(0xFF0F1111) : Colors.white;
    final title = toS(section['title']).isEmpty ? tr('أفضل العروض') : tr(toS(section['title']));
    final link = section['link'] as String?;

    return LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth;
        // بطاقتان وشوي في الجوال (46%)، وأكثر في الشاشات العريضة
        final cardW = w < 600 ? (w - 20 - 20) * 0.46 : 200.0;
        return Container(
          margin: const EdgeInsets.fromLTRB(10, 10, 10, 6),
          padding: const EdgeInsets.fromLTRB(0, 14, 0, 14),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: fg, fontSize: 19, fontWeight: FontWeight.w800),
                      ),
                    ),
                    if (link != null && link.isNotEmpty)
                      InkWell(
                        onTap: () => openLink(context, link),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Text(
                            tr('اكتشف كل العروض'),
                            style: TextStyle(
                              color: fg,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              decoration: TextDecoration.underline,
                              decorationColor: fg,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              SizedBox(
                height: cardW + 96,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  itemCount: products.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, i) => SizedBox(
                    width: cardW,
                    child: _DealCard(product: products[i]),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DealCard extends StatelessWidget {
  const _DealCard({required this.product});

  final Product product;

  static const _red = Color(0xFFC7253E);

  @override
  Widget build(BuildContext context) {
    final p = product;
    return Material(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openProduct(context, p.slug, preview: p),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // صور المنتجات على أبيض حتى في الوضع الليلي
              AspectRatio(
                aspectRatio: 1,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: ColoredBox(color: Colors.white, child: NetImage(p.image)),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                p.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13.5, color: AppColors.text),
              ),
              const SizedBox(height: 6),
              if (p.onSale)
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                      decoration: BoxDecoration(color: _red, borderRadius: BorderRadius.circular(6)),
                      child: Text(
                        tr('خصم {0}%', [p.discountPercent]),
                        style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        tr('عرض لمدة محدودة'),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: _red, fontSize: 10.5, fontWeight: FontWeight.w700, height: 1.25),
                      ),
                    ),
                  ],
                ),
              const Spacer(),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6,
                children: [
                  Text(
                    kwd(p.price),
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.text),
                  ),
                  if (p.onSale)
                    Text(
                      kwd(p.old!),
                      style: TextStyle(fontSize: 11.5, color: AppColors.muted, decoration: TextDecoration.lineThrough),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
