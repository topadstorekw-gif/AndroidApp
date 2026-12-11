import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import '../core/models.dart';
import '../core/theme.dart';

enum SortBy { featured, newest, priceLow, priceHigh }

Map<SortBy, String> get sortLabels => {
  SortBy.featured: tr('الترتيب الافتراضي'),
  SortBy.newest: tr('الأحدث'),
  SortBy.priceLow: tr('السعر: من الأقل'),
  SortBy.priceHigh: tr('السعر: من الأعلى'),
};

/// تصفية متقدمة لقائمة منتجات: نطاق السعر، العلامات التجارية، المتوفر فقط، والترتيب
class ProductFilter {
  double? min;
  double? max;
  final Set<String> brands = {};
  bool inStockOnly = false;
  SortBy sort = SortBy.featured;

  int get activeCount => (min != null || max != null ? 1 : 0) + (brands.isNotEmpty ? 1 : 0) + (inStockOnly ? 1 : 0);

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
    switch (sort) {
      case SortBy.newest:
        list.sort((a, b) => b.created.compareTo(a.created));
      case SortBy.priceLow:
        list.sort((a, b) => a.price.compareTo(b.price));
      case SortBy.priceHigh:
        list.sort((a, b) => b.price.compareTo(a.price));
      case SortBy.featured:
        break;
    }
    return list;
  }
}

/// شريط: عدد المنتجات + زر «تصفية» + الترتيب
class FilterBar extends StatelessWidget {
  const FilterBar({super.key, required this.count, required this.filter, required this.all, required this.onChanged});

  final int count;
  final ProductFilter filter;
  final List<Product> all;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final n = filter.activeCount;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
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
            initialValue: filter.sort,
            onSelected: (v) {
              filter.sort = v;
              onChanged();
            },
            itemBuilder: (_) => [for (final e in sortLabels.entries) PopupMenuItem(value: e.key, child: Text(e.value))],
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Row(children: [const Icon(Icons.sort, size: 20), const SizedBox(width: 4), Text(tr('ترتيب'))]),
            ),
          ),
        ],
      ),
    );
  }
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
                child: Text(tr('مسح الكل')),
              ),
            ],
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                if (_max > _min) ...[
                  const SizedBox(height: 8),
                  Text(tr('السعر'), style: title),
                  RangeSlider(
                    values: RangeValues(_lo, _hi),
                    min: _min,
                    max: _max,
                    divisions: (_max - _min).round().clamp(1, 200),
                    activeColor: AppColors.orange,
                    labels: RangeLabels(kwd(_lo), kwd(_hi)),
                    onChanged: (v) => setState(() {
                      _lo = v.start;
                      _hi = v.end;
                    }),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(tr('من {0}', [kwd(_lo)]), style: TextStyle(color: AppColors.muted)),
                      Text(tr('إلى {0}', [kwd(_hi)]), style: TextStyle(color: AppColors.muted)),
                    ],
                  ),
                ],
                if (brands.length > 1) ...[
                  const SizedBox(height: 16),
                  Text(tr('العلامة التجارية'), style: title),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final b in brands)
                        FilterChip(
                          label: Text('$b (${brandCounts[b]})'),
                          selected: _brands.contains(b),
                          onSelected: (v) => setState(() => v ? _brands.add(b) : _brands.remove(b)),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeThumbColor: AppColors.orange,
                  title: Text(tr('المتوفر فقط'), style: title),
                  value: _stock,
                  onChanged: (v) => setState(() => _stock = v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: () {
              final f = widget.filter;
              f.min = _lo > _min ? _lo : null;
              f.max = _hi < _max ? _hi : null;
              f.inStockOnly = _stock;
              f.brands
                ..clear()
                ..addAll(_brands);
              Navigator.pop(context, true);
            },
            child: Text(tr('عرض {0} منتج', [_matching()])),
          ),
        ],
      ),
    );
  }
}
