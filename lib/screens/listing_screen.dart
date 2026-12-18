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
  final _q = TextEditingController(); // بحث داخل القسم (0.11.56)

  @override
  void initState() {
    super.initState();
    _load();
    ListingView.load();
    ListingView.list.addListener(_changed);
    _q.addListener(_changed);
  }

  @override
  void dispose() {
    ListingView.list.removeListener(_changed);
    _q.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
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

  /// البحث داخل القسم: كل كلمة لازم تكون في الاسم (عربي/إنجليزي) أو العلامة، بدون فرق أ/ا، ة/ه، ى/ي
  List<Product> _search(List<Product> list) {
    final words = _norm(_q.text).split(' ').where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return list;
    return list.where((p) {
      final hay = _norm('${p.nameAr} ${p.nameEn} ${p.brand}');
      return words.every(hay.contains);
    }).toList();
  }

  static String _norm(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[أإآ]'), 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي')
      .replaceAll(RegExp(r'[\u064B-\u0652\u0640]'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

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
              // الشريط السفلي يختفي أثناء النزول (0.11.56)؛ true حتى لا يُحسب مرتين في تبويب «التخفيضات»
              builder: (context) => NotificationListener<ScrollNotification>(
                onNotification: (n) {
                  NavAutoHide.onScroll(n);
                  return true;
                },
                child: RefreshIndicator(color: AppColors.orange, onRefresh: _load, child: _body(context, cat, title)),
              ),
            ),
      // الشريط السفلي يبقى ظاهراً لما تُفتح القائمة فوق التبويبات (وليس في تبويب التخفيضات نفسه — فيه شريط الشاشة الرئيسية)
      bottomNavigationBar: ModalRoute.of(context)?.isFirst == false ? const ShellNavBar() : null,
    );
  }

  Widget _body(BuildContext context, Map<String, dynamic>? cat, String title) {
    final children = toList(_data?['children']).map(Category.fromJson).toList();
    final all = _all();
    final products = _filter.apply(_search(all));
    final query = _q.text.trim();
    final listMode = ListingView.list.value;
    final bottom = 10 + MediaQuery.paddingOf(context).bottom;
    final description = toS(cat?['description']);
    final isCategory = widget.kind == ListingKind.category;
    return CustomScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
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
        if (all.isNotEmpty)
          SliverToBoxAdapter(
            child: _InSearch(
              controller: _q,
              hint: title.isEmpty ? tr('ابحث في هذه الصفحة') : tr('ابحث في {0}', [title]),
            ),
          ),
        SliverToBoxAdapter(
          child: FilterBar(
            count: products.length,
            filter: _filter,
            all: all,
            onChanged: () => setState(() {}),
            listMode: listMode,
            onView: ListingView.toggle,
          ),
        ),
        if (products.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: query.isNotEmpty
                ? EmptyState(
                    icon: Icons.search_off_rounded,
                    title: tr('لا توجد نتائج لـ «{0}»', [query]),
                    message: tr('جرّب كلمة ثانية أو امسح البحث.'),
                    action: tr('مسح البحث'),
                    onAction: _q.clear,
                  )
                : EmptyState(
                    icon: Icons.inventory_2_outlined,
                    title: tr('لا توجد منتجات هنا حالياً.'),
                    message: tr('نضيف منتجات جديدة باستمرار، ارجع لنا قريباً.'),
                  ),
          )
        else if (listMode)
          // عرض القائمة: صف لكل منتج (على الآيباد بعرض مريح في الوسط)
          SliverPadding(
            padding: EdgeInsets.fromLTRB(wideSide(context, 760, 10), 10, wideSide(context, 760, 10), bottom),
            sliver: SliverList.separated(
              itemCount: products.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, i) => ProductRow(product: products[i]),
            ),
          )
        else
          SliverPadding(
            padding: EdgeInsets.fromLTRB(10, 10, 10, bottom),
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

/// مربع البحث داخل القسم: كبسولة 44 بنفس روح بحث الرئيسية (عدسة، ✕ للمسح عند وجود نص)
class _InSearch extends StatelessWidget {
  const _InSearch({required this.controller, required this.hint});

  final TextEditingController controller;
  final String hint;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(wideSide(context, 760, 12), 10, wideSide(context, 760, 12), 0),
    child: Container(
      height: 44,
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.dark ? AppColors.border : const Color(0xFFE6E8EB)),
        boxShadow: AppColors.dark
            ? null
            : const [BoxShadow(color: Color(0x0F000000), blurRadius: 10, offset: Offset(0, 3))],
      ),
      child: Row(
        children: [
          const SizedBox(width: 14),
          Icon(Icons.search_rounded, size: 21, color: AppColors.muted),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: controller,
              textInputAction: TextInputAction.search,
              style: TextStyle(fontSize: 14, color: AppColors.text),
              decoration: InputDecoration(
                hintText: hint,
                hintStyle: TextStyle(fontSize: 13.5, color: AppColors.muted),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, v, _) => v.text.isEmpty
                ? const SizedBox(width: 12)
                : IconButton(
                    tooltip: tr('مسح'),
                    visualDensity: VisualDensity.compact,
                    icon: Icon(Icons.close_rounded, size: 19, color: AppColors.muted),
                    onPressed: controller.clear,
                  ),
          ),
        ],
      ),
    ),
  );
}
