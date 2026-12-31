import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/i18n.dart';
import '../core/local_store.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../core/touch_feel.dart';
import '../widgets/bottom_bar.dart';
import '../widgets/card_designs.dart';
import '../widgets/common.dart';
import '../widgets/filter_sheet.dart';
import '../widgets/listing_toolbar.dart';
import '../widgets/product_card.dart';
import '../widgets/search_suggest.dart';
import '../widgets/voice_search.dart';
import 'listing_screen.dart';
import 'product_screen.dart';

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
  final _focus = FocusNode();
  Timer? _debounce;
  int _seq = 0;
  int _sugSeq = 0;
  bool _loading = false;
  String? _error;
  String _query = '';
  List<Product> _products = [];
  List<Map<String, dynamic>> _categories = [];
  final _filter = ProductFilter();

  /// اقتراحات أثناء الكتابة (قبل الضغط على بحث)، وعمليات البحث الأخيرة
  bool _suggest = false;
  String _sugFor = '';
  List<Product> _sugProducts = [];
  List<Map<String, dynamic>> _sugCategories = [];
  int _sugTotal = 0;

  /// النص اللي ما وصلت اقتراحاته (انقطع الاتصال)، حتى يوقف المؤشر
  String? _sugFailed;
  List<String> _history = [];

  @override
  void initState() {
    super.initState();
    ListingView.load();
    ListingView.list.addListener(_viewChanged);
    SuggestDesigns.style.addListener(_viewChanged);
    SearchHistory.load().then((h) {
      if (mounted) setState(() => _history = h);
    });
    final q = widget.query;
    if (q != null && q.isNotEmpty) {
      _controller.text = q;
      WidgetsBinding.instance.addPostFrameCallback((_) => _submit(q));
    }
  }

  @override
  void dispose() {
    ListingView.list.removeListener(_viewChanged);
    SuggestDesigns.style.removeListener(_viewChanged);
    _debounce?.cancel();
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _viewChanged() {
    if (mounted) setState(() {});
  }

  void _onChanged(String v) {
    _debounce?.cancel();
    setState(() => _suggest = v.trim().isNotEmpty);
    if (v.trim().isEmpty) return;
    _debounce = Timer(const Duration(milliseconds: 250), () => _fetchSuggest(v));
  }

  Future<void> _fetchSuggest(String raw) async {
    final q = raw.trim();
    final my = ++_sugSeq;
    try {
      final r = await Api.instance.get('search', query: {'q': q, 'limit': '6'});
      if (my != _sugSeq || !mounted) return;
      setState(() {
        _sugFailed = null;
        _sugFor = q;
        _sugProducts = toList(r['products']).map(Product.fromJson).toList();
        _sugCategories = toList(r['categories']).take(3).toList();
        _sugTotal = toI(r['total']);
      });
    } catch (_) {
      if (my == _sugSeq && mounted) setState(() => _sugFailed = q);
    }
  }

  void _retrySuggest() {
    setState(() => _sugFailed = null);
    _fetchSuggest(_controller.text);
  }

  /// بحث كامل (زر البحث، البحث الصوتي، أو اختيار اقتراح) ويُحفظ في عمليات البحث الأخيرة
  void _submit(String raw) {
    final q = raw.trim();
    if (q.isEmpty) return;
    _debounce?.cancel();
    if (_controller.text != q) {
      _controller.value = TextEditingValue(
        text: q,
        selection: TextSelection.collapsed(offset: q.length),
      );
    }
    _focus.unfocus();
    setState(() => _suggest = false);
    _remember(q);
    _search(q);
  }

  void _remember(String q) => SearchHistory.add(q).then((h) {
    if (mounted) setState(() => _history = h);
  });

  /// يضع النص في المربع ويكمل الكتابة عليه (سهم ↖ بجانب الاقتراح)
  void _fill(String q) {
    final t = '$q ';
    _controller.value = TextEditingValue(
      text: t,
      selection: TextSelection.collapsed(offset: t.length),
    );
    _focus.requestFocus();
    _onChanged(t);
  }

  void _clear() {
    _debounce?.cancel();
    _controller.clear();
    _focus.requestFocus();
    _search('');
    setState(() => _suggest = false);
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
      final r = await Api.instance.get('search', query: {'q': q, 'limit': '60'});
      if (my != _seq || !mounted) return;
      setState(() {
        if (q != _query) _filter.reset(); // بحث جديد: تصفية البحث السابق لا تخفي نتائجه (الترتيب يبقى)
        _query = q;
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
      extendBody: true, // الشريط السفلي عائم فوق النتائج بدون خلفية (0.11.42)؛ ListView يأخذ مسافته تلقائياً
      // مربع البحث بنفس تصميم الرئيسية: كبسولة بيضاء بظل فوق رأس فاتح متدرّج
      appBar: AppBar(
        titleSpacing: 0,
        toolbarHeight: 66,
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        foregroundColor: AppColors.text,
        systemOverlayStyle: AppColors.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        flexibleSpace: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: AppColors.dark ? [AppColors.card, AppColors.page] : const [Colors.white, Color(0xFFEEF0F2)],
            ),
            boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 10, offset: Offset(0, 3))],
          ),
        ),
        title: Container(
          height: 46,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 12, offset: Offset(0, 4))],
          ),
          child: Material(
            color: AppColors.card,
            shape: StadiumBorder(side: BorderSide(color: AppColors.dark ? AppColors.border : const Color(0xFFE6E8EB))),
            child: Row(
              children: [
                const SizedBox(width: 16),
                Icon(Icons.search_rounded, color: AppColors.muted, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _controller,
                    focusNode: _focus,
                    autofocus: widget.query == null,
                    textInputAction: TextInputAction.search,
                    onChanged: _onChanged,
                    onSubmitted: _submit,
                    style: TextStyle(color: AppColors.text, fontSize: 15),
                    cursorColor: AppColors.orange,
                    decoration: InputDecoration(
                      hintText: tr('ابحث عن منتج، علامة أو قسم'),
                      hintStyle: TextStyle(color: AppColors.muted, fontSize: 15),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ),
                // البحث الصوتي 🎤
                VoiceSearchButton(color: AppColors.icon, onText: _submit),
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _controller,
                  builder: (_, v, _) => v.text.isEmpty
                      ? const SizedBox(width: 4)
                      : IconButton(
                          icon: Icon(Icons.close_rounded, color: AppColors.muted, size: 20),
                          onPressed: _clear,
                        ),
                ),
              ],
            ),
          ),
        ),
        actions: const [SizedBox(width: 14)],
      ),
      // الشريط السفلي يختفي أثناء النزول (0.11.56)
      body: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          NavAutoHide.onScroll(n);
          return false;
        },
        child: Builder(builder: _body),
      ),
      bottomNavigationBar: const ShellNavBar(), // الشريط السفلي يبقى ظاهراً (طلب المالك)
    );
  }

  Widget _body(BuildContext context) {
    final text = _controller.text.trim();
    if (text.isEmpty) return _historyView();
    if (_suggest) return _suggestView(text);
    if (_loading && _products.isEmpty) return const SkeletonGrid();
    if (_error != null) return ErrorView(message: _error!, onRetry: () => _search(_controller.text));
    if (_query.isEmpty) return _historyView();
    if (_products.isEmpty && _categories.isEmpty) {
      return EmptyState(
        icon: Icons.search_off_rounded,
        title: tr('لا توجد نتائج لـ «{0}»', [_query]),
        message: tr('جرّب كلمة ثانية أو اسم العلامة التجارية.'),
        color: AppColors.link,
      );
    }
    final shown = _filter.apply(_products);
    final listMode = ListingView.list.value;
    final side = wideSide(context, 760, 10);
    return CustomScrollView(
      scrollCacheExtent: const ScrollCacheExtent.pixels(900),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        if (_loading) SliverToBoxAdapter(child: LinearProgressIndicator(color: AppColors.orange, minHeight: 2)),
        if (_categories.isNotEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in _categories)
                    ActionChip(
                      avatar: const Icon(Icons.category_outlined, size: 18),
                      label: Text(toS(c['name'])),
                      onPressed: () =>
                          openListing(context, ListingKind.category, toS(c['slug']), title: toS(c['name'])),
                    ),
                ],
              ),
            ),
          ),
        // نفس شكل شريط التصفية/الترتيب/العرض الذي اختاره المالك لصفحات الأقسام (0.11.59)، بدون مربع البحث
        SliverToBoxAdapter(
          child: ValueListenableBuilder<int>(
            valueListenable: ToolbarDesigns.style,
            builder: (context, style, _) => ListingToolbar(
              style: style,
              count: shown.length,
              filter: _filter,
              all: _products,
              onChanged: () => setState(() {}),
              listMode: listMode,
              onView: ListingView.toggle,
            ),
          ),
        ),
        if (shown.isEmpty && _products.isNotEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: EmptyState(
              icon: Icons.filter_alt_off_outlined,
              title: tr('لا توجد منتجات بهذه التصفية.'),
              message: tr('امسح التصفية لتظهر لك المنتجات.'),
              action: tr('مسح التصفية'),
              onAction: () => setState(_filter.reset),
            ),
          )
        else if (listMode)
          SliverPadding(
            padding: EdgeInsets.fromLTRB(side, 10, side, 10 + MediaQuery.paddingOf(context).bottom),
            sliver: SliverList.separated(
              itemCount: shown.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, i) => ProductRow(product: shown[i]),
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
              delegate: SliverChildBuilderDelegate((_, i) => ProductCard(product: shown[i]), childCount: shown.length),
            ),
          ),
      ],
    );
  }

  /// قبل الكتابة: عمليات البحث الأخيرة (حذف واحدة أو مسح الكل)
  Widget _historyView() {
    if (_history.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.manage_search_rounded, size: 46, color: AppColors.muted.withValues(alpha: 0.6)),
              const SizedBox(height: 10),
              Text(
                tr('اكتب اسم المنتج أو العلامة التجارية'),
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.muted),
              ),
            ],
          ),
        ),
      );
    }
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 6, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  tr('عمليات البحث الأخيرة'),
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.text),
                ),
              ),
              TextButton(
                onPressed: () async {
                  final h = await SearchHistory.clear();
                  if (mounted) setState(() => _history = h);
                },
                style: TextButton.styleFrom(foregroundColor: AppColors.link),
                child: Text(tr('مسح الكل')),
              ),
            ],
          ),
        ),
        _Panel(
          children: [
            for (final h in _history)
              _SuggestRow(
                icon: Icons.history_rounded,
                text: h,
                onTap: () => _submit(h),
                trailing: IconButton(
                  tooltip: tr('حذف'),
                  visualDensity: VisualDensity.compact,
                  icon: Icon(Icons.close_rounded, size: 19, color: AppColors.muted),
                  onPressed: () async {
                    final list = await SearchHistory.remove(h);
                    if (mounted) setState(() => _history = list);
                  },
                ),
              ),
          ],
        ),
      ],
    );
  }

  /// أثناء الكتابة: من عمليات البحث السابقة، ثم الأقسام، ثم المنتجات بصورها
  Widget _suggestView(String text) {
    final low = text.toLowerCase();
    final past = _history.where((h) => h.toLowerCase().contains(low) && h.toLowerCase() != low).take(3).toList();
    final fresh = _sugFor.toLowerCase() == low;
    final failed = !fresh && _sugFailed?.toLowerCase() == low;
    final style = SuggestDesigns.style.value;
    if (style > 0) {
      // أشكال الاقتراحات من لوحة التحكم (0.11.60)
      return SearchSuggestions(
        style: style,
        listMode: ListingView.list.value,
        onView: ListingView.toggle,
        d: SuggestData(
          text: text,
          past: past,
          categories: fresh ? _sugCategories : const [],
          products: fresh ? _sugProducts : const [],
          total: fresh ? _sugTotal : 0,
          loading: !fresh && !failed,
          onRetry: failed ? _retrySuggest : null,
          onSubmit: _submit,
          onFill: _fill,
          onCategory: (c) {
            _remember(text);
            openListing(context, ListingKind.category, toS(c['slug']), title: toS(c['name']));
          },
          onProduct: (p) {
            _remember(text);
            openProduct(context, p.slug, preview: p);
          },
        ),
      );
    }
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.only(top: 10, bottom: MediaQuery.paddingOf(context).bottom + 16),
      children: [
        _Panel(
          children: [
            _SuggestRow(icon: Icons.search_rounded, text: text, query: text, onTap: () => _submit(text), strong: true),
            for (final h in past)
              _SuggestRow(
                icon: Icons.history_rounded,
                text: h,
                query: text,
                onTap: () => _submit(h),
                trailing: _FillButton(onTap: () => _fill(h)),
              ),
            if (fresh)
              for (final c in _sugCategories)
                _SuggestRow(
                  icon: Icons.category_outlined,
                  text: toS(c['name']),
                  query: text,
                  sub: tr('قسم'),
                  onTap: () {
                    _remember(text);
                    openListing(context, ListingKind.category, toS(c['slug']), title: toS(c['name']));
                  },
                ),
          ],
        ),
        if (fresh && _sugProducts.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(18, 14, 18, 6),
            child: Text(
              tr('منتجات'),
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.muted),
            ),
          ),
          _Panel(
            children: [
              for (final p in _sugProducts)
                CalmTap(
                  child: _ProductSuggestion(
                    product: p,
                    query: text,
                    onTap: () {
                      _remember(text);
                      openProduct(context, p.slug, preview: p);
                    },
                  ),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: Center(
              child: TextButton.icon(
                onPressed: () => _submit(text),
                style: TextButton.styleFrom(foregroundColor: AppColors.link),
                icon: const Icon(Icons.search_rounded, size: 18),
                label: Text(tr('عرض كل النتائج لـ «{0}»', [text])),
              ),
            ),
          ),
        ],
        if (failed)
          SuggestFailed(onRetry: _retrySuggest)
        else if (!fresh)
          Padding(
            padding: const EdgeInsets.only(top: 18),
            child: Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.muted.withValues(alpha: 0.6)),
              ),
            ),
          ),
      ],
    );
  }
}

/// بطاقة بيضاء بزوايا 16 تجمع صفوف الاقتراحات بفواصل
class _Panel extends StatelessWidget {
  const _Panel({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) rows.add(Divider(height: 1, thickness: 1, indent: 52, color: AppColors.border.withValues(alpha: 0.6)));
      rows.add(children[i]);
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Material(
        color: AppColors.card,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: AppColors.border.withValues(alpha: 0.7)),
        ),
        child: Column(children: rows),
      ),
    );
  }
}

/// النص مع الجزء المطابق للكتابة بخط عريض
Widget _highlight(String text, String query, {double size = 15, Color? color, bool strong = false}) {
  final base = TextStyle(
    fontSize: size,
    color: color ?? AppColors.text,
    fontWeight: strong ? FontWeight.w700 : FontWeight.w400,
  );
  final i = query.isEmpty ? -1 : text.toLowerCase().indexOf(query.toLowerCase());
  if (i < 0 || strong) return Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: base);
  return Text.rich(
    TextSpan(
      style: base,
      children: [
        TextSpan(text: text.substring(0, i)),
        TextSpan(
          text: text.substring(i, i + query.length),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        TextSpan(text: text.substring(i + query.length)),
      ],
    ),
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
  );
}

class _SuggestRow extends StatelessWidget {
  const _SuggestRow({
    required this.icon,
    required this.text,
    required this.onTap,
    this.query = '',
    this.sub,
    this.trailing,
    this.strong = false,
  });

  final IconData icon;
  final String text;
  final String query;
  final String? sub;
  final Widget? trailing;
  final bool strong;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 50),
        child: Padding(
          padding: EdgeInsetsDirectional.only(start: 16, end: trailing == null ? 16 : 4),
          child: Row(
            children: [
              Icon(icon, size: 21, color: strong ? AppColors.link : AppColors.muted),
              const SizedBox(width: 14),
              Expanded(child: _highlight(text, query, strong: strong)),
              if (sub != null)
                Container(
                  margin: const EdgeInsetsDirectional.only(start: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(10)),
                  child: Text(sub!, style: TextStyle(fontSize: 11.5, color: AppColors.muted)),
                ),
              ?trailing,
            ],
          ),
        ),
      ),
    );
  }
}

/// سهم صغير يضع الاقتراح في المربع لإكمال الكتابة عليه
class _FillButton extends StatelessWidget {
  const _FillButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return IconButton(
      tooltip: tr('إكمال'),
      visualDensity: VisualDensity.compact,
      onPressed: onTap,
      icon: Icon(rtl ? Icons.north_east_rounded : Icons.north_west_rounded, size: 19, color: AppColors.muted),
    );
  }
}

class _ProductSuggestion extends StatelessWidget {
  const _ProductSuggestion({required this.product, required this.query, required this.onTap});

  final Product product;
  final String query;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = product;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        child: Row(
          children: [
            Stack(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(7),
                    child: NetImage(p.image, decode: NetImage.card),
                  ),
                ),
                PositionedDirectional(top: 3, start: 3, child: NewBadge.of(p, tight: true)),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _highlight(p.name, query, size: 14),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Flexible(
                        child: PriceView(price: p.price, old: p.old, size: 14),
                      ),
                      if (!p.canBuy) ...[
                        const SizedBox(width: 8),
                        Text(tr('نفدت الكمية'), style: const TextStyle(fontSize: 11.5, color: Color(0xFFB12704))),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
