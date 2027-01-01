import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import '../core/links.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../core/touch_feel.dart';
import '../screens/product_screen.dart';
import 'card_colors.dart';
import 'card_designs.dart';
import 'common.dart';
import 'product_card.dart';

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
          margin: const EdgeInsets.fromLTRB(12, 14, 12, 6),
          padding: const EdgeInsets.fromLTRB(0, 14, 0, 14),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(16), boxShadow: AppShadow.soft),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: fg, fontSize: 19, fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 4),
                          _Countdown(fg: fg),
                        ],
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
                height: cardW + 96 + CardColors.extraOf(products),
                child: ListView.builder(
                  key: ValueKey(section['id']), // تغيّر ترتيب الأقسام: مكان التمرير ما ينتقل لبوكس ثاني
                  scrollDirection: Axis.horizontal,
                  physics: CardSnapPhysics(itemExtent: cardW + 8), // نفس نعومة باقي الصفوف
                  padding: const EdgeInsetsDirectional.only(start: 10, end: 2),
                  itemExtent: cardW + 8,
                  itemCount: products.length,
                  itemBuilder: (context, i) => Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: CalmTap(
                      child: ColorPick(
                        product: products[i],
                        builder: (_, p) => _DealCard(product: p),
                      ),
                    ),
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
                  child: ColoredBox(
                    color: Colors.white,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        NetImage(p.image, decode: NetImage.card),
                        PositionedDirectional(top: 5, start: 5, child: NewBadge.of(p)),
                      ],
                    ),
                  ),
                ),
              ),
              CardColors(p, gap: 6),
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

/// عدّاد العروض: «ينتهي خلال 05:23:10» حتى نهاية اليوم بتوقيت الكويت، يتحدث كل ثانية
class _Countdown extends StatefulWidget {
  const _Countdown({required this.fg});
  final Color fg;

  @override
  State<_Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<_Countdown> {
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      // تبويب ثاني أو صفحة فوقها: لا يشتغل وهو مخفي، ويرجع للوقت الصحيح لما يظهر
      if (!mounted || !TickerMode.valuesOf(context).enabled || !Visibility.of(context)) return;
      setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  Duration get _left {
    final kw = DateTime.now().toUtc().add(const Duration(hours: 3));
    final end = DateTime.utc(kw.year, kw.month, kw.day).add(const Duration(days: 1));
    return end.difference(kw);
  }

  @override
  Widget build(BuildContext context) {
    final d = _left;
    String two(int n) => n.toString().padLeft(2, '0');
    final time = '${two(d.inHours)}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}';
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.timer_outlined, size: 15, color: widget.fg),
        const SizedBox(width: 4),
        Text(
          tr('ينتهي خلال'),
          style: TextStyle(color: widget.fg, fontSize: 12.5, fontWeight: FontWeight.w600),
        ),
        const SizedBox(width: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(color: widget.fg.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(8)),
          child: Text(
            time,
            textDirection: TextDirection.ltr,
            style: TextStyle(
              color: widget.fg,
              fontSize: 13,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
              height: 1.2,
            ),
          ),
        ),
      ],
    );
  }
}
