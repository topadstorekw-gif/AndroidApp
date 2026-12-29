import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import 'common.dart';

/// شاشة تكبير صور المنتج (0.11.48): خلفية داكنة، الصورة داخل بطاقة بيضاء بزوايا 20 (تبدو مرتبة سواء كانت خلفيتها بيضاء أو داكنة)،
/// تكبير بالأصابع أو بالضغط المزدوج، زر إغلاق دائري واضح، عدّاد «1 / 6» كبسولة بالأعلى، وشريط صور مصغّرة بالأسفل
/// (النشطة بإطار أصفر، الضغط ينتقل لها، والشريط يتحرك ليبقيها بالوسط). يرجع رقم الصورة الأخيرة عند الإغلاق.
Future<int?> openImageViewer(BuildContext context, List<String> images, {int start = 0}) {
  return Navigator.of(context).push<int>(
    PageRouteBuilder(
      opaque: true,
      transitionDuration: const Duration(milliseconds: 220),
      reverseTransitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (_, _, _) => ImageViewer(images: images, start: start),
      transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
    ),
  );
}

class ImageViewer extends StatefulWidget {
  const ImageViewer({super.key, required this.images, this.start = 0});
  final List<String> images;
  final int start;

  @override
  State<ImageViewer> createState() => _ImageViewerState();
}

class _ImageViewerState extends State<ImageViewer> {
  static const _bg = Color(0xFF0B0D10);
  static const _active = Color(0xFFFFC107);
  static const _thumb = 60.0, _gap = 10.0, _side = 16.0;

  late final PageController _pages = PageController(initialPage: widget.start);
  final _strip = ScrollController();
  late int _i = widget.start.clamp(0, math.max(0, widget.images.length - 1));
  bool _zoomed = false;
  final _zooms = <int, TransformationController>{};

  TransformationController _zoomOf(int i) => _zooms.putIfAbsent(i, TransformationController.new);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _center(_i, animate: false);
      _near(_i);
    });
  }

  @override
  void dispose() {
    _pages.dispose();
    _strip.dispose();
    for (final z in _zooms.values) {
      z.dispose();
    }
    super.dispose();
  }

  void _center(int i, {bool animate = true}) {
    if (!_strip.hasClients) return;
    final pos = _strip.position;
    final target = (_side + i * (_thumb + _gap) - (pos.viewportDimension - _thumb) / 2).clamp(0.0, pos.maxScrollExtent);
    animate
        ? _strip.animateTo(target, duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic)
        : _strip.jumpTo(target);
  }

  void _go(int i) {
    if (i == _i) return;
    HapticFeedback.selectionClick();
    _pages.animateToPage(i, duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic);
  }

  void _onPage(int i) {
    _zooms[_i]?.value = Matrix4.identity(); // الصورة السابقة ترجع لحجمها
    setState(() {
      _i = i;
      _zoomed = false;
    });
    _center(i);
    _near(i);
  }

  /// الصورة التالية والسابقة تتحمل قبل ما يسحب العميل
  void _near(int i) {
    for (final k in [i + 1, i - 1]) {
      if (k >= 0 && k < widget.images.length) preloadImage(context, widget.images[k]);
    }
  }

  void _doubleTap(TapDownDetails d) {
    final z = _zoomOf(_i);
    if (_zoomed) {
      z.value = Matrix4.identity();
    } else {
      const s = 2.5;
      final p = d.localPosition;
      z.value = Matrix4.identity()
        ..translateByDouble(-p.dx * (s - 1), -p.dy * (s - 1), 0, 1)
        ..scaleByDouble(s, s, 1, 1);
    }
    setState(() => _zoomed = !_zoomed);
  }

  @override
  Widget build(BuildContext context) {
    final images = widget.images;
    final many = images.length > 1;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) Navigator.of(context).pop(_i);
        },
        child: Scaffold(
          backgroundColor: _bg,
          body: SafeArea(
            child: Column(
              children: [
                // الأعلى: زر الإغلاق جهة البداية، والعدّاد بالوسط
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      if (many)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
                          ),
                          child: Text(
                            '${_i + 1} / ${images.length}',
                            textDirection: TextDirection.ltr,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      PositionedDirectional(
                        start: 12,
                        child: _RoundButton(
                          icon: Icons.close_rounded,
                          tooltip: tr('إغلاق'),
                          onTap: () => Navigator.of(context).pop(_i),
                        ),
                      ),
                    ],
                  ),
                ),
                // الصورة داخل بطاقة بيضاء مربعة بقدر المساحة المتاحة
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, c) {
                      final side = math.max(0.0, math.min(c.maxWidth - 2 * _side, c.maxHeight - 24));
                      return PageView.builder(
                        controller: _pages,
                        itemCount: images.length,
                        physics: _zoomed ? const NeverScrollableScrollPhysics() : null,
                        onPageChanged: _onPage,
                        itemBuilder: (_, i) => Center(
                          child: Container(
                            width: side,
                            height: side,
                            decoration: BoxDecoration(
                              color: Colors.white, // صور المنتجات على أبيض حتى في الليلي
                              borderRadius: BorderRadius.circular(20),
                              boxShadow: const [
                                BoxShadow(color: Color(0x66000000), blurRadius: 24, offset: Offset(0, 8)),
                              ],
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: GestureDetector(
                              onDoubleTapDown: _doubleTap,
                              onDoubleTap: () {},
                              child: InteractiveViewer(
                                transformationController: _zoomOf(i),
                                maxScale: 4,
                                onInteractionEnd: (_) {
                                  final z = _zoomOf(i).value.getMaxScaleOnAxis() > 1.01;
                                  if (z != _zoomed) setState(() => _zoomed = z);
                                },
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Center(
                                    // الشاشة الكبيرة: صورة أصغر من المربع تظهر بحجمها، والمصغّرة تملأه فتقفز
                                    child: NetImage(images[i], under: many && side <= 450 ? NetImage.thumb : null),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                // شريط المصغّرات (فقط لو أكثر من صورة)
                if (many)
                  SizedBox(
                    height: _thumb + 28,
                    child: Center(
                      child: ListView.separated(
                        controller: _strip,
                        scrollDirection: Axis.horizontal,
                        shrinkWrap: true,
                        padding: const EdgeInsets.symmetric(horizontal: _side, vertical: 14),
                        itemCount: images.length,
                        separatorBuilder: (_, _) => const SizedBox(width: _gap),
                        itemBuilder: (_, i) => _Thumb(
                          url: images[i],
                          size: _thumb,
                          active: i == _i,
                          color: _active,
                          label: tr('صورة {0}', [i + 1]),
                          onTap: () => _go(i),
                        ),
                      ),
                    ),
                  )
                else
                  const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.onTap, required this.tooltip});
  final IconData icon;
  final VoidCallback onTap;
  final String tooltip;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Material(
      color: Colors.white.withValues(alpha: 0.12),
      shape: CircleBorder(side: BorderSide(color: Colors.white.withValues(alpha: 0.16))),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(width: 42, height: 42, child: Icon(icon, color: Colors.white, size: 24)),
      ),
    ),
  );
}

class _Thumb extends StatelessWidget {
  const _Thumb({
    required this.url,
    required this.size,
    required this.active,
    required this.color,
    required this.label,
    required this.onTap,
  });
  final String url;
  final double size;
  final bool active;
  final Color color;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: active,
    label: label,
    child: GestureDetector(
      onTap: onTap,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: active ? 1 : 0.5,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: size,
          height: size,
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: active ? color : Colors.transparent, width: 2.5),
            boxShadow: active ? [BoxShadow(color: color.withValues(alpha: 0.35), blurRadius: 10)] : null,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(7),
            child: NetImage(url, decode: NetImage.thumb),
          ),
        ),
      ),
    ),
  );
}
