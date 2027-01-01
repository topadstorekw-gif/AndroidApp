import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/models.dart';
import '../core/theme.dart';
import 'common.dart';
import 'product_styles.dart' show PsSlot;

// ===== ألوان المنتج على البطاقة (1.0.36، مثل الموقع `.pcs`) =====
// دوائر صغيرة تحت صورة المنتج: الضغط على لون يبدّل صورة البطاقة وسعرها، وفتح المنتج بعدها يكون على نفس اللون.
// الألوان من الخادم (`colors`)، وإيقافها من لوحة التحكم («ألوان المنتج على البطاقة»): الخادم ما يرسلها فلا يظهر شيء.
//
// أي شكل بطاقة جديد: يُبنى داخل [ColorPick]، و[CardColors] بعد الصورة مكان المسافة التي قبل الاسم.

/// حول البطاقة: يحفظ اللون المختار ويبني البطاقة بصورته وسعره
class ColorPick extends StatefulWidget {
  const ColorPick({super.key, required this.product, required this.builder, this.decode = NetImage.card});

  final Product product;
  final Widget Function(BuildContext context, Product product) builder;

  /// حجم صورة هذه البطاقة في الذاكرة (نفس NetImage فيها)، حتى تجهز صورة اللون قبل ما تتبدّل
  final int decode;

  @override
  State<ColorPick> createState() => _ColorPickState();
}

class _ColorPickState extends State<ColorPick> {
  String? _on; // الدائرة المختارة: تتبدّل من لحظة الضغط
  Product? _shown; // والصورة والسعر مع بعض لما تجهز الصورة

  @override
  void didUpdateWidget(ColorPick old) {
    super.didUpdateWidget(old);
    final p = widget.product;
    if (_on == null || identical(p, old.product)) return;
    final c = p.id == old.product.id ? p.colors.where((c) => c.id == _on).firstOrNull : null;
    _on = c?.id;
    _shown = c == null ? null : p.tint(c);
  }

  Future<void> _pick(ProductColor c) async {
    if (c.id == (_on ?? widget.product.color)) return;
    HapticFeedback.selectionClick();
    final p = widget.product;
    final first = _on == null;
    setState(() => _on = c.id);
    final url = Api.img(c.image);
    if (url.isNotEmpty && !photoReady(url, widget.decode)) {
      // الصورة القديمة تبقى لين تجهز الجديدة (ولا ننتظر أكثر من ثانية ونص)
      final wait = Completer<void>();
      void go() => wait.isCompleted ? null : wait.complete();
      final limit = Timer(const Duration(milliseconds: 1500), go);
      precacheImage(photoOf(url, widget.decode), context, onError: (_, _) {}).whenComplete(go).ignore();
      await wait.future;
      limit.cancel();
    }
    if (!mounted || _on != c.id || widget.product.id != p.id) return;
    final now = widget.product.colors.where((x) => x.id == c.id).firstOrNull;
    if (now != null) setState(() => _shown = widget.product.tint(now));
    if (!first) return;
    // بدأ يقلّب الألوان: صور الباقي تجهز في الخلفية
    for (final o in p.colors) {
      if (o.id != c.id) preloadImage(context, o.image, decode: widget.decode);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    if (!p.hasColors) return widget.builder(context, p);
    return _Pick(
      on: _on ?? p.color,
      pick: _pick,
      child: Builder(builder: (context) => widget.builder(context, _shown ?? p)),
    );
  }
}

class _Pick extends InheritedWidget {
  const _Pick({required this.on, required this.pick, required super.child});

  final String on;
  final ValueChanged<ProductColor> pick;

  @override
  bool updateShouldNotify(_Pick old) => old.on != on;
}

/// صف دوائر الألوان، من جهة بداية السطر. يأخذ مكان المسافة [gap] التي تحت الصورة؛ والمنتج بدون ألوان = [gap] كما هي
class CardColors extends StatelessWidget {
  const CardColors(this.p, {super.key, this.gap = 8, this.night, this.inset = -3});

  final Product p;
  final double gap;

  /// فوق لون غامق دائماً (بدونه: حسب الوضع الليلي)
  final bool? night;

  /// بداية أول حلقة؛ −3 = الدائرة نفسها على خط الاسم
  final double inset;

  static const height = 32.0;

  /// كم تطول البطاقة ذات الارتفاع الثابت حتى لا تصغر صورتها
  static const extra = 24.0;

  static const _step = 34.0, _ring = 26.0;

  /// صف فيه منتج له ألوان
  static double extraOf(Iterable<Product> products) => products.any((p) => p.hasColors) ? extra : 0;

  @override
  Widget build(BuildContext context) {
    if (!p.hasColors) return SizedBox(height: gap);
    // بطاقة قياس (PsSlot): المقاس فقط
    final pick = context.dependOnInheritedWidgetOfExactType<_Pick>();
    if (pick == null || PsSlot.of(context).measure) return const SizedBox(height: height);
    return SizedBox(
      height: height,
      width: double.infinity,
      child: LayoutBuilder(builder: (context, c) => _row(context, pick, c.maxWidth - inset)),
    );
  }

  Widget _row(BuildContext context, _Pick pick, double w) {
    final n = p.colors.length;
    // لين 5 ألوان، وأكثر = 4 و«+الباقي»؛ والبطاقة الضيقة 3 و«+الباقي»
    final show = n > 4 && w <= 125 ? 3 : (n > 5 ? 4 : n);
    final cells = show < n ? show + 1 : show;
    var step = math.min(_step, w / cells);
    final ring = math.min(_ring, step);
    if (step < _step) step = (w - ring) / (cells - 1);
    final dark = night ?? AppColors.dark;
    final line = dark ? const Color(0xFFF1F3F5) : const Color(0xFF131921);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    // أول خانة أقصر: حلقتها على البداية تماماً، وما بعدها في وسط خانته
    Widget cell(int i, Widget child, {VoidCallback? onTap, String? label, bool on = false}) {
      final box = SizedBox(
        width: i == 0 ? (ring + step) / 2 : (i == cells - 1 ? (ring + step) / 2 : step),
        height: height,
        child: Align(
          alignment: i == 0
              ? AlignmentDirectional.centerStart
              : (i == cells - 1 ? AlignmentDirectional.centerEnd : Alignment.center),
          child: child,
        ),
      );
      if (onTap == null) return box;
      return Semantics(
        button: true,
        selected: on,
        label: label,
        child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: box),
      );
    }

    return Transform.translate(
      offset: Offset(rtl ? -inset : inset, 0),
      child: OverflowBox(
        alignment: AlignmentDirectional.centerStart,
        maxWidth: double.infinity,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (i, c) in p.colors.take(show).indexed)
              cell(
                i,
                _dot(c, ring, c.id == pick.on ? line : null, dark),
                onTap: () => pick.pick(c),
                label: c.name,
                on: c.id == pick.on,
              ),
            if (show < n)
              // الباقي داخل صفحة المنتج: الضغط عليه يفتح المنتج مثل باقي البطاقة
              cell(
                cells - 1,
                SizedBox(
                  width: ring,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '+${n - show}',
                      textDirection: TextDirection.ltr,
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: line, height: 1.2),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  static Widget _dot(ProductColor c, double ring, Color? line, bool dark) => Container(
    width: ring,
    height: ring,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: line == null ? null : Border.all(color: line),
    ),
    child: Container(
      width: ring - 6,
      height: ring - 6,
      decoration: BoxDecoration(
        color: c.color,
        shape: BoxShape.circle,
        border: Border.all(color: edge(c.color, dark)),
      ),
    ),
  );

  /// إطار الدائرة من لونها: أغمق على الفاتح وأفتح على الغامق، حتى يبان الأبيض والأسود بدون ما يبهت اللون
  static Color edge(Color c, bool dark) {
    int f(double v) => (dark ? v * 255 * 0.7 + 76 : v * 255 * 0.45).round().clamp(0, 255);
    return Color.fromARGB(255, f(c.r), f(c.g), f(c.b));
  }
}

/// شبكة البطاقات العادية: كل البطاقات بنفس النسبة، والصف الذي فيه منتج له ألوان أطول بقدر صف الألوان فقط
class CardGrid extends SliverGridDelegate {
  CardGrid({required this.columns, required List<Product> products})
    : tall = [
        for (var i = 0; i < products.length; i += columns) products.skip(i).take(columns).any((p) => p.hasColors),
      ];

  final int columns;
  final List<bool> tall;

  static const gap = 10.0, aspect = 0.66;

  @override
  SliverGridLayout getLayout(SliverConstraints c) {
    final w = math.max(0.0, c.crossAxisExtent - gap * (columns - 1)) / columns;
    final h = w / aspect;
    final tops = <double>[0];
    for (final t in tall) {
      tops.add(tops.last + h + (t ? CardColors.extra : 0) + gap);
    }
    return _CardGridLayout(columns, w, tops, axisDirectionIsReversed(c.crossAxisDirection), c.crossAxisExtent);
  }

  @override
  bool shouldRelayout(CardGrid old) => old.columns != columns || !listEquals(old.tall, tall);
}

class _CardGridLayout extends SliverGridLayout {
  const _CardGridLayout(this.columns, this.width, this.tops, this.reversed, this.cross);

  final int columns;
  final double width, cross;

  /// بداية كل صف، وآخرها نهاية الأخير مع المسافة
  final List<double> tops;
  final bool reversed;

  int get _rows => tops.length - 1;

  /// آخر صف يبدأ عند [y] أو قبله
  int _rowAt(double y) {
    var lo = 0, hi = math.max(0, _rows - 1);
    while (lo < hi) {
      final mid = (lo + hi + 1) ~/ 2;
      if (tops[mid] <= y) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    return lo;
  }

  @override
  int getMinChildIndexForScrollOffset(double scrollOffset) => _rowAt(scrollOffset) * columns;

  @override
  int getMaxChildIndexForScrollOffset(double scrollOffset) => _rowAt(scrollOffset) * columns + columns - 1;

  @override
  SliverGridGeometry getGeometryForChildIndex(int index) {
    final row = math.min(index ~/ columns, math.max(0, _rows - 1));
    final x = (index % columns) * (width + CardGrid.gap);
    return SliverGridGeometry(
      scrollOffset: tops[row],
      crossAxisOffset: reversed ? cross - x - width : x,
      mainAxisExtent: _rows == 0 ? 0 : tops[row + 1] - tops[row] - CardGrid.gap,
      crossAxisExtent: width,
    );
  }

  @override
  double computeMaxScrollOffset(int childCount) {
    if (childCount == 0 || _rows == 0) return 0;
    return tops[math.min((childCount - 1) ~/ columns + 1, _rows)] - CardGrid.gap;
  }
}
