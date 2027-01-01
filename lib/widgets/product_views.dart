import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/cart.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../screens/product_screen.dart';
import 'card_colors.dart';
import 'card_designs.dart';
import 'common.dart';
import 'favorite_button.dart';
import 'photo_flight.dart';
import 'product_card.dart';
import 'product_views_more.dart';

/// طريقة عرض المنتجات من لوحة التحكم (sections[].view، نفس أسماء الموقع في products.js):
/// carousel صف متحرك، featured منتج كبير + شبكة، list قائمة مرقّمة، spot عرض كبير متحرك،
/// circles دوائر، bento فسيفساء، band شريط داكن (الثلاثة في product_views_more.dart، وخلفية الشريط من viewPanel)، وغيرها = شبكة.
class ProductViews extends StatelessWidget {
  const ProductViews({super.key, required this.view, required this.products});

  final String view;
  final List<Product> products;

  @override
  Widget build(BuildContext context) {
    if (products.isEmpty) return const SizedBox.shrink();
    return switch (view) {
      'carousel' => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: _cards(ProductStrip(products: products)),
      ),
      'featured' => _own(_Featured(products.take(_Featured.max).toList())),
      'list' => _own(_Ranked(products)),
      'spot' => _own(_Spot(products)),
      'circles' => _own(CirclesView(products)),
      'bento' => _own(BentoView(products)),
      'band' => _own(BandView(products)),
      _ => _cards(ProductGrid(products: products, shrink: true)),
    };
  }
}

/// بطاقات المنتجات العادية ارتفاعها ثابت: الخط المكبّر جداً في الجهاز يتوقف عند حد لا يطلع عن البطاقة
Widget _cards(Widget child) => MediaQuery.withClampedTextScaling(maxScaleFactor: 1.15, child: child);

Widget _own(Widget child) => MediaQuery.withClampedTextScaling(maxScaleFactor: 1.6, child: child);

const _ink = Color(0xFF0F1111);
const _yellow = Color(0xFFFFD814);
const _wide = 600.0;

/// الضغط على أي مكان يفتح المنتج: تصغير بسيط، وصوره تتحمل من أول لمسة، وصورته تنتقل لصفحته (Hero)
class _Tap extends StatefulWidget {
  const _Tap({required this.product, required this.child, this.shape, this.gradient, this.color = Colors.transparent});

  final Product product;
  final Widget child;
  final ShapeBorder? shape;
  final Gradient? gradient;
  final Color color;

  @override
  State<_Tap> createState() => _TapState();
}

class _TapState extends State<_Tap> {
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
          scale: _down ? 0.985 : 1,
          duration: const Duration(milliseconds: 120),
          child: Material(
            color: widget.color,
            shape: widget.shape,
            clipBehavior: widget.shape == null ? Clip.none : Clip.antiAlias,
            child: Ink(
              decoration: widget.gradient == null ? null : BoxDecoration(gradient: widget.gradient),
              child: InkWell(
                onTap: () => openProduct(context, p.slug, preview: p, heroTag: _tag),
                child: widget.child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// صورة واحدة على أبيض (بدون تقليب الصور، مثل الموقع) وتنتقل لصفحة المنتج
class _Photo extends StatelessWidget {
  const _Photo(this.p, {required this.radius, required this.pad, this.border, this.decode = NetImage.card});

  final Product p;
  final double radius;
  final double pad;
  final Border? border;

  /// حجم الصورة في الذاكرة: المربع الصغير لا يحتاج الملف كامل، والصورة الكبيرة [NetImage.full]
  final int decode;

  @override
  Widget build(BuildContext context) {
    final tag = CardScope.tagOf(context);
    final img = NetImage(p.image, width: double.infinity, height: double.infinity, decode: decode);
    return Container(
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(radius), border: border),
      clipBehavior: Clip.antiAlias,
      padding: EdgeInsets.all(pad),
      child: tag == null ? img : Hero(tag: tag, flightShuttleBuilder: PhotoMelt.shuttle, child: img),
    );
  }
}

/// صورة كبيرة وفوقها ما في بطاقة المنتج: الخصم والمفضلة و«حجز مسبق» / «نفدت الكمية» و«آخر القطع»
class _BigPhoto extends StatelessWidget {
  const _BigPhoto(this.p, {this.gallery = false});

  final Product p;
  final bool gallery;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(
        child: gallery
            ? CardImage(p, pad: 12, decode: NetImage.full)
            : _Photo(p, radius: 14, pad: 14, decode: NetImage.full),
      ),
      if (p.onSale)
        PositionedDirectional(
          top: 8,
          start: 8,
          child: UnderNew(
            p,
            dy: gallery ? 4 : 0,
            child: _pill(tr('خصم {0}%', ['${p.discountPercent}']), const Color(0xFFCC0C39)),
          ),
        ),
      if (!gallery) PositionedDirectional(top: 8, start: 8, child: NewBadge.of(p)), // CardImage يعرضها بنفسه
      if (p.isPreorder)
        PositionedDirectional(bottom: 8, start: 8, child: _pill(tr('حجز مسبق'), const Color(0xFFB26A00)))
      else if (!p.inStock)
        Positioned.fill(
          child: IgnorePointer(
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(12),
              ),
              alignment: Alignment.center,
              child: Text(
                tr('نفدت الكمية'),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Color(0xFFCC0C39)),
              ),
            ),
          ),
        )
      else if (!gallery) // تقليب الصور يعرض الشارة بنفسه
        PositionedDirectional(bottom: 8, start: 8, child: CardBadge(p)),
      PositionedDirectional(top: 6, end: 6, child: FavoriteButton(product: p, size: 38)),
    ],
  );

  static Widget _pill(String text, Color bg) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
    child: Text(
      text,
      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700, height: 1.2),
    ),
  );
}

/// السعر مثل البطاقات: الرقم كبير والعملة صغيرة، والأحمر للمخفّض
class _Price extends StatelessWidget {
  const _Price(this.p, this.size);

  final Product p;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = p.onSale ? AppColors.sale : AppColors.text;
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: p.price.toStringAsFixed(3),
              style: TextStyle(fontSize: size, fontWeight: FontWeight.w800, height: 1.15),
            ),
            TextSpan(
              text: L.en ? ' KWD' : ' د.ك',
              style: TextStyle(fontSize: size * 0.55, fontWeight: FontWeight.w700),
            ),
          ],
        ),
        maxLines: 1,
        style: TextStyle(color: color),
      ),
    );
  }
}

/// السعر القديم؛ ومكانه محجوز إذا كان الخصم على لون ثاني من المنتج، فلا تتحرك البطاقة عند اختياره
Widget _old(Product p, double size) => !p.everOnSale
    ? const SizedBox.shrink()
    : Text(
        p.onSale ? kwd(p.old!) : '',
        maxLines: 1,
        style: TextStyle(fontSize: size, color: AppColors.muted, decoration: TextDecoration.lineThrough, height: 1.3),
      );

/// زر الإضافة الكبير، وحالاته مثل بطاقة الموقع: «احجز الآن» و«غير متوفر»
class _BuyButton extends StatelessWidget {
  const _BuyButton(this.p);

  final Product p;

  @override
  Widget build(BuildContext context) => AmazonButton(
    label: p.isPreorder
        ? tr('احجز الآن')
        : p.inStock
        ? (p.options ? tr('عرض الخيارات') : tr('أضف للسلة'))
        : tr('غير متوفر'),
    icon: p.canBuy ? Icons.add_shopping_cart_rounded : null,
    height: 46,
    fit: true,
    onTap: p.canBuy ? () => addFromCard(context, p) : null,
  );
}

// ===== منتج مميز + شبكة: أول منتج كبير بخلفية صفراء ناعمة، والباقي (حتى 6) بطاقات عادية حوله =====
class _Featured extends StatelessWidget {
  const _Featured(this.products);

  final List<Product> products;

  static const max = 7;
  static const _gap = 10.0;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(10),
    child: LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth;
        final rest = products.sublist(1);
        final n = rest.length;
        if (w < _wide) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _first(image: w * 0.72),
              if (n > 0) ...[const SizedBox(height: _gap), ..._rows(rest, 2, (w - _gap) / 2 / 0.66, phone: true)],
            ],
          );
        }
        if (n == 0) return _first(image: 300, side: true);
        // عرض متوسط (جوال بالعرض، تابلت صغير) مع 5 أو 6 بطاقات: الكبير فوقها، لأنه بجانبها يصير عموداً ضيقاً وطويلاً
        if (w < 740 && n > 4) {
          return Column(
            children: [
              _first(image: 240, side: true),
              const SizedBox(height: _gap),
              ..._rows(rest, 3, (w - _gap * 2) / 3 / 0.66),
            ],
          );
        }
        // الشاشات العريضة: الكبير بجانب البطاقات وبنفس ارتفاعها
        final cols = n <= 2 ? n : (n <= 4 ? 2 : 3);
        final lines = (n / cols).ceil();
        final unit = (w - _gap * cols) / (1.6 + cols);
        final cells = (unit / 0.66 * lines + _gap * (lines - 1)).clamp(400.0, lines == 1 ? 460.0 : 230.0 * lines + 180);
        final list = _rows(rest, cols, (cells - _gap * (lines - 1)) / lines);
        // الصف الذي فيه ألوان أطول بقدرها
        final h =
            cells +
            [for (var i = 0; i < n; i += cols) CardColors.extraOf(rest.skip(i).take(cols))].fold(0.0, (a, b) => a + b);
        return SizedBox(
          height: h,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(width: unit * 1.6, child: _first()),
              const SizedBox(width: _gap),
              Expanded(child: Column(children: list)),
            ],
          ),
        );
      },
    ),
  );

  Widget _first({double? image, bool side = false}) => ColorPick(
    product: products.first,
    decode: NetImage.full,
    builder: (_, p) => _FeaturedCard(p, image: image, side: side),
  );

  /// صفوف البطاقات: الصف الأخير الناقص يملأ العرض بدل فراغ (وبطاقة لوحدها في الجوال تصير صفاً عريضاً)
  static List<Widget> _rows(List<Product> list, int cols, double height, {bool phone = false}) => [
    for (var i = 0; i < list.length; i += cols) ...[
      if (i > 0) const SizedBox(height: _gap),
      if (phone && i == list.length - 1)
        _cards(ProductRow(product: list[i]))
      else
        SizedBox(
          height: height + CardColors.extraOf(list.skip(i).take(cols)),
          child: Row(
            children: [
              for (var k = i; k < math.min(i + cols, list.length); k++) ...[
                if (k > i) const SizedBox(width: _gap),
                Expanded(child: _cards(ProductCard(product: list[k]))),
              ],
            ],
          ),
        ),
    ],
  ];
}

class _FeaturedCard extends StatelessWidget {
  const _FeaturedCard(this.p, {this.image, this.side = false});

  final Product p;

  /// ارتفاع الصورة، وبدونه تأخذ كل المساحة الباقية من ارتفاع البطاقة
  final double? image;

  /// الصورة بجانب الكلام (منتج واحد في شاشة عريضة)
  final bool side;

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.dark;
    final photo = _BigPhoto(p, gallery: true);
    final info = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          p.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: side ? 21 : 16.5,
            fontWeight: FontWeight.w700,
            height: 1.35,
            color: AppColors.text,
          ),
        ),
        side ? CardColors(p, gap: 6) : const SizedBox(height: 6),
        _Price(p, side ? 32 : 26),
        _old(p, 13),
        const SizedBox(height: 10),
        _BuyButton(p),
      ],
    );
    return _Tap(
      product: p,
      color: AppColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: dark ? const Color(0xFF5A4A1C) : const Color(0xFFFFE39A)),
      ),
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: dark ? const [Color(0xFF2B2412), Color(0xFF181C21)] : const [Color(0xFFFFF8E1), Colors.white],
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: side
            ? Row(
                children: [
                  Expanded(
                    child: SizedBox(height: image, child: photo),
                  ),
                  const SizedBox(width: 20),
                  Expanded(child: info),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (image == null) Expanded(child: photo) else SizedBox(height: image, child: photo),
                  Padding(padding: const EdgeInsets.symmetric(horizontal: 3), child: CardColors(p, gap: 10)),
                  Padding(padding: const EdgeInsets.symmetric(horizontal: 3), child: info),
                ],
              ),
      ),
    );
  }
}

// ===== قائمة مرقّمة: رقم كبير، صورة صغيرة، الاسم والسعر، وزر + (عمودان في الشاشات العريضة) =====
class _Ranked extends StatelessWidget {
  const _Ranked(this.products);

  final List<Product> products;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
    child: LayoutBuilder(
      builder: (context, c) {
        final cols = c.maxWidth >= _wide && products.length > 1 ? 2 : 1;
        // خانة الرقم تتسع لأكبر رقم، فتبقى الصور على خط واحد
        final numW = MediaQuery.textScalerOf(context).scale(products.length > 9 ? 38 : 26);
        return Column(
          children: [
            for (var i = 0; i < products.length; i += cols) ...[
              if (i > 0) Divider(height: 1, color: AppColors.dark ? const Color(0xFF2D353F) : const Color(0xFFECEEF0)),
              Row(
                children: [
                  for (var k = i; k < i + cols; k++) ...[
                    if (k > i) const SizedBox(width: 24),
                    Expanded(
                      child: k < products.length
                          ? ColorPick(product: products[k], builder: (_, p) => _RankedRow(p, k + 1, numW))
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ],
          ],
        );
      },
    ),
  );
}

class _RankedRow extends StatelessWidget {
  const _RankedRow(this.p, this.number, this.numberWidth);

  final Product p;
  final int number;
  final double numberWidth;

  @override
  Widget build(BuildContext context) => _Tap(
    product: p,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          SizedBox(
            width: numberWidth,
            child: Text(
              '$number',
              maxLines: 1,
              softWrap: false,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w900,
                fontStyle: FontStyle.italic,
                color: AppColors.orange,
                height: 1.1,
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 80,
            height: 80,
            child: Stack(
              children: [
                Positioned.fill(
                  child: _Photo(
                    p,
                    radius: 12,
                    pad: 6,
                    border: AppColors.dark ? null : Border.all(color: const Color(0xFFECEEF0)),
                  ),
                ),
                PositionedDirectional(top: 3, start: 3, child: NewBadge.of(p, tight: true)),
                PositionedDirectional(top: 2, end: 2, child: FavoriteButton(product: p, size: 28)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, height: 1.35, color: AppColors.text),
                ),
                CardColors(p, gap: 3),
                _Price(p, 18),
                if (p.everOnSale) _sale(p),
                if (p.isPreorder)
                  Text(
                    tr('حجز مسبق'),
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.warn, height: 1.4),
                  )
                else
                  CardBadge(p),
              ],
            ),
          ),
          const SizedBox(width: 4),
          _PlusButton(p),
        ],
      ),
    ),
  );
}

/// السعر القديم والنسبة؛ ومكانهما محجوز إذا كان الخصم على لون ثاني من المنتج
Widget _sale(Product p) {
  final on = p.onSale;
  if (!on) p = p.tint(p.colors.firstWhere((c) => c.onSale));
  return Visibility(
    visible: on,
    maintainState: true,
    maintainAnimation: true,
    maintainSize: true,
    child: Wrap(
      spacing: 6,
      children: [
        _old(p, 11.5),
        Text(
          tr('خصم {0}%', ['${p.discountPercent}']),
          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.sale, height: 1.3),
        ),
      ],
    ),
  );
}

/// زر «+» دائري أصفر (مساحة لمس 48)، يتحول إلى ✓ لحظة الإضافة؛ والحجز كبسولة «احجز»، والنافد كلمة فقط
class _PlusButton extends StatefulWidget {
  const _PlusButton(this.p);

  final Product p;

  @override
  State<_PlusButton> createState() => _PlusButtonState();
}

class _PlusButtonState extends State<_PlusButton> {
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _add() {
    final cart = context.read<Cart>();
    final before = cart.qtyOf(widget.p.id);
    addFromCard(context, widget.p);
    if (cart.qtyOf(widget.p.id) <= before) return;
    _timer?.cancel();
    setState(
      () => _timer = Timer(const Duration(milliseconds: 1300), () {
        if (mounted) setState(() => _timer = null);
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.p;
    if (!p.canBuy) {
      return ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 62),
        child: Text(
          tr('نفدت الكمية'),
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.sale, height: 1.3),
        ),
      );
    }
    final done = _timer != null;
    final icon = Icon(
      done ? Icons.check_rounded : Icons.add_rounded,
      key: ValueKey(done),
      size: done ? 22 : 24,
      color: _ink,
    );
    return Semantics(
      button: true,
      label:
          '${p.isPreorder
              ? tr('احجز الآن')
              : p.options
              ? tr('عرض الخيارات')
              : tr('أضف للسلة')}: ${p.name}',
      excludeSemantics: true,
      onTap: _add,
      child: InkResponse(
        radius: 26,
        onTap: _add,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Container(
            height: 40,
            constraints: const BoxConstraints(minWidth: 40),
            padding: EdgeInsets.symmetric(horizontal: p.isPreorder && !done ? 12 : 0),
            decoration: ShapeDecoration(color: _yellow, shape: const StadiumBorder()),
            alignment: Alignment.center,
            child: p.isPreorder && !done
                ? Text(
                    tr('احجز'),
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: _ink, height: 1.2),
                  )
                : AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                    child: icon,
                  ),
          ),
        ),
      ),
    );
  }
}

// ===== عرض كبير متحرك: منتج واحد في كل شريحة، تحته أسهم ونقاط (ومصغّرات في الشاشات العريضة) =====
// مثل الموقع لا يتحرك لوحده: العميل يسحب أو يضغط الأسهم
class _Spot extends StatefulWidget {
  const _Spot(this.products);

  final List<Product> products;

  @override
  State<_Spot> createState() => _SpotState();
}

class _SpotState extends State<_Spot> {
  // بدون حفظ الصفحة: كل تبويب يبدأ من أول منتج
  final _pages = PageController(keepPage: false);
  int _index = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _preloadNext();
  }

  @override
  void didUpdateWidget(_Spot old) {
    super.didUpdateWidget(old);
    _index = _index.clamp(0, widget.products.length - 1); // تحديث الصفحة رجّع منتجات أقل
    _preloadNext();
  }

  /// صورة المنتج التالي تتحمل قبل السحب، فلا تظهر الشريحة فارغة
  void _preloadNext() {
    if (_index + 1 < widget.products.length) preloadImage(context, widget.products[_index + 1].image);
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int i) {
    if (!_pages.hasClients) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _pages.jumpToPage(i);
    } else {
      _pages.animateToPage(i, duration: const Duration(milliseconds: 420), curve: Curves.easeInOutCubic);
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final items = widget.products;
      final n = items.length;
      final wide = c.maxWidth >= _wide;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(
          children: [
            SizedBox(
              height: _SpotSlide.heightFor(context, c.maxWidth, items),
              child: PageView.builder(
                controller: _pages,
                itemCount: n,
                onPageChanged: (i) {
                  setState(() => _index = i);
                  _preloadNext();
                },
                itemBuilder: (_, i) => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: ColorPick(
                    key: ValueKey(items[i].id),
                    product: items[i],
                    decode: NetImage.full,
                    builder: (_, p) => _SpotSlide(p, wide: wide),
                  ),
                ),
              ),
            ),
            if (n > 1 && wide) Padding(padding: const EdgeInsets.fromLTRB(12, 12, 12, 0), child: _thumbs(items)),
            if (n > 1) Padding(padding: const EdgeInsets.fromLTRB(12, 8, 12, 0), child: _nav(items)),
          ],
        ),
      );
    },
  );

  Widget _thumbs(List<Product> items) => Wrap(
    spacing: 8,
    runSpacing: 8,
    alignment: WrapAlignment.center,
    children: [
      for (final (i, p) in items.indexed)
        Semantics(
          button: true,
          selected: i == _index,
          label: p.name,
          child: GestureDetector(
            onTap: () => _go(i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 56,
              height: 56,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  width: 2,
                  color: i == _index
                      ? AppColors.orange
                      : (AppColors.dark ? Colors.transparent : const Color(0xFFECEEF0)),
                ),
              ),
              child: NetImage(p.image),
            ),
          ),
        ),
    ],
  );

  Widget _nav(List<Product> items) {
    final dot = AppColors.dark ? const Color(0xFF3A4450) : const Color(0xFFC9CCD1);
    final on = AppColors.dark ? AppColors.accent : _ink;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _arrow(Icons.chevron_left_rounded, _index - 1, items),
        const SizedBox(width: 10),
        Flexible(
          child: ExcludeSemantics(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                children: [
                  for (var i = 0; i < items.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: i == _index ? 24 : 8,
                      height: 8,
                      decoration: BoxDecoration(color: i == _index ? on : dot, borderRadius: BorderRadius.circular(4)),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        _arrow(Icons.chevron_right_rounded, _index + 1, items),
      ],
    );
  }

  /// سهم (مساحة لمس 48) واسمه لقارئ الشاشة اسم المنتج الذي ينتقل له. أيقونات chevron تنعكس تلقائياً بالعربي
  Widget _arrow(IconData icon, int to, List<Product> items) {
    final on = to >= 0 && to < items.length;
    final dark = AppColors.dark;
    return Semantics(
      button: true,
      enabled: on,
      label: on ? items[to].name : null,
      child: InkResponse(
        radius: 26,
        onTap: on ? () => _go(to) : null,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 200),
            opacity: on ? 1 : 0.35,
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: dark ? const Color(0xFF2A323D) : Colors.white,
                border: Border.all(color: dark ? const Color(0xFF3A434F) : const Color(0xFFD5D9D9)),
              ),
              child: Icon(icon, size: 26, color: AppColors.text),
            ),
          ),
        ),
      ),
    );
  }
}

class _SpotSlide extends StatelessWidget {
  const _SpotSlide(this.p, {required this.wide});

  final Product p;
  final bool wide;

  static double _nameSize(bool wide) => wide ? 23 : 18;
  static double _priceSize(bool wide) => wide ? 34 : 28;
  static double _pad(bool wide) => wide ? 18 : 12;

  /// ارتفاع واحد لكل الشرائح يتسع لأطول كلام (مع تكبير الخط)، والصورة تأخذ الباقي
  static double heightFor(BuildContext context, double width, List<Product> items) {
    final wide = width >= _wide;
    final s = MediaQuery.textScalerOf(context);
    final info =
        s.scale(_nameSize(wide)) * 1.35 * (wide ? 3 : 2) +
        8 +
        s.scale(_priceSize(wide)) * 1.15 +
        (items.any((p) => p.everOnSale) ? s.scale(14) * 1.3 : 0) +
        CardColors.extraOf(items) +
        14 +
        46 +
        6; // فرق التقريب
    if (!wide) return math.min(width - 48, 270) + 12 + info + _pad(wide) * 2;
    final image = math
        .min((width - 84) / 2, 380.0)
        .clamp(230.0, math.max(230.0, MediaQuery.sizeOf(context).height * 0.6));
    return math.max(image, info) + _pad(wide) * 2;
  }

  @override
  Widget build(BuildContext context) {
    final info = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          p.name,
          maxLines: wide ? 3 : 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: _nameSize(wide), fontWeight: FontWeight.w800, height: 1.35, color: AppColors.text),
        ),
        wide ? CardColors(p) : const SizedBox(height: 8),
        _Price(p, _priceSize(wide)),
        _old(p, 14),
        const SizedBox(height: 14),
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: wide ? 280 : double.infinity),
          child: _BuyButton(p),
        ),
      ],
    );
    return _Tap(
      product: p,
      color: AppColors.dark ? const Color(0xFF20262E) : const Color(0xFFF4F6FB),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: EdgeInsets.all(_pad(wide)),
        child: wide
            ? Row(
                children: [
                  Expanded(child: _BigPhoto(p)),
                  const SizedBox(width: 24),
                  Expanded(child: info),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _BigPhoto(p)),
                  CardColors(p, gap: 12),
                  info,
                ],
              ),
      ),
    );
  }
}
