import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/cart.dart';
import '../core/config.dart';
import '../core/i18n.dart';
import '../core/links.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../core/touch_feel.dart';
import '../screens/product_screen.dart';
import 'common.dart';

/// «ستوري المنتجات» تحت البحث في الرئيسية (1.0.13، اعتمد المالك تصميمه): دوائر بصور منتجات يختارها ويرتبها من
/// لوحة التحكم ← التطبيق: تحكم وإحصاءات (/api/home ← stories {seconds, products[]}؛ بدونه لا يظهر شيء).
/// الضغط على الدائرة يفتح المنتج بملء الشاشة: السعر و«أضف للسلة» و«رؤية المنتج بالكامل»، وينتقل للتالي لحاله.
/// ومن 1.0.37 قسم بدائرة واحدة باسمه (stories.circles): فتحها يمرّر بين منتجاته، وبعد آخرها ينتقل للدائرة التالية.
/// ومن 1.0.15 صورة يختارها المالك برابط أو قسم: الصورة وتحتها زر «زيارة» فقط (stories.items بالترتيب، وبدونها products).
class ProductStories extends StatefulWidget {
  ProductStories({super.key, required this.circles, this.seconds = 6})
    : items = [for (final c in circles) ...c.items],
      _circleOf = [for (var k = 0; k < circles.length; k++) ...List.filled(circles[k].items.length, k)];

  final List<StoryCircle> circles;

  /// كل ما يمر في العارض بالترتيب، و[_circleOf] رقم دائرة كل واحد
  final List<StoryItem> items;
  final List<int> _circleOf;
  final int seconds;

  /// null إذا موقف من اللوحة أو خادم قديم
  static Widget? maybe(Object? raw) {
    if (raw is! Map) return null;
    final key = raw['circles'] is List ? 'circles' : (raw['items'] is List ? 'items' : 'products');
    bool ok(StoryItem s) => s.isImage ? s.image.isNotEmpty && s.link.isNotEmpty : s.product.slug.isNotEmpty;
    final circles = [
      for (final j in toList(raw[key]))
        if (j['type'] == 'category')
          StoryCircle(
            [for (final p in toList(j['products'])) StoryItem(p)].where(ok).toList(),
            group: pickName(toS(j['name']), toS(j['name_en'])),
          )
        else if (key == 'products' || j['type'] == 'product' || j['type'] == 'image')
          StoryCircle([StoryItem(j)].where(ok).toList()),
    ].where((c) => c.items.isNotEmpty).toList();
    if (circles.isEmpty) return null;
    final s = toI(raw['seconds']);
    return ProductStories(circles: circles, seconds: s <= 0 ? 6 : s.clamp(3, 15));
  }

  @override
  State<ProductStories> createState() => _ProductStoriesState();
}

/// دائرة في الصف: منتج أو صورة، أو قسم فيه عدة منتجات باسمه ([group])
class StoryCircle {
  const StoryCircle(this.items, {this.group});

  final List<StoryItem> items;
  final String? group;

  /// صورة القسم = أول منتج فيه
  StoryItem get cover => items.first;
  String get name => group ?? cover.name;
  String get label => group ?? cover.label;
}

class StoryItem {
  StoryItem(Map<String, dynamic> j)
    : isImage = j['type'] == 'image',
      id = toS(j['id']),
      product = Product.fromJson(j['type'] == 'image' ? const {} : j),
      _name = toS(j['name']),
      _short = toS(j['short']),
      _image = toS(j['image']),
      thumb = toS(j['thumb']),
      link = toS(j['link']),
      ratio = toD(j['w']) > 0 && toD(j['h']) > 0 ? toD(j['w']) / toD(j['h']) : null;

  /// صورة برابط أو قسم (وليست منتجاً)
  final bool isImage;

  /// رقم المنتج، أو رقم الصورة (s…) ← لحفظ «شافها»
  final String id;
  final Product product;
  final String _name, _short, _image, link;

  /// العرض ÷ الطول للصورة (null = غير معروف)
  final double? ratio;

  String get name => isImage ? _name : product.name;

  /// تحت الدائرة: الاسم القصير من اللوحة (من 1.0.17)، وإذا فاضي اسم المنتج
  String get label => _short.isEmpty ? name : _short;
  String get image => isImage ? _image : product.image;

  /// النسخة الصغيرة من الصورة للدائرة (فاضية = الصورة نفسها)
  final String thumb;
}

/// خلفية الدوائر = آخر لون في رأس الرئيسية فوقها
Color get _railColor => AppColors.dark ? AppColors.page : const Color(0xFFEEF0F2);

class _ProductStoriesState extends State<ProductStories> {
  static const _seenKey = 'stories_seen_v1';
  static const _side = 8.0, _top = 10.0;

  /// عرض الدائرة مع مسافتها: محسوب حتى يبان نص الدائرة الأخيرة، فيعرف العميل إن فيه زيادة ويسحب
  double _item = 86, _ring = 74;

  void _fit(double width) {
    final w = width - _side;
    _item = w / (math.max(3, (w / 82 - .5).floor()) + .5);
    _ring = math.min(80, _item - 12);
  }

  final _scroll = ScrollController();
  final _seen = <String>{};
  int? _down;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance()
        .then((p) {
          final ids = p.getStringList(_seenKey) ?? const <String>[];
          if (mounted) setState(() => _seen.addAll(ids));
        })
        .catchError((_) {});
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// يظهر في العارض الآن: حلقته تصير رمادية، والصف يتحرك حتى تبقى دائرته ظاهرة (الإغلاق يرجع لها)
  void _shown(int i) {
    if (!mounted || i >= widget.items.length) return;
    if (_seen.add(widget.items[i].id)) {
      setState(() {});
      final now = {for (final s in widget.items) s.id};
      SharedPreferences.getInstance()
          .then((p) => p.setStringList(_seenKey, [for (final id in _seen.where(now.contains)) id]))
          .catchError((_) => false);
    }
    if (!_scroll.hasClients) return;
    final p = _scroll.position;
    final start = _side + widget._circleOf[i] * _item;
    final to = p.pixels.clamp(start + _item + _side - p.viewportDimension, math.max(start - _side, 0.0));
    final safe = to.clamp(p.minScrollExtent, p.maxScrollExtent).toDouble();
    if (safe != p.pixels) _scroll.jumpTo(safe);
  }

  /// وسط دائرة العنصر على الشاشة: منها يكبر العارض وإليها يرجع
  Offset? _centerOf(int at) {
    final i = at < widget.items.length ? widget._circleOf[at] : 0;
    final box = mounted ? context.findRenderObject() : null;
    if (box is! RenderBox || !box.attached) return null;
    final x = _side + i * _item + _item / 2 - (_scroll.hasClients ? _scroll.offset : 0);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return box.localToGlobal(Offset(rtl ? box.size.width - x : x, _top + _ring / 2));
  }

  void _open(int circle) {
    final i = widget._circleOf.indexOf(circle);
    final still = MediaQuery.disableAnimationsOf(context);
    final at = ValueNotifier(i);
    // الإغلاق يبدأ سريعاً ثم يهدأ: منحنى الفتح معكوساً يبقى كاملاً أول 100ms فيبان كأنه علّق
    var from = 1.0, start = 1.0;
    double shown(Animation<double> a) {
      if (a.status == AnimationStatus.reverse) {
        return from * (1 - const Cubic(.25, .6, .4, 1).transform((1 - a.value / start).clamp(0, 1)));
      }
      start = math.max(a.value, .001);
      return from = const Cubic(.3, 0, .2, 1).transform(a.value);
    }

    Navigator.of(context)
        .push(
          PageRouteBuilder<void>(
            opaque: false, // الرئيسية تبان خلفه أثناء السحب للإغلاق
            transitionDuration: still ? Duration.zero : const Duration(milliseconds: 380),
            reverseTransitionDuration: still ? Duration.zero : const Duration(milliseconds: 340),
            pageBuilder: (_, _, _) =>
                StoryViewer(circles: widget.circles, at: at, seconds: widget.seconds, onShown: _shown),
            transitionsBuilder: (_, a, _, child) => AnimatedBuilder(
              animation: a,
              child: child,
              builder: (_, child) => ClipPath(
                clipBehavior: a.isCompleted ? Clip.none : Clip.antiAlias,
                clipper: _CircleClip(_centerOf(at.value), shown(a)),
                child: child,
              ),
            ),
          ),
        )
        .whenComplete(() => Future<void>.delayed(const Duration(seconds: 1), at.dispose));
  }

  @override
  Widget build(BuildContext context) {
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: LayoutBuilder(
        builder: (context, c) {
          _fit(c.maxWidth);
          final text = (MediaQuery.textScalerOf(context).scale(13) * 1.35).ceilToDouble();
          return Container(
            color: _railColor,
            height: _top + _ring + 6 + text + 10,
            child: ListView.builder(
              controller: _scroll,
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(_side, _top, _side, 10),
              itemCount: widget.circles.length,
              itemBuilder: (context, i) => CalmTap(child: _circle(i, text)),
            ),
          );
        },
      ),
    );
  }

  Widget _circle(int i, double textHeight) {
    final c = widget.circles[i];
    final s = c.cover;
    final seen = c.items.every((s) => _seen.contains(s.id)); // القسم: بعد مشاهدة كل منتجاته
    return Semantics(
      button: true,
      label: c.name,
      excludeSemantics: true,
      onTap: () => _open(i),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) {
          preloadImage(context, s.image);
          setState(() => _down = i);
        },
        onTapUp: (_) => setState(() => _down = null),
        onTapCancel: () => setState(() => _down = null),
        onTap: () => _open(i),
        child: SizedBox(
          width: _item,
          child: Column(
            children: [
              AnimatedScale(
                scale: _down == i ? 0.94 : 1,
                duration: const Duration(milliseconds: 160),
                child: Container(
                  width: _ring,
                  height: _ring,
                  padding: EdgeInsets.all(seen ? 1.5 : 3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: seen ? (AppColors.dark ? const Color(0xFF333C47) : const Color(0xFFD9DDE1)) : null,
                    gradient: seen
                        ? null
                        : const SweepGradient(
                            colors: [Color(0xFFFFC107), Color(0xFFFF9900), Color(0xFFFF5A3C), Color(0xFFFFC107)],
                            transform: GradientRotation(2.1),
                          ),
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white, // صور المنتجات على أبيض حتى في الليلي
                      border: Border.all(color: _railColor, width: seen ? 4.5 : 3),
                    ),
                    child: ClipOval(
                      child: SizedBox.expand(
                        child: NetImage(
                          s.thumb.isEmpty ? s.image : s.thumb,
                          fit: s.isImage ? BoxFit.cover : BoxFit.contain, // صورة المالك تملأ الدائرة
                          trim: !s.isImage,
                          round: true,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              SizedBox(
                height: textHeight,
                width: _item - 6,
                child: Text(
                  c.label,
                  // سطر واحد بالكلمات الكاملة التي تدخل فيه، بدون نقط (طلب المالك): يلتف عند الكلمة ويظهر أول سطر فقط
                  maxLines: 1,
                  softWrap: true,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.clip,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.35,
                    fontWeight: seen ? FontWeight.w500 : FontWeight.w600,
                    color: AppColors.text,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CircleClip extends CustomClipper<Path> {
  const _CircleClip(this.center, this.t);

  final Offset? center;
  final double t;

  @override
  Path getClip(Size size) {
    final c = center ?? Offset(size.width / 2, size.height * .2);
    final far = Offset(math.max(c.dx, size.width - c.dx), math.max(c.dy, size.height - c.dy)).distance;
    return Path()..addOval(Rect.fromCircle(center: c, radius: far * t));
  }

  @override
  bool shouldReclip(_CircleClip old) => old.center != center || old.t != t;
}

/// العارض بملء الشاشة. فاتح دائماً (حتى في الليلي) لأن صور المنتجات خلفيتها بيضاء.
class StoryViewer extends StatefulWidget {
  StoryViewer({super.key, required this.circles, required this.at, required this.seconds, required this.onShown})
    : items = [for (final c in circles) ...c.items];

  final List<StoryCircle> circles;
  final List<StoryItem> items;
  final ValueNotifier<int> at;
  final int seconds;
  final ValueChanged<int> onShown;

  @override
  State<StoryViewer> createState() => _StoryViewerState();
}

enum _Add { idle, done, full }

class _StoryViewerState extends State<StoryViewer> with SingleTickerProviderStateMixin {
  // preserve: «تقليل الحركة» في الجوال يسرّع المؤقتات العادية فيقلب المنتجات بسرعة
  late final _time = AnimationController(
    vsync: this,
    duration: Duration(seconds: widget.seconds),
    animationBehavior: AnimationBehavior.preserve,
  );
  late final AppLifecycleListener _life;
  Animation<double>? _route;
  Timer? _wait;
  int _fingers = 0;
  bool _away = false, _hidden = false, _dragging = false, _reader = false;
  double _dy = 0;
  _Add _add = _Add.idle;

  int get _i => widget.at.value;

  /// خطوط الوقت فوق: (أولها، عددها). القسم له خطوطه، والمنتجات والصور المتجاورة خطوطها مع بعض
  late final _parts = () {
    final parts = <(int, int)>[];
    var start = 0, count = 0;
    void end() {
      parts.addAll(List.filled(count, (start, count)));
      start += count;
      count = 0;
    }

    for (final c in widget.circles) {
      if (c.group != null) end();
      count += c.items.length;
      if (c.group != null) end();
    }
    end();
    return parts;
  }();

  /// الصور الغامقة من فوق: الاسم والخطوط فوقها بالأبيض
  final _dark = <String>{};

  /// صورة المالك بعرض الشاشة وطولها كاملين، والاسم والخطوط والزر تطفو فوقها (طلبه)
  bool get _cover => _s.isImage && _full(MediaQuery.sizeOf(context));
  bool get _light => _cover && _dark.contains(_s.id);
  StoryItem get _s => widget.items[_i];
  Product get _p => _s.product;

  @override
  void initState() {
    super.initState();
    _time.addStatusListener((s) {
      if (s == AnimationStatus.completed) _go(1);
    });
    _life = AppLifecycleListener(
      onHide: () => _pause(() => _hidden = true),
      onShow: () => _pause(() => _hidden = false),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _shown();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // قارئ الشاشة: لا انتقال تلقائي، العميل ينتقل بنفسه
    _reader = MediaQuery.accessibleNavigationOf(context);
    final a = ModalRoute.of(context)?.animation;
    if (a != _route) {
      _route?.removeStatusListener(_onRoute);
      _route = a?..addStatusListener(_onRoute);
    }
    _sync();
  }

  void _onRoute(AnimationStatus _) => _sync();

  @override
  void dispose() {
    _route?.removeStatusListener(_onRoute);
    _wait?.cancel();
    _life.dispose();
    _time.dispose();
    super.dispose();
  }

  void _pause(VoidCallback change) {
    change();
    _sync();
  }

  /// الوقت يمشي فقط والعارض ظاهر كامل وبدون إصبع عليه
  void _sync() {
    if (!mounted) return;
    final run =
        (_route?.isCompleted ?? true) &&
        (ModalRoute.of(context)?.isCurrent ?? true) && // «زيارة» فتحت صفحة فوقه
        _fingers == 0 &&
        !_away &&
        !_hidden &&
        !_dragging &&
        !_reader &&
        _wait == null;
    if (run == _time.isAnimating) return;
    run ? _time.forward() : _time.stop();
  }

  void _shown() {
    widget.onShown(_i);
    if (_i + 1 < widget.items.length) preloadImage(context, widget.items[_i + 1].image);
  }

  void _go(int d) {
    if (!mounted || ModalRoute.of(context)?.isCurrent == false) return;
    final to = _i + d;
    if (to >= widget.items.length) {
      _close();
      return;
    }
    _wait?.cancel();
    _wait = null;
    _time.stop();
    _time.value = 0;
    setState(() {
      widget.at.value = math.max(to, 0);
      _add = _Add.idle;
    });
    _shown();
    _sync();
  }

  void _close() {
    if (ModalRoute.of(context)?.isCurrent ?? false) Navigator.of(context).pop();
  }

  void _addToCart() {
    if (_p.options) {
      _openProduct(); // يختار اللون من صفحته
      return;
    }
    if (_wait != null) return; // ضغطتين سريعتين = قطعة وحدة
    final ok = context.read<Cart>().add(_p, 1) > 0;
    if (ok) HapticFeedback.lightImpact();
    setState(() => _add = ok ? _Add.done : _Add.full);
    _wait = Timer(const Duration(milliseconds: 1500), () {
      _wait = null;
      if (mounted) setState(() => _add = _Add.idle);
      _sync();
    });
    _sync();
  }

  Future<void> _openProduct() async {
    _pause(() => _away = true);
    final p = _p;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ProductScreen(slug: p.slug, preview: p),
      ),
    );
    if (mounted) _pause(() => _away = false);
  }

  /// زر «زيارة»: روابط المتجر والأقسام داخل التطبيق، وغيرها في المتصفح
  void _visit() {
    if (ModalRoute.of(context)?.isCurrent ?? true) openLink(context, _s.link);
  }

  void _dragEnd(DragEndDetails d) {
    final close = _dy > 110 || (_dy > 30 && (d.primaryVelocity ?? 0) > 900);
    // حتى عند الإغلاق ترجع الصفحة لمكانها وهي تصغر، وإلا تختفي تحت الدائرة ولا توصل لها
    setState(() {
      _dragging = false;
      _dy = 0;
    });
    close ? _close() : _sync();
  }

  static const _ink = Color(0xFF0F1111);

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: _light ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.2,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: _dy),
          duration: _dragging || still ? Duration.zero : const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          builder: (_, y, child) => Transform.translate(
            offset: Offset(0, y),
            child: Transform.scale(
              scale: 1 - math.min(y, 400) / 2600,
              child: ClipRRect(borderRadius: BorderRadius.circular(math.min(y * 1.5, 28)), child: child),
            ),
          ),
          child: Listener(
            onPointerDown: (_) => _pause(() => _fingers++),
            onPointerUp: (_) => _pause(() => _fingers = math.max(0, _fingers - 1)),
            onPointerCancel: (_) => _pause(() => _fingers = math.max(0, _fingers - 1)),
            child: GestureDetector(
              onVerticalDragStart: (_) => setState(() => _dragging = true),
              onVerticalDragUpdate: (d) => setState(() => _dy = math.max(0, _dy + d.delta.dy)),
              onVerticalDragEnd: _dragEnd,
              onVerticalDragCancel: () {
                if (!_dragging || !mounted) return;
                setState(() {
                  _dragging = false;
                  _dy = 0;
                });
                _sync();
              },
              child: Material(
                color: Color.alphaBlend(_shade, Colors.white),
                child: DefaultTextStyle.merge(
                  style: const TextStyle(color: _ink),
                  child: SafeArea(
                    top: !_cover,
                    bottom: !_cover,
                    child: LayoutBuilder(builder: (context, c) => _body(c.biggest, still)),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// لون الأطراف (فوق الأبيض)
  static const _shade = Color(0x14131921);

  Widget _body(Size size, bool still) {
    if (_cover) return _coverBody(still, size);
    final side = size.width > size.height; // الجوال بالعرض والآيباد بالعرض: الصورة بجانب الكرت
    final card = Center(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: _s.isImage ? _visitButton() : _card(),
      ),
    );
    Widget half(Widget start, Widget end) => Row(
      children: [
        Expanded(child: start),
        Expanded(child: end),
      ],
    );
    Widget area(Widget child) => side ? half(child, const SizedBox.shrink()) : child;
    return Column(
      children: [
        _head(),
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              const ColoredBox(color: Colors.white),
              area(_photo(still, size)),
              if (!_s.isImage)
                // التدرّج فوق الصورة أيضاً، فلا يبان مربع خلفيتها البيضاء
                const IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [_shade, Color(0x00131921), Color(0x00131921), _shade],
                        stops: [0, .3, .65, 1],
                      ),
                    ),
                  ),
                ),
              // بالعربي: اليسار التالي واليمين السابق (وبالإنجليزي العكس)
              // والشاشة بالعرض: اللمس في كل الشاشة، ربع لجهة الصورة = السابق والباقي حتى حول الكرت = التالي
              Row(
                children: [
                  Expanded(child: _tap(tr('السابق'), -1)),
                  Expanded(flex: side ? 3 : 1, child: _tap(tr('التالي'), 1)),
                ],
              ),
              if (side)
                half(
                  const SizedBox.shrink(),
                  Center(
                    // فوق الاسم والسعر = التالي أيضاً، والأزرار كما هي
                    child: GestureDetector(
                      excludeFromSemantics: true,
                      onLongPress: () {},
                      onTap: () => _go(1),
                      child: SingleChildScrollView(child: card),
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (!side) card,
      ],
    );
  }

  double get _headHeight => MediaQuery.paddingOf(context).top + 72;

  /// بعد زر «زيارة» عن آخر الشاشة
  double get _visitBottom {
    final safe = MediaQuery.paddingOf(context).bottom;
    return safe > 0 ? safe + 4 : 24;
  }

  Widget _coverBody(bool still, Size size) {
    final tone = _light ? Colors.black : Colors.white;
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: Colors.white),
        _photo(still, size),
        // ظل ناعم تحت الاسم والخطوط حتى تنقرأ فوق أي صورة
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: _headHeight + 34,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [tone.withValues(alpha: .42), tone.withValues(alpha: .26), tone.withValues(alpha: 0)],
                  stops: const [0, .55, 1],
                ),
              ),
            ),
          ),
        ),
        Row(
          children: [
            Expanded(child: _tap(tr('السابق'), -1)),
            Expanded(child: _tap(tr('التالي'), 1)),
          ],
        ),
        Align(alignment: Alignment.bottomCenter, child: _floatingVisit()),
        Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
            child: _head(),
          ),
        ),
      ],
    );
  }

  Widget _tap(String label, int d) => Semantics(
    button: true,
    label: label,
    // الضغط المطوّل يوقف فقط ولا ينتقل
    child: GestureDetector(behavior: HitTestBehavior.opaque, onLongPress: () {}, onTap: () => _go(d)),
  );

  Widget _head() {
    final (first, count) = _parts[_i];
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 14, 12, 0),
          child: AnimatedBuilder(
            animation: _time,
            builder: (_, _) => Row(
              children: [
                for (var k = first; k < first + count; k++) ...[
                  if (k > first) const SizedBox(width: 4),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: Container(
                        height: 3,
                        color: _light ? const Color(0x59FFFFFF) : const Color(0x260F1111),
                        alignment: AlignmentDirectional.centerStart,
                        child: FractionallySizedBox(
                          widthFactor: k < _i ? 1 : (k == _i ? _time.value : 0),
                          // البرتقالي يضيع فوق صورة برتقالية
                          child: ColoredBox(
                            color: _light ? Colors.white : const Color(0xFFFF9900),
                            child: const SizedBox.expand(),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
          child: Row(
            children: [
              ClipOval(child: Image.asset('assets/logo.png', width: 36, height: 36)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  L.en ? 'King Future' : AppConfig.appName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: _light ? Colors.white : _ink),
                ),
              ),
              Semantics(
                button: true,
                label: tr('إغلاق'),
                child: Material(
                  color: _light ? const Color(0x40000000) : const Color(0x0F0F1111),
                  shape: const CircleBorder(),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: _close,
                    child: SizedBox.square(
                      dimension: 44,
                      child: Icon(Icons.close_rounded, color: _light ? Colors.white : _ink, size: 24),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _photo(bool still, Size size) => Padding(
    padding: !_s.isImage
        ? const EdgeInsets.fromLTRB(20, 6, 20, 10)
        : (_cover ? EdgeInsets.zero : const EdgeInsets.fromLTRB(12, 4, 12, 12)),
    child: Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: _s.isImage ? double.infinity : (size.shortestSide >= 600 ? 560 : 380)),
        child: TweenAnimationBuilder<double>(
          key: ValueKey(_i),
          tween: Tween(begin: still ? 1 : 0, end: 1),
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
          builder: (_, v, child) => Opacity(
            opacity: v,
            // الصورة المعبّية المكان تظهر بدون تكبير، وإلا يبان طرف أبيض حولها
            child: Transform.scale(scale: _cover ? 1 : .94 + .06 * v, child: child),
          ),
          child: Semantics(
            image: true,
            label: _s.name,
            child: _s.isImage ? _picture() : SizedBox.expand(child: NetImage(_p.image)),
          ),
        ),
      ),
    ),
  );

  /// الشاشة الطولية (جوال أو آيباد): الصورة تعبّيها. بالعرض أو القريبة من المربع: الصورة كاملة وحدها
  static bool _full(Size s) => s.width <= s.height * .8;

  /// صورة المالك: كاملة بدون قص، ولون أطرافها يعبّي باقي الشاشة (FillPhoto)،
  /// والشاشة بالعرض: كاملة بدون قص بأطراف دائرية
  Widget _picture() {
    if (_cover) {
      final id = _s.id;
      return SizedBox.expand(
        child: NetImage(
          _s.image,
          fill: true,
          head: _headHeight,
          foot: _visitBottom + 50 + 12,
          onHead: (dark) {
            if (mounted && dark != _dark.contains(id)) setState(() => dark ? _dark.add(id) : _dark.remove(id));
          },
        ),
      );
    }
    final r = _s.ratio;
    if (r == null) return SizedBox.expand(child: NetImage(_s.image));
    return AspectRatio(
      aspectRatio: r,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: NetImage(_s.image, fit: BoxFit.cover),
      ),
    );
  }

  /// يطفو فوق الصورة مرفوعاً عن آخر الشاشة (طلب المالك)
  Widget _floatingVisit() {
    return Padding(
      padding: EdgeInsets.fromLTRB(24, 0, 24, _visitBottom),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: DecoratedBox(
          decoration: const ShapeDecoration(
            shape: StadiumBorder(),
            shadows: [BoxShadow(color: Color(0x47000000), blurRadius: 22, offset: Offset(0, 8))],
          ),
          child: AmazonButton(label: tr('زيارة'), onTap: _visit),
        ),
      ),
    );
  }

  Widget _visitButton() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
    child: AmazonButton(label: tr('زيارة'), onTap: _visit),
  );

  Widget _card() {
    final p = _p;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE3E6E6)),
        boxShadow: const [BoxShadow(color: Color(0x1F0F1111), blurRadius: 26, offset: Offset(0, 8))],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // سطران محجوزان دائماً حتى لا يقفز الكرت بين المنتجات
          ConstrainedBox(
            constraints: BoxConstraints(minHeight: MediaQuery.textScalerOf(context).scale(16.5) * 1.45 * 2),
            child: Text(
              p.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, height: 1.45),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: MediaQuery.textScalerOf(context).scale(30),
            child: Row(
              children: [
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Row(
                      children: [
                        Text(kwd(p.price), style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
                        if (p.onSale) ...[
                          const SizedBox(width: 9),
                          Text(
                            kwd(p.old!),
                            style: const TextStyle(
                              fontSize: 14,
                              color: Color(0xFF62686A),
                              decoration: TextDecoration.lineThrough,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                if (p.discountPercent > 0) ...[
                  const SizedBox(width: 9),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(color: const Color(0xFFCC0C39), borderRadius: BorderRadius.circular(20)),
                    child: Text(
                      tr('خصم {0}%', ['${p.discountPercent}']),
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          switch (_add) {
            _Add.idle => AmazonButton(
              label: tr(
                p.isPreorder
                    ? 'احجز الآن'
                    : p.options
                    ? 'عرض الخيارات'
                    : 'أضف للسلة',
              ),
              icon: Icons.shopping_cart_outlined,
              onTap: _addToCart,
            ),
            _Add.done => _state(tr('تمت الإضافة'), Icons.check_rounded, const Color(0xFF067D62)),
            _Add.full => _state(tr('لا توجد كمية إضافية متوفرة'), Icons.info_outline_rounded, const Color(0xFF5A6169)),
          },
          const SizedBox(height: 9),
          Material(
            color: Colors.white,
            shape: const StadiumBorder(side: BorderSide(color: Color(0xFFD5D9D9))),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: _openProduct,
              child: SizedBox(
                height: 50,
                child: Center(
                  child: Text(
                    tr('رؤية المنتج بالكامل'),
                    maxLines: 1,
                    style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, height: 1.2, color: _ink),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// مكان زر السلة لثانية ونصف بعد الضغط
  Widget _state(String text, IconData icon, Color color) => Semantics(
    liveRegion: true,
    child: Container(
      height: 50,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(25)),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 21, color: Colors.white),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, height: 1.2, color: Colors.white),
            ),
          ),
        ],
      ),
    ),
  );
}
