import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import '../core/theme.dart';
import 'card_colors.dart';
import 'favorite_button.dart';
import 'product_styles.dart';

/// أشكال بطاقات المنتجات، المجموعة C: الاسم فوق، السعر كبير، الكلام على الصورة، ملصق الخصم، باستيل، خطوط فاصلة
final psStylesC = <String, PsStyle>{
  'top': PsStyle(card: _top),
  'price': PsStyle(card: _price),
  'overlay': PsStyle(card: _overlay),
  'sticker': PsStyle(card: _sticker),
  'pastel': PsStyle(card: _pastel),
  'line': PsStyle(
    card: _line,
    width: (w) => w < 600 ? (w * 0.44).clamp(150.0, 200.0) : 214,
    gap: 0,
    rowGap: 14,
    pad: const EdgeInsets.fromLTRB(4, 6, 4, 8),
  ),
};

bool _wide(BuildContext context) => MediaQuery.sizeOf(context).width >= 600;

/// 15) الاسم فوق الصورة
Widget _top(BuildContext context, Product p, int i) => PsCard(
  p,
  side: psLine,
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: PsName(p, weight: FontWeight.w700),
      ),
      const SizedBox(height: 7),
      PsPhoto(p, radius: 8),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 2), child: CardColors(p, gap: 7)),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 2), child: PsPrices(p)),
      const Spacer(),
      PsAdd(p),
    ],
  ),
);

/// 16) السعر كبير في الوسط تحت الصورة، ثم الاسم رمادي، وزر أبيض بإطار
Widget _price(BuildContext context, Product p, int i) {
  final size = _wide(context) ? 25.0 : 22.0;
  return PsCard(
    p,
    side: psLine,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PsPhoto(p, radius: 8),
        CardColors(p, gap: 6),
        // ارتفاع ثابت حتى لو صغر السعر الطويل، فتبقى الأسماء على سطر واحد
        ConstrainedBox(
          constraints: BoxConstraints(minHeight: MediaQuery.textScalerOf(context).scale(size) * 1.25),
          child: PsPrice(p, size: size, off: true, center: true),
        ),
        const SizedBox(height: 2),
        PsName(p, size: 12.5, center: true, color: AppColors.dark ? const Color(0xFFC6CAD0) : const Color(0xFF565959)),
        const SizedBox(height: 2),
        PsOld(p, center: true),
        Center(child: PsStock(p)),
        const Spacer(),
        PsAdd(
          p,
          bg: AppColors.dark ? const Color(0xFF181C21) : Colors.white,
          fg: AppColors.text,
          side: BorderSide(color: AppColors.dark ? const Color(0xFF3B4550) : const Color(0xFFD5D9D9)),
        ),
      ],
    ),
  );
}

/// 17) الاسم والسعر على أسفل الصورة فوق تدرّج أسود، وزر سلة دائري
Widget _overlay(BuildContext context, Product p, int i) {
  const night = Color(0xFF0F1111);
  final wide = _wide(context);
  // نفس لون بلاطة الصورة (والنافد أفتح) حتى لا يظهر حد بينها وبين التدرّج
  final tile = Color.alphaBlend(PsPhoto.tile, Colors.white);
  final base = p.canBuy ? tile : Color.alphaBlend(Colors.white.withValues(alpha: 0.5), tile);
  final button = wide ? 38.0 : 34.0;
  return PsCard(
    p,
    color: base,
    radius: 14,
    side: AppColors.dark ? psLine : BorderSide.none,
    pad: EdgeInsets.zero,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // الصورة تكبر إذا كان الكلام أقصر من جيرانه
        Expanded(child: PsPhoto(p, aspect: 1.08, radius: 0, pad: 10)),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [night.withValues(alpha: 0), night.withValues(alpha: 0.82), night.withValues(alpha: 0.93)],
              stops: const [0, 0.32, 1],
            ),
          ),
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 32, 10, 9),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    CardColors(p, gap: 0, night: true),
                    PsName(p, color: Colors.white, weight: FontWeight.w700, reserve: false),
                    const SizedBox(height: 2),
                    // بارتفاع الزر على الأقل حتى لا يغطي الاسم
                    Container(
                      constraints: BoxConstraints(minHeight: button + 2),
                      alignment: AlignmentDirectional.centerStart,
                      padding: EdgeInsetsDirectional.only(end: button + 4),
                      child: PsPrices(
                        p,
                        color: Colors.white,
                        offColor: const Color(0xFFFF9B9B),
                        old: false,
                        lowColor: const Color(0xFFFFB366),
                        outColor: const Color(0xFFFF9B9B),
                      ),
                    ),
                  ],
                ),
              ),
              PositionedDirectional(
                bottom: 3,
                end: 3,
                child: PsAdd.round(
                  p,
                  icon: Icons.shopping_cart_outlined,
                  size: button,
                  offBg: const Color(0xFF3A3E40),
                  offFg: const Color(0xFFD5D9D9),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// 18) ملصق خصم دائري مائل على زاوية الصورة، و«آخر N قطع» كبسولة أسفلها؛ والمفضلة في الزاوية الثانية
Widget _sticker(BuildContext context, Product p, int i) {
  final size = _wide(context) ? 50.0 : 42.0;
  return PsCard(
    p,
    side: psLine,
    pad: EdgeInsets.zero,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PsPhoto(
          p,
          radius: 0,
          pad: 8,
          fav: 0,
          newTop: 31, // تحت المفضلة
          bottom: !PsStock.has(p)
              ? null
              : IgnorePointer(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.card,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: const [BoxShadow(color: Color(0x260F1111), blurRadius: 6, offset: Offset(0, 2))],
                    ),
                    child: PsStock(p, size: 11),
                  ),
                ),
          over: [
            PositionedDirectional(top: 4, start: 4, child: FavoriteButton(product: p, size: 30)),
            if (p.onSale)
              PositionedDirectional(
                top: 7,
                end: 7,
                child: IgnorePointer(
                  child: Transform.rotate(
                    angle: -0.21,
                    child: Container(
                      width: size,
                      height: size,
                      alignment: Alignment.center,
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(
                        color: Color(0xFFCC0C39),
                        shape: BoxShape.circle,
                        boxShadow: [BoxShadow(color: Color(0x59CC0C39), blurRadius: 8, offset: Offset(0, 3))],
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: PsOff(p, size: size * 0.29, color: Colors.white, weight: FontWeight.w800),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(9, 0, 9, 9),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CardColors(p, gap: 9),
                PsName(p),
                const SizedBox(height: 3),
                PsPrices(p, off: false, stock: false),
                const Spacer(),
                PsAdd(p),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

/// 19) باستيل: لون هادئ لكل بطاقة حسب موضعها (خمسة ألوان تتكرر)، بنسخة داكنة لليل
Widget _pastel(BuildContext context, Product p, int i) {
  const light = [Color(0xFFFDECEF), Color(0xFFE6F1FF), Color(0xFFE5F6EC), Color(0xFFFFF1DB), Color(0xFFEFE9FF)];
  const night = [Color(0xFF371017), Color(0xFF102137), Color(0xFF123521), Color(0xFF372810), Color(0xFF1B1037)];
  final dark = AppColors.dark;
  return PsCard(
    p,
    color: (dark ? night : light)[i % 5],
    radius: 17,
    pad: const EdgeInsets.all(7),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PsPhoto(p, radius: 13, tint: null),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: CardColors(p, gap: 9)),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: PsName(p)),
        const SizedBox(height: 3),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: PsPrices(p)),
        const Spacer(),
        PsAdd(
          p,
          radius: 12,
          bg: dark ? const Color(0xFF181C21) : Colors.white,
          fg: AppColors.text,
          side: BorderSide.none,
          shadow: const [BoxShadow(color: Color(0x1F0F1111), blurRadius: 3, offset: Offset(0, 1))],
        ),
      ],
    ),
  );
}

/// 20) خطوط فاصلة بدون بطاقات: الخط قبل كل بطاقة عدا أول الصف
Widget _line(BuildContext context, Product p, int i) => DecoratedBox(
  decoration: BoxDecoration(border: BorderDirectional(start: PsSlot.of(context).first ? BorderSide.none : psLine)),
  child: PsCard(
    p,
    color: Colors.transparent,
    radius: 0,
    pad: EdgeInsets.symmetric(horizontal: _wide(context) ? 12 : 8, vertical: 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PsPhoto(p, radius: 8, tint: null),
        CardColors(p),
        PsName(p),
        const SizedBox(height: 3),
        PsPrices(p),
        const Spacer(),
        PsAdd(p, size: 34),
      ],
    ),
  ),
);
