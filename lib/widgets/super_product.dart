import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/i18n.dart';
import '../core/links.dart';
import 'common.dart';

/// «المنتج الخارق»: بلوكات العرض الفخمة تحت معلومات المنتج (مثل الموقع: public/js/super-product.js + css/super-product.css)
/// البيانات من `products/{slug}` ← super: {animate, sticky, blocks: [{type, theme, color, title, text, note, ...}]}
/// الأنواع: hero duo grid split icons specs video stats compare slider hotspots faq box
class SuperProductView extends StatelessWidget {
  const SuperProductView({super.key, required this.data});

  final Map<String, dynamic> data;

  static const types = {
    'hero',
    'duo',
    'grid',
    'split',
    'icons',
    'specs',
    'video',
    'stats',
    'compare',
    'slider',
    'hotspots',
    'faq',
    'box',
  };

  @override
  Widget build(BuildContext context) {
    final blocks = _list(data['blocks']).where((b) => b['hidden'] != true && types.contains(b['type'])).toList();
    if (blocks.isEmpty) return const SizedBox.shrink();
    final animate = data['animate'] != false && !MediaQuery.of(context).disableAnimations;
    var split = 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final b in blocks)
          _SpScope(
            theme: _SpTheme.of(b),
            animate: animate,
            child: _Block(block: b, splitIndex: b['type'] == 'split' ? split++ : 0),
          ),
      ],
    );
  }
}

// ===== أدوات =====

List<Map<String, dynamic>> _list(Object? v) =>
    v is List ? v.whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList() : <Map<String, dynamic>>[];

String _s(Object? v) => v == null ? '' : '$v'.trim();

/// النص بالإنجليزي إذا التطبيق بالإنجليزي وله ترجمة، وإلا العربي
String _tx(Map<String, dynamic>? o, String k) {
  if (o == null) return '';
  final en = _s(o['${k}_en']);
  return L.en && en.isNotEmpty ? en : _s(o[k]);
}

bool _isLight(Color c) => c.computeLuminance() > 0.4;

Color? _hex(Object? v) {
  final s = _s(v);
  if (!RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(s)) return null;
  return Color(0xFF000000 | int.parse(s.substring(1), radix: 16));
}

/// ألوان كل خلفية (نفس متغيرات --sp-* في الموقع)
class _SpTheme {
  const _SpTheme({
    required this.name,
    required this.bg,
    required this.fg,
    required this.mu,
    required this.line,
    required this.card,
    required this.acc,
    this.gradient,
  });

  final String name;
  final Color bg, fg, mu, line, card, acc;
  final Gradient? gradient;

  bool get dark => name == 'dark';
  bool get brand => name == 'brand';

  /// لون الأيقونات: برتقالي غامق على الأبيض والرمادي، وإلا لون التمييز
  Color get iconColor => name == 'light' || name == 'soft' ? const Color(0xFFC45500) : acc;

  static _SpTheme of(Map<String, dynamic> b) {
    switch (_s(b['theme'])) {
      case 'soft':
        return const _SpTheme(
          name: 'soft',
          bg: Color(0xFFF5F5F7),
          fg: Color(0xFF1D1D1F),
          mu: Color(0xFF6E6E73),
          line: Color(0x14000000),
          card: Colors.white,
          acc: Color(0xFFFF9900),
        );
      case 'dark':
        return const _SpTheme(
          name: 'dark',
          bg: Colors.black,
          fg: Color(0xFFF5F5F7),
          mu: Color(0xFFA1A1A6),
          line: Color(0x1FFFFFFF),
          card: Color(0xFF16161A),
          acc: Color(0xFFFF9900),
          gradient: RadialGradient(
            center: Alignment(0, -1.2),
            radius: 1.1,
            colors: [Color(0xFF23232B), Colors.black],
            stops: [0, 0.6],
          ),
        );
      case 'brand':
        final c = _hex(b['color']) ?? const Color(0xFFFF9900);
        final fg = _isLight(c) ? const Color(0xFF0F1111) : Colors.white;
        return _SpTheme(
          name: 'brand',
          bg: c,
          fg: fg,
          mu: fg.withValues(alpha: _isLight(c) ? 0.72 : 0.8),
          line: fg.withValues(alpha: 0.16),
          card: fg.withValues(alpha: 0.08),
          acc: fg,
        );
    }
    return const _SpTheme(
      name: 'light',
      bg: Colors.white,
      fg: Color(0xFF1D1D1F),
      mu: Color(0xFF6E6E73),
      line: Color(0x14000000),
      card: Color(0xFFF5F5F7),
      acc: Color(0xFFFF9900),
    );
  }
}

class _SpScope extends InheritedWidget {
  const _SpScope({required this.theme, required this.animate, required super.child});

  final _SpTheme theme;
  final bool animate;

  static _SpScope of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<_SpScope>()!;

  @override
  bool updateShouldNotify(_SpScope old) => old.theme != theme || old.animate != animate;
}

/// حركة الظهور عند النزول (مثل .sp-r في الموقع): يبدأ لما يدخل الشاشة
class _Reveal extends StatefulWidget {
  const _Reveal({
    this.delay = 0,
    this.duration = const Duration(milliseconds: 800),
    this.curve = const Cubic(0.2, 0.7, 0.2, 1),
    required this.builder,
  });

  final int delay;
  final Duration duration;
  final Curve curve;
  final Widget Function(BuildContext context, double t) builder;

  @override
  State<_Reveal> createState() => _RevealState();
}

class _RevealState extends State<_Reveal> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.duration);
  ScrollPosition? _pos;
  bool _started = false;
  Timer? _timer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_SpScope.of(context).animate) {
      _c.value = 1;
      _started = true;
      return;
    }
    final pos = Scrollable.maybeOf(context, axis: Axis.vertical)?.position;
    if (pos != _pos) {
      _pos?.removeListener(_check);
      _pos = pos;
      _pos?.addListener(_check);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  void _check() {
    if (_started || !mounted) return;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return;
    final top = box.localToGlobal(Offset.zero).dy;
    final h = MediaQuery.sizeOf(context).height;
    if (top < h * 0.92 && top + box.size.height > 0) {
      _started = true;
      _pos?.removeListener(_check);
      _timer = Timer(Duration(milliseconds: math.min(widget.delay, 8) * 90), () {
        if (mounted) _c.forward();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pos?.removeListener(_check);
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (context, _) => widget.builder(context, widget.curve.transform(_c.value)),
  );
}

/// ظهور ناعم: شفافية + صعود 34 بكسل
class _Rise extends StatelessWidget {
  const _Rise({this.delay = 0, required this.child});
  final int delay;
  final Widget child;

  @override
  Widget build(BuildContext context) => _Reveal(
    delay: delay,
    builder: (_, t) => Opacity(
      opacity: t,
      child: Transform.translate(offset: Offset(0, 34 * (1 - t)), child: child),
    ),
  );
}

/// تكبير بسيط للصورة يرجع لحجمها عند الظهور (.sp-zoom)
class _Zoom extends StatelessWidget {
  const _Zoom({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => _Reveal(
    duration: const Duration(milliseconds: 1600),
    builder: (_, t) => ClipRect(
      child: Transform.scale(scale: 1.08 - 0.08 * t, child: child),
    ),
  );
}

/// صورة بعرض مكانها كاملاً وطولها حسب نسبتها (بدون عرض لا نهائي: الأب يحدد العرض)
Widget _img(String? path, {BoxFit fit = BoxFit.fitWidth}) => NetImage(path, fit: fit);

// ===== البلوك =====

class _Block extends StatelessWidget {
  const _Block({required this.block, required this.splitIndex});

  final Map<String, dynamic> block;
  final int splitIndex;

  @override
  Widget build(BuildContext context) {
    final th = _SpScope.of(context).theme;
    final b = block;
    final type = _s(b['type']);
    final note = _s(b['note']);
    final Widget body = switch (type) {
      'hero' => _Hero(b: b),
      'duo' => _Duo(b: b),
      'grid' => _GridBlock(b: b),
      'split' => _Split(b: b, index: splitIndex),
      'icons' => _Icons(b: b),
      'specs' => _Specs(b: b),
      'video' => _Video(b: b),
      'stats' => _Stats(b: b),
      'compare' => _Compare(b: b),
      'slider' => _Slider(b: b),
      'hotspots' => _Hotspots(b: b),
      'faq' => _Faq(b: b),
      'box' => _Box(b: b),
      _ => const SizedBox.shrink(),
    };
    final noteW = note.isEmpty
        ? null
        : Padding(
            padding: EdgeInsets.fromLTRB(16, 18, 16, type == 'hero' ? 24 : 0),
            child: Text(
              note,
              textAlign: TextAlign.center,
              style: TextStyle(color: th.mu.withValues(alpha: th.mu.a * 0.9), fontSize: 12.5),
            ),
          );
    return DefaultTextStyle.merge(
      style: TextStyle(color: th.fg),
      child: Container(
        decoration: BoxDecoration(color: th.bg, gradient: th.gradient),
        padding: type == 'hero' ? EdgeInsets.zero : const EdgeInsets.fromLTRB(16, 44, 16, 44),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [body, ?noteW]),
      ),
    );
  }
}

/// عنوان كبير (وعلى الأسود بتدرّج فضي مثل الموقع)
class _Title extends StatelessWidget {
  const _Title(this.text, {this.color, this.align = TextAlign.center});
  final String text;
  final Color? color;
  final TextAlign align;

  @override
  Widget build(BuildContext context) {
    final th = _SpScope.of(context).theme;
    final t = Text(
      text,
      textAlign: align,
      style: TextStyle(
        fontSize: 26,
        fontWeight: FontWeight.w800,
        height: 1.25,
        color: color ?? (th.dark ? Colors.white : th.fg),
      ),
    );
    if (!th.dark || color != null) return t;
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (r) => const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Colors.white, Colors.white, Color(0xFFA7A7B0)],
        stops: [0, 0.3, 1],
      ).createShader(r),
      child: t,
    );
  }
}

class _Para extends StatelessWidget {
  const _Para(this.text, {this.align = TextAlign.center, this.color, this.size = 15});
  final String text;
  final TextAlign align;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: align,
    style: TextStyle(fontSize: size, height: 1.85, color: color ?? _SpScope.of(context).theme.mu),
  );
}

/// عنوان البلوك ووصفه في الوسط (.sp-h)
class _Head extends StatelessWidget {
  const _Head(this.b);
  final Map<String, dynamic> b;

  @override
  Widget build(BuildContext context) {
    final t = _tx(b, 'title'), d = _tx(b, 'text');
    if (t.isEmpty && d.isEmpty) return const SizedBox.shrink();
    return _Rise(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (t.isNotEmpty) _Title(t),
            if (d.isNotEmpty) ...[const SizedBox(height: 14), _Para(d)],
          ],
        ),
      ),
    );
  }
}

/// بطاقة: صورة + عنوان + وصف (صورتين، الشبكة، السلايدر)
class _Card extends StatelessWidget {
  const _Card({required this.it, this.aspect, this.small = false});
  final Map<String, dynamic> it;
  final double? aspect;
  final bool small;

  static bool filled(Map<String, dynamic> it) =>
      _s(it['image']).isNotEmpty || _tx(it, 'title').isNotEmpty || _tx(it, 'text').isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final th = _SpScope.of(context).theme;
    final t = _tx(it, 'title'), d = _tx(it, 'text');
    final image = _s(it['image']);
    Widget? pic;
    if (image.isNotEmpty) {
      pic = ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: ColoredBox(
          color: th.card,
          child: aspect == null
              ? _img(image)
              : AspectRatio(
                  aspectRatio: aspect!,
                  child: _img(image, fit: BoxFit.cover),
                ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ?pic,
        if (t.isNotEmpty || d.isNotEmpty)
          Padding(
            padding: EdgeInsets.fromLTRB(4, pic == null ? 0 : (small ? 12 : 16), 4, 0),
            child: Column(
              children: [
                if (t.isNotEmpty)
                  Text(
                    t,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: small ? 15 : 17, fontWeight: FontWeight.w700, height: 1.4),
                  ),
                if (d.isNotEmpty) ...[const SizedBox(height: 6), _Para(d, size: small ? 13 : 14.5)],
              ],
            ),
          ),
      ],
    );
  }
}

// 1) صورة كبيرة
class _Hero extends StatelessWidget {
  const _Hero({required this.b});
  final Map<String, dynamic> b;

  @override
  Widget build(BuildContext context) {
    final th = _SpScope.of(context).theme;
    final t = _tx(b, 'title'), d = _tx(b, 'text');
    final image = _s(b['image']);
    final layout = image.isEmpty ? 'below' : (_s(b['layout']).isEmpty ? 'over' : _s(b['layout']));
    final over = layout == 'over';
    final hasCap = t.isNotEmpty || d.isNotEmpty;

    // على الجوال: الكلام تحت الصورة على خلفية سوداء متصلة بتدرّج (مثل الموقع)
    final cap = !hasCap
        ? null
        : _Rise(
            child: Container(
              color: over ? Colors.black : null,
              padding: over ? const EdgeInsets.fromLTRB(18, 26, 18, 30) : const EdgeInsets.fromLTRB(16, 36, 16, 36),
              child: Column(
                children: [
                  if (t.isNotEmpty) _Title(t, color: over ? Colors.white : null),
                  if (d.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    _Para(d, color: over ? Colors.white.withValues(alpha: 0.88) : th.mu),
                  ],
                ],
              ),
            ),
          );
    final pic = image.isEmpty
        ? null
        : Stack(
            fit: StackFit.passthrough,
            children: [
              _Zoom(child: _img(image)),
              if (over && hasCap)
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [Colors.black, Colors.black.withValues(alpha: 0)],
                          stops: const [0, 0.4],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: layout == 'above' ? [?cap, ?pic] : [?pic, ?cap],
    );
  }
}

// 2) صورتين (تحت بعض في الجوال)
class _Duo extends StatelessWidget {
  const _Duo({required this.b});
  final Map<String, dynamic> b;

  @override
  Widget build(BuildContext context) {
    final items = _list(b['items']).where(_Card.filled).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Head(b),
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(height: 22),
          _Rise(
            delay: i,
            child: _Card(it: items[i]),
          ),
        ],
      ],
    );
  }
}

// 3) شبكة صور (عمودين في الجوال)
class _GridBlock extends StatelessWidget {
  const _GridBlock({required this.b});
  final Map<String, dynamic> b;

  @override
  Widget build(BuildContext context) {
    final items = _list(b['items']).where(_Card.filled).toList();
    final cols = MediaQuery.sizeOf(context).width >= 900 ? (b['cols'] is int ? b['cols'] as int : 3).clamp(2, 4) : 2;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Head(b),
        LayoutBuilder(
          builder: (context, c) {
            const gap = 12.0;
            final w = (c.maxWidth - gap * (cols - 1)) / cols;
            return Wrap(
              spacing: gap,
              runSpacing: 18,
              children: [
                for (var i = 0; i < items.length; i++)
                  SizedBox(
                    width: w,
                    child: _Rise(
                      delay: i,
                      child: _Card(it: items[i], aspect: 1, small: true),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

// 4) صورة + نص ونقاط
class _Split extends StatelessWidget {
  const _Split({required this.b, required this.index});
  final Map<String, dynamic> b;
  final int index;

  @override
  Widget build(BuildContext context) {
    final th = _SpScope.of(context).theme;
    final t = _tx(b, 'title'), d = _tx(b, 'text');
    final image = _s(b['image']);
    final points = (b['points'] is List ? b['points'] as List : const []).map(_s).where((p) => p.isNotEmpty).toList();
    final centered = image.isEmpty;
    final align = centered ? TextAlign.center : TextAlign.start;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (image.isNotEmpty) ...[
          _Rise(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: ColoredBox(
                color: th.card,
                child: _Zoom(child: _img(image)),
              ),
            ),
          ),
          const SizedBox(height: 22),
        ],
        _Rise(
          delay: 1,
          child: Column(
            crossAxisAlignment: centered ? CrossAxisAlignment.center : CrossAxisAlignment.start,
            children: [
              if (t.isNotEmpty) _Title(t, align: align),
              if (d.isNotEmpty) ...[const SizedBox(height: 14), _Para(d, align: align)],
              if (points.isNotEmpty) ...[
                const SizedBox(height: 22),
                for (final p in points)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      mainAxisSize: centered ? MainAxisSize.min : MainAxisSize.max,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Icon(Icons.check_circle_outline, size: 22, color: th.acc),
                        ),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            p,
                            style: const TextStyle(fontSize: 15, height: 1.6, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

// 5) المميزات بأيقونات
const _iconMap = <String, IconData>{
  'shield': Icons.verified_user_outlined,
  'truck': Icons.local_shipping_outlined,
  'check': Icons.check_circle_outline,
  'battery': Icons.battery_charging_full,
  'bolt': Icons.bolt,
  'star': Icons.star_outline,
  'gift': Icons.card_giftcard,
  'clock': Icons.schedule,
  'refresh': Icons.autorenew,
  'headset': Icons.headset_mic_outlined,
  'cpu': Icons.memory,
  'screen': Icons.desktop_windows_outlined,
  'fan': Icons.toys_outlined,
  'wifi': Icons.wifi,
  'bluetooth': Icons.bluetooth,
  'camera': Icons.photo_camera_outlined,
  'speaker': Icons.volume_up_outlined,
  'game': Icons.sports_esports_outlined,
  'drop': Icons.water_drop_outlined,
  'lock': Icons.lock_outline,
  'medal': Icons.military_tech_outlined,
  'leaf': Icons.eco_outlined,
  'heart': Icons.favorite_border,
  'box': Icons.inventory_2_outlined,
};

class _Icons extends StatelessWidget {
  const _Icons({required this.b});
  final Map<String, dynamic> b;

  @override
  Widget build(BuildContext context) {
    final th = _SpScope.of(context).theme;
    final items = _list(b['items']).where((it) => _tx(it, 'title').isNotEmpty || _tx(it, 'text').isNotEmpty).toList();
    final cols = items.length == 1 ? 1 : 2;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Head(b),
        LayoutBuilder(
          builder: (context, c) {
            const gap = 10.0;
            final w = (c.maxWidth - gap * (cols - 1)) / cols;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              alignment: WrapAlignment.center,
              children: [
                for (var i = 0; i < items.length; i++)
                  SizedBox(
                    width: w,
                    child: _Rise(
                      delay: i,
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(12, 20, 12, 18),
                        decoration: BoxDecoration(
                          color: th.card,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: th.line),
                        ),
                        child: Column(
                          children: [
                            Container(
                              width: 52,
                              height: 52,
                              margin: const EdgeInsets.only(bottom: 14),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(15),
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [th.acc.withValues(alpha: 0.22), th.acc.withValues(alpha: 0.06)],
                                ),
                              ),
                              child: Icon(
                                _iconMap[_s(items[i]['icon'])] ?? Icons.check_circle_outline,
                                size: 27,
                                color: th.iconColor,
                              ),
                            ),
                            if (_tx(items[i], 'title').isNotEmpty)
                              Text(
                                _tx(items[i], 'title'),
                                textAlign: TextAlign.center,
                                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, height: 1.4),
                              ),
                            if (_tx(items[i], 'text').isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                _tx(items[i], 'text'),
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 13, height: 1.75, color: th.mu),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

// 6) المواصفات
class _Specs extends StatelessWidget {
  const _Specs({required this.b});
  final Map<String, dynamic> b;

  @override
  Widget build(BuildContext context) {
    final th = _SpScope.of(context).theme;
    final rows = _list(b['rows']).where((r) => _s(r['k']).isNotEmpty && _s(r['v']).isNotEmpty).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Head(b),
        _Rise(
          child: Column(
            children: [
              for (final r in rows)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 2),
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: th.line)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 10,
                        child: Text(_s(r['k']), style: TextStyle(color: th.mu, fontSize: 14)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 13,
                        child: Text(_s(r['v']), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

// 7) فيديو: صورة + زر تشغيل، والضغط يفتح يوتيوب (أو الملف) خارج التطبيق
class _Video extends StatelessWidget {
  const _Video({required this.b});
  final Map<String, dynamic> b;

  @override
  Widget build(BuildContext context) {
    final url = _s(b['url']);
    if (url.isEmpty) return _Head(b);
    final yt = RegExp(r'[?&]v=([A-Za-z0-9_-]{11})').firstMatch(url)?.group(1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Head(b),
        _Rise(
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              boxShadow: const [
                BoxShadow(color: Color(0x73000000), blurRadius: 60, offset: Offset(0, 24), spreadRadius: -24),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: Material(
                  color: Colors.black,
                  child: InkWell(
                    onTap: () => openExternal(yt != null ? url : Api.img(url)),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (yt != null)
                          ColorFiltered(
                            colorFilter: const ColorFilter.matrix([
                              0.82, 0, 0, 0, 0, //
                              0, 0.82, 0, 0, 0,
                              0, 0, 0.82, 0, 0,
                              0, 0, 0, 1, 0,
                            ]),
                            child: NetImage('https://i.ytimg.com/vi/$yt/hqdefault.jpg', fit: BoxFit.cover),
                          ),
                        const Center(child: _PlayButton()),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// حلقة تنبض: تشتغل وهي ظاهرة في الشاشة فقط، وتقف مع «تقليل الحركة» أو إيقاف الحركة من لوحة التحكم
class _Pulse extends StatefulWidget {
  const _Pulse({required this.duration, required this.child});
  final Duration duration;
  final Widget child;

  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.duration)
    ..addStatusListener(_done);
  ScrollPosition? _pos;
  bool _allowed = false, _waiting = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _allowed = _SpScope.of(context).animate;
    final pos = _allowed ? Scrollable.maybeOf(context, axis: Axis.vertical)?.position : null;
    if (pos != _pos) {
      _pos?.removeListener(_later);
      _pos = pos;
      _pos?.addListener(_later);
    }
    if (_allowed) {
      _later();
    } else {
      _c.value = 0;
    }
  }

  bool get _seen {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return false;
    final top = box.localToGlobal(Offset.zero).dy;
    return top < MediaQuery.sizeOf(context).height && top + box.size.height > 0;
  }

  /// بعد رسم الإطار: مكان الحلقة وقت التمرير نفسه يكون قديم
  void _later() {
    if (_waiting) return;
    _waiting = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _waiting = false;
      _check();
    });
  }

  void _check() {
    if (!mounted || !_allowed) return;
    final seen = _seen;
    if (seen && !_c.isAnimating) {
      _c.forward(from: _c.value == 1 ? 0 : null);
    } else if (!seen && _c.isAnimating) {
      _c.stop();
    }
  }

  /// كل نبضة تفحص الظهور قبل اللي بعدها: المحتوى ممكن يتحرك بدون تمرير (صورة فوقها تحمّلت)
  void _done(AnimationStatus s) {
    if (s == AnimationStatus.completed && _allowed && _seen) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _pos?.removeListener(_later);
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (_, child) => Transform.scale(
        scale: 0.9 + 0.7 * _c.value,
        child: Opacity(opacity: 0.9 * (1 - _c.value), child: child),
      ),
    ),
  );
}

class _PlayButton extends StatelessWidget {
  const _PlayButton();

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 72,
    height: 72,
    child: Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        // حلقة تنبض حول زر التشغيل
        _Pulse(
          duration: const Duration(milliseconds: 2200),
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withValues(alpha: 0.6), width: 2),
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white.withValues(alpha: 0.22),
            border: Border.all(color: Colors.white.withValues(alpha: 0.45)),
          ),
          child: const Center(child: Icon(Icons.play_arrow_rounded, color: Colors.white, size: 40)),
        ),
      ],
    ),
  );
}

// 8) أرقام كبيرة تعدّ من الصفر
class _Stats extends StatelessWidget {
  const _Stats({required this.b});
  final Map<String, dynamic> b;

  @override
  Widget build(BuildContext context) {
    final items = _list(b['items']).where((it) => _s(it['value']).isNotEmpty).toList();
    final cols = items.length == 1 ? 1 : 2;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Head(b),
        LayoutBuilder(
          builder: (context, c) {
            const gap = 8.0;
            final w = (c.maxWidth - gap * (cols - 1)) / cols;
            return Wrap(
              spacing: gap,
              runSpacing: 18,
              alignment: WrapAlignment.center,
              children: [
                for (var i = 0; i < items.length; i++)
                  SizedBox(
                    width: w,
                    child: _Rise(
                      delay: i,
                      child: _Stat(it: items[i]),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.it});
  final Map<String, dynamic> it;

  /// نفس عدّاد الموقع: يحفظ الفواصل والكسور، والنص بدون رقم يبقى كما هو
  static String frame(String v, double t) {
    final m = RegExp(r'^([^\d]*)(\d[\d,]*(?:\.\d+)?)(.*)$').firstMatch(v);
    if (m == null || t >= 1) return v;
    final raw = m.group(2)!;
    final num = double.tryParse(raw.replaceAll(',', '')) ?? 0;
    final dec = raw.contains('.') ? raw.split('.')[1].length : 0;
    var s = (num * t).toStringAsFixed(dec);
    if (raw.contains(',')) {
      final parts = s.split('.');
      parts[0] = parts[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
      s = parts.join('.');
    }
    return '${m.group(1)}$s${m.group(3)}';
  }

  @override
  Widget build(BuildContext context) {
    final th = _SpScope.of(context).theme;
    final value = _s(it['value']), unit = _s(it['unit']), label = _tx(it, 'label');
    Widget number(String v) {
      final row = Directionality(
        textDirection: TextDirection.ltr,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  v,
                  style: TextStyle(
                    fontSize: 40,
                    fontWeight: FontWeight.w900,
                    height: 1.1,
                    color: th.brand ? th.fg : Colors.white,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
            if (unit.isNotEmpty) ...[
              const SizedBox(width: 6),
              Text(
                unit,
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: th.brand ? th.fg : Colors.white),
              ),
            ],
          ],
        ),
      );
      if (th.brand) return row;
      // تدرّج برتقالي ← وردي داخل الرقم (مثل الموقع)
      return ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (r) => const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFF9900), Color(0xFFFF5F1F), Color(0xFFE1306C)],
          stops: [0, 0.6, 1],
        ).createShader(r),
        child: row,
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
      child: Column(
        children: [
          _Reveal(
            duration: const Duration(milliseconds: 1600),
            curve: Curves.easeOutCubic,
            builder: (_, t) => number(frame(value, t)),
          ),
          if (label.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(color: th.mu, fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ],
        ],
      ),
    );
  }
}

// 9) قبل / بعد بخط سحب
class _Compare extends StatefulWidget {
  const _Compare({required this.b});
  final Map<String, dynamic> b;

  @override
  State<_Compare> createState() => _CompareState();
}

class _CompareState extends State<_Compare> {
  double _p = 0.5; // مكان الخط من بداية السطر

  @override
  Widget build(BuildContext context) {
    final th = _SpScope.of(context).theme;
    final b = widget.b;
    final bl = _s(b['before_label']).isEmpty ? tr('قبل') : _s(b['before_label']);
    final al = _s(b['after_label']).isEmpty ? tr('بعد') : _s(b['after_label']);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    Widget label(String t) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.55), borderRadius: BorderRadius.circular(99)),
      child: Text(
        t,
        style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Head(b),
        _Rise(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: ColoredBox(
              color: th.card,
              child: LayoutBuilder(
                builder: (context, c) {
                  final w = c.maxWidth;
                  // «قبل» في جهة نهاية السطر من الخط، و«بعد» في جهة البداية (نفس الموقع)
                  final x = rtl ? w * (1 - _p) : w * _p; // مكان الخط من اليسار
                  void move(double dx) => setState(() {
                    final f = (dx / w).clamp(0.0, 1.0);
                    _p = rtl ? 1 - f : f;
                  });
                  return GestureDetector(
                    onHorizontalDragUpdate: (d) => move(d.localPosition.dx),
                    onTapDown: (d) => move(d.localPosition.dx),
                    child: Stack(
                      fit: StackFit.passthrough,
                      children: [
                        _img(_s(b['after'])),
                        Positioned.fill(
                          child: ClipRect(
                            clipper: _SideClip(left: rtl ? 0 : x, right: rtl ? x : w),
                            child: _img(_s(b['before']), fit: BoxFit.cover),
                          ),
                        ),
                        Positioned(
                          top: 0,
                          bottom: 0,
                          left: x - 1.5,
                          child: IgnorePointer(
                            child: Container(
                              width: 3,
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                boxShadow: [BoxShadow(color: Color(0x59000000), blurRadius: 12)],
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: x - 24,
                          top: 0,
                          bottom: 0,
                          child: IgnorePointer(
                            child: Center(
                              child: Container(
                                width: 48,
                                height: 48,
                                decoration: const BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(color: Color(0x4D000000), blurRadius: 20, offset: Offset(0, 6)),
                                  ],
                                ),
                                child: const Icon(Icons.code, color: Color(0xFF111111)),
                              ),
                            ),
                          ),
                        ),
                        PositionedDirectional(top: 14, end: 14, child: label(bl)),
                        PositionedDirectional(top: 14, start: 14, child: label(al)),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SideClip extends CustomClipper<Rect> {
  const _SideClip({required this.left, required this.right});
  final double left, right;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(left, 0, right, size.height);

  @override
  bool shouldReclip(_SideClip old) => old.left != left || old.right != right;
}

// 10) سلايدر صور
class _Slider extends StatefulWidget {
  const _Slider({required this.b});
  final Map<String, dynamic> b;

  @override
  State<_Slider> createState() => _SliderState();
}

class _SliderState extends State<_Slider> {
  final _ctrl = PageController(viewportFraction: 0.86);
  int _i = 0;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final th = _SpScope.of(context).theme;
    final items = _list(widget.b['items']).where(_Card.filled).toList();
    if (items.isEmpty) return _Head(widget.b);
    final hasText = items.any((it) => _tx(it, 'title').isNotEmpty || _tx(it, 'text').isNotEmpty);
    // مكان النص تحت الصورة: العنوان وحده أقل من العنوان مع الوصف
    final hasPara = items.any((it) => _tx(it, 'text').isNotEmpty);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Head(widget.b),
        _Rise(
          child: LayoutBuilder(
            builder: (context, c) {
              final cardW = c.maxWidth * 0.86 - 10;
              return SizedBox(
                // الصورة 16:10 + مكان للعنوان والوصف تحتها
                height: cardW * 10 / 16 + (hasPara ? 104 : (hasText ? 48 : 0)),
                child: PageView.builder(
                  controller: _ctrl,
                  padEnds: true,
                  itemCount: items.length,
                  onPageChanged: (i) => setState(() => _i = i),
                  itemBuilder: (_, i) => Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    child: _Card(it: items[i], aspect: 16 / 10),
                  ),
                ),
              );
            },
          ),
        ),
        if (items.length > 1) ...[
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < items.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  margin: const EdgeInsets.symmetric(horizontal: 3.5),
                  width: i == _i ? 26 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(99),
                    color: i == _i
                        ? th.fg
                        : (th.name == 'light' || th.name == 'soft' ? const Color(0xFFD2D2D7) : th.line),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

// 11) نقاط على الصورة: الضغط على النقطة يعرض شرحها تحت الصورة
class _Hotspots extends StatefulWidget {
  const _Hotspots({required this.b});
  final Map<String, dynamic> b;

  @override
  State<_Hotspots> createState() => _HotspotsState();
}

class _HotspotsState extends State<_Hotspots> {
  int _on = 0;

  @override
  Widget build(BuildContext context) {
    final th = _SpScope.of(context).theme;
    final b = widget.b;
    final pts = _list(b['points']);
    final image = _s(b['image']);
    final cur = pts.isEmpty ? null : pts[_on.clamp(0, pts.length - 1)];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Head(b),
        _Rise(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: ColoredBox(
              color: th.card,
              child: LayoutBuilder(
                builder: (context, c) => Stack(
                  fit: StackFit.passthrough,
                  clipBehavior: Clip.none,
                  children: [
                    _img(image),
                    for (var i = 0; i < pts.length; i++)
                      Positioned.fill(
                        child: Align(
                          // x و y نسبة من اليسار والأعلى (مثل الموقع، بغض النظر عن اتجاه اللغة)
                          alignment: Alignment(
                            (((pts[i]['x'] as num?) ?? 50).toDouble() / 50) - 1,
                            (((pts[i]['y'] as num?) ?? 50).toDouble() / 50) - 1,
                          ),
                          child: _Dot(n: i + 1, on: i == _on, onTap: () => setState(() => _on = i)),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (cur != null && _tx(cur, 'title').isNotEmpty) ...[
          const SizedBox(height: 16),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 350),
            transitionBuilder: (w, a) => FadeTransition(
              opacity: a,
              child: SlideTransition(
                position: Tween(begin: const Offset(0, 0.1), end: Offset.zero).animate(a),
                child: w,
              ),
            ),
            child: Container(
              key: ValueKey(_on),
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
              decoration: BoxDecoration(
                color: th.card,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: th.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 26,
                        height: 26,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(color: Color(0xFFFF9900), shape: BoxShape.circle),
                        child: Text(
                          '${_on + 1}',
                          style: const TextStyle(color: Color(0xFF111111), fontSize: 13, fontWeight: FontWeight.w800),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _tx(cur, 'title'),
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                  if (_tx(cur, 'text').isNotEmpty) ...[
                    const SizedBox(height: 6),
                    _Para(_tx(cur, 'text'), align: TextAlign.start, size: 14.5),
                  ],
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.n, required this.on, required this.onTap});
  final int n;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    behavior: HitTestBehavior.opaque,
    child: SizedBox(
      width: 44,
      height: 44,
      child: Stack(
        alignment: Alignment.center,
        children: [
          _Pulse(
            duration: const Duration(seconds: 2),
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white.withValues(alpha: 0.85), width: 2),
              ),
            ),
          ),
          AnimatedScale(
            scale: on ? 1.15 : 1,
            duration: const Duration(milliseconds: 250),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: on ? const Color(0xFFFF9900) : Colors.white,
                shape: BoxShape.circle,
                boxShadow: const [BoxShadow(color: Color(0x4D000000), blurRadius: 16, offset: Offset(0, 4))],
              ),
              child: Text(
                '$n',
                style: const TextStyle(color: Color(0xFF111111), fontSize: 12, fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

// 12) الأسئلة الشائعة: سؤال واحد مفتوح بالمرة
class _Faq extends StatefulWidget {
  const _Faq({required this.b});
  final Map<String, dynamic> b;

  @override
  State<_Faq> createState() => _FaqState();
}

class _FaqState extends State<_Faq> {
  int? _open;

  @override
  Widget build(BuildContext context) {
    final th = _SpScope.of(context).theme;
    final items = _list(widget.b['items']).where((it) => _tx(it, 'q').isNotEmpty).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Head(widget.b),
        for (var i = 0; i < items.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _Rise(
              delay: math.min(i, 6),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                decoration: BoxDecoration(
                  color: th.card,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: th.line),
                  boxShadow: _open == i
                      ? const [
                          BoxShadow(color: Color(0x59000000), blurRadius: 30, offset: Offset(0, 10), spreadRadius: -18),
                        ]
                      : null,
                ),
                child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => setState(() => _open = _open == i ? null : i),
                    child: AnimatedSize(
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOutCubic,
                      alignment: Alignment.topCenter,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    _tx(items[i], 'q'),
                                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, height: 1.5),
                                  ),
                                ),
                                const SizedBox(width: 14),
                                AnimatedRotation(
                                  turns: _open == i ? 0.5 : 0,
                                  duration: const Duration(milliseconds: 300),
                                  child: Container(
                                    width: 28,
                                    height: 28,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: th.fg.withValues(alpha: 0.08),
                                    ),
                                    child: Icon(_open == i ? Icons.remove : Icons.add, size: 16, color: th.fg),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (_open == i && _tx(items[i], 'a').isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                              child: _Para(_tx(items[i], 'a'), align: TextAlign.start, size: 14.5),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// 13) في العلبة
class _Box extends StatelessWidget {
  const _Box({required this.b});
  final Map<String, dynamic> b;

  @override
  Widget build(BuildContext context) {
    final th = _SpScope.of(context).theme;
    final items = _list(b['items']).where((it) => _s(it['image']).isNotEmpty || _tx(it, 'label').isNotEmpty).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Head(b),
        LayoutBuilder(
          builder: (context, c) {
            const gap = 12.0;
            final w = (c.maxWidth - gap * 2) / 3;
            return Wrap(
              spacing: gap,
              runSpacing: 16,
              alignment: WrapAlignment.center,
              children: [
                for (var i = 0; i < items.length; i++)
                  SizedBox(
                    width: w,
                    child: _Rise(
                      delay: i,
                      child: Column(
                        children: [
                          AspectRatio(
                            aspectRatio: 1,
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: th.name == 'light' ? const Color(0xFFF5F5F7) : th.card,
                                borderRadius: BorderRadius.circular(22),
                                border: Border.all(color: th.line),
                              ),
                              child: _s(items[i]['image']).isEmpty
                                  ? Icon(Icons.inventory_2_outlined, color: th.mu, size: 34)
                                  : NetImage(_s(items[i]['image']), fit: BoxFit.contain),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _tx(items[i], 'label'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, height: 1.5),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
