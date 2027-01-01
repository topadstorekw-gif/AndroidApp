import 'dart:math' as math;

import 'package:flutter/rendering.dart' show OverflowBoxFit;
import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import '../core/models.dart';
import '../core/theme.dart';
import 'common.dart';

/// خيارات المنتج في صفحته (1.0.27): اللون والرام والمساحة، نفس شكل المتجر (`.pvo-*` في style.css): أي تغيير يكون في الاثنين.
/// بطاقة اللون بصورته وإطارها بلونه من لوحة التحكم، والسعر داخلها فقط إذا يختلف بين القيم، وتحتها «متوفر» أو «غير متوفر».
/// حتى 3 ألوان تملأ السطر، و4 أو أكثر سطر ينسحب ويظهر دائماً «ونص» (3.5 في الجوال) حتى يبان أن فيه ألواناً ثانية.
class OptionCards extends StatelessWidget {
  const OptionCards({super.key, required this.product, required this.onPick, this.bleed = 0});

  final ProductDetail product;
  final ValueChanged<OptionVariant> onPick;

  /// مسافة جنب المحتوى: السطر المنسحب يوصل لحافة الشاشة (أو البطاقة) بدل ما ينقطع قبلها
  final double bleed;

  @override
  Widget build(BuildContext context) {
    final o = product.options!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, g) in o.groups.indexed) ...[
          if (i > 0) const SizedBox(height: 18),
          Semantics(
            header: true,
            child: Text(
              '${g.name}: ${o.value(i)?.name ?? ''}',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, height: 1.35, color: AppColors.text),
            ),
          ),
          const SizedBox(height: 10),
          g.color
              ? _Colors(product: product, group: i, onPick: onPick, bleed: bleed)
              : LayoutBuilder(
                  builder: (_, c) => Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final v in g.values)
                        ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: c.maxWidth),
                          child: _Chip(_Cell(product, i, v), () => onPick(o.at(i, v.id))),
                        ),
                    ],
                  ),
                ),
        ],
      ],
    );
  }
}

/// ما يظهر في بطاقة قيمة واحدة مع باقي الاختيار الحالي
class _Cell {
  _Cell(ProductDetail p, int group, this.value)
    : on = p.options!.keys[group] == value.id,
      price = p.options!.varies(group) ? p.options!.at(group, value.id).price : null,
      stock = p.options!.exact(group, value.id)?.stock,
      preorder = p.preorder;

  final OptionValue value;
  final bool on;

  /// null: نفس السعر لكل القيم، ما نكرره
  final double? price;

  /// null: ما فيه هذه التركيبة
  final int? stock;
  final bool preorder;

  bool get gone => stock == null || (stock! <= 0 && !preorder);
  String get status => gone
      ? tr('غير متوفر')
      : stock! <= 0
      ? tr('حجز مسبق')
      : tr('متوفر');

  Widget semantics(VoidCallback onTap, Widget child) => Semantics(
    button: true,
    inMutuallyExclusiveGroup: true,
    checked: on,
    label: [value.name, if (price != null) kwd(price!), status].join('، '),
    onTap: onTap,
    excludeSemantics: true,
    child: child,
  );
}

class _Price extends StatelessWidget {
  const _Price(this.cell);
  final _Cell cell;

  @override
  Widget build(BuildContext context) {
    const small = TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600);
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Text.rich(
        TextSpan(
          children: [
            if (L.en) const TextSpan(text: 'KWD\u00A0', style: small),
            TextSpan(text: cell.price!.toStringAsFixed(3)),
            if (!L.en) const TextSpan(text: '\u00A0د.ك', style: small),
          ],
        ),
        maxLines: 1,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w800,
          height: 1.5,
          color: cell.gone ? AppColors.muted : AppColors.text,
        ),
      ),
    );
  }
}

/// الرام والمساحة والمقاس: كبسولة نص، والمختارة صفراء
class _Chip extends StatelessWidget {
  const _Chip(this.cell, this.onTap);
  final _Cell cell;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = cell;
    final line = c.on ? const Color(0xFFFADB3F) : (AppColors.dark ? const Color(0xFF38414A) : const Color(0xFFDFE3E6));
    return c.semantics(
      onTap,
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: CustomPaint(
          foregroundPainter: _Line(line, dashed: c.gone),
          child: Container(
            constraints: const BoxConstraints(minHeight: 46),
            padding: const EdgeInsets.symmetric(horizontal: 19, vertical: 7),
            decoration: BoxDecoration(
              color: !c.on ? AppColors.card : (AppColors.dark ? const Color(0xFF3A3216) : const Color(0xFFFFFBE6)),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  c.value.name,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    height: 1.35,
                    color: c.gone ? AppColors.muted : AppColors.text,
                    decoration: c.gone ? TextDecoration.lineThrough : null,
                    decorationColor: AppColors.muted,
                  ),
                ),
                if (c.price != null) _Price(c),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// إطار الكبسولة، ومتقطع لغير المتوفر
class _Line extends CustomPainter {
  const _Line(this.color, {required this.dashed});
  final Color color;
  final bool dashed;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius((Offset.zero & size).deflate(0.75), const Radius.circular(11.25)));
    if (!dashed) {
      canvas.drawPath(path, paint);
      return;
    }
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 7.5) {
        canvas.drawPath(m.extractPath(d, math.min(d + 4.5, m.length)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_Line old) => old.color != color || old.dashed != dashed;
}

class _Colors extends StatefulWidget {
  const _Colors({required this.product, required this.group, required this.onPick, required this.bleed});
  final ProductDetail product;
  final int group;
  final ValueChanged<OptionVariant> onPick;
  final double bleed;

  @override
  State<_Colors> createState() => _ColorsState();
}

class _ColorsState extends State<_Colors> {
  ScrollController? _scroll;
  double _width = 0, _card = 0, _gap = 10;

  /// بداية السطر المنسحب أقرب لحافة الشاشة من باقي المحتوى (--pvo-in في المتجر)
  double get _in => math.min(7, widget.bleed);

  ProductOptions get _o => widget.product.options!;
  List<OptionValue> get _values => _o.groups[widget.group].values;

  /// مكان السطر والمختارة في وسطه
  double _center() {
    final n = _values.length;
    final at = math.max(0, _values.indexWhere((v) => v.id == _o.keys[widget.group]));
    final view = _width + 2 * widget.bleed;
    final max = math.max(0.0, n * _card + (n - 1) * _gap + 2 * _in - view);
    return (_in + at * (_card + _gap) + (_card - view) / 2).clamp(0.0, max);
  }

  @override
  void didUpdateWidget(_Colors old) {
    super.didUpdateWidget(old);
    if (old.product.options!.keys[old.group] == _o.keys[widget.group]) return;
    final calm = MediaQuery.disableAnimationsOf(context);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final s = _scroll;
      if (!mounted || s == null || !s.hasClients) return;
      calm
          ? s.jumpTo(_center())
          : s.animateTo(_center(), duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
    });
  }

  @override
  void dispose() {
    _scroll?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final swipe = _values.length > 3;
      // لف الجهاز: المختارة ترجع في الوسط
      if (_width > 0 && _width != c.maxWidth) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && (_scroll?.hasClients ?? false)) _scroll!.jumpTo(_center());
        });
      }
      _width = c.maxWidth;
      _gap = swipe ? 8 : 10;
      final shown = _width < 480
          ? 3.5
          : _width < 620
          ? 4.5
          : 5.5;
      _card = swipe
          ? math.min(140, (_width + 2 * widget.bleed - _in - (shown - 0.5) * _gap) / shown)
          : math.min(132, (_width - 2 * _gap) / 3);
      // كل البطاقات بطول أطولها (اسم من سطرين)
      final row = IntrinsicHeight(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, v) in _values.indexed) ...[
              if (i > 0) SizedBox(width: _gap),
              _ColorCard(
                key: ValueKey(v.id),
                cell: _Cell(widget.product, widget.group, v),
                photo: widget.product.photoOf(v.id),
                width: _card,
                onTap: () => widget.onPick(_o.at(widget.group, v.id)),
              ),
            ],
          ],
        ),
      );
      if (!swipe) return Align(alignment: AlignmentDirectional.centerStart, child: row);
      // السطر أعرض من المحتوى بـ bleed من كل جهة: يوصل لحافة الشاشة
      return OverflowBox(
        minWidth: _width + 2 * widget.bleed, // إذا كفت البطاقات المكان تبدأ من أول السطر
        maxWidth: _width + 2 * widget.bleed,
        fit: OverflowBoxFit.deferToChild,
        child: SingleChildScrollView(
          controller: _scroll ??= ScrollController(initialScrollOffset: _center()),
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.symmetric(horizontal: _in),
          child: row,
        ),
      );
    },
  );
}

class _ColorCard extends StatelessWidget {
  const _ColorCard({super.key, required this.cell, required this.photo, required this.width, required this.onTap});

  final _Cell cell;
  final String? photo;
  final double width;
  final VoidCallback onTap;

  static const _ring = 3.0;

  @override
  Widget build(BuildContext context) {
    final c = cell;
    final color = c.value.edge(dark: AppColors.dark);
    final line = AppColors.dark ? const Color(0xFF38414A) : const Color(0xFFDFE3E6);
    final photoBg = AppColors.dark ? const Color(0xFFE9EBEE) : Colors.white;
    final side = c.on ? _ring : 1.5;
    final tile = width - 2 * (_ring + 4);
    return c.semantics(
      onTap,
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: width,
          // الإطار أعرض للمختارة، والمحتوى ثابت مكانه
          padding: EdgeInsets.fromLTRB(_ring + 4 - side, _ring + 4 - side, _ring + 4 - side, _ring + 7 - side),
          decoration: BoxDecoration(
            color: c.on ? Color.lerp(AppColors.card, color, 0.09) : AppColors.card,
            borderRadius: BorderRadius.circular(17),
            border: Border.all(color: c.on ? color : Color.lerp(line, color, 0.45)!, width: side),
          ),
          child: Column(
            children: [
              Opacity(
                opacity: c.gone ? 0.4 : 1,
                child: Container(
                  width: tile,
                  height: tile,
                  padding: photo == null ? null : const EdgeInsets.all(4),
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: photo == null ? c.value.color : photoBg,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: photo == null
                      ? null
                      : NetImage(
                          photo,
                          decode: NetImage.card, // نفس نسخة المعرض: صورة اللون تظهر فيه فوراً
                          color: AppColors.dark ? photoBg : null,
                          colorBlendMode: AppColors.dark ? BlendMode.multiply : null,
                        ),
                ),
              ),
              const SizedBox(height: 7),
              Text(
                c.value.name,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, height: 1.3, color: AppColors.text),
              ),
              if (c.price != null) _Price(c),
              const SizedBox(height: 2),
              Text(
                c.status,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  height: 1.3,
                  color: c.gone
                      ? (AppColors.dark ? const Color(0xFFFF9F8A) : const Color(0xFFB12704))
                      : AppColors.success,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
