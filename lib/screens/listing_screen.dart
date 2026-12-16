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
          : RefreshIndicator(color: AppColors.orange, onRefresh: _load, child: _body(cat)),
      // الشريط السفلي يبقى ظاهراً لما تُفتح القائمة فوق التبويبات (وليس في تبويب التخفيضات نفسه — فيه شريط الشاشة الرئيسية)
      bottomNavigationBar: ModalRoute.of(context)?.isFirst == false ? const ShellNavBar() : null,
    );
  }

  Widget _body(Map<String, dynamic>? cat) {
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
                      child: _SubChip(
                        label: tr('الكل'),
                        selected: _sub == null,
                        onTap: () => setState(() => _sub = null),
                      ),
                    ),
                  for (final c in children)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 8),
                      child: isCategory
                          ? _SubChip(
                              label: c.name,
                              selected: false,
                              trailingArrow: true,
                              onTap: () => openListing(context, ListingKind.category, c.slug, title: c.name),
                            )
                          : _SubChip(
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
                crossAxisCount: MediaQuery.sizeOf(context).width >= 600 ? 3 : 2,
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
class _SubChip extends StatelessWidget {
  const _SubChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.count,
    this.trailingArrow = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int? count;
  final bool trailingArrow;

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.dark;
    final fg = selected ? (dark ? const Color(0xFF131921) : Colors.white) : AppColors.text;
    final badgeBg = selected
        ? (dark ? const Color(0x26131921) : const Color(0xFFFFC107))
        : (dark ? AppColors.page : AppColors.card);
    final badgeFg = selected ? const Color(0xFF131921) : AppColors.muted;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            height: 36,
            padding: EdgeInsetsDirectional.fromSTEB(14, 0, count == null && !trailingArrow ? 14 : 8, 0),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              color: selected ? null : AppColors.soft,
              gradient: selected
                  ? LinearGradient(
                      colors: dark
                          ? const [Color(0xFFFFE066), Color(0xFFFFC107)]
                          : const [Color(0xFF2A3442), Color(0xFF131921)],
                    )
                  : null,
              border: Border.all(color: selected ? Colors.transparent : AppColors.border.withValues(alpha: 0.7)),
              boxShadow: selected
                  ? const [BoxShadow(color: Color(0x26000000), blurRadius: 8, offset: Offset(0, 3))]
                  : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: TextStyle(fontSize: 13.5, fontWeight: selected ? FontWeight.w800 : FontWeight.w600, color: fg),
                ),
                if (count != null) ...[
                  const SizedBox(width: 6),
                  Container(
                    constraints: const BoxConstraints(minWidth: 20),
                    height: 20,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: badgeBg, borderRadius: BorderRadius.circular(10)),
                    child: Text(
                      '$count',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: badgeFg, height: 1.1),
                    ),
                  ),
                ],
                if (trailingArrow) ...[
                  const SizedBox(width: 4),
                  Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.muted),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
