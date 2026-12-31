import 'package:flutter/foundation.dart' show mergeSort;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import '../core/models.dart';
import '../core/theme.dart';
import 'common.dart';

enum SortBy { featured, newest, priceLow, priceHigh }

Map<SortBy, String> get sortLabels => {
  SortBy.featured: tr('الترتيب الافتراضي'),
  SortBy.newest: tr('الأحدث'),
  SortBy.priceLow: tr('السعر: من الأقل'),
  SortBy.priceHigh: tr('السعر: من الأعلى'),
};

/// خيارات الترتيب لهذه المنتجات: «الأحدث» يختفي إذا ولا منتج له تاريخ (خادم قديم لا يرسله في البحث)
List<SortBy> sortOptions(List<Product> all) => [
  for (final s in SortBy.values)
    if (s != SortBy.newest || all.any((p) => p.created.isNotEmpty)) s,
];

/// تصفية متقدمة لقائمة منتجات: نطاق السعر، العلامات التجارية، المتوفر فقط، والترتيب
class ProductFilter {
  double? min;
  double? max;
  final Set<String> brands = {};
  bool inStockOnly = false;
  SortBy sort = SortBy.featured;

  int get activeCount => (min != null || max != null ? 1 : 0) + (brands.isNotEmpty ? 1 : 0) + (inStockOnly ? 1 : 0);

  /// الترتيب الظاهر: «الأحدث» بدون تواريخ = الافتراضي (نفس ما تعرضه القائمة)
  SortBy sortIn(List<Product> all) => sortOptions(all).contains(sort) ? sort : SortBy.featured;

  void reset() {
    min = max = null;
    brands.clear();
    inStockOnly = false;
  }

  List<Product> apply(List<Product> all) {
    var list = all.where((p) {
      if (min != null && p.price < min! - 0.0005) return false;
      if (max != null && p.price > max! + 0.0005) return false;
      if (brands.isNotEmpty && !brands.contains(p.brand)) return false;
      if (inStockOnly && !p.canBuy) return false;
      return true;
    }).toList();
    // mergeSort وليس list.sort: المتساوية تبقى بترتيبها الأصلي (list.sort يخلطها إذا زادت عن 32)
    switch (sort) {
      case SortBy.newest:
        mergeSort(list, compare: (a, b) => b.created.compareTo(a.created));
      case SortBy.priceLow:
        mergeSort(list, compare: (a, b) => a.price.compareTo(b.price));
      case SortBy.priceHigh:
        mergeSort(list, compare: (a, b) => b.price.compareTo(a.price));
      case SortBy.featured:
        break;
    }
    return list;
  }
}

/// شريط: عدد المنتجات + زر «تصفية» + الترتيب
class FilterBar extends StatelessWidget {
  const FilterBar({
    super.key,
    required this.count,
    required this.filter,
    required this.all,
    required this.onChanged,
    this.listMode,
    this.onView,
    this.side = 12,
  });

  /// البعد عن الطرفين
  final double side;

  /// شبكة أو قائمة (صفحات الأقسام فقط، 0.11.56): null = بدون زر
  final bool? listMode;
  final VoidCallback? onView;

  final int count;
  final ProductFilter filter;
  final List<Product> all;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final n = filter.activeCount;
    return Padding(
      padding: EdgeInsets.fromLTRB(side, 10, side, 0),
      child: Row(
        children: [
          Text(tr('{0} منتج', [count]), style: const TextStyle(fontWeight: FontWeight.w700)),
          const Spacer(),
          OutlinedButton.icon(
            onPressed: () async {
              if (await showFilterSheet(context, filter, all)) onChanged();
            },
            style: OutlinedButton.styleFrom(
              visualDensity: VisualDensity.compact,
              foregroundColor: AppColors.text,
              side: BorderSide(color: n > 0 ? AppColors.orange : AppColors.border),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            ),
            icon: const Icon(Icons.tune, size: 18),
            label: Text(n > 0 ? tr('تصفية ({0})', [n]) : tr('تصفية')),
          ),
          const SizedBox(width: 4),
          PopupMenuButton<SortBy>(
            initialValue: filter.sortIn(all),
            onSelected: (v) {
              filter.sort = v;
              onChanged();
            },
            itemBuilder: (_) => [
              for (final s in sortOptions(all)) PopupMenuItem(value: s, child: Text(sortLabels[s]!)),
            ],
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Row(children: [const Icon(Icons.sort, size: 20), const SizedBox(width: 4), Text(tr('ترتيب'))]),
            ),
          ),
          if (listMode != null && onView != null) ...[
            const SizedBox(width: 4),
            _ViewToggle(list: listMode!, onTap: onView!),
          ],
        ],
      ),
    );
  }
}

/// زر تبديل العرض: يظهر شكل العرض الثاني (القائمة وهو شبكة، والشبكة وهو قائمة)
class _ViewToggle extends StatelessWidget {
  const _ViewToggle({required this.list, required this.onTap});

  final bool list;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: list ? tr('عرض شبكة') : tr('عرض قائمة'),
    child: Material(
      color: AppColors.soft,
      shape: CircleBorder(side: BorderSide(color: AppColors.border)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: SizedBox(
          width: 38,
          height: 38,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
            child: Icon(
              list ? Icons.grid_view_rounded : Icons.view_agenda_outlined,
              key: ValueKey(list),
              size: 19,
              color: AppColors.text,
            ),
          ),
        ),
      ),
    ),
  );
}

/// يرجع true إذا طُبّقت التصفية
Future<bool> showFilterSheet(BuildContext context, ProductFilter filter, List<Product> all) async {
  final r = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: AppColors.card,
    builder: (_) => _FilterSheet(filter: filter, all: all),
  );
  return r == true;
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.filter, required this.all});

  final ProductFilter filter;
  final List<Product> all;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late double _lo, _hi;
  late final double _min, _max;
  late final Set<String> _brands = {...widget.filter.brands};
  late bool _stock = widget.filter.inStockOnly;

  @override
  void initState() {
    super.initState();
    final prices = widget.all.map((p) => p.price).toList();
    _min = prices.isEmpty ? 0 : prices.reduce((a, b) => a < b ? a : b).floorToDouble();
    _max = prices.isEmpty ? 0 : prices.reduce((a, b) => a > b ? a : b).ceilToDouble();
    _lo = (widget.filter.min ?? _min).clamp(_min, _max);
    _hi = (widget.filter.max ?? _max).clamp(_min, _max);
  }

  int _matching() {
    final f = ProductFilter()
      ..min = _lo > _min ? _lo : null
      ..max = _hi < _max ? _hi : null
      ..inStockOnly = _stock;
    f.brands.addAll(_brands);
    return f.apply(widget.all).length;
  }

  @override
  Widget build(BuildContext context) {
    final brandCounts = <String, int>{};
    for (final p in widget.all) {
      if (p.brand.isNotEmpty) brandCounts[p.brand] = (brandCounts[p.brand] ?? 0) + 1;
    }
    final brands = brandCounts.keys.toList()..sort((a, b) => brandCounts[b]!.compareTo(brandCounts[a]!));
    final title = TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppColors.text);
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(tr('تصفية المنتجات'), style: title.copyWith(fontSize: 18)),
              const Spacer(),
              TextButton(
                onPressed: () => setState(() {
                  _lo = _min;
                  _hi = _max;
                  _brands.clear();
                  _stock = false;
                }),
                style: TextButton.styleFrom(foregroundColor: AppColors.link),
                child: Text(tr('مسح الكل'), style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                if (_max > _min) ...[
                  const SizedBox(height: 10),
                  Text(tr('السعر'), style: title),
                  const SizedBox(height: 4),
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 5,
                      activeTrackColor: AppColors.orange,
                      inactiveTrackColor: AppColors.dark ? AppColors.border : const Color(0xFFE7E9EC),
                      activeTickMarkColor: Colors.transparent,
                      inactiveTickMarkColor: Colors.transparent,
                      overlayColor: AppColors.orange.withValues(alpha: 0.14),
                      rangeThumbShape: const _RingThumb(),
                      valueIndicatorColor: AppColors.dark ? const Color(0xFFFFC107) : const Color(0xFF131921),
                      valueIndicatorTextStyle: TextStyle(
                        color: AppColors.dark ? const Color(0xFF131921) : Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                      ),
                    ),
                    child: RangeSlider(
                      values: RangeValues(_lo, _hi),
                      min: _min,
                      max: _max,
                      divisions: (_max - _min).round().clamp(1, 200),
                      labels: RangeLabels(kwd(_lo), kwd(_hi)),
                      onChanged: (v) => setState(() {
                        _lo = v.start;
                        _hi = v.end;
                      }),
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: _PriceBox(label: tr('من'), value: kwd(_lo)),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Container(width: 12, height: 2, color: AppColors.muted.withValues(alpha: 0.5)),
                      ),
                      Expanded(
                        child: _PriceBox(label: tr('إلى'), value: kwd(_hi)),
                      ),
                    ],
                  ),
                ],
                if (brands.length > 1) ...[
                  const SizedBox(height: 22),
                  Text(tr('العلامة التجارية'), style: title),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 10,
                    children: [
                      for (final b in brands)
                        PillChip(
                          label: b,
                          count: brandCounts[b],
                          selected: _brands.contains(b),
                          check: true,
                          height: 40,
                          onTap: () => setState(() => _brands.contains(b) ? _brands.remove(b) : _brands.add(b)),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 22),
                _StockRow(value: _stock, onChanged: (v) => setState(() => _stock = v)),
                const SizedBox(height: 4),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _ApplyButton(
            label: tr('عرض {0} منتج', [_matching()]),
            onTap: () {
              final f = widget.filter;
              f.min = _lo > _min ? _lo : null;
              f.max = _hi < _max ? _hi : null;
              f.inStockOnly = _stock;
              f.brands
                ..clear()
                ..addAll(_brands);
              Navigator.pop(context, true);
            },
          ),
        ],
      ),
    );
  }
}

/// قيمة السعر: صندوق هادئ فيه «من/إلى» صغيرة والمبلغ عريض
class _PriceBox extends StatelessWidget {
  const _PriceBox({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: AppColors.soft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 11.5, color: AppColors.muted, height: 1.2)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              value,
              maxLines: 1,
              style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: AppColors.text, height: 1.3),
            ),
          ),
        ],
      ),
    );
  }
}

/// نقطة سحب بيضاء بحلقة برتقالية وظل خفيف
class _RingThumb extends RangeSliderThumbShape {
  const _RingThumb();

  static const double _r = 12;

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) => const Size.fromRadius(_r);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    bool isDiscrete = false,
    bool isEnabled = false,
    bool? isOnTop,
    TextDirection? textDirection,
    required SliderThemeData sliderTheme,
    Thumb? thumb,
    bool? isPressed,
  }) {
    final c = context.canvas;
    final r = _r + activationAnimation.value * 2;
    c.drawCircle(
      center.translate(0, 1.5),
      r,
      Paint()
        ..color = const Color(0x33000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    c.drawCircle(center, r, Paint()..color = Colors.white);
    c.drawCircle(
      center,
      r - 2.5,
      Paint()
        ..color = AppColors.orange
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4,
    );
  }
}

/// «المتوفر فقط»: صندوق هادئ بأيقونة + مفتاح واضح بالحالتين
class _StockRow extends StatelessWidget {
  const _StockRow({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  static const _on = Color(0xFF12A150);

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.dark;
    return Material(
      color: AppColors.soft,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: AppColors.border.withValues(alpha: 0.7)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => onChanged(!value),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 8, 10),
          child: Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: value ? _on.withValues(alpha: dark ? 0.22 : 0.12) : AppColors.card,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.inventory_2_outlined, size: 20, color: value ? _on : AppColors.muted),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  tr('المتوفر فقط'),
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppColors.text),
                ),
              ),
              Switch(
                value: value,
                onChanged: onChanged,
                thumbIcon: WidgetStateProperty.resolveWith(
                  (s) =>
                      s.contains(WidgetState.selected) ? const Icon(Icons.check_rounded, size: 16, color: _on) : null,
                ),
                thumbColor: WidgetStateProperty.resolveWith(
                  (s) => s.contains(WidgetState.selected) || !dark ? Colors.white : AppColors.muted,
                ),
                trackColor: WidgetStateProperty.resolveWith(
                  (s) => s.contains(WidgetState.selected) ? _on : (dark ? AppColors.page : const Color(0xFFDDE0E4)),
                ),
                trackOutlineColor: WidgetStateProperty.resolveWith(
                  (s) => s.contains(WidgetState.selected) ? Colors.transparent : AppColors.border,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// زر التأكيد الرئيسي: كبسولة برتقالية متدرّجة بكلام داكن وظل، تصغر عند الضغط
class _ApplyButton extends StatefulWidget {
  const _ApplyButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  State<_ApplyButton> createState() => _ApplyButtonState();
}

class _ApplyButtonState extends State<_ApplyButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _down ? 0.97 : 1,
          duration: const Duration(milliseconds: 120),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            height: 54,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(27),
              gradient: LinearGradient(
                begin: AlignmentDirectional.centerStart,
                end: AlignmentDirectional.centerEnd,
                colors: _down
                    ? const [Color(0xFFF59E0B), Color(0xFFE77600)]
                    : const [Color(0xFFFFB627), Color(0xFFFF8A00)],
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFFF8A00).withValues(alpha: AppColors.dark ? 0.25 : 0.35),
                  blurRadius: _down ? 6 : 14,
                  offset: Offset(0, _down ? 2 : 5),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.check_circle_rounded, size: 21, color: Color(0xFF131921)),
                const SizedBox(width: 8),
                Text(
                  widget.label,
                  style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: Color(0xFF131921)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
