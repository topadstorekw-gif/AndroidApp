import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../core/touch_feel.dart';
import '../screens/product_screen.dart';
import 'card_designs.dart';
import 'common.dart';

const _ink = Color(0xFF131921);
const _yellow = Color(0xFFFFD814);

/// الاسم العربي بدون الاسم الإنجليزي الطويل المكرر في آخره (رقم الموديل القصير يبقى). الاسم الإنجليزي لا يُختصر.
String shortName(String name) {
  final n = name.trim();
  final m = RegExp(r'\s+[A-Za-z][A-Za-z0-9 .\-–&,]{19,}$').firstMatch(n);
  if (m == null || m.start < 10) return n;
  final head = n.substring(0, m.start);
  return RegExp(r'[\u0600-\u06FF]').hasMatch(head) ? head : n;
}

/// السعر: الدينار كبير والفلوس والعملة أصغر
class BigPrice extends StatelessWidget {
  const BigPrice(this.price, {super.key, required this.size, required this.color});

  final double price;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final a = price.toStringAsFixed(3).split('.');
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: a[0],
              style: TextStyle(fontSize: size, letterSpacing: -0.5),
            ),
            TextSpan(
              text: '.${a[1]}',
              style: TextStyle(fontSize: size * 0.52),
            ),
            TextSpan(
              text: L.en ? ' KWD' : ' د.ك',
              style: TextStyle(fontSize: size * 0.44, fontWeight: FontWeight.w600),
            ),
          ],
        ),
        maxLines: 1,
        style: TextStyle(color: color, fontWeight: FontWeight.w700, height: 1.15),
      ),
    );
  }
}

/// «منتج الأسبوع» بالشكل الأصفر (style = hero من لوحة التحكم): بطاقة صفراء، الكلام جهة البداية والمنتج على قرص أبيض.
/// الجوال والآيباد: بطاقة واحدة كاملة بعرض الصفحة، تتغير تلقائياً (product_week.autoplay ثواني) أو بالسحب، ونقاط تحتها.
/// من عرض 1200: بطاقتان أو ثلاث جنب بعض. ومنتج واحد = بطاقة بعرض أقصاه 960.
class ProductWeekHero extends StatefulWidget {
  const ProductWeekHero({super.key, required this.data});

  final Map<String, dynamic> data;

  @override
  State<ProductWeekHero> createState() => _ProductWeekHeroState();
}

class _ProductWeekHeroState extends State<ProductWeekHero> with AutomaticKeepAliveClientMixin {
  static const _side = 12.0;

  Timer? _t;

  /// التغيير التلقائي: يعد الثواني اللي البطاقة ظاهرة فيها، و[_back] يرجّعه بعد رفع الإصبع
  Timer? _auto;
  Timer? _back;
  int _every = 0;
  int _idle = 0;
  bool _hold = false;
  bool _moving = false;
  bool _one = false; // بطاقة واحدة في الشاشة وبعدها غيرها
  late List<Product> _items;
  DateTime? _ends;
  final _now = ValueNotifier<DateTime>(DateTime.now());
  PageController? _pages;
  double _fraction = 0;
  int _index = 0;

  /// الصفحة المختارة ما ترجع للأولى عند النزول والرجوع
  @override
  bool get wantKeepAlive => true;

  bool get _ended => _ends != null && !_ends!.isAfter(DateTime.now());

  @override
  void initState() {
    super.initState();
    _read();
    WidgetsBinding.instance.addPostFrameCallback((_) => _ready(_index + 1));
  }

  @override
  void didUpdateWidget(ProductWeekHero old) {
    super.didUpdateWidget(old);
    if (old.data != widget.data) _read();
  }

  void _read() {
    final list = toList(widget.data['products']).map(Product.fromJson).toList();
    _items = list.isEmpty ? [Product.fromJson(toMap(widget.data['product']))] : list;
    _ends = DateTime.tryParse(toS(widget.data['ends_at']));
    _index = math.min(_index, _items.length - 1); // المنتجات قلّت بعد التحديث
    final sec = toI(widget.data['autoplay']);
    final every = sec <= 0 || _items.length < 2 || _ended ? 0 : sec.clamp(2, 30);
    if (every != _every) {
      _every = every;
      _restart();
    }
    _t?.cancel();
    if (_ends == null || _ended) return;
    _t = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_ended) {
        t.cancel();
        _auto?.cancel();
        _every = 0; // لو جاء عرض جديد بعد التحديث يبدأ العد من جديد
        setState(() {}); // انتهى العرض: تختفي البطاقة
      } else {
        _now.value = DateTime.now();
      }
    });
  }

  /// يبدأ العد من جديد
  void _restart() {
    _auto?.cancel();
    _idle = 0;
    if (_every == 0 || _hold) return;
    _auto = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _tick() {
    if (!_canMove()) {
      _idle = 0;
      return;
    }
    if (++_idle < _every) return;
    _idle = 0;
    _moving = true;
    // بعد الأخيرة يرجع للأولى
    _pages!
        .animateToPage(
          (_index + 1) % _items.length,
          duration: const Duration(milliseconds: 550),
          curve: Curves.easeInOutCubic,
        )
        .whenComplete(() => _moving = false);
  }

  /// يقف إذا التطبيق في الخلفية، أو فوقه صفحة ثانية، أو الحركة موقفة، أو قارئ الشاشة شغال، أو البطاقة طالعة من الشاشة
  bool _canMove() {
    if (!mounted || !_one || _ended) return false;
    final life = WidgetsBinding.instance.lifecycleState;
    if (life != null && life != AppLifecycleState.resumed) return false;
    // تبويب ثاني من الشريط السفلي، أو صفحة/نافذة فوقها
    if (!TickerMode.valuesOf(context).enabled || !Visibility.of(context)) return false;
    if (ModalRoute.isCurrentOf(context) == false) return false;
    if (MediaQuery.disableAnimationsOf(context) || MediaQuery.accessibleNavigationOf(context)) return false;
    final pages = _pages;
    if (pages == null || !pages.hasClients || pages.position.isScrollingNotifier.value) return false;
    return _halfVisible();
  }

  /// نصف البطاقة على الأقل ظاهر داخل القائمة (القائمة تبقيها حية بعد ما تطلع من الشاشة)
  bool _halfVisible() {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return false;
    final list = Scrollable.maybeOf(context)?.context.findRenderObject();
    var top = 0.0, bottom = MediaQuery.sizeOf(context).height;
    if (list is RenderBox && list.hasSize) {
      top = list.localToGlobal(Offset.zero).dy;
      bottom = top + list.size.height;
    }
    bottom -= MediaQuery.paddingOf(context).bottom; // خلف الشريط السفلي
    final y = box.localToGlobal(Offset.zero).dy; // NaN لو القائمة شايلتها على جنب = غير ظاهرة
    final h = box.size.height;
    final seen = math.min(y + h, bottom) - math.max(y, top);
    return seen >= math.min(h, bottom - top) / 2;
  }

  void _touch() {
    _hold = true;
    _back?.cancel();
    _auto?.cancel();
  }

  void _release() {
    _back?.cancel();
    if (!mounted) return;
    _back = Timer(const Duration(milliseconds: 1500), () {
      _hold = false;
      _restart();
    });
  }

  void _changed(int i) {
    setState(() => _index = i);
    if (!_moving) _restart(); // تغيّرت باليد
    _ready(i + 1);
  }

  /// صورة البطاقة القادمة تتحمّل قبل دورها
  void _ready(int i) {
    if (mounted && _items.length > 1) preloadImage(context, _items[i % _items.length].image, decode: NetImage.card);
  }

  @override
  void dispose() {
    _auto?.cancel();
    _back?.cancel();
    _t?.cancel();
    _now.dispose();
    _pages?.dispose();
    super.dispose();
  }

  /// نفس المتحكم ما دام عرض الصفحة ثابتاً، وعند تدوير الشاشة يبقى على نفس المنتج
  PageController _controller(double fraction, int last) {
    if (_pages == null || fraction != _fraction) {
      _dropPages();
      _index = _index.clamp(0, last);
      _fraction = fraction;
      _pages = PageController(viewportFraction: fraction, initialPage: _index);
    }
    return _pages!;
  }

  /// البطاقات ما عادت تُسحب (تدوير لعرض البطاقتين، أو انتهى العرض): المتحكم القديم يرجع لصفحته الأولى، فنبدأ بغيره على نفس المنتج
  void _dropPages() {
    final old = _pages;
    _pages = null;
    if (old != null) WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  void _go(int i) {
    HapticFeedback.selectionClick();
    _moving = false;
    _restart();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pages?.jumpToPage(i);
    } else {
      _pages?.animateToPage(i, duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_ended) {
      _dropPages();
      return const SizedBox.shrink();
    }
    final n = _items.length;
    final title = toS(widget.data['title']).isEmpty ? tr('منتج الأسبوع') : toS(widget.data['title']);
    final note = toS(widget.data['note']).trim();
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.4,
        child: LayoutBuilder(
          builder: (context, c) {
            final w = c.maxWidth;
            // كم بطاقة تظهر مع بعض
            final per = w < 1200 ? 1 : math.min(n, 3);
            final swipe = n > per;
            _one = swipe && per == 1;
            if (!swipe) _dropPages();
            // بطاقة واحدة: الفراغ بين البطاقات = الهامش، فلا يظهر طرف التالية
            final gap = _one ? _side : 10.0;
            final side = n == 1 ? math.max(_side, (w - 960) / 2) : _side - gap / 2;
            final view = w - side * 2;
            final fraction = 1 / per;
            final cardW = n == 1 ? view : view * fraction - gap;

            Widget card(int i) => CalmTap(
              child: _HeroCard(title: title, note: note, product: _items[i], ends: _ends, now: _now),
            );
            Widget slot(int i) => Padding(
              padding: EdgeInsets.symmetric(horizontal: n == 1 ? 0 : gap / 2),
              child: card(i),
            );
            final last = n - per;
            final cards = swipe
                ? PageView.builder(
                    controller: _controller(fraction, last),
                    padEnds: false,
                    clipBehavior: Clip.none,
                    itemCount: n,
                    onPageChanged: (i) => _changed(i.clamp(0, last)),
                    itemBuilder: (_, i) => slot(i),
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [for (var i = 0; i < n; i++) Expanded(child: slot(i))],
                  );
            return Column(
              children: [
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: side),
                  child: Stack(
                    children: [
                      // نسخة مخفية من كلام كل البطاقات: الارتفاع يطلع على قد أطول واحدة مهما كبر الخط أو طال الاسم
                      for (final p in _items)
                        // قارئ الشاشة ما يقرأ النسخة المخفية (وإلا يقرأ كل بطاقة مرتين)
                        ExcludeSemantics(
                          child: Visibility.maintain(
                            visible: false,
                            child: Align(
                              alignment: AlignmentDirectional.topStart,
                              heightFactor: 1,
                              child: _HeroText(
                                title: title,
                                note: note,
                                product: p,
                                ends: _ends,
                                now: _now,
                                width: cardW,
                                minHeight: true,
                              ),
                            ),
                          ),
                        ),
                      Positioned.fill(
                        child: Listener(
                          onPointerDown: (_) => _touch(),
                          onPointerUp: (_) => _release(),
                          onPointerCancel: (_) => _release(),
                          child: cards,
                        ),
                      ),
                    ],
                  ),
                ),
                if (swipe) _Dots(count: last + 1, index: _index.clamp(0, last), onTap: _go),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.index, required this.onTap});

  final int count;
  final int index;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Wrap(
      alignment: WrapAlignment.center,
      children: [
        for (var i = 0; i < count; i++)
          Semantics(
            button: true,
            selected: i == index,
            label: '${i + 1}',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onTap(i),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 6),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  width: i == index ? 20 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: i == index ? AppColors.text : AppColors.muted.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// الخط والحشوة يكبران مع البطاقة العريضة (1 على الجوال، حتى 1.5)، والجوال بالعرض يبقى 1 لأن شاشته قصيرة
double _scale(double cardW, double screenH) =>
    cardW <= 430 || screenH < 500 ? 1 : math.min(1.5, 1 + (cardW - 430) / 900);

class _HeroCard extends StatefulWidget {
  const _HeroCard({
    required this.title,
    required this.note,
    required this.product,
    required this.ends,
    required this.now,
  });

  final String title;
  final String note;
  final Product product;
  final DateTime? ends;
  final ValueNotifier<DateTime> now;

  @override
  State<_HeroCard> createState() => _HeroCardState();
}

class _HeroCardState extends State<_HeroCard> {
  bool _down = false;

  void _press(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    return Semantics(
      button: true,
      child: GestureDetector(
        onTapDown: (_) {
          _press(true);
          preloadProduct(context, p);
        },
        onTapUp: (_) => _press(false),
        onTapCancel: () => _press(false),
        onTap: () => openProduct(context, p.slug, preview: p),
        child: AnimatedScale(
          scale: _down ? 0.985 : 1,
          duration: const Duration(milliseconds: 120),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFFFE14D), _yellow],
                ),
              ),
              child: LayoutBuilder(
                builder: (context, c) {
                  final w = c.maxWidth, h = c.maxHeight;
                  // القرص الأبيض خلف المنتج يناسب الصور الشفافة والصور بخلفية بيضاء (الصورة مقصوصة على القرص)
                  final seen = math.min(w * 0.56, h * 1.12); // الظاهر من القرص
                  final d = math.max(h * 1.08, seen * 1.22);
                  final ring = d * 1.2;
                  final pic = math.min(seen * 1.07, h - 14);
                  return Stack(
                    children: [
                      PositionedDirectional(
                        end: seen - d / 2 - ring / 2,
                        top: (h - ring) / 2,
                        width: ring,
                        height: ring,
                        child: const DecoratedBox(
                          decoration: BoxDecoration(color: Color(0x66FFFFFF), shape: BoxShape.circle),
                        ),
                      ),
                      PositionedDirectional(
                        end: seen - d,
                        top: (h - d) / 2,
                        width: d,
                        height: d,
                        child: ClipOval(
                          child: ColoredBox(
                            color: Colors.white,
                            child: Stack(
                              children: [
                                PositionedDirectional(
                                  end: d - seen + (seen - pic) / 2,
                                  top: (d - pic) / 2,
                                  width: pic,
                                  height: pic,
                                  child: NetImage(p.image, decode: NetImage.card),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      PositionedDirectional(top: 12, end: 12, child: NewBadge.of(p)),
                      PositionedDirectional(
                        start: 0,
                        top: 0,
                        bottom: 0,
                        child: _HeroText(
                          title: widget.title,
                          note: widget.note,
                          product: p,
                          ends: widget.ends,
                          now: widget.now,
                          width: w,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// كلام البطاقة: العنوان والعدّاد والاسم والملاحظة فوق، والسعر و«تسوّق الآن» تحت
class _HeroText extends StatelessWidget {
  const _HeroText({
    required this.title,
    required this.note,
    required this.product,
    required this.ends,
    required this.now,
    required this.width,
    this.minHeight = false,
  });

  final String title;
  final String note;
  final Product product;
  final DateTime? ends;
  final ValueNotifier<DateTime> now;

  /// عرض البطاقة كاملة
  final double width;
  final bool minHeight;

  @override
  Widget build(BuildContext context) {
    final p = product;
    final f = _scale(width, MediaQuery.sizeOf(context).height);
    final pad = 18 * f;
    return Container(
      width: pad + width * 0.445,
      constraints: BoxConstraints(minHeight: minHeight ? 236 * f : 0),
      padding: EdgeInsetsDirectional.fromSTEB(pad, pad, 0, pad),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 6 * f,
                runSpacing: 6,
                children: [
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 11 * f, vertical: 4 * f),
                    decoration: BoxDecoration(color: _ink, borderRadius: BorderRadius.circular(20)),
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: _yellow, fontSize: 11.5 * f, fontWeight: FontWeight.w700, height: 1.5),
                    ),
                  ),
                  if (ends != null) _Countdown(ends: ends!, now: now, f: f),
                ],
              ),
              SizedBox(height: 9 * f),
              // هامش صغير حتى لا يلمس الاسم الطويل صورة المنتج في البطاقة الصغيرة
              Padding(
                padding: EdgeInsetsDirectional.only(end: width < 500 ? 10 : 0),
                child: Text(
                  shortName(p.name),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: _ink, fontSize: 14 * f, fontWeight: FontWeight.w600, height: 1.45),
                ),
              ),
              if (note.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(
                  note,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: const Color(0xCC131921), fontSize: 12 * f, height: 1.4),
                ),
              ],
              SizedBox(height: 10 * f),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (p.onSale)
                Wrap(
                  spacing: 7 * f,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      p.old!.toStringAsFixed(3),
                      style: TextStyle(
                        color: const Color(0xB3131921),
                        fontSize: 13 * f,
                        height: 1.3,
                        decoration: TextDecoration.lineThrough,
                        decorationColor: const Color(0xB3131921),
                      ),
                    ),
                    if (p.discountPercent > 0)
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 7 * f, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFFCC0C39),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          tr('خصم {0}%', [p.discountPercent]),
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11 * f,
                            fontWeight: FontWeight.w700,
                            height: 1.35,
                          ),
                        ),
                      ),
                  ],
                ),
              BigPrice(p.price, size: 34 * f, color: _ink),
              SizedBox(height: 9 * f),
              Container(
                height: 42 * f,
                padding: EdgeInsets.symmetric(horizontal: 18 * f),
                decoration: BoxDecoration(color: _ink, borderRadius: BorderRadius.circular(21 * f)),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        tr('تسوّق الآن'),
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 14 * f,
                          fontWeight: FontWeight.w700,
                          height: 1.3,
                        ),
                      ),
                      SizedBox(width: 8 * f),
                      Icon(Icons.arrow_forward_rounded, size: 18 * f, color: Colors.white),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// «⏱ 3 يوم 04:12:09» على كبسولة بيضاء شفافة
class _Countdown extends StatelessWidget {
  const _Countdown({required this.ends, required this.now, required this.f});

  final DateTime ends;
  final ValueNotifier<DateTime> now;
  final double f;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(horizontal: 9 * f, vertical: 4 * f),
    decoration: BoxDecoration(color: const Color(0x8CFFFFFF), borderRadius: BorderRadius.circular(20)),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: ValueListenableBuilder<DateTime>(
        valueListenable: now,
        builder: (context, _, _) {
          final d = ends.difference(DateTime.now());
          final s = math.max(0, d.inSeconds);
          String two(int n) => n.toString().padLeft(2, '0');
          final style = TextStyle(
            color: _ink,
            fontSize: 11.5 * f,
            fontWeight: FontWeight.w700,
            height: 1.5,
            fontFeatures: const [FontFeature.tabularFigures()],
          );
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.timer_outlined, size: 14 * f, color: _ink),
              SizedBox(width: 4 * f),
              if (s >= 86400) ...[
                Text(tr('{0} يوم', [s ~/ 86400]), style: style),
                SizedBox(width: 5 * f),
              ],
              Text(
                '${two(s ~/ 3600 % 24)}:${two(s ~/ 60 % 60)}:${two(s % 60)}',
                textDirection: TextDirection.ltr,
                style: style,
              ),
            ],
          );
        },
      ),
    ),
  );
}
