import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import '../core/theme.dart';
import 'card_colors.dart';
import 'product_styles.dart';

/// أشكال بطاقات المنتجات، المجموعة A: نظيف، زر دائري، داكن، السعر على الصورة، أفقي، صورة طويلة، مضغوط
final psStylesA = <String, PsStyle>{
  'clean': PsStyle(card: _clean, gap: 12),
  'fab': PsStyle(card: _fab),
  'dark': PsStyle(card: _dark, panel: _darkPanel),
  'tag': PsStyle(card: _tag),
  'row': PsStyle(
    card: _row,
    width: (w) => w < 420 ? w * 0.84 : 340,
    columns: (w) => w >= 1100
        ? 3
        : w >= 600
        ? 2
        : 1,
  ),
  'tall': PsStyle(card: _tall, gap: 12),
  'mini': PsStyle(
    card: _mini,
    width: (w) => w < 520 ? w * 0.3 : 152,
    columns: (w) => w >= 1100
        ? 8
        : w >= 700
        ? 5
        : w >= 560
        ? 4
        : 3,
    gap: 8,
  ),
};

/// 1) نظيف: بدون إطار، الصورة على بلاطة رمادية ناعمة، وزر مفرّغ
Widget _clean(BuildContext context, Product p, int i) => PsCard(
  p,
  color: Colors.transparent,
  radius: 14,
  pad: EdgeInsets.zero,
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      PsPhoto(p, radius: 14, pad: 8),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(3, 0, 3, 2),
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
                bg: AppColors.card,
                fg: AppColors.text,
                side: BorderSide(color: AppColors.dark ? const Color(0xFFCDD1D6) : PsAdd.ink, width: 1.5),
              ),
            ],
          ),
        ),
      ),
    ],
  ),
);

/// 3) زر دائري (+) في زاوية البطاقة، والخصم كبسولة على الصورة
Widget _fab(BuildContext context, Product p, int i) => PsCard(
  p,
  radius: 14,
  side: psLine,
  pad: const EdgeInsets.all(7),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      PsPhoto(p, off: true),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 3), child: CardColors(p)),
      Padding(padding: const EdgeInsets.fromLTRB(3, 0, 3, 2), child: PsName(p)),
      Expanded(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Align(
                alignment: AlignmentDirectional.topStart,
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(start: 3, bottom: 3),
                  child: PsPrices(p, off: false),
                ),
              ),
            ),
            PsAdd.round(p),
          ],
        ),
      ),
    ],
  ),
);

/// 4) داكن: القسم كله كحلي (في الوضعين)، والبطاقات أفتح منه والسعر ذهبي
PsPanel _darkPanel() => const PsPanel(
  gradient: LinearGradient(
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
    colors: [Color(0xFF232F3E), Color(0xFF131921)],
  ),
  title: Colors.white,
  more: Color(0xFFFEBD69),
);

Widget _dark(BuildContext context, Product p, int i) => PsCard(
  p,
  color: const Color(0xFF2B3848),
  side: const BorderSide(color: Color(0xFF3B4A5D)),
  pad: const EdgeInsets.all(7),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      PsPhoto(p, radius: 8, tint: null),
      CardColors(p, night: true),
      PsName(p, color: const Color(0xFFF2F3F3)),
      const SizedBox(height: 3),
      PsPrices(
        p,
        color: const Color(0xFFFEBD69),
        offColor: const Color(0xFFFF8A8A),
        oldColor: const Color(0xFFA9B3BF),
        lowColor: const Color(0xFFFFB366),
        outColor: const Color(0xFFFF8A8A),
      ),
      const Spacer(),
      PsAdd(p, offBg: const Color(0xFF37475A), offFg: const Color(0xFFA9B3BF)),
    ],
  ),
);

/// 5) السعر على الصورة: بطاقة سعر ذهبية أسفل الصورة، والصورة تملأ أعلى البطاقة
Widget _tag(BuildContext context, Product p, int i) => PsCard(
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
        off: true,
        bottom: IgnorePointer(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.accent,
              borderRadius: BorderRadius.circular(8),
              boxShadow: const [BoxShadow(color: Color(0x260F1111), blurRadius: 6, offset: Offset(0, 2))],
            ),
            child: PsPrice(p, size: 17, color: PsAdd.ink),
          ),
        ),
      ),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(9, 0, 9, 9),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CardColors(p, gap: 9),
              PsName(p),
              const SizedBox(height: 2),
              Align(alignment: AlignmentDirectional.centerStart, child: PsOld(p)),
              PsStock(p),
              const Spacer(),
              PsAdd(p, radius: 8),
            ],
          ),
        ),
      ),
    ],
  ),
);

/// 7) أفقي: الصورة جهة البداية والكلام بجانبها
Widget _row(BuildContext context, Product p, int i) => PsCard(
  p,
  side: psLine,
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(
        flex: 40,
        child: Align(alignment: Alignment.topCenter, child: PsPhoto(p, tight: true)),
      ),
      const SizedBox(width: 10),
      Expanded(
        flex: 60,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 2),
            PsName(p, size: 13.5, reserve: !p.hasColors),
            CardColors(p, gap: 3),
            PsPrices(p, size: 19),
            const Spacer(),
            PsAdd(p, size: 34),
          ],
        ),
      ),
    ],
  ),
);

/// 8) صورة طويلة: بدون إطار، الصورة 4:5 على تدرّج، والكلام في الوسط وزر أسود
Widget _tall(BuildContext context, Product p, int i) => PsCard(
  p,
  color: Colors.transparent,
  radius: 14,
  pad: EdgeInsets.zero,
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      PsPhoto(
        p,
        aspect: 4 / 5,
        radius: 14,
        pad: 12,
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x080F1111), Color(0x141A2A30)],
        ),
      ),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CardColors(p, gap: 9),
              PsName(p, center: true),
              const SizedBox(height: 3),
              PsPrices(p, center: true),
              const Spacer(),
              PsAdd(
                p,
                bg: AppColors.dark ? const Color(0xFFE3E6E8) : PsAdd.ink,
                fg: AppColors.dark ? PsAdd.ink : Colors.white,
                side: BorderSide.none,
              ),
            ],
          ),
        ),
      ),
    ],
  ),
);

/// 10) مضغوط: بطاقات صغيرة، ثلاث في عرض الجوال
Widget _mini(BuildContext context, Product p, int i) => PsCard(
  p,
  radius: 10,
  side: psLine,
  pad: const EdgeInsets.all(5),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      PsPhoto(p, radius: 8, pad: 4, fav: 26, tight: true),
      CardColors(p, gap: 6),
      PsName(p, size: 11.5, center: true),
      const SizedBox(height: 2),
      PsPrices(p, size: 15.5, small: 10.5, offWithOld: true, center: true),
      const Spacer(),
      PsAdd(p, size: 30, font: 11.5),
    ],
  ),
);
