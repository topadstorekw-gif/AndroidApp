import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../screens/product_screen.dart';
import 'card_colors.dart';
import 'card_designs.dart';
import 'common.dart';
import 'favorite_button.dart';
import 'product_card.dart';
import 'product_styles_a.dart';
import 'product_styles_b.dart';
import 'product_styles_c.dart';

// ===== أشكال بطاقات المنتجات لكل قسم (sections[].style و blocks[].style من لوحة التحكم، نفس أسماء الموقع ps-<style>) =====
//
// الاستخدام: StyledProducts.has(style) ثم StyledProducts(style:, grid:, products:).
// إضافة شكل: PsStyle جديد في إحدى الخرائط (psStylesA / B / C)، وبطاقته تُبنى من القطع المشتركة هنا:
//   PsCard   غلاف البطاقة: اللون والإطار والزوايا، والضغط يفتح المنتج (تصغير، تحميل الصور، انتقال الصورة)
//   PsPhoto  الصورة على بلاطة فاتحة مع التقليب والمفضلة وشارة «جديد» وكبسولة الخصم وتبهيت النافد
//   PsName / PsPrice / PsOld / PsPrices / PsOff / PsStock  النصوص، كل واحد بسطر واحد (الاسم سطرين محجوزين)
//   PsAdd    زر الإضافة (عريض أو دائري) بحالاته: أضف / احجز الآن / غير متوفر، ومساحة لمسه 44 على الأقل
//
// قواعد البطاقة (الارتفاع يُقاس من المحتوى ولا يوجد رقم ثابت):
// - البطاقة تأخذ ارتفاعاً محدداً (كل بطاقات الصف متساوية)، فيصح داخلها Spacer و Expanded.
// - ممنوع LayoutBuilder خارج PsPhoto. ومقاسات الصورة نسبية (aspect) أو بـ Expanded(flex).
// - ارتفاعها يتغير بأربعة أشياء فقط: العرض، وجود خصم (everOnSale)، وظهور سطر التوفر (PsStock.has)، وصف الألوان (hasColors).
// - CardColors مكان المسافة بين الصورة والاسم (card_colors.dart).

/// شكل واحد: بطاقته، وعرضها في الصف المتحرك، وأعمدة الشبكة، والمسافات، وألوان القسم إن كانت خاصة
class PsStyle {
  const PsStyle({
    required this.card,
    this.width = psWidth,
    this.columns = productColumns,
    this.gap = 10,
    this.rowGap,
    this.pad = const EdgeInsets.fromLTRB(10, 6, 10, 8),
    this.panel,
  });

  /// [index] ترتيب المنتج في القسم (للألوان والميلان حسب الموضع)؛ وأول بطاقة في الصف: PsSlot.of(context).first
  final Widget Function(BuildContext context, Product product, int index) card;

  /// عرض البطاقة في الصف المتحرك حسب العرض المتاح
  final double Function(double available) width;

  /// عدد أعمدة الشبكة حسب العرض المتاح
  final int Function(double available) columns;

  /// المسافة بين البطاقات، وبين صفوف الشبكة إذا اختلفت
  final double gap;
  final double? rowGap;

  /// حول الصف أو الشبكة (الجانبان متساويان)
  final EdgeInsets pad;

  /// ألوان القسم كله (null = الأبيض المعتاد). دالة حتى تتبع الوضع الليلي
  final PsPanel Function()? panel;
}

/// ألوان القسم حول البطاقات: خلفيته وعنوانه و«عرض الكل»
class PsPanel {
  const PsPanel({this.color, this.gradient, this.title, this.more});

  final Color? color;
  final Gradient? gradient;
  final Color? title;
  final Color? more;

  BoxDecoration get box => BoxDecoration(color: gradient == null ? color ?? AppColors.card : null, gradient: gradient);
}

/// عرض البطاقة المعتاد: في الجوال بطاقتان وطرف الثالثة، وفي الشاشات الأكبر 200 (مثل الموقع)
double psWidth(double w) => w < 600 ? (w * 0.42).clamp(140.0, 190.0) : 200;

PsStyle? psStyle(String? name) => psStylesA[name] ?? psStylesB[name] ?? psStylesC[name];

/// كل الأشكال المتوفرة (للاختبارات)
Map<String, PsStyle> get psStyles => {...psStylesA, ...psStylesB, ...psStylesC};

/// ألوان القسم لهذا الشكل؛ الشكل العادي أو غير المعروف = خلفية بيضاء بدون تغيير
PsPanel psPanel(String? style) => psStyle(style)?.panel?.call() ?? const PsPanel();

/// المنتجات فقط (بدون العنوان): صف متحرك أو شبكة بالشكل المختار
class StyledProducts extends StatelessWidget {
  const StyledProducts({super.key, required this.style, required this.products, this.grid = false});

  final String style;
  final List<Product> products;
  final bool grid;

  /// false للشكل الأصلي (classic) أو الفارغ أو غير المعروف: يبقى العرض الحالي
  static bool has(String? style) => psStyle(style) != null;

  @override
  Widget build(BuildContext context) {
    final s = psStyle(style);
    if (s == null || products.isEmpty) return const SizedBox.shrink();
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.6,
      // سطر «آخر N قطع» يتبع إعداد المتجر، ويغيّر ارتفاع البطاقات
      child: ValueListenableBuilder<int>(
        valueListenable: CardDesigns.lowStock,
        builder: (context, _, _) => LayoutBuilder(
          builder: (context, c) => grid ? _grid(context, s, c.maxWidth) : _strip(context, s, c.maxWidth),
        ),
      ),
    );
  }

  Widget _grid(BuildContext context, PsStyle s, double w) {
    final cols = s.columns(w);
    return Padding(
      padding: s.pad,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < products.length; i += cols) ...[
            if (i > 0) SizedBox(height: s.rowGap ?? s.gap),
            // كل صف بارتفاع أطول بطاقة فيه
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var k = i; k < i + cols; k++) ...[
                    if (k > i) SizedBox(width: s.gap),
                    Expanded(
                      child: k < products.length ? _steady(s, products[k], k, first: k == i) : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _strip(BuildContext context, PsStyle s, double available) {
    final w = s.width(available);
    final extent = w + s.gap;
    return Stack(
      children: [
        // الارتفاع: بطاقات قياس خفيفة (بدون صور) لكل حالة موجودة، لا تظهر ولا تُلمس؛ والصف نفسه يبني ما يظهر فقط
        // (وقارئ الشاشة لا يقرأها)
        Visibility(
          visible: false,
          maintainState: true,
          maintainAnimation: true,
          maintainSize: true,
          child: Padding(
            padding: EdgeInsets.only(top: s.pad.top, bottom: s.pad.bottom),
            child: Stack(
              children: [
                for (final p in _samples())
                  SizedBox(
                    width: w,
                    child: IntrinsicHeight(child: _slot(s, p, 0, measure: true)),
                  ),
              ],
            ),
          ),
        ),
        Positioned.fill(
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            scrollCacheExtent: const ScrollCacheExtent.pixels(500),
            physics: CardSnapPhysics(itemExtent: extent), // يقف على بداية بطاقة
            padding: EdgeInsetsDirectional.fromSTEB(
              s.pad.left,
              s.pad.top,
              math.max(0, s.pad.right - s.gap),
              s.pad.bottom,
            ),
            itemExtent: extent,
            itemCount: products.length,
            itemBuilder: (_, i) => Padding(
              padding: EdgeInsetsDirectional.only(end: s.gap),
              child: _slot(s, products[i], i, first: i == 0),
            ),
          ),
        ),
      ],
    );
  }

  static Widget _slot(PsStyle s, Product p, int i, {bool first = false, bool measure = false}) => PsSlot(
    first: first,
    measure: measure,
    child: measure
        ? Builder(builder: (context) => s.card(context, p, i))
        : ColorPick(product: p, builder: (context, p) => s.card(context, p, i)),
  );

  /// بعض ألوان المنتج عليها خصم وبعضها لا: البطاقة بارتفاع الأطول من البداية، فلا يتحرك ما تحتها عند اختيار لون
  static Widget _steady(PsStyle s, Product p, int i, {required bool first}) {
    final card = _slot(s, p, i, first: first);
    if (p.onSale || !p.everOnSale) return card;
    return Stack(
      children: [
        Visibility(
          visible: false,
          maintainState: true,
          maintainAnimation: true,
          maintainSize: true,
          child: _slot(s, _sample(p), 0, measure: true),
        ),
        Positioned.fill(child: card),
      ],
    );
  }

  static Product _sample(Product p) => Product(
    id: 0,
    slug: '',
    name: 'م\nم',
    price: p.price,
    old: p.everOnSale ? p.price * 1.5 + 1 : p.old,
    stock: p.stock,
    preorder: p.preorder,
    options: p.options,
    image: '',
    colors: p.colors,
  );

  /// منتج واحد لكل حالة تغيّر الارتفاع، باسم من سطرين
  Iterable<Product> _samples() =>
      {for (final p in products) (p.everOnSale, PsStock.has(p), p.hasColors): _sample(p)}.values;
}

/// مكان البطاقة: أول الصف؟ أو بطاقة قياس (القطع المشتركة تُبنى بمقاسها فقط)
class PsSlot extends InheritedWidget {
  const PsSlot({super.key, this.first = false, this.measure = false, required super.child});

  final bool first;
  final bool measure;

  static PsSlot of(BuildContext c) =>
      c.dependOnInheritedWidgetOfExactType<PsSlot>() ?? const PsSlot(child: SizedBox.shrink());

  @override
  bool updateShouldNotify(PsSlot old) => old.first != first || old.measure != measure;
}

/// غلاف البطاقة: الضغط يفتح المنتج مع تصغير بسيط، وصوره تتحمل من أول لمسة، وصورته تنتقل لصفحته (Hero)
class PsCard extends StatefulWidget {
  const PsCard(
    this.product, {
    super.key,
    required this.child,
    this.color,
    this.gradient,
    this.radius = 12,
    this.side = BorderSide.none,
    this.shape,
    this.elevation = 0,
    this.shadowColor = const Color(0x33000000),
    this.pad = const EdgeInsets.all(8),
  });

  final Product product;
  final Widget child;

  /// بدون لون = لون البطاقات المعتاد؛ و Colors.transparent لبطاقة بلا خلفية
  final Color? color;
  final Gradient? gradient;
  final double radius;
  final BorderSide side;

  /// شكل غير المستطيل المدوّر (يلغي radius و side)
  final ShapeBorder? shape;
  final double elevation;
  final Color shadowColor;
  final EdgeInsetsGeometry pad;

  @override
  State<PsCard> createState() => _PsCardState();
}

class _PsCardState extends State<PsCard> {
  final _tag = Object();
  final _photos = PressPreload();
  bool _down = false;

  @override
  void dispose() {
    _photos.cancel();
    super.dispose();
  }

  void _press(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    final body = Padding(padding: widget.pad, child: widget.child);
    if (PsSlot.of(context).measure) return body;
    final ink = InkWell(
      onTap: () => openProduct(context, p.slug, preview: p, heroTag: _tag),
      child: body,
    );
    return CardScope(
      tag: _tag,
      child: Listener(
        onPointerDown: (e) {
          _press(true);
          _photos.down(e, context, p);
        },
        onPointerMove: _photos.move,
        onPointerUp: (_) {
          _press(false);
          _photos.up();
        },
        onPointerCancel: (_) {
          _press(false);
          _photos.cancel();
        },
        child: AnimatedScale(
          scale: _down ? 0.97 : 1,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          child: Material(
            color: widget.gradient == null ? widget.color ?? AppColors.card : Colors.transparent,
            shape:
                widget.shape ??
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(widget.radius), side: widget.side),
            elevation: widget.elevation,
            shadowColor: widget.shadowColor,
            clipBehavior: Clip.antiAlias,
            child: widget.gradient == null
                ? ink
                : Ink(
                    decoration: BoxDecoration(gradient: widget.gradient),
                    child: ink,
                  ),
          ),
        ),
      ),
    );
  }
}

/// إطار البطاقات الرمادي الخفيف
BorderSide get psLine => BorderSide(color: AppColors.dark ? const Color(0xFF2D3540) : const Color(0xFFE3E6E6));

/// صورة المنتج: على أبيض مع التقليب (حسب إعداد المتجر)، وفوقها المفضلة و«جديد» والخصم، والنافد باهت
class PsPhoto extends StatelessWidget {
  const PsPhoto(
    this.p, {
    super.key,
    this.aspect = 1,
    this.radius = 10,
    this.pad = 6,
    this.tint = tile,
    this.gradient,
    this.off = false,
    this.newTop = 0,
    this.tight = false,
    this.fav = 30,
    this.bottom,
    this.over = const [],
  });

  final Product p;

  /// العرض ÷ الارتفاع
  final double aspect;

  /// زوايا الصورة (999 = دائرة)
  final double radius;
  final double pad;

  /// طبقة شفافة فوق الأبيض تعطي البلاطة لونها بدون تلوين الصورة: لون واحد أو تدرّج، وnull = أبيض صافي
  final Color? tint;
  final Gradient? gradient;

  /// كبسولة الخصم أول الزاوية العلوية
  final bool off;

  /// تنزيل علامة «جديد» إذا كانت الزاوية مشغولة
  final double newTop;

  /// صورة صغيرة: «الأكثر مبيعاً» أيقونة فقط
  final bool tight;

  /// مقاس زر المفضلة في الزاوية العلوية (0 = بدون)
  final double fav;

  /// شيء أسفل الصورة جهة البداية (سعر، شريط، زر)؛ يرتفع لوحده فوق نقاط التقليب
  final Widget? bottom;

  /// أي طبقات إضافية (Positioned) فوق الصورة وتحت الشارات
  final List<Widget> over;

  /// رمادي بلاطات الموقع #f3f4f4
  static const tile = Color(0x0C0F1111);

  @override
  Widget build(BuildContext context) {
    if (PsSlot.of(context).measure) return AspectRatio(aspectRatio: aspect);
    final corners = BorderRadius.circular(radius);
    final gone = !p.canBuy;
    return AspectRatio(
      aspectRatio: aspect,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Container(
            foregroundDecoration: BoxDecoration(
              color: gradient == null ? tint : null,
              gradient: gradient,
              borderRadius: corners,
            ),
            child: CardImage(p, radius: radius, pad: pad, badges: false),
          ),
          if (gone)
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.5), borderRadius: corners),
              ),
            ),
          ...over,
          if (bottom != null)
            ValueListenableBuilder<bool>(
              valueListenable: CardDesigns.gallery,
              builder: (context, on, _) => Padding(
                padding: EdgeInsets.fromLTRB(8, 8, 8, on && p.images.length > 1 ? 24 : 8),
                child: Align(alignment: AlignmentDirectional.bottomStart, child: bottom),
              ),
            ),
          // «آخر N قطع» سطر تحت السعر مثل الموقع، فلا تتكرر على الصورة
          PositionedDirectional(
            top: 7 + newTop,
            start: 7,
            child: NewBadge.of(p, tight: tight),
          ),
          if (off && p.onSale)
            PositionedDirectional(
              top: 7,
              start: 7,
              child: UnderNew(p, child: IgnorePointer(child: PsOff.pill(p))),
            ),
          if (fav > 0)
            PositionedDirectional(
              top: 4,
              end: 4,
              child: FavoriteButton(product: p, size: fav),
            ),
        ],
      ),
    );
  }
}

/// الاسم: سطران، ومكانهما محجوز حتى تتساوى الأسعار بجانب بعض
class PsName extends StatelessWidget {
  const PsName(
    this.p, {
    super.key,
    this.size = 13,
    this.weight = FontWeight.w600,
    this.color,
    this.center = false,
    this.reserve = true,
  });

  final Product p;
  final double size;
  final FontWeight weight;
  final Color? color;
  final bool center;
  final bool reserve;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(minHeight: reserve ? MediaQuery.textScalerOf(context).scale(size) * 1.4 * 2 : 0),
    child: Text(
      p.name,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      textAlign: center ? TextAlign.center : null,
      style: TextStyle(fontSize: size, fontWeight: weight, height: 1.4, color: color ?? AppColors.text),
    ),
  );
}

/// السعر سطر واحد (يصغر إذا ضاق المكان): الرقم كبير والعملة صغيرة، و[off] نسبة الخصم قبله
class PsPrice extends StatelessWidget {
  const PsPrice(
    this.p, {
    super.key,
    this.size = 18,
    this.weight = FontWeight.w800,
    this.color,
    this.off = false,
    this.offColor,
    this.center = false,
  });

  final Product p;
  final double size;
  final FontWeight weight;
  final Color? color;
  final bool off;
  final Color? offColor;
  final bool center;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: center ? Alignment.center : AlignmentDirectional.centerStart,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        if (off && p.onSale) ...[PsOff(p, size: size * 0.8, color: offColor), SizedBox(width: size * 0.35)],
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: p.price.toStringAsFixed(3),
                style: TextStyle(fontSize: size, fontWeight: weight),
              ),
              TextSpan(
                text: L.en ? ' KWD' : ' د.ك',
                style: TextStyle(fontSize: size * 0.6, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          style: TextStyle(color: color ?? AppColors.text, height: 1.25),
        ),
      ],
    ),
  );
}

/// نسبة الخصم: كلام أحمر «-23%»، أو كبسولة حمراء (PsOff.pill)
class PsOff extends StatelessWidget {
  const PsOff(this.p, {super.key, this.size = 14, this.color, this.weight = FontWeight.w600}) : _pill = false;

  const PsOff.pill(this.p, {super.key, this.size = 11, this.color}) : weight = FontWeight.w800, _pill = true;

  final Product p;
  final double size;
  final Color? color;
  final FontWeight weight;
  final bool _pill;

  @override
  Widget build(BuildContext context) {
    final text = Text(
      '-${p.discountPercent}%',
      textDirection: TextDirection.ltr,
      maxLines: 1,
      style: TextStyle(
        fontSize: size,
        fontWeight: weight,
        color: _pill ? Colors.white : color ?? AppColors.sale,
        height: 1.25,
      ),
    );
    if (!_pill) return text;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
      decoration: BoxDecoration(color: color ?? const Color(0xFFCC0C39), borderRadius: BorderRadius.circular(20)),
      child: text,
    );
  }
}

/// السعر قبل الخصم مشطوباً (لا شيء بدون خصم)، و[off] النسبة قبله
class PsOld extends StatelessWidget {
  const PsOld(this.p, {super.key, this.size = 11.5, this.color, this.off = false, this.offColor, this.center = false});

  final Product p;
  final double size;
  final Color? color;
  final bool off;
  final Color? offColor;
  final bool center;

  @override
  Widget build(BuildContext context) {
    if (!p.onSale) return const SizedBox.shrink();
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: center ? Alignment.center : AlignmentDirectional.centerStart,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (off) ...[PsOff(p, size: size, color: offColor, weight: FontWeight.w800), const SizedBox(width: 4)],
          Text(
            kwd(p.old!),
            style: TextStyle(
              fontSize: size,
              color: color ?? AppColors.muted,
              decoration: TextDecoration.lineThrough,
              decorationColor: color ?? AppColors.muted,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

/// السعر مع النسبة، وتحته السعر القديم، وتحته سطر التوفر — مثل بطاقة الموقع
class PsPrices extends StatelessWidget {
  const PsPrices(
    this.p, {
    super.key,
    this.size = 18,
    this.weight = FontWeight.w800,
    this.color,
    this.off = true,
    this.offWithOld = false,
    this.offColor,
    this.old = true,
    this.oldColor,
    this.small = 11.5,
    this.stock = true,
    this.lowColor,
    this.outColor,
    this.center = false,
  });

  final Product p;
  final double size;
  final FontWeight weight;
  final Color? color;

  /// النسبة قبل السعر، أو قبل السعر القديم في البطاقات الضيقة [offWithOld]
  final bool off;
  final bool offWithOld;
  final Color? offColor;
  final bool old;
  final Color? oldColor;

  /// حجم السعر القديم وسطر التوفر
  final double small;
  final bool stock;
  final Color? lowColor;
  final Color? outColor;
  final bool center;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: center ? CrossAxisAlignment.center : CrossAxisAlignment.start,
    children: [
      PsPrice(p, size: size, weight: weight, color: color, off: off && !offWithOld, offColor: offColor, center: center),
      if (old) PsOld(p, size: small, color: oldColor, off: off && offWithOld, offColor: offColor, center: center),
      if (stock) PsStock(p, size: small, lowColor: lowColor, outColor: outColor),
    ],
  );
}

/// سطر التوفر: «آخر N قطع» (حسب إعداد المتجر) أو «حجز مسبق» أو «نفدت الكمية»، ولا شيء للمتوفر
class PsStock extends StatelessWidget {
  const PsStock(this.p, {super.key, this.size = 11.5, this.lowColor, this.outColor});

  final Product p;
  final double size;
  final Color? lowColor;
  final Color? outColor;

  static bool has(Product p) => _text(p) != null;

  static String? _text(Product p) {
    if (p.isPreorder) return tr('حجز مسبق');
    if (!p.inStock) return tr('نفدت الكمية');
    if (p.options || p.stock > CardDesigns.lowStock.value) return null;
    return p.stock == 1 ? tr('آخر قطعة') : tr('آخر {0} قطع', ['${p.stock}']);
  }

  @override
  Widget build(BuildContext context) {
    final text = _text(p);
    if (text == null) return const SizedBox.shrink();
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: size,
        fontWeight: FontWeight.w700,
        height: 1.4,
        color: p.canBuy
            ? lowColor ?? (AppColors.dark ? const Color(0xFFFFB366) : const Color(0xFFC45500))
            : outColor ?? AppColors.sale,
      ),
    );
  }
}

/// زر الإضافة للسلة بحالاته: «أضف للسلة»، «احجز الآن»، و«غير متوفر» (معطّل).
/// العريض ياخذ عرض مكانه، و PsAdd.round دائرة بأيقونة. اللون الافتراضي أصفر المتجر.
class PsAdd extends StatefulWidget {
  const PsAdd(
    this.p, {
    super.key,
    this.size = 36,
    this.radius = 30,
    this.font = 13,
    this.bg = yellow,
    this.fg = ink,
    this.gradient,
    this.side = const BorderSide(color: Color(0xFFFCD200)),
    this.shadow,
    this.offBg,
    this.offFg,
    this.align = Alignment.bottomCenter,
    this.touch = 44,
  }) : icon = null;

  const PsAdd.round(
    this.p, {
    super.key,
    IconData this.icon = Icons.add_rounded,
    this.size = 38,
    this.radius = 30,
    this.bg = yellow,
    this.fg = ink,
    this.gradient,
    this.side = BorderSide.none,
    this.shadow = const [BoxShadow(color: Color(0x2E0F1111), blurRadius: 10, offset: Offset(0, 3))],
    this.offBg,
    this.offFg,
    this.align = Alignment.center,
    this.touch = 46,
  }) : font = 0;

  final Product p;

  /// ارتفاع الزر الظاهر (قطر الدائري)، ومساحة اللمس حوله [touch] وموضعه داخلها [align]
  final double size;
  final double touch;
  final Alignment align;
  final double radius;
  final double font;
  final IconData? icon;
  final Color bg;
  final Color fg;
  final Gradient? gradient;
  final BorderSide side;
  final List<BoxShadow>? shadow;

  /// ألوان «غير متوفر»
  final Color? offBg;
  final Color? offFg;

  static const yellow = Color(0xFFFFD814);
  static const ink = Color(0xFF0F1111);

  static String label(Product p) => p.isPreorder
      ? tr('احجز الآن')
      : p.inStock
      ? (p.options ? tr('عرض الخيارات') : tr('أضف للسلة'))
      : tr('غير متوفر');

  @override
  State<PsAdd> createState() => _PsAddState();
}

class _PsAddState extends State<PsAdd> {
  bool _down = false;

  void _press(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final b = widget;
    final p = b.p;
    final round = b.icon != null;
    final box = math.max(b.touch, b.size);
    if (PsSlot.of(context).measure) return SizedBox(width: round ? box : null, height: box);
    final on = p.canBuy;
    final fg = on ? b.fg : b.offFg ?? (AppColors.dark ? const Color(0xFF8D96A0) : const Color(0xFF7C8282));
    final face = Container(
      width: round ? b.size : double.infinity,
      height: b.size,
      alignment: Alignment.center,
      padding: round ? null : const EdgeInsets.symmetric(horizontal: 6),
      decoration: ShapeDecoration(
        color: !on
            ? b.offBg ?? (AppColors.dark ? const Color(0xFF232A32) : const Color(0xFFF0F2F2))
            : b.gradient == null
            ? b.bg
            : null,
        gradient: on ? b.gradient : null,
        shadows: on ? b.shadow : null,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(b.radius),
          side: on ? b.side : BorderSide.none,
        ),
      ),
      child: round
          ? Icon(on ? b.icon : Icons.close_rounded, size: b.size * 0.6, color: fg)
          : FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                PsAdd.label(p),
                maxLines: 1,
                style: TextStyle(fontSize: b.font, fontWeight: FontWeight.w700, color: fg, height: 1.25),
              ),
            ),
    );
    return Semantics(
      container: true,
      button: true,
      enabled: on,
      label: '${PsAdd.label(p)}: ${p.name}',
      onTap: on ? () => addFromCard(context, p) : null,
      child: ExcludeSemantics(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: on ? (_) => _press(true) : null,
          onTapUp: on ? (_) => _press(false) : null,
          onTapCancel: on ? () => _press(false) : null,
          onTap: on ? () => addFromCard(context, p) : null,
          child: SizedBox(
            width: round ? box : null,
            height: box,
            child: Align(
              alignment: b.align,
              child: AnimatedScale(scale: _down ? 0.93 : 1, duration: const Duration(milliseconds: 110), child: face),
            ),
          ),
        ),
      ),
    );
  }
}
