import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/bottom_bar.dart';
import '../widgets/brand_cats.dart';
import '../widgets/common.dart';
import '../widgets/device_picker.dart';
import '../widgets/filter_sheet.dart';
import '../widgets/listing_toolbar.dart';
import '../widgets/product_card.dart';
import '../widgets/card_colors.dart';

/// collection = «عرض المزيد» في بطاقة الأقسام بالرئيسية (/h/{section}/{card})، والـ slug = "section/card"
/// all = «كل المنتجات» (/products، 1.0.38): يفتحها «عرض الكل» في أقسام الرئيسية
enum ListingKind { category, brand, deals, collection, all }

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

/// منتج في القائمة مع نص البحث المنظّف (يُحسب مرة واحدة، أول ما يبحث العميل)
class _Item {
  _Item(this.product, [this.more = '']);
  final Product product;

  /// اسم العلامة بالإنجليزي (كل المنتجات فقط)
  final String more;
  late final String text = _norm('${product.nameAr} ${product.nameEn} ${product.brand} $more');

  static final _alef = RegExp('[أإآ]');
  static final _marks = RegExp(r'[\u064B-\u0652\u0640]');
  static final _spaces = RegExp(r'\s+');

  static String _norm(String s) => s
      .toLowerCase()
      .replaceAll(_alef, 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي')
      .replaceAll(_marks, '')
      .replaceAll(_spaces, ' ')
      .trim();
}

class _ListingScreenState extends State<ListingScreen> {
  Map<String, dynamic>? _data;

  /// منتجات الرد وأجهزته: تُحوّل مرة واحدة مع كل تحميل، وليس مع كل حرف في البحث
  List<_Item> _items = const [];
  List<FitDevice> _devices = const []; // فاضية في العلامات والعروض ومع خادم قديم
  String? _error;
  final _filter = ProductFilter();
  int? _sub; // تصفية حسب قسم فرعي (في العلامات والعروض)
  int? _device; // «شنو جهازك؟» (null = الكل)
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
      ListingKind.all => 'catalog',
    };
    try {
      final d = await Api.instance.get(path);
      if (mounted) {
        setState(() {
          _data = d;
          _error = null;
          _items = [for (final p in toList(d['products'])) _Item(Product.fromJson(p), toS(p['brand_en']))];
          _devices = toList(d['devices']).map(FitDevice.fromJson).toList();
          if (!_devices.any((x) => x.id == _device)) _device = null; // الجهاز المختار اختفى بعد التحديث
        });
      }
    } catch (e) {
      if (!mounted) return;
      // سحب للتحديث والمنتجات ظاهرة: تبقى كما هي، والعميل يعرف أنها ما تحدّثت
      if (_data != null) return toast(context, e.toString());
      setState(() => _error = e.toString());
    }
  }

  List<_Item> _shown() => _items
      .where((i) => _sub == null || i.product.subs.contains(_sub))
      .where((i) => _device == null || i.product.devices.contains(_device))
      .toList();

  /// البحث داخل القسم: كل كلمة لازم تكون في الاسم (عربي/إنجليزي) أو العلامة، بدون فرق أ/ا، ة/ه، ى/ي
  List<Product> _search(List<_Item> list) {
    final words = _Item._norm(_q.text).split(' ').where((w) => w.isNotEmpty).toList();
    return [
      for (final i in list)
        if (words.isEmpty || words.every(i.text.contains)) i.product,
    ];
  }

  /// القسم الرئيسي الذي يتبعه هذا القسم (هو نفسه إذا كان رئيسياً)
  static int? _topOf(List<Map<String, dynamic>> tree, int? id) {
    final by = {for (final c in tree) toI(c['id']): c};
    var c = by[id];
    for (var i = 0; c != null && toI(c['depth']) > 0 && i < 20; i++) {
      c = by[toI(c['parent_id'])];
    }
    return c == null ? null : toI(c['id']);
  }

  @override
  Widget build(BuildContext context) {
    final cat = _data?['category'] is Map ? Map<String, dynamic>.from(_data!['category'] as Map) : null;
    final title = widget.kind == ListingKind.all
        ? tr('كل المنتجات')
        : cat != null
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
      // isFirstOf وليس of: الثانية تعيد بناء القائمة كلها عند فتح منتج والرجوع
      // الشريط السفلي يبقى ظاهراً لما تُفتح القائمة فوق التبويبات (وليس في تبويب التخفيضات نفسه — فيه شريط الشاشة الرئيسية)
      bottomNavigationBar: ModalRoute.isFirstOf(context) == false ? const ShellNavBar() : null,
    );
  }

  Widget _body(BuildContext context, Map<String, dynamic>? cat, String title) {
    // «كل المنتجات»: الأقسام الرئيسية في صف، وأقسام المختار الفرعية في صف تحته
    final tree = widget.kind == ListingKind.all ? toList(_data?['children']) : const <Map<String, dynamic>>[];
    final children = (tree.isEmpty ? toList(_data?['children']) : tree.where((c) => toI(c['depth']) == 0))
        .map(Category.fromJson)
        .toList();
    final top = _topOf(tree, _sub);
    final nested = [
      for (final c in tree)
        if (top != null && toI(c['depth']) > 0 && _topOf(tree, toI(c['id'])) == top) Category.fromJson(c),
    ];
    final devices = _devices;
    final items = _shown();
    final all = [for (final i in items) i.product];
    final products = _filter.apply(_search(items));
    final query = _q.text.trim();
    final listMode = ListingView.list.value;
    final bottom = 10 + MediaQuery.paddingOf(context).bottom;
    final description = toS(cat?['description']);
    final isCategory = widget.kind == ListingKind.category;
    return CustomScrollView(
      scrollCacheExtent: const ScrollCacheExtent.pixels(900), // صور البطاقات اللي تحت تتحمل قبل ما توصلها الشاشة
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        if (devices.isNotEmpty)
          SliverToBoxAdapter(
            child: DevicePicker(devices: devices, selected: _device, onSelect: (id) => setState(() => _device = id)),
          ),
        if (description.isNotEmpty)
          SliverToBoxAdapter(
            child: Container(
              color: AppColors.card,
              padding: const EdgeInsets.all(14),
              child: Text(description, style: TextStyle(color: AppColors.muted, height: 1.5)),
            ),
          ),
        // أقسام العلامة: صورة واسم وعدد (1.0.22)
        if (children.isNotEmpty && widget.kind == ListingKind.brand)
          SliverToBoxAdapter(
            child: BrandCats(
              cats: children,
              total: _data?['products'] is List ? (_data!['products'] as List).length : 0,
              selected: _sub,
              onSelect: (id) => setState(() => _sub = id),
            ),
          )
        else if (children.isNotEmpty)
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
                              selected: _sub == c.id || top == c.id,
                              onTap: () => setState(() => _sub = _sub == c.id || top == c.id ? null : c.id),
                            ),
                    ),
                ],
              ),
            ),
          ),
        if (nested.isNotEmpty)
          SliverToBoxAdapter(
            child: Container(
              color: AppColors.card,
              height: 47,
              child: ListView(
                key: ValueKey('nested-$top'),
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 11),
                children: [
                  for (final c in nested)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 8),
                      child: PillChip(
                        label: c.name,
                        count: c.count,
                        selected: _sub == c.id,
                        onTap: () => setState(() => _sub = _sub == c.id ? top : c.id),
                      ),
                    ),
                ],
              ),
            ),
          ),
        // شريط البحث والتصفية والترتيب: شكله من لوحة التحكم (0.11.57)
        SliverToBoxAdapter(
          child: ValueListenableBuilder<int>(
            valueListenable: ToolbarDesigns.style,
            builder: (context, style, _) => ListingToolbar(
              style: style,
              controller: _q,
              hint: title.isEmpty ? tr('ابحث في هذه الصفحة') : tr('ابحث في {0}', [title]),
              count: products.length,
              filter: _filter,
              all: all,
              onChanged: () => setState(() {}),
              listMode: listMode,
              onView: ListingView.toggle,
            ),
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
                : _filter.activeCount > 0 || _sub != null
                // تصفية أو قسم فرعي باقٍ من جهاز سابق: المنتجات موجودة لكنها مخفية (الجهاز المختار يبقى)
                ? EmptyState(
                    icon: Icons.filter_alt_off_outlined,
                    title: tr('لا توجد منتجات بهذه التصفية.'),
                    message: tr('امسح التصفية لتظهر لك المنتجات.'),
                    action: tr('مسح التصفية'),
                    onAction: () => setState(() {
                      _filter.reset();
                      _sub = null;
                    }),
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
              gridDelegate: CardGrid(columns: productColumns(MediaQuery.sizeOf(context).width), products: products),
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
