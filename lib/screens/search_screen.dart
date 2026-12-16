import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/bottom_bar.dart';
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

  @override
  void initState() {
    super.initState();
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
                    autofocus: widget.query == null,
                    textInputAction: TextInputAction.search,
                    onChanged: _onChanged,
                    onSubmitted: _search,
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
                VoiceSearchButton(
                  color: AppColors.icon,
                  onText: (t) {
                    _controller.text = t;
                    _search(t);
                  },
                ),
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _controller,
                  builder: (_, v, _) => v.text.isEmpty
                      ? const SizedBox(width: 4)
                      : IconButton(
                          icon: Icon(Icons.close_rounded, color: AppColors.muted, size: 20),
                          onPressed: () {
                            _controller.clear();
                            _search('');
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
        actions: const [SizedBox(width: 14)],
      ),
      body: _body(),
      bottomNavigationBar: const ShellNavBar(), // الشريط السفلي يبقى ظاهراً (طلب المالك)
    );
  }

  Widget _body() {
    if (_loading && _products.isEmpty) return const SkeletonGrid();
    if (_error != null) return ErrorView(message: _error!, onRetry: () => _search(_controller.text));
    if (_query.isEmpty) {
      return Center(
        child: Text(tr('اكتب اسم المنتج أو العلامة التجارية'), style: TextStyle(color: AppColors.muted)),
      );
    }
    if (_products.isEmpty && _categories.isEmpty) {
      return EmptyState(
        icon: Icons.search_off_rounded,
        title: tr('لا توجد نتائج لـ «{0}»', [_query]),
        message: tr('جرّب كلمة ثانية أو اسم العلامة التجارية.'),
        color: AppColors.link,
      );
    }
    return ListView(
      children: [
        if (_loading) LinearProgressIndicator(color: AppColors.orange, minHeight: 2),
        if (_categories.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in _categories)
                  ActionChip(
                    avatar: const Icon(Icons.category_outlined, size: 18),
                    label: Text(toS(c['name'])),
                    onPressed: () => openListing(context, ListingKind.category, toS(c['slug']), title: toS(c['name'])),
                  ),
              ],
            ),
          ),
        FilterBar(
          count: _filter.apply(_products).length,
          filter: _filter,
          all: _products,
          onChanged: () => setState(() {}),
        ),
        ProductGrid(products: _filter.apply(_products), shrink: true),
      ],
    );
  }
}
