import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/bottom_bar.dart';
import '../widgets/common.dart';
import '../widgets/filter_sheet.dart';
import '../widgets/product_card.dart';

/// collection = «عرض المزيد» في بطاقة الأقسام بالرئيسية (/h/{section}/{card})، والـ slug = "section/card"
enum ListingKind { category, brand, deals, collection }

void openListing(BuildContext context, ListingKind kind, String slug, {String? title}) {
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => ListingScreen(kind: kind, slug: slug, title: title),
    ),
  );
}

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
  final _filter = ProductFilter();
  int? _sub; // تصفية حسب قسم فرعي (في العلامات والعروض)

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
      ListingKind.collection => 'collections/${widget.slug}',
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

  List<Product> _all() {
    var list = toList(_data?['products']).map(Product.fromJson).toList();
    if (_sub != null) list = list.where((p) => p.subs.contains(_sub)).toList();
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final cat = _data?['category'] is Map ? Map<String, dynamic>.from(_data!['category'] as Map) : null;
    final title = cat != null
        ? toS(cat['name'])
        : (widget.title ?? (widget.kind == ListingKind.deals ? tr('التخفيضات') : ''));
    return Scaffold(
      extendBody: true, // الشريط السفلي عائم فوق المنتجات بدون مستطيل رمادي تحته (0.11.42)
      appBar: AppBar(title: Text(title)),
      body: _data == null
          ? (_error == null
                ? const SkeletonGrid()
                : ErrorView(
                    message: _error!,
                    onRetry: () {
                      setState(() => _error = null);
                      _load();
                    },
                  ))
          : Builder(
              // Builder: مسافة الشريط السفلي من MediaQuery داخل الـ body
              builder: (context) =>
                  RefreshIndicator(color: AppColors.orange, onRefresh: _load, child: _body(context, cat)),
            ),
      // الشريط السفلي يبقى ظاهراً لما تُفتح القائمة فوق التبويبات (وليس في تبويب التخفيضات نفسه — فيه شريط الشاشة الرئيسية)
      bottomNavigationBar: ModalRoute.of(context)?.isFirst == false ? const ShellNavBar() : null,
    );
  }

  Widget _body(BuildContext context, Map<String, dynamic>? cat) {
    final children = toList(_data?['children']).map(Category.fromJson).toList();
    final all = _all();
    final products = _filter.apply(all);
    final description = toS(cat?['description']);
    final isCategory = widget.kind == ListingKind.category;
    return CustomScrollView(
      slivers: [
        if (description.isNotEmpty)
          SliverToBoxAdapter(
            child: Container(
              color: AppColors.card,
              padding: const EdgeInsets.all(14),
              child: Text(description, style: TextStyle(color: AppColors.muted, height: 1.5)),
            ),
          ),
        if (children.isNotEmpty)
          SliverToBoxAdapter(
            // شريط الأقسام الفرعية (0.11.33): رقائق كبسولة بخلفية هادئة، والمختار كحلي (الليلي أصفر)، والعدد في شارة صغيرة
            child: Container(
              color: AppColors.card,
              height: 58,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                children: [
                  if (!isCategory)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 8),
                      child: PillChip(
                        label: tr('الكل'),
                        selected: _sub == null,
                        onTap: () => setState(() => _sub = null),
                      ),
                    ),
                  for (final c in children)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 8),
                      child: isCategory
                          ? PillChip(
                              label: c.name,
                              selected: false,
                              trailingArrow: true,
                              onTap: () => openListing(context, ListingKind.category, c.slug, title: c.name),
                            )
                          : PillChip(
                              label: c.name,
                              count: c.count,
                              selected: _sub == c.id,
                              onTap: () => setState(() => _sub = _sub == c.id ? null : c.id),
                            ),
                    ),
                ],
              ),
            ),
          ),
        SliverToBoxAdapter(
          child: FilterBar(count: products.length, filter: _filter, all: all, onChanged: () => setState(() {})),
        ),
        if (products.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: EmptyState(
              icon: Icons.inventory_2_outlined,
              title: tr('لا توجد منتجات هنا حالياً.'),
              message: tr('نضيف منتجات جديدة باستمرار، ارجع لنا قريباً.'),
            ),
          )
        else
          SliverPadding(
            padding: EdgeInsets.fromLTRB(10, 10, 10, 10 + MediaQuery.paddingOf(context).bottom),
            sliver: SliverGrid(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: productColumns(MediaQuery.sizeOf(context).width),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 0.66,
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

/// رقاقة قسم فرعي: كبسولة 36، العادية خلفية هادئة بإطار ناعم، والمختارة كحلية بكلام أبيض (في الليلي صفراء بكلام داكن)،
/// والعدد شارة صغيرة بجانب الاسم بدل «(1)»
