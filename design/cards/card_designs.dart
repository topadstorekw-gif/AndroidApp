import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/cart.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../screens/product_screen.dart';
import 'common.dart';
import 'favorite_button.dart';

/// معاينة 6 تصاميم لبطاقة المنتج (للمعاينة فقط — لا تُستخدم في التطبيق قبل «اعتمد»)
class CardDesigns {
  static int v = 0;

  static Widget build(BuildContext context, Product p) => switch (v) {
    1 => _D1(p),
    2 => _D2(p),
    3 => _D3(p),
    4 => _D4(p),
    5 => _D5(p),
    _ => _D6(p),
  };
}

const _ink = Color(0xFF0F1111);

void _open(BuildContext c, Product p) => openProduct(c, p.slug, preview: p);
void _add(BuildContext c, Product p) => c.read<Cart>().add(p, 1);

/// الصورة على أبيض
Widget _pic(Product p, {double radius = 12, double pad = 8, Border? border}) => Container(
  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(radius), border: border),
  clipBehavior: Clip.antiAlias,
  padding: EdgeInsets.all(pad),
  child: NetImage(p.image),
);

/// السعر: الرقم كبير والعملة صغيرة
Widget _price(Product p, {double size = 17, Color? color}) {
  final c = color ?? (p.onSale ? AppColors.sale : AppColors.text);
  return FittedBox(
    fit: BoxFit.scaleDown,
    alignment: AlignmentDirectional.centerStart,
    child: Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: p.price.toStringAsFixed(3),
            style: TextStyle(fontSize: size, fontWeight: FontWeight.w800, color: c, height: 1.1),
          ),
          TextSpan(
            text: L.en ? ' KWD' : ' د.ك',
            style: TextStyle(fontSize: size * 0.6, fontWeight: FontWeight.w700, color: c),
          ),
        ],
      ),
    ),
  );
}

Widget _old(Product p, {double size = 11}) => p.onSale
    ? Text(
        kwd(p.old!),
        style: TextStyle(fontSize: size, color: AppColors.muted, decoration: TextDecoration.lineThrough, height: 1.3),
      )
    : const SizedBox.shrink();

Widget _name(Product p, {double size = 12.5, FontWeight w = FontWeight.w600, double h = 34}) => SizedBox(
  height: h,
  child: Text(
    p.name,
    maxLines: 2,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(fontSize: size, fontWeight: w, height: 1.35, color: AppColors.text),
  ),
);

Widget _pill(String t, Color bg, {Color fg = Colors.white, double size = 10.5}) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
  decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
  child: Text(
    t,
    style: TextStyle(color: fg, fontSize: size, fontWeight: FontWeight.w800, height: 1.2),
  ),
);

Color get _line => AppColors.dark ? const Color(0xFF2D3540) : const Color(0xFFE6E8EB);

// ===== 1) الأنيق الناعم: ظل ناعم، زوايا 18، زر سلة دائري أصفر متدرّج =====
class _D1 extends StatelessWidget {
  const _D1(this.p);
  final Product p;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: AppColors.dark ? _line : const Color(0xFFEEF0F2)),
      boxShadow: const [BoxShadow(color: Color(0x12000000), blurRadius: 16, offset: Offset(0, 6))],
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => _open(context, p),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(child: _pic(p, radius: 14, pad: 10)),
                  if (p.onSale)
                    PositionedDirectional(
                      top: 6,
                      start: 6,
                      child: _pill('-${p.discountPercent}%', const Color(0xFFE11D48)),
                    ),
                  PositionedDirectional(top: 2, end: 2, child: FavoriteButton(product: p, size: 30)),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 3), child: _name(p, size: 13)),
            const SizedBox(height: 4),
            Row(
              children: [
                const SizedBox(width: 3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _price(p, size: 17, color: AppColors.text),
                      _old(p),
                    ],
                  ),
                ),
                if (p.canBuy)
                  GestureDetector(
                    onTap: () => _add(context, p),
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(colors: [Color(0xFFFFE066), Color(0xFFFFC107)]),
                        boxShadow: [BoxShadow(color: Color(0x40FFB300), blurRadius: 10, offset: Offset(0, 4))],
                      ),
                      child: const Icon(Icons.add_shopping_cart_rounded, size: 19, color: _ink),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

// ===== 2) الكلاسيكي: إطار رمادي، زر «أضف للسلة» أصفر بعرض البطاقة =====
class _D2 extends StatelessWidget {
  const _D2(this.p);
  final Product p;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: AppColors.dark ? _line : const Color(0xFFDDE1E4)),
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => _open(context, p),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(child: _pic(p, radius: 8, pad: 6)),
                  PositionedDirectional(top: 0, end: 0, child: FavoriteButton(product: p, size: 28)),
                ],
              ),
            ),
            const SizedBox(height: 6),
            _name(p, size: 12.5, w: FontWeight.w500),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Flexible(child: _price(p, size: 16)),
                if (p.onSale) ...[
                  const SizedBox(width: 6),
                  Text(
                    tr('خصم {0}%', ['${p.discountPercent}']),
                    style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: AppColors.sale),
                  ),
                ],
              ],
            ),
            SizedBox(height: 15, child: _old(p, size: 10.5)),
            const SizedBox(height: 4),
            if (p.canBuy)
              SizedBox(
                height: 32,
                child: Material(
                  color: const Color(0xFFFFD814),
                  shape: const StadiumBorder(side: BorderSide(color: Color(0xFFF7CA00))),
                  child: InkWell(
                    customBorder: const StadiumBorder(),
                    onTap: () => _add(context, p),
                    child: Center(
                      child: Text(
                        tr('أضف للسلة'),
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: _ink),
                      ),
                    ),
                  ),
                ),
              )
            else
              const SizedBox(height: 32),
          ],
        ),
      ),
    ),
  );
}

// ===== 3) الفاخر: السعر بكبسولة داكنة فوق الصورة، زر سلة أسود =====
class _D3 extends StatelessWidget {
  const _D3(this.p);
  final Product p;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: AppColors.dark ? _line : const Color(0xFFECEEF1)),
      boxShadow: const [BoxShadow(color: Color(0x0D000000), blurRadius: 12, offset: Offset(0, 4))],
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: () => _open(context, p),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(child: _pic(p, radius: 16, pad: 10)),
                  if (p.onSale)
                    PositionedDirectional(
                      top: 8,
                      start: 8,
                      child: _pill(tr('خصم {0}%', ['${p.discountPercent}']), const Color(0xFFFF7A00)),
                    ),
                  PositionedDirectional(top: 4, end: 4, child: FavoriteButton(product: p, size: 30)),
                  PositionedDirectional(
                    bottom: 8,
                    start: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: const Color(0xFF111827),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: _price(p, size: 13.5, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 9),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _name(p, size: 13, w: FontWeight.w700, h: 35),
                      SizedBox(
                        height: 16,
                        child: p.onSale
                            ? _old(p, size: 11)
                            : Text(p.brand, style: TextStyle(fontSize: 11, color: AppColors.muted)),
                      ),
                    ],
                  ),
                ),
                if (p.canBuy) ...[
                  const SizedBox(width: 6),
                  GestureDetector(
                    onTap: () => _add(context, p),
                    child: Container(
                      width: 36,
                      height: 36,
                      margin: const EdgeInsets.only(top: 6),
                      decoration: BoxDecoration(
                        color: AppColors.dark ? const Color(0xFFFFC107) : const Color(0xFF111827),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.shopping_bag_outlined, size: 18, color: AppColors.dark ? _ink : Colors.white),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

// ===== 4) الملصق: دائرة خصم صفراء على الزاوية، سعر برتقالي، زر مربع بإطار أصفر =====
class _D4 extends StatelessWidget {
  const _D4(this.p);
  final Product p;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.dark ? _line : const Color(0xFFE9ECEF)),
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => _open(context, p),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(child: _pic(p, radius: 12, pad: 10)),
                  if (p.onSale)
                    PositionedDirectional(
                      top: -2,
                      start: -2,
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: const BoxDecoration(
                          color: Color(0xFFFFC107),
                          shape: BoxShape.circle,
                          boxShadow: [BoxShadow(color: Color(0x33000000), blurRadius: 6, offset: Offset(0, 2))],
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '-${p.discountPercent}%',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: _ink),
                        ),
                      ),
                    ),
                  PositionedDirectional(top: 2, end: 2, child: FavoriteButton(product: p, size: 30)),
                ],
              ),
            ),
            const SizedBox(height: 8),
            _name(p, size: 12.5),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _price(p, size: 17, color: const Color(0xFFE77600)),
                      _old(p),
                    ],
                  ),
                ),
                if (p.canBuy)
                  GestureDetector(
                    onTap: () => _add(context, p),
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFFFC107), width: 2),
                        color: AppColors.dark ? Colors.transparent : const Color(0xFFFFFBEB),
                      ),
                      child: Icon(Icons.add_shopping_cart_rounded, size: 19, color: AppColors.text),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

// ===== 5) البسيط: بدون بطاقة، الصورة بإطار وزر «+» عائم على زاويتها =====
class _D5 extends StatelessWidget {
  const _D5(this.p);
  final Product p;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(16),
    onTap: () => _open(context, p),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(
                child: _pic(
                  p,
                  radius: 18,
                  pad: 12,
                  border: Border.all(color: AppColors.dark ? _line : const Color(0xFFE8EAED)),
                ),
              ),
              if (p.onSale)
                PositionedDirectional(
                  top: 8,
                  start: 8,
                  child: _pill(tr('خصم {0}%', ['${p.discountPercent}']), AppColors.sale),
                ),
              PositionedDirectional(top: 4, end: 4, child: FavoriteButton(product: p, size: 30)),
              if (p.canBuy)
                PositionedDirectional(
                  bottom: 8,
                  end: 8,
                  child: GestureDetector(
                    onTap: () => _add(context, p),
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [BoxShadow(color: Color(0x2E000000), blurRadius: 10, offset: Offset(0, 3))],
                      ),
                      child: const Icon(Icons.add_rounded, size: 22, color: _ink),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: _name(p, size: 13)),
        const SizedBox(height: 2),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(child: _price(p, size: 16.5)),
              const SizedBox(width: 6),
              _old(p, size: 11),
            ],
          ),
        ),
        const SizedBox(height: 4),
      ],
    ),
  );
}

// ===== 6) الزر العريض الداكن: العلامة فوق الاسم، زر «أضف للسلة» داكن بأيقونة صفراء =====
class _D6 extends StatelessWidget {
  const _D6(this.p);
  final Product p;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: _line),
      boxShadow: const [BoxShadow(color: Color(0x0A000000), blurRadius: 10, offset: Offset(0, 3))],
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => _open(context, p),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(child: _pic(p, radius: 14, pad: 8)),
                  if (p.onSale)
                    PositionedDirectional(
                      top: 6,
                      start: 6,
                      child: _pill(tr('خصم {0}%', ['${p.discountPercent}']), AppColors.sale),
                    ),
                  PositionedDirectional(top: 2, end: 2, child: FavoriteButton(product: p, size: 30)),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text(
              p.brand.toUpperCase(),
              maxLines: 1,
              style: TextStyle(fontSize: 10, letterSpacing: 0.6, fontWeight: FontWeight.w700, color: AppColors.muted),
            ),
            _name(p, size: 12.5, h: 33),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Flexible(child: _price(p, size: 16)),
                const SizedBox(width: 6),
                _old(p, size: 10.5),
              ],
            ),
            const SizedBox(height: 6),
            if (p.canBuy)
              SizedBox(
                height: 34,
                child: Material(
                  color: AppColors.dark ? const Color(0xFFFFC107) : const Color(0xFF131921),
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => _add(context, p),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.shopping_cart_outlined,
                          size: 16,
                          color: AppColors.dark ? _ink : const Color(0xFFFFC107),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          tr('أضف للسلة'),
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.dark ? _ink : Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else
              const SizedBox(height: 34),
          ],
        ),
      ),
    ),
  );
}
