import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/cart.dart';
import '../core/local_store.dart';
import '../widgets/cart_popup.dart';
import 'product_screen.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import '../widgets/filter_sheet.dart';
import '../widgets/product_card.dart';
import '../widgets/voice_search.dart';
import 'listing_screen.dart';

void openSearch(BuildContext context, {String? query}) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => SearchScreen(query: query)));

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, this.query});

  /// من البحث الصوتي في الرئيسية
  final String? query;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _controller = TextEditingController();
  Timer? _debounce;
  int _seq = 0;
  bool _loading = false;
  String? _error;
  String _query = '';
  List<Product> _products = [];
  List<Map<String, dynamic>> _categories = [];
  final _filter = ProductFilter();

  /// آخر عمليات البحث (محفوظة في الجهاز) والأقسام لاقتراحات ما قبل الكتابة
  List<String> _recent = [];
  List<Category> _cats = [];

  @override
  void initState() {
    super.initState();
    LocalStore.searches().then((v) {
      if (mounted) setState(() => _recent = v);
    });
    Api.instance
        .get('categories')
        .then((r) {
          if (mounted) setState(() => _cats = toList(r['categories']).map(Category.fromJson).toList());
        })
        .catchError((Object _) {});
    final q = widget.query;
    if (q != null && q.isNotEmpty) {
      _controller.text = q;
      WidgetsBinding.instance.addPostFrameCallback((_) => _search(q));
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => _search(v));
  }

  Future<void> _search(String raw) async {
    final q = raw.trim();
    final my = ++_seq;
    if (q.isEmpty) {
      setState(() {
        _query = '';
        _products = [];
        _categories = [];
        _loading = false;
        _error = null;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await Api.instance.get('search', query: {'q': q});
      if (my != _seq || !mounted) return;
      setState(() {
        _query = q;
        if (toList(r['products']).isNotEmpty) {
          LocalStore.addSearch(q);
          _recent = [q, ..._recent.where((e) => e != q)].take(8).toList();
        }
        _products = toList(r['products']).map(Product.fromJson).toList();
        _categories = toList(r['categories']);
        _loading = false;
      });
    } catch (e) {
      if (my != _seq || !mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 60,
        titleSpacing: 0,
        flexibleSpace: const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF131921), Color(0xFF232F3E)],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
        ),
        // خانة بحث أمازون: بيضاء، مايك ومسح، وزر بحث برتقالي في الطرف
        title: Container(
          height: 44,
          margin: const EdgeInsetsDirectional.only(end: 12),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            boxShadow: const [BoxShadow(color: Color(0x66F3A847), spreadRadius: 2)],
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  autofocus: widget.query == null,
                  textInputAction: TextInputAction.search,
                  onChanged: _onChanged,
                  onSubmitted: _search,
                  style: const TextStyle(fontSize: 15.5, color: Color(0xFF0F1111)),
                  cursorColor: const Color(0xFF007185),
                  decoration: InputDecoration(
                    hintText: tr('ابحث عن منتج، علامة أو قسم'),
                    hintStyle: const TextStyle(color: Color(0xFF6F7373), fontSize: 15),
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  ),
                ),
              ),
              if (_controller.text.isNotEmpty)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.cancel, size: 20, color: Color(0xFF8D9096)),
                  onPressed: () {
                    _controller.clear();
                    _search('');
                  },
                ),
              VoiceSearchButton(
                color: const Color(0xFF565959),
                onText: (t) {
                  _controller.text = t;
                  _search(t);
                },
              ),
              GestureDetector(
                onTap: () => _search(_controller.text),
                child: Container(
                  width: 50,
                  height: 44,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFFFEBD69), Color(0xFFF3A847)],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                  ),
                  child: const Icon(Icons.search_rounded, color: Color(0xFF0F1111), size: 26),
                ),
              ),
            ],
          ),
        ),
      ),
      body: _body(),
    );
  }

  /// قبل الكتابة: آخر عمليات البحث + الأقسام (مثل أمازون)
  Widget _suggestions() => ListView(
    children: [
      if (_recent.isNotEmpty)
        Container(
          color: AppColors.card,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                child: Row(
                  children: [
                    Text(tr('عمليات البحث الأخيرة'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    const Spacer(),
                    InkWell(
                      onTap: () {
                        LocalStore.clearSearches();
                        setState(() => _recent = []);
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Text(
                          tr('مسح'),
                          style: TextStyle(fontSize: 13.5, color: AppColors.link, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              for (final r in _recent)
                InkWell(
                  onTap: () {
                    _controller.text = r;
                    _search(r);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    child: Row(
                      children: [
                        Icon(Icons.history_rounded, size: 21, color: AppColors.muted),
                        const SizedBox(width: 14),
                        Expanded(child: Text(r, style: const TextStyle(fontSize: 15))),
                        Icon(Icons.north_west_rounded, size: 18, color: AppColors.muted),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 6),
            ],
          ),
        ),
      if (_cats.isNotEmpty)
        Container(
          color: AppColors.card,
          margin: EdgeInsets.only(top: _recent.isEmpty ? 0 : 10),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr('تسوق حسب القسم'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in _cats)
                    InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () => openListing(context, ListingKind.category, c.slug, title: c.name),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(
                          color: AppColors.soft,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.grid_view_rounded, size: 15, color: Color(0xFFE77600)),
                            const SizedBox(width: 5),
                            Text(c.name, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500)),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
    ],
  );

  Widget _body() {
    if (_loading && _products.isEmpty) return const LoadingView();
    if (_error != null) return ErrorView(message: _error!, onRetry: () => _search(_controller.text));
    if (_query.isEmpty) return _suggestions();
    if (_products.isEmpty && _categories.isEmpty) {
      return Center(
        child: Text(tr('لا توجد نتائج لـ «{0}»', [_query]), style: TextStyle(color: AppColors.muted, fontSize: 15)),
      );
    }
    final list = _filter.apply(_products);
    return ListView(
      children: [
        if (_loading) LinearProgressIndicator(color: AppColors.orange, minHeight: 2),
        Container(
          color: AppColors.card,
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilterBar(count: list.length, filter: _filter, all: _products, onChanged: () => setState(() {})),
              if (_categories.isNotEmpty)
                SizedBox(
                  height: 44,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                    children: [
                      for (final c in _categories)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 8),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(20),
                            onTap: () =>
                                openListing(context, ListingKind.category, toS(c['slug']), title: toS(c['name'])),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Text(
                                toS(c['name']),
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
          child: Text(tr('النتائج'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        ),
        for (final p in list) _ResultRow(product: p),
        const SizedBox(height: 16),
      ],
    );
  }
}

/// نتيجة بحث بأسلوب أمازون: الصورة في جهة والتفاصيل في الجهة الثانية، وزر «أضف إلى السلة»
class _ResultRow extends StatelessWidget {
  const _ResultRow({required this.product});
  final Product product;

  @override
  Widget build(BuildContext context) {
    final p = product;
    return Container(
      margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(8)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openProduct(context, p.slug, preview: p),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                width: 140,
                color: const Color(0xFFF3F4F4),
                padding: const EdgeInsets.all(14),
                child: Stack(
                  children: [
                    Positioned.fill(child: NetImage(p.image)),
                    if (p.onSale)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(
                          color: const Color(0xFFCC0C39),
                          borderRadius: BorderRadius.circular(3),
                        ),
                        child: Text(
                          tr('خصم {0}%', ['${p.discountPercent}']),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            height: 1.4,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 14.5, height: 1.4, fontWeight: FontWeight.w500),
                      ),
                      if (p.ratingCount > 0) ...[
                        const SizedBox(height: 4),
                        Stars(avg: p.ratingAvg ?? 0, count: p.ratingCount, size: 14),
                      ],
                      const SizedBox(height: 6),
                      AmazonPrice(price: p.price, old: p.onSale ? p.old : null, size: 22),
                      const SizedBox(height: 6),
                      Text(
                        p.isPreorder ? tr('حجز مسبق') : (p.inStock ? tr('متوفر') : tr('نفدت الكمية')),
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.3,
                          fontWeight: FontWeight.w600,
                          color: p.isPreorder ? AppColors.warn : (p.inStock ? AppColors.green : AppColors.sale),
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (p.canBuy)
                        SizedBox(
                          height: 36,
                          width: double.infinity,
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 36),
                              padding: EdgeInsets.zero,
                              textStyle: TextStyle(fontFamily: appFont, fontSize: 13.5, fontWeight: FontWeight.w600),
                            ),
                            onPressed: () {
                              if (context.read<Cart>().add(p, 1) > 0) CartPopup.show(context, product: p);
                            },
                            child: Text(tr('أضف إلى السلة')),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
