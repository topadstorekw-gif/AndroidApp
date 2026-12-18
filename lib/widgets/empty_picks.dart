import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import 'common.dart';
import 'product_card.dart';

/// صفحة فارغة (السلة / المفضلة) وتحت رسالتها «الأكثر مبيعاً» يضيف منها العميل مباشرة (0.11.56).
/// المنتجات من `GET recommend` (الأكثر مبيعاً في المتجر، نفس «قد يعجبك أيضاً» في سلة الموقع)،
/// محفوظة 10 دقائق. لو ما وصلت (لا يوجد اتصال/خطأ) تبقى الصفحة الفارغة كما كانت.
class EmptyWithBestSellers extends StatefulWidget {
  const EmptyWithBestSellers({super.key, required this.empty});

  final EmptyState empty;

  @override
  State<EmptyWithBestSellers> createState() => _EmptyWithBestSellersState();
}

class _EmptyWithBestSellersState extends State<EmptyWithBestSellers> {
  static List<Product>? _cache;
  static DateTime? _at;

  List<Product>? _items;

  @override
  void initState() {
    super.initState();
    final fresh = _at != null && DateTime.now().difference(_at!) < const Duration(minutes: 10);
    if (fresh) _items = _cache;
    if (!fresh) _load();
  }

  Future<void> _load() async {
    try {
      final d = await Api.instance.get('recommend', query: {'limit': '6'});
      final list = toList(d['products']).map(Product.fromJson).where((p) => p.slug.isNotEmpty).toList();
      _cache = list;
      _at = DateTime.now();
      if (mounted) setState(() => _items = list);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    if (items == null || items.isEmpty) return widget.empty;
    final w = MediaQuery.sizeOf(context).width;
    return CustomScrollView(
      scrollCacheExtent: const ScrollCacheExtent.pixels(900),
      slivers: [
        SliverToBoxAdapter(child: widget.empty.compact()),
        SliverToBoxAdapter(child: SectionHeader(title: tr('الأكثر مبيعاً'))),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(10, 6, 10, 16 + MediaQuery.paddingOf(context).bottom),
          sliver: SliverGrid(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: productColumns(w),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 0.66,
            ),
            delegate: SliverChildBuilderDelegate((_, i) => ProductCard(product: items[i]), childCount: items.length),
          ),
        ),
      ],
    );
  }
}
