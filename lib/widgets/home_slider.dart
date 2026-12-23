import 'dart:async';
import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import '../core/links.dart';
import '../core/models.dart';
import '../core/theme.dart';
import 'category_card_styles.dart';
import 'common.dart';

/// سلايدر الصفحة الرئيسية من لوحة التحكم (GET /api/home → slider)
/// بعرض الشاشة كاملاً، النقاط فوق الصورة، تشغيل تلقائي يتوقف عند اللمس، والضغط يفتح الرابط داخل التطبيق
class HomeSlider extends StatefulWidget {
  const HomeSlider({super.key, required this.data});
  final Map<String, dynamic> data;

  /// null إذا لا توجد شرائح
  static Widget? maybe(Object? raw) {
    if (raw is! Map) return null;
    final slides = toList(raw['slides']);
    if (slides.isEmpty) return null;
    return HomeSlider(data: Map<String, dynamic>.from(raw));
  }

  @override
  State<HomeSlider> createState() => _HomeSliderState();
}

class _HomeSliderState extends State<HomeSlider> {
  /// صفحة بداية كبيرة حتى يدور السلايدر في الاتجاهين بلا نهاية
  static const _base = 10000;
  static const _radius = BorderRadius.all(Radius.circular(16));

  List<Map<String, dynamic>> _slides = const [];
  PageController? _pages;
  double _fraction = 1;
  Timer? _timer;
  int _every = 0; // ثواني التشغيل التلقائي (0 = موقف)
  int _index = 0;
  bool _touching = false;
  String _effect = 'slide';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(HomeSlider old) {
    super.didUpdateWidget(old);
    _sync();
  }

  /// يطبّق بيانات اللوحة (أول مرة وبعد كل تحديث للرئيسية): الشرائح والحركة والتشغيل التلقائي، ويبقى على نفس الشريحة
  void _sync() {
    // إيقاف الحركة من إعدادات الجهاز: انزلاق عادي وبدون تشغيل تلقائي (مثل الموقع)
    final still = MediaQuery.disableAnimationsOf(context);
    final slides = toList(widget.data['slides']);
    final n = slides.length;
    _effect = still ? 'slide' : toS(widget.data['effect']);

    var i = _index;
    if (_slides.isNotEmpty) {
      final now = _id(_slides[_index]);
      // نفس الشريحة ولو تغيّر ترتيبها؛ انحذفت = اللي صارت مكانها
      if (i >= n || _id(slides[i]) != now) {
        final at = slides.indexWhere((s) => _id(s) == now);
        i = at >= 0 ? at : i.clamp(0, n - 1);
      }
    }
    // 0.92: الشريحة التالية يبان طرفها من الجانب (التلاشي والمكعب مكانهم ثابت، فبعرض الشاشة)
    final fraction = n > 1 && _effect != 'fade' && _effect != 'cube' ? 0.92 : 1.0;
    if (_pages == null || fraction != _fraction || n != _slides.length || i != _index) {
      final old = _pages;
      if (old != null) WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
      _fraction = fraction;
      _pages = PageController(initialPage: n > 1 ? _base * n + i : 0, viewportFraction: fraction, keepPage: false);
    }
    _slides = slides;
    _index = i;
    _preload();

    final every = widget.data['autoplay'] == false || n < 2 || still ? 0 : toI(widget.data['interval']).clamp(3, 15);
    if (every != _every) {
      _every = every;
      _start();
    }
  }

  /// صورة الشريحة التالية والسابقة تتحمل قبل الحركة: التلاشي والمكعب بعرض الشاشة فلا تُبنى جارتها قبلها وتظهر رمادية
  void _preload() {
    final n = _slides.length;
    if (n < 2) return;
    final w = MediaQuery.sizeOf(context).width;
    for (final i in {(_index + 1) % n, (_index - 1) % n}) {
      preloadImage(context, _image(_slides[i], w).$1);
    }
  }

  static String _id(Map<String, dynamic> s) => '${s['image']}|${s['link']}';

  void _start() {
    _timer?.cancel();
    if (_every == 0) return;
    _timer = Timer.periodic(Duration(seconds: _every), (_) {
      final pages = _pages;
      if (!mounted || _touching || pages == null || !pages.hasClients) return;
      if (TickerMode.valuesOf(context).enabled == false) return;
      pages.nextPage(duration: const Duration(milliseconds: 550), curve: Curves.easeInOutCubic);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pages?.dispose();
    super.dispose();
  }

  /// صورة حسب عرض الشاشة (مثل `<picture>` في الموقع)، وهل تُعرض كاملة بلا قص
  (String, bool) _image(Map<String, dynamic> s, double w) {
    final img = s['image'] is Map ? Map<String, dynamic>.from(s['image'] as Map) : <String, dynamic>{};
    final fit = s['fit'] is Map ? Map<String, dynamic>.from(s['fit'] as Map) : <String, dynamic>{};
    final key = w < 600 ? 'mobile' : (w < 1024 ? 'tablet' : 'desktop');
    final url = toS(img[key]).isNotEmpty ? toS(img[key]) : toS(img['tablet'] ?? img['desktop']);
    final contain = key == 'mobile' ? fit['mobile'] == true : (key == 'tablet' ? fit['tablet'] == true : false);
    return (url, contain);
  }

  double _ratio(double w) => w < 600 ? 800 / 400 : (w < 1024 ? 1200 / 450 : 1600 / 500);

  /// ظل الشرائح من اللوحة (slider.shadow)، والخادم القديم = الظل الناعم
  List<BoxShadow> get _shadow {
    final raw = widget.data['shadow'];
    return raw is Map ? sliderShadow(raw) : AppShadow.soft;
  }

  /// [p] مكان الشريحة من وسط الشاشة: -1 يسار، 0 الوسط، 1 يمين (بالعربي والإنجليزي)
  Widget _move(double p, double slideW, double gap, Widget pic, Widget Function(Widget pic) card) {
    final a = p.abs();
    switch (_effect) {
      case 'parallax':
        return card(Transform.translate(offset: Offset(-p * slideW * 0.35, 0), child: pic));
      case 'zoom':
        return card(Transform.scale(scale: 1 + a * 0.3, child: pic));
      case 'fade':
        // الشرائح في مكانها وتتبدل بالتلاشي
        return Transform.translate(
          offset: Offset(-p * (slideW + gap), 0),
          child: Opacity(opacity: 1 - a, child: card(pic)),
        );
      case 'cards':
        // المجاورة أصغر وأبهت، وطرفها القريب ثابت حتى يبان من الجانب
        return Transform.scale(
          scale: 1 - a * 0.16,
          alignment: Alignment(p > 0 ? -1 : 1, 0),
          child: Opacity(opacity: 1 - a * 0.35, child: card(pic)),
        );
      case 'cube':
        // نفس الموقع: perspective(1100px) rotateY(p × 70°) حول الحافة المشتركة، والوجه الملتف أغمق
        return Transform(
          alignment: Alignment(p > 0 ? -1 : (p < 0 ? 1 : 0), 0),
          transform: Matrix4.translationValues(-2 * gap * p * (1 - a), 0, 0)
            ..multiply(Matrix4.identity()..setEntry(3, 2, -1 / 1100))
            ..rotateY(p * 70 * math.pi / 180),
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(color: Color.fromRGBO(0, 0, 0, a * 0.45), borderRadius: _radius),
            child: card(pic),
          ),
        );
    }
    return card(pic);
  }

  Widget _slide(int p, double w, double slideW, double pad, List<BoxShadow> shadow) {
    final s = _slides[p % _slides.length];
    final (url, contain) = _image(s, w);
    final link = toS(s['link']);
    final pic = CachedNetworkImage(
      imageUrl: url,
      fit: contain ? BoxFit.contain : BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      fadeInDuration: const Duration(milliseconds: 150),
      placeholder: (_, _) => ColoredBox(color: AppColors.soft),
      errorWidget: (_, _, _) => ColoredBox(color: AppColors.soft),
    );
    Widget card(Widget pic) => DecoratedBox(
      decoration: BoxDecoration(borderRadius: _radius, boxShadow: shadow),
      child: ClipRRect(
        borderRadius: _radius,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: contain ? const LinearGradient(colors: [Color(0xFF232F3E), Color(0xFF37475A)]) : null,
          ),
          child: pic,
        ),
      ),
    );
    final pages = _pages!;
    final dir = Directionality.of(context) == TextDirection.rtl ? -1 : 1;
    return Semantics(
      label: toS(s['alt']),
      button: link.isNotEmpty,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: link.isEmpty ? null : () => openLink(context, link),
        // زوايا 16 وهوامش من الجانبين
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: pad),
          child: AnimatedBuilder(
            animation: pages,
            child: pic,
            builder: (_, pic) {
              final page = pages.hasClients && pages.position.haveDimensions
                  ? (pages.page ?? p.toDouble())
                  : pages.initialPage.toDouble();
              return _move((p - page).clamp(-1.0, 1.0) * dir, slideW, pad * 2, pic!, card);
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final n = _slides.length;
    final pad = _fraction < 1 ? 5.0 : 12.0;
    final slideW = w * _fraction - pad * 2;
    final shadow = _shadow;
    return Column(
      children: [
        SizedBox(
          height: slideW / _ratio(w),
          child: Listener(
            onPointerDown: (_) => _touching = true,
            onPointerUp: (_) {
              _touching = false;
              _start();
            },
            onPointerCancel: (_) => _touching = false,
            child: PageView.builder(
              key: ObjectKey(_pages), // متحكم جديد = يبدأ من صفحته هو
              controller: _pages,
              clipBehavior: Clip.none, // الظل ينزل تحت الشريحة بدون قص
              itemCount: n > 1 ? null : 1,
              onPageChanged: (p) {
                setState(() => _index = p % n);
                _preload();
              },
              itemBuilder: (_, p) => _slide(p, w, slideW, pad, shadow),
            ),
          ),
        ),
        // النقاط تحت السلايدر: خط صغير يتمدد للشريحة الحالية
        if (n > 1)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < n; i++)
                  GestureDetector(
                    onTap: () {
                      final cur = _pages?.page?.round() ?? 0;
                      _pages?.animateToPage(
                        cur - (cur % n) + i,
                        duration: const Duration(milliseconds: 450),
                        curve: Curves.easeInOutCubic,
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2.5, vertical: 4),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeOutCubic,
                        width: i == _index ? 22 : 6,
                        height: 6,
                        decoration: BoxDecoration(
                          gradient: i == _index
                              ? const LinearGradient(colors: [Color(0xFFFFC107), Color(0xFFFF9900)])
                              : null,
                          color: i == _index
                              ? null
                              : (AppColors.dark ? const Color(0xFF3A4450) : const Color(0xFFC9CDD2)),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          )
        else
          // شريحة وحدة بدون نقاط: مكان للظل القوي حتى ما يغطيه القسم اللي بعده
          SizedBox(height: [0.0, for (final s in shadow) s.offset.dy + s.blurRadius * 0.6 - 14].reduce(math.max)),
      ],
    );
  }
}

/// ظل السلايدر من اللوحة {enabled, strength 0-100, color} بنفس حساب الموقع (App\Services\HomeSlider::shadowCss)
@visibleForTesting
List<BoxShadow> sliderShadow(Map<Object?, Object?> s) {
  if (s['enabled'] != true) return const [];
  final k = (s['strength'] == null ? 40 : toI(s['strength'])).clamp(0, 100) / 100;
  final hex = toS(s['color']);
  final rgb = RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(hex) ? int.parse(hex.substring(1), radix: 16) : 0x0F1111;
  final y = (2 + k * 14).roundToDouble();
  final blur = (6 + k * 30).roundToDouble();
  return [
    BoxShadow(
      color: Color(0xFF000000 | rgb).withValues(alpha: ((0.08 + k * 0.55) * 100).round() / 100),
      offset: Offset(0, y),
      // تمويه CSS نصفه sigma، وفلاتر sigma = r × 0.577 + 0.5
      blurRadius: (blur / 2 - 0.5) / 0.57735,
      spreadRadius: -(y / 3).roundToDouble(),
    ),
  ];
}

/// بطاقات الأقسام: البلوكات المتتالية تُدمج في صف واحد مثل الموقع
/// الجوال: بطاقتان بجانب بعض (كل بطاقة 2×2)، التابلت: 3، الشاشات الكبيرة: حتى 4
class CategoryCardsRow extends StatelessWidget {
  const CategoryCardsRow({super.key, required this.cards, required this.tileBuilder});

  final List<Map<String, dynamic>> cards;
  final Widget Function(Map<String, dynamic> item) tileBuilder;

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final n = cards.length;
    final cols = math.min(n, w >= 1024 ? 4 : (w >= 600 ? 3 : 2));
    const gap = 10.0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 0),
      child: LayoutBuilder(
        builder: (context, c) {
          final cardW = (c.maxWidth - gap * (cols - 1)) / cols;
          // البطاقة الأخيرة لوحدها في سطرها تأخذ العرض كامل (صورها الأربع في سطر واحد) بدل فراغ بجانبها
          bool wide(int i) => cols == 1 || (i == n - 1 && n % cols == 1);
          Widget card(int i, {bool fill = false}) {
            final width = wide(i) ? c.maxWidth : cardW;
            return SizedBox(
              width: width,
              child: categoryCardStyles.contains(cards[i]['style'])
                  ? StyledCategoryCard(
                      card: cards[i],
                      index: i,
                      width: width,
                      wide: wide(i),
                      onOpen: (link) => openLink(context, link),
                    )
                  : _Card(card: cards[i], tileBuilder: tileBuilder, width: width, wide: wide(i), fill: fill),
            );
          }

          if (!cards.any((x) => categoryCardStyles.contains(x['style']))) {
            return Wrap(spacing: gap, runSpacing: gap, children: [for (var i = 0; i < n; i++) card(i)]);
          }
          // أشكال لوحة التحكم: بطاقات السطر الواحد بنفس الارتفاع والزر تحت (مثل الموقع)
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var r = 0; r < n; r += cols) ...[
                if (r > 0) const SizedBox(height: gap),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = r; i < math.min(r + cols, n); i++) ...[
                        if (i > r) const SizedBox(width: gap),
                        card(i, fill: true),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({
    required this.card,
    required this.tileBuilder,
    required this.width,
    required this.wide,
    required this.fill,
  });

  final Map<String, dynamic> card;
  final Widget Function(Map<String, dynamic> item) tileBuilder;
  final double width;
  final bool wide;

  /// تتمدد بارتفاع جارتها (بجانب بطاقة بشكل آخر)
  final bool fill;

  @override
  Widget build(BuildContext context) {
    final items = toList(card['items']).take(4).toList();
    final link = toS(card['link']);
    final perRow = wide ? 4 : 2;
    const g = 10.0;
    final tw = (width - 24 - 2 - g * (perRow - 1)) / perRow; // 24 حشوة البطاقة و2 إطارها
    // بطاقة أنعم (0.11.37): زوايا 20، إطار رفيع + ظل خفيف، العنوان بخط أصفر مثل عناوين الأقسام
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border.withValues(alpha: AppColors.dark ? 0.9 : 0.55)),
        boxShadow: AppShadow.soft,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 4,
                height: wide ? 20 : 18,
                decoration: BoxDecoration(color: const Color(0xFFFFC107), borderRadius: BorderRadius.circular(2)),
              ),
              const SizedBox(width: 8),
              // سطر واحد يصغر قليلاً لو طال، حتى تبقى البطاقتان المتجاورتان على نفس المستوى
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    toS(card['title']),
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: wide ? 18 : 16,
                      fontWeight: FontWeight.w800,
                      height: 1.3,
                      color: AppColors.text,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: g,
            runSpacing: 12,
            children: [for (final it in items) SizedBox(width: tw, child: tileBuilder(it))],
          ),
          if (fill) const Spacer(),
          if (link.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: _CardMore(onTap: () => openLink(context, link)),
            ),
        ],
      ),
    );
  }
}

/// «عرض المزيد» داخل بطاقة الأقسام: شريط هادئ بعرض البطاقة، الكلام في الوسط وسهم داخل دائرة برتقالية صغيرة
class _CardMore extends StatelessWidget {
  const _CardMore({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.dark;
    return Material(
      color: dark ? AppColors.soft : const Color(0xFFF6F7F8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: AppColors.border.withValues(alpha: 0.6)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 38,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                tr('عرض المزيد'),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.text, height: 1.2),
              ),
              const SizedBox(width: 8),
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: AppColors.orange.withValues(alpha: dark ? 0.22 : 0.14),
                  shape: BoxShape.circle,
                ),
                // arrow_forward ينعكس تلقائياً: يشير لليسار بالعربي
                child: Icon(
                  Icons.arrow_forward_rounded,
                  size: 14,
                  color: dark ? AppColors.orange : const Color(0xFFE47911),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
