import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import '../core/theme.dart';
import 'card_colors.dart';
import 'card_designs.dart';
import 'product_styles.dart';

/// أشكال بطاقات المنتجات، المجموعة B: صورة دائرية، شريط كحلي، رف، بولارويد، الزر على الصورة، برتقالي، كحلي
final psStylesB = <String, PsStyle>{
  'circle': PsStyle(card: _circle),
  'band': PsStyle(card: _band),
  // الرف متصل من طرف الشاشة لطرفها
  'shelf': PsStyle(
    card: _shelf,
    width: (w) => psWidth(w).roundToDouble(),
    gap: 0,
    rowGap: 20,
    pad: const EdgeInsets.fromLTRB(0, 4, 0, 8),
  ),
  // مساحة حول البطاقات للميلان والظل
  'polaroid': PsStyle(card: _polaroid, gap: 14, rowGap: 18, pad: const EdgeInsets.fromLTRB(14, 10, 14, 18)),
  'ovbtn': PsStyle(card: _ovbtn),
  'orange': PsStyle(card: _orange),
  'navy': PsStyle(card: _navy),
};

/// إطار الأزرار المفرّغة
Color get _btnLine => AppColors.dark ? const Color(0xFF3E4956) : const Color(0xFFD5D9D9);

/// 2) صورة دائرية: بدون إطار، والكلام في الوسط، وزر مفرّغ بحد أصفر
Widget _circle(BuildContext context, Product p, int i) => PsCard(
  p,
  color: Colors.transparent,
  radius: 14,
  pad: const EdgeInsets.fromLTRB(4, 4, 4, 2),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      FractionallySizedBox(
        widthFactor: 0.9,
        child: PsPhoto(
          p,
          radius: 999,
          pad: 22,
          gradient: const RadialGradient(
            center: Alignment(0, -0.2),
            radius: 0.72,
            colors: [Color(0x000F1111), Color(0x120F1111)],
          ),
          over: [
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    shape: CircleBorder(side: BorderSide(color: psLine.color)),
                  ),
                ),
              ),
            ),
            // الخصم فوق إطار الدائرة
            if (p.onSale)
              PositionedDirectional(
                top: 6,
                start: 2,
                child: UnderNew(p, dy: 1, child: IgnorePointer(child: PsOff.pill(p))),
              ),
          ],
        ),
      ),
      CardColors(p, gap: 10),
      PsName(p, center: true),
      const SizedBox(height: 3),
      PsPrices(p, off: false, center: true),
      const Spacer(),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: PsAdd(
          p,
          bg: AppColors.card,
          fg: AppColors.text,
          side: const BorderSide(color: PsAdd.yellow, width: 1.5),
        ),
      ),
    ],
  ),
);

/// 6) شريط كحلي أسفل البطاقة: السعر أبيض وزر السلة ذهبي
Widget _band(BuildContext context, Product p, int i) => PsCard(
  p,
  side: psLine,
  pad: EdgeInsets.zero,
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      PsPhoto(p, radius: 0, pad: 8),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [CardColors(p, gap: 9), PsName(p), const SizedBox(height: 2), PsOld(p, off: true), PsStock(p)],
          ),
        ),
      ),
      ColoredBox(
        color: AppColors.dark ? const Color(0xFF2B3A4D) : const Color(0xFF232F3E),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(10, 1, 2, 1),
          child: Row(
            children: [
              Expanded(child: PsPrice(p, size: 19, color: Colors.white)),
              const SizedBox(width: 4),
              PsAdd.round(
                p,
                icon: Icons.shopping_cart_outlined,
                size: 34,
                radius: 8,
                bg: AppColors.accent,
                shadow: null,
                offBg: const Color(0xFF3D4E63),
                offFg: const Color(0xFFA9B3BF),
              ),
            ],
          ),
        ),
      ),
    ],
  ),
);

/// 9) رف: المنتجات واقفة على رف واحد متصل
Widget _shelf(BuildContext context, Product p, int i) => PsCard(
  p,
  color: Colors.transparent,
  shape: const _Joined(),
  pad: EdgeInsets.zero,
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
          child: PsPhoto(p, radius: 0, pad: 3, tint: null),
        ),
      ),
      SizedBox(
        height: 16,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // ظل الرف
            Positioned(
              left: 0,
              right: 0,
              top: 7,
              bottom: 0,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(AppColors.dark ? 0x66000000 : 0x290F1111), const Color(0x000F1111)],
                  ),
                ),
              ),
            ),
            // أعرض من البطاقة بشعرة من كل جهة حتى لا يظهر خط بين الألواح
            Positioned(
              left: -0.7,
              right: -0.7,
              top: 0,
              height: 7,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: AppColors.dark
                        ? const [Color(0xFF4A5663), Color(0xFF333C47)]
                        : const [Color(0xFFDFE3E3), Color(0xFFCDD2D2)],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 7),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CardColors(p, gap: 3),
              PsName(p, center: true),
              const SizedBox(height: 3),
              PsPrices(p, center: true),
              const Spacer(),
              PsAdd(
                p,
                size: 34,
                radius: 6,
                bg: AppColors.card,
                fg: AppColors.text,
                side: BorderSide(color: _btnLine),
              ),
            ],
          ),
        ),
      ),
    ],
  ),
);

/// مستطيل أعرض قليلاً من البطاقة: لا يقص طرفي الرف
class _Joined extends RoundedRectangleBorder {
  const _Joined();

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => Path()..addRect(rect.inflate(1));
}

/// 11) بولارويد: صورة مطبوعة بإطار أبيض، تميل يميناً ويساراً بالتناوب
Widget _polaroid(BuildContext context, Product p, int i) => Transform.rotate(
  angle: i.isEven ? -0.028 : 0.028,
  child: PsCard(
    p,
    color: AppColors.dark ? const Color(0xFF242C36) : Colors.white,
    radius: 3,
    elevation: 4,
    shadowColor: const Color(0x660F1111),
    pad: const EdgeInsets.fromLTRB(7, 7, 7, 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PsPhoto(p, radius: 0, tint: const Color(0x0F0F1111)),
        CardColors(p, gap: 9),
        PsName(p, weight: FontWeight.w700, center: true),
        const SizedBox(height: 3),
        PsPrices(p, center: true),
        const Spacer(),
        PsAdd(p, radius: 4, offBg: AppColors.dark ? const Color(0xFF343E4A) : null),
      ],
    ),
  ),
);

/// 12) زر السلة على الصورة: داخل بلاطتها من الأسفل، ونقاط التقليب تبقى ظاهرة فوقه
Widget _ovbtn(BuildContext context, Product p, int i) {
  final tile = Color.alphaBlend(PsPhoto.tile, Colors.white);
  return PsCard(
    p,
    side: psLine,
    pad: EdgeInsets.zero,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ColoredBox(
          color: p.canBuy ? tile : Color.lerp(tile, Colors.white, 0.5)!,
          child: Stack(
            children: [
              Padding(padding: const EdgeInsets.only(bottom: 40), child: PsPhoto(p, radius: 0, pad: 5)),
              Positioned(
                left: 8,
                right: 8,
                bottom: 8,
                child: PsAdd(
                  p,
                  size: 35,
                  radius: 10,
                  bg: const Color(0xF0FFD814),
                  side: BorderSide.none,
                  shadow: const [BoxShadow(color: Color(0x2E0F1111), blurRadius: 12, offset: Offset(0, 4))],
                  offBg: const Color(0xF0E9ECEC),
                  offFg: const Color(0xFF6F7676),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [CardColors(p, gap: 9), PsName(p), const SizedBox(height: 3), PsPrices(p)],
          ),
        ),
      ],
    ),
  );
}

/// 13) برتقالي: خط برتقالي أعلى البطاقة، وسعر وزر برتقاليان
Widget _orange(BuildContext context, Product p, int i) => PsCard(
  p,
  shape: _TopLine(line: psLine.color, top: AppColors.orange),
  pad: const EdgeInsets.fromLTRB(8, 10, 8, 8),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      PsPhoto(p, radius: 6, tint: null),
      CardColors(p),
      PsName(p),
      const SizedBox(height: 3),
      PsPrices(p, color: AppColors.dark ? const Color(0xFFF0934C) : const Color(0xFFC45500)),
      const Spacer(),
      PsAdd(
        p,
        radius: 8,
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFB340), Color(0xFFFF9900)],
        ),
        side: const BorderSide(color: Color(0xFFE88B00)),
      ),
    ],
  ),
);

/// إطار رفيع بزوايا مدوّرة، وأعلاه خط ملوّن 3 يلتف مع الزاويتين
class _TopLine extends ShapeBorder {
  const _TopLine({required this.line, required this.top});

  final Color line;
  final Color top;

  static const _r = Radius.circular(10);

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => Path()..addRRect(RRect.fromRectAndRadius(rect, _r));

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => getOuterPath(rect);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    final outer = RRect.fromRectAndRadius(rect, _r);
    final inner = RRect.fromLTRBAndCorners(
      rect.left + 1,
      rect.top + 3,
      rect.right - 1,
      rect.bottom - 1,
      topLeft: const Radius.elliptical(9, 7),
      topRight: const Radius.elliptical(9, 7),
      bottomLeft: const Radius.circular(9),
      bottomRight: const Radius.circular(9),
    );
    for (final (color, from, to) in [(top, rect.top, rect.top + 5), (line, rect.top + 5, rect.bottom)]) {
      canvas
        ..save()
        ..clipRect(Rect.fromLTRB(rect.left, from, rect.right, to))
        ..drawDRRect(outer, inner, Paint()..color = color)
        ..restore();
    }
  }

  @override
  ShapeBorder scale(double t) => this;
}

/// 14) زوايا دائرية كبيرة وزر كحلي بنص ذهبي
Widget _navy(BuildContext context, Product p, int i) {
  final wide = MediaQuery.sizeOf(context).width >= 600;
  return PsCard(
    p,
    radius: wide ? 22 : 18,
    side: psLine,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PsPhoto(p, radius: wide ? 16 : 13),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(3, 0, 3, 1),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CardColors(p, gap: 9),
                PsName(p),
                const SizedBox(height: 3),
                PsPrices(p),
                const Spacer(),
                PsAdd(
                  p,
                  bg: Color(AppColors.dark ? 0xFF37475A : 0xFF232F3E),
                  fg: AppColors.accent,
                  side: AppColors.dark ? const BorderSide(color: Color(0xFF4A5D73)) : BorderSide.none,
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
