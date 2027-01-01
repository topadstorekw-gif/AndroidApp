import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import '../core/theme.dart';
import 'card_colors.dart';
import 'card_designs.dart';
import 'common.dart';
import 'favorite_button.dart';
import 'product_card.dart';
import 'product_styles.dart';

// ===== باقي طرق عرض المنتجات (sections[].view مثل الموقع): circles دوائر، bento فسيفساء، band شريط بعرض الشاشة =====
// صورة واحدة لكل منتج بدون تقليب مثل الموقع، وزر إضافة دائري صغير (بطاقاتها في الموقع بدون زر)

/// ألوان القسم كله لطريقة العرض: «الشريط» خلفيته كحلية متدرجة خلف العنوان أيضاً، والباقي أبيض معتاد
PsPanel viewPanel(String view) => view == 'band'
    ? const PsPanel(
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [Color(0xFF0B1A33), Color(0xFF1F3D7A), Color(0xFF3B2B7A)],
          stops: [0, 0.6, 1],
        ),
        title: Colors.white,
        more: PsAdd.yellow,
      )
    : const PsPanel();

const _red = Color(0xFFCC0C39);
const _wide = 600.0;

/// نسبة تكبير الخط في الجهاز
double _scale(BuildContext c) => MediaQuery.textScalerOf(c).scale(10) / 10;

/// صورة المنتج مندمجة مع لون مكانها [base]: بياض الصورة يأخذ نفس اللون؛ والنافد باهت
class _Shot extends StatelessWidget {
  const _Shot(this.p, {required this.base, this.pad = EdgeInsets.zero});

  final Product p;
  final Color base;
  final EdgeInsets pad;

  @override
  Widget build(BuildContext context) {
    final tag = CardScope.tagOf(context);
    final img = NetImage(
      p.image,
      width: double.infinity,
      height: double.infinity,
      color: base,
      colorBlendMode: BlendMode.multiply,
    );
    return Container(
      color: base,
      padding: pad,
      foregroundDecoration: p.canBuy ? null : BoxDecoration(color: base.withValues(alpha: 0.55)),
      child: tag == null ? img : Hero(tag: tag, child: img),
    );
  }
}

/// سطر صغير تحت الاسم: حالة التوفر، وإلا السعر قبل الخصم
class _Note extends StatelessWidget {
  const _Note(this.p, {this.size = 11.5, this.center = false, this.old, this.low, this.out});

  final Product p;
  final double size;
  final bool center;
  final Color? old;
  final Color? low;
  final Color? out;

  static bool has(Product p) => p.everOnSale || PsStock.has(p);

  @override
  Widget build(BuildContext context) => PsStock.has(p)
      ? PsStock(p, size: size, lowColor: low, outColor: out)
      : PsOld(p, size: size, color: old, center: center);
}

/// صف أفقي بارتفاع محسوب (مع تكبير الخط)، يبني ما يظهر فقط ويقف على بداية بطاقة
Widget _strip({
  required double height,
  required double card,
  required double gap,
  required double side,
  required List<Product> products,
  required Widget Function(Product p) build,
}) => SizedBox(
  height: height,
  child: ListView.builder(
    scrollDirection: Axis.horizontal,
    scrollCacheExtent: const ScrollCacheExtent.pixels(500),
    physics: CardSnapPhysics(itemExtent: card + gap),
    padding: EdgeInsetsDirectional.only(start: side, end: math.max(0, side - gap)),
    itemExtent: card + gap,
    itemCount: products.length,
    itemBuilder: (_, i) => Padding(
      padding: EdgeInsetsDirectional.only(end: gap),
      child: ColorPick(product: products[i], decode: NetImage.full, builder: (_, p) => build(p)),
    ),
  ),
);

// ===== دوائر: صور دائرية بحلقة ملوّنة، تحتها الاسم والسعر =====
class CirclesView extends StatelessWidget {
  const CirclesView(this.products, {super.key});

  final List<Product> products;

  static const _side = 12.0;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
    valueListenable: CardDesigns.lowStock, // سطر «آخر N قطع» يغيّر الارتفاع
    builder: (context, _, _) => LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth;
        final s = _scale(context);
        final phone = w < _wide;
        var gap = phone ? 12.0 : 18.0;
        // في الجوال ثلاث دوائر وطرف الرابعة؛ والخط المكبّر يوسّعها حتى تتسع للاسم
        final card = (phone ? ((w - _side) / 3.35 - gap).clamp(90.0, 116.0) : 124.0) * (1 + (s - 1) * 0.5);
        final n = products.length;
        // شاشة عريضة تكفي الكل: تتوزع بدل فراغ كبير في الآخر
        if (!phone && n > 1) gap = ((w - _side * 2 - card * n) / (n - 1)).clamp(gap, 56.0);
        final text = s * (_Circle.name * 1.4 * 2 + _Circle.price * 1.25 + (products.any(_Note.has) ? 11 * 1.4 : 0));
        return Padding(
          padding: const EdgeInsets.only(top: 10),
          child: _strip(
            height: card + 8 + text + 6 + CardColors.extraOf(products),
            card: card,
            gap: gap,
            side: _side,
            products: products,
            build: (p) => _Circle(p, card),
          ),
        );
      },
    ),
  );
}

class _Circle extends StatelessWidget {
  const _Circle(this.p, this.size);

  final Product p;
  final double size;

  static const name = 12.5, price = 15.5;

  static const _ring = SweepGradient(
    colors: [
      Color(0xFFFEDA75),
      Color(0xFFFA7E1E),
      Color(0xFFD62976),
      Color(0xFF962FBF),
      Color(0xFF4F5BD5),
      Color(0xFFFEDA75),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.dark;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return PsCard(
      p,
      color: Colors.transparent,
      pad: EdgeInsets.zero,
      child: Column(
        children: [
          SizedBox.square(
            dimension: size,
            child: Stack(
              children: [
                Positioned.fill(
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: p.canBuy ? _ring : null,
                      color: p.canBuy ? null : (dark ? const Color(0xFF3A434F) : const Color(0xFFD5D9D9)),
                    ),
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.card),
                      child: ClipOval(
                        child: _Shot(
                          p,
                          base: dark ? const Color(0xFFE4E7EA) : const Color(0xFFF7F8F8),
                          pad: EdgeInsets.all(size * 0.13),
                        ),
                      ),
                    ),
                  ),
                ),
                PositionedDirectional(top: 0, start: 0, child: NewBadge.of(p)),
                if (p.onSale)
                  PositionedDirectional(
                    top: 0,
                    start: 0,
                    child: UnderNew(p, child: IgnorePointer(child: PsOff.pill(p, size: 10.5))),
                  ),
                PositionedDirectional(
                  bottom: 0,
                  end: 0,
                  child: PsAdd.round(
                    p,
                    size: 32,
                    touch: 44,
                    align: rtl ? Alignment.bottomLeft : Alignment.bottomRight,
                    side: BorderSide(color: AppColors.card, width: 2),
                    shadow: null,
                  ),
                ),
              ],
            ),
          ),
          CardColors(p, inset: 0), // بطاقة بلا حشوة: الحلقة لا تنقص
          PsName(p, size: name, center: true),
          PsPrice(p, size: price, center: true, color: dark ? const Color(0xFFFF8A65) : const Color(0xFFB12704)),
          _Note(p, size: 11, center: true),
        ],
      ),
    );
  }
}

// ===== فسيفساء: كل 6 منتجات = مربع كبير، عريض، مربعان، عريضان، بألوان هادئة والسعر شارة بالزاوية =====
class BentoView extends StatelessWidget {
  const BentoView(this.products, {super.key});

  final List<Product> products;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final w = c.maxWidth;
      final phone = w < _wide;
      final gap = phone ? 8.0 : 10.0;
      // الخط المكبّر يزيد ارتفاع المربعات
      final row = (phone ? 188.0 : (w < 1100 ? 190.0 : 216.0)) + (_scale(context) - 1) * 60;
      final double big = phone ? math.min(w * 0.86, row * 2 + gap) + (_scale(context) - 1) * 40 : row * 2 + gap;
      return Padding(
        padding: const EdgeInsets.fromLTRB(10, 6, 10, 0),
        child: Column(
          children: [
            for (var i = 0; i < products.length; i += 6) ...[
              if (i > 0) SizedBox(height: gap),
              ..._six(i, math.min(6, products.length - i), phone, gap, row, big),
            ],
          ],
        ),
      );
    },
  );

  Widget _tile(int i, _Shape shape) => ColorPick(
    key: ValueKey(products[i].id),
    product: products[i],
    decode: NetImage.full,
    builder: (_, p) => _Tile(p, i % 6, shape),
  );

  /// ست بطاقات تبدأ من [i]؛ والناقص منها يملأ مكانه بدون فراغات
  List<Widget> _six(int i, int n, bool phone, double gap, double row, double big) {
    final space = SizedBox(width: gap, height: gap);
    Widget line(List<Widget> tiles, double height) => SizedBox(
      height: height + CardColors.extraOf([for (final t in tiles) (t as ColorPick).product]),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (k, t) in tiles.indexed) ...[if (k > 0) space, Expanded(child: t)],
        ],
      ),
    );
    final last = n > 4
        ? [
            if (phone)
              for (var k = 4; k < n; k++) ...[
                space,
                line([_tile(i + k, _Shape.wide)], row),
              ]
            else ...[
              space,
              line([for (var k = 4; k < n; k++) _tile(i + k, _Shape.wide)], row),
            ],
          ]
        : const <Widget>[];
    // الثالث والرابع مربعان جنب بعض، والثالث وحده عريض
    final pair = n < 3
        ? null
        : line(n == 3 ? [_tile(i + 2, _Shape.wide)] : [_tile(i + 2, _Shape.square), _tile(i + 3, _Shape.square)], row);
    if (phone) {
      return [
        line([_tile(i, _Shape.big)], big),
        if (n > 1) ...[
          space,
          line([_tile(i + 1, _Shape.wide)], row),
        ],
        if (pair != null) ...[space, pair],
        ...last,
      ];
    }
    if (n == 1) {
      return [
        line([_tile(i, _Shape.wide)], row * 1.25),
      ];
    }
    return [
      SizedBox(
        // بجانبه سطران، وكل سطر فيه ألوان أطول بقدرها
        height:
            big +
            (pair == null
                ? CardColors.extraOf(products.skip(i).take(2))
                : CardColors.extraOf([products[i + 1]]) +
                      CardColors.extraOf(products.skip(i + 2).take(math.min(2, n - 2)))),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: _tile(i, _Shape.big)),
            space,
            Expanded(
              child: pair == null
                  ? _tile(i + 1, _Shape.big)
                  : Column(
                      children: [
                        line([_tile(i + 1, _Shape.wide)], row),
                        space,
                        pair,
                      ],
                    ),
            ),
          ],
        ),
      ),
      ...last,
    ];
  }
}

enum _Shape { big, wide, square }

class _Tile extends StatelessWidget {
  const _Tile(this.p, this.color, this.shape);

  final Product p;

  /// ترتيب لونها (0–5)
  final int color;
  final _Shape shape;

  static const _light = [
    Color(0xFFFDE7D9),
    Color(0xFFDFF1FF),
    Color(0xFFE8F7E4),
    Color(0xFFF1E8FF),
    Color(0xFFFFF3C4),
    Color(0xFFFFE4EC),
  ];
  static const _night = [
    Color(0xFF3A2416),
    Color(0xFF14283D),
    Color(0xFF16301F),
    Color(0xFF2A2145),
    Color(0xFF3A3112),
    Color(0xFF3D1A26),
  ];

  Widget _name(double size, int lines) => Text(
    p.name,
    maxLines: lines,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(fontSize: size, fontWeight: FontWeight.w700, height: 1.35, color: AppColors.text),
  );

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.dark;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final corner = rtl ? Alignment.bottomLeft : Alignment.bottomRight;
    final bg = (dark ? _night : _light)[color];
    // السعر على شارة بيضاء في الوضعين، ومعه نسبة الخصم
    final price = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 6, offset: Offset(0, 2))],
      ),
      child: PsPrice(p, size: shape == _Shape.big ? 19 : 15, color: PsAdd.ink, off: true, offColor: _red),
    );
    final note = _Note(p, old: dark ? null : const Color(0xFF565B5E));
    final inset = dark ? 6.0 : 0.0;
    final photo = ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: _Shot(
        p,
        base: dark ? const Color(0xFFE4E7EA) : bg,
        // في المربع الصغير الصورة تحت السعر، فلا يغطيها
        pad: EdgeInsets.fromLTRB(inset, shape == _Shape.square ? 26 : inset, inset, inset),
      ),
    );
    final fav = FavoriteButton(product: p, size: shape == _Shape.big ? 36 : 30);
    // الزاوية للمفضلة، فالعلامة تحتها وتحت السعر (خارج سطره حتى لا يصغر)
    Widget marked(Widget line) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [line, NewBadge.of(p)],
    );
    // المفضلة أول السطر والسعر آخره، فوق الصورة
    final top = Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: marked(
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            fav,
            const SizedBox(width: 6),
            Expanded(
              child: Align(alignment: AlignmentDirectional.topEnd, child: price),
            ),
          ],
        ),
      ),
    );
    final card = PsCard(
      p,
      color: bg,
      radius: 16,
      pad: const EdgeInsets.all(10),
      child: switch (shape) {
        _Shape.big => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(child: photo),
                  top,
                ],
              ),
            ),
            CardColors(p),
            Row(
              // الاسم تحت الألوان مباشرة
              crossAxisAlignment: p.hasColors ? CrossAxisAlignment.start : CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [_name(17, 2), note],
                  ),
                ),
                const SizedBox(width: 8),
                PsAdd.round(p, size: 44, touch: 48, align: corner),
              ],
            ),
          ],
        ),
        _Shape.square => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(child: photo),
                  top,
                  PositionedDirectional(bottom: 0, end: 0, child: PsAdd.round(p, size: 34, touch: 46, align: corner)),
                ],
              ),
            ),
            CardColors(p, gap: 5),
            _name(13, 2),
            note,
          ],
        ),
        _Shape.wide => Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(child: photo),
                  PositionedDirectional(top: 0, start: 0, child: marked(fav)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(alignment: AlignmentDirectional.topEnd, child: price),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Flexible(child: _name(14, 3)),
                        CardColors(p, gap: 0),
                      ],
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(child: note),
                      PsAdd.round(p, size: 38, touch: 46, align: corner),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      },
    );
    // لون الضغط لا يصل للصورة فيظهر مربعها: يكفي تصغير البطاقة
    const none = Colors.transparent;
    return Theme(
      data: Theme.of(context).copyWith(splashColor: none, highlightColor: none, hoverColor: none),
      child: card,
    );
  }
}

// ===== شريط بعرض الشاشة: صور طويلة بيضاء على خلفية كحلية (viewPanel)، والسعر شارة صفراء على الصورة =====
class BandView extends StatelessWidget {
  const BandView(this.products, {super.key});

  final List<Product> products;

  static const _side = 14.0;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
    valueListenable: CardDesigns.lowStock,
    builder: (context, _, _) => LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth;
        final phone = w < _wide;
        final card = phone ? (w * 0.56).clamp(170.0, 240.0) : 220.0;
        final text = _scale(context) * (_BandCard.name * 1.4 * 2 + (products.any(_Note.has) ? 12 * 1.4 : 0));
        return Padding(
          padding: const EdgeInsets.only(top: 10),
          child: _strip(
            height: card * 4 / 3 + 8 + text + 4 + CardColors.extraOf(products),
            card: card,
            gap: phone ? 12 : 16,
            side: _side,
            products: products,
            build: _BandCard.new,
          ),
        );
      },
    ),
  );
}

class _BandCard extends StatelessWidget {
  const _BandCard(this.p);

  final Product p;

  static const name = 13.5;

  @override
  Widget build(BuildContext context) => PsCard(
    p,
    color: Colors.transparent,
    radius: 18,
    pad: EdgeInsets.zero,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AspectRatio(
          aspectRatio: 3 / 4,
          child: Stack(
            children: [
              Positioned.fill(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: _Shot(p, base: Colors.white, pad: const EdgeInsets.all(14)),
                ),
              ),
              PositionedDirectional(top: 10, start: 10, child: NewBadge.of(p)),
              if (p.onSale)
                PositionedDirectional(
                  top: 10,
                  start: 10,
                  child: UnderNew(p, child: IgnorePointer(child: PsOff.pill(p))),
                ),
              PositionedDirectional(top: 6, end: 6, child: FavoriteButton(product: p, size: 34)),
              Positioned(
                left: 8,
                right: 8,
                bottom: 6,
                child: Row(
                  children: [
                    Expanded(
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                          decoration: BoxDecoration(color: PsAdd.yellow, borderRadius: BorderRadius.circular(30)),
                          child: PsPrice(p, size: 16.5, color: PsAdd.ink),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    PsAdd.round(p, size: 38, offBg: const Color(0xFFF0F2F2), offFg: const Color(0xFF7C8282)),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: CardColors(p, night: true)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PsName(p, size: name, color: const Color(0xF2FFFFFF), reserve: false),
              _Note(
                p,
                size: 12,
                old: const Color(0xFFB9C4DA),
                low: const Color(0xFFFFC46B),
                out: const Color(0xFFFF9DAE),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
