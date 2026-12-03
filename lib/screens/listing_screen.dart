import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import '../widgets/product_card.dart';

enum ListingKind { category, brand, deals }

void openListing(BuildContext context, ListingKind kind, String slug, {String? title}) {
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => ListingScreen(kind: kind, slug: slug, title: title),
    ),
  );
}

enum SortBy { featured, newest, priceLow, priceHigh }

const _sortLabels = {
  SortBy.featured: 'الترتيب الافتراضي',
  SortBy.newest: 'الأحدث',
  SortBy.priceLow: 'السعر: من الأقل',
  SortBy.priceHigh: 'السعر: من الأعلى',
};

/// قائمة منتجات: قسم، أو علامة تجارية، أو العروض
class ListingScreen extends StatefulWidget {
  const ListingScreen({super.key, required this.kind, required this.slug, this.title});

  final ListingKind kind;
  final String slug;
  final String? title;

  @override
  State<ListingScreen> createState() => _ListingScreenState();
}

class _ListingScreenState extends State<ListingScreen> {
  Map<String, dynamic>? _data;
  String? _error;
  SortBy _sort = SortBy.featured;
  int? _sub; // تصفية حسب قسم فرعي (في العلامات والعروض)
  bool _inStockOnly = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final path = switch (widget.kind) {
      ListingKind.category => 'categories/${Uri.encodeComponent(widget.slug)}',
      ListingKind.brand => 'brands/${Uri.encodeComponent(widget.slug)}',
      ListingKind.deals => 'deals',
    };
    try {
      final d = await Api.instance.get(path);
      if (mounted) {
        setState(() {
          _data = d;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  List<Product> _products() {
    var list = toList(_data?['products']).map(Product.fromJson).toList();
    if (_sub != null) list = list.where((p) => p.subs.contains(_sub)).toList();
    if (_inStockOnly) list = list.where((p) => p.inStock).toList();
    switch (_sort) {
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

  @override
  Widget build(BuildContext context) {
    final cat = _data?['category'] is Map ? Map<String, dynamic>.from(_data!['category'] as Map) : null;
    final title = cat != null ? toS(cat['name']) : (widget.title ?? (widget.kind == ListingKind.deals ? 'العروض' : ''));
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: _data == null
          ? (_error == null
                ? const LoadingView()
                : ErrorView(
                    message: _error!,
                    onRetry: () {
                      setState(() => _error = null);
                      _load();
                    },
                  ))
          : RefreshIndicator(color: AppColors.orange, onRefresh: _load, child: _body(cat)),
    );
  }

  Widget _body(Map<String, dynamic>? cat) {
    final children = toList(_data?['children']).map(Category.fromJson).toList();
    final products = _products();
    final description = toS(cat?['description']);
    final isCategory = widget.kind == ListingKind.category;
    return CustomScrollView(
      slivers: [
        if (description.isNotEmpty)
          SliverToBoxAdapter(
            child: Container(
              color: Colors.white,
              padding: const EdgeInsets.all(14),
              child: Text(description, style: const TextStyle(color: AppColors.muted, height: 1.5)),
            ),
          ),
        if (children.isNotEmpty)
          SliverToBoxAdapter(
            child: Container(
              color: Colors.white,
              height: 54,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                children: [
                  if (!isCategory)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 8),
                      child: ChoiceChip(
                        label: const Text('الكل'),
                        selected: _sub == null,
                        onSelected: (_) => setState(() => _sub = null),
                      ),
                    ),
                  for (final c in children)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 8),
                      child: isCategory
                          ? ActionChip(
                              label: Text(c.name),
                              onPressed: () => openListing(context, ListingKind.category, c.slug, title: c.name),
                            )
                          : ChoiceChip(
                              label: Text(c.count == null ? c.name : '${c.name} (${c.count})'),
                              selected: _sub == c.id,
                              onSelected: (_) => setState(() => _sub = _sub == c.id ? null : c.id),
                            ),
                    ),
                ],
              ),
            ),
          ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
            child: Row(
              children: [
                Text('${products.length} منتج', style: const TextStyle(fontWeight: FontWeight.w700)),
                const Spacer(),
                FilterChip(
                  label: const Text('المتوفر فقط'),
                  selected: _inStockOnly,
                  onSelected: (v) => setState(() => _inStockOnly = v),
                ),
                const SizedBox(width: 6),
                PopupMenuButton<SortBy>(
                  initialValue: _sort,
                  onSelected: (v) => setState(() => _sort = v),
                  itemBuilder: (_) => [
                    for (final e in _sortLabels.entries) PopupMenuItem(value: e.key, child: Text(e.value)),
                  ],
                  child: const Padding(
                    padding: EdgeInsets.all(6),
                    child: Row(children: [Icon(Icons.sort, size: 20), SizedBox(width: 4), Text('ترتيب')]),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (products.isEmpty)
          const SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: Text('لا توجد منتجات هنا حالياً.', style: TextStyle(color: AppColors.muted)),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.all(10),
            sliver: SliverGrid(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: MediaQuery.sizeOf(context).width >= 600 ? 3 : 2,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 0.64,
              ),
              delegate: SliverChildBuilderDelegate(
                (_, i) => ProductCard(product: products[i]),
                childCount: products.length,
              ),
            ),
          ),
      ],
    );
  }
}
