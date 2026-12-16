import 'dart:async';
import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import '../core/links.dart';
import '../core/models.dart';
import '../core/theme.dart';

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
  late final List<Map<String, dynamic>> _slides = toList(widget.data['slides']);

  /// 0.92: الشريحة التالية يبان طرفها من الجانب
  late final PageController _ctrl = PageController(
    initialPage: _slides.length > 1 ? _base * _slides.length : 0,
    viewportFraction: _slides.length > 1 ? 0.92 : 1,
  );
  Timer? _timer;
  int _index = 0;
  bool _touching = false;

  bool get _autoplay => widget.data['autoplay'] != false && _slides.length > 1;
  Duration get _interval => Duration(seconds: toI(widget.data['interval']).clamp(3, 15));
  String get _effect => toS(widget.data['effect']);

  @override
  void initState() {
    super.initState();
    _start();
  }

  void _start() {
    _timer?.cancel();
    if (!_autoplay) return;
    _timer = Timer.periodic(_interval, (_) {
      if (!mounted || _touching || !_ctrl.hasClients) return;
      if (TickerMode.valuesOf(context).enabled == false) return;
      _ctrl.nextPage(duration: const Duration(milliseconds: 550), curve: Curves.easeInOutCubic);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ctrl.dispose();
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

  Widget _slide(Map<String, dynamic> s, double w, double offset) {
    final (url, contain) = _image(s, w);
    final link = toS(s['link']);
    Widget pic = CachedNetworkImage(
      imageUrl: url,
      fit: contain ? BoxFit.contain : BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      fadeInDuration: const Duration(milliseconds: 150),
      placeholder: (_, _) => ColoredBox(color: AppColors.soft),
      errorWidget: (_, _, _) => ColoredBox(color: AppColors.soft),
    );
    // حركات الانتقال التي يختارها المدير (الأساسية منها)
    switch (_effect) {
      case 'parallax':
        pic = Transform.translate(offset: Offset(-offset * w * 0.35, 0), child: pic);
      case 'zoom':
        pic = Transform.scale(scale: 1 + offset.abs() * 0.15, child: pic);
      case 'fade':
        pic = Opacity(opacity: (1 - offset.abs()).clamp(0.0, 1.0), child: pic);
      case 'cards':
        pic = Transform.scale(scale: 1 - offset.abs() * 0.12, child: pic);
    }
    return Semantics(
      label: toS(s['alt']),
      button: link.isNotEmpty,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: link.isEmpty ? null : () => openLink(context, link),
        // زوايا 16 وظل ناعم وهوامش من الجانبين
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5),
          child: DecoratedBox(
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), boxShadow: AppShadow.soft),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: contain ? const LinearGradient(colors: [Color(0xFF232F3E), Color(0xFF37475A)]) : null,
                ),
                child: pic,
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final n = _slides.length;
    final slideW = (n > 1 ? w * 0.92 : w - 14) - 10;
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
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: n > 1 ? 0 : 7),
              child: PageView.builder(
                controller: _ctrl,
                itemCount: n > 1 ? null : 1,
                onPageChanged: (p) => setState(() => _index = p % n),
                itemBuilder: (_, p) => AnimatedBuilder(
                  animation: _ctrl,
                  builder: (_, _) {
                    final page = _ctrl.hasClients && _ctrl.position.haveDimensions
                        ? (_ctrl.page ?? p.toDouble())
                        : _ctrl.initialPage.toDouble();
                    return _slide(_slides[p % n], w, (p - page).clamp(-1.0, 1.0));
                  },
                ),
              ),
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
                      final cur = _ctrl.page?.round() ?? 0;
                      final target = cur - (cur % n) + i;
                      _ctrl.animateToPage(
                        target,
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
          ),
      ],
    );
  }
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
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (var i = 0; i < n; i++)
                // البطاقة الأخيرة لوحدها في سطرها تأخذ العرض كامل (صورها الأربع في سطر واحد) بدل فراغ بجانبها
                if (cols > 1 && i == n - 1 && n % cols == 1)
                  SizedBox(
                    width: c.maxWidth,
                    child: _Card(card: cards[i], tileBuilder: tileBuilder, wide: true),
                  )
                else
                  SizedBox(
                    width: cardW,
                    child: _Card(card: cards[i], tileBuilder: tileBuilder, wide: cols == 1),
                  ),
            ],
          );
        },
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.card, required this.tileBuilder, required this.wide});

  final Map<String, dynamic> card;
  final Widget Function(Map<String, dynamic> item) tileBuilder;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final items = toList(card['items']).take(4).toList();
    final link = toS(card['link']);
    final perRow = wide ? 4 : 2;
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
          LayoutBuilder(
            builder: (context, c) {
              const g = 10.0;
              final tw = (c.maxWidth - g * (perRow - 1)) / perRow;
              return Wrap(
                spacing: g,
                runSpacing: 12,
                children: [for (final it in items) SizedBox(width: tw, child: tileBuilder(it))],
              );
            },
          ),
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
