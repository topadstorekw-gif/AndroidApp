import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/i18n.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../core/touch_feel.dart';
import 'card_designs.dart';
import 'common.dart';

/// شكل اقتراحات البحث أثناء الكتابة (0.11.60)، يختاره المالك من لوحة التحكم ← التطبيق: تحكم وإحصاءات
/// (settings/public.app.suggest_style)، ويُحفظ في الجهاز: 0 الأساسي (0.11.50)، 1 الشرائح والبطاقات، 2 أمازون المرتب، 3 العصري الجريء
class SuggestDesigns {
  SuggestDesigns._();

  static final style = ValueNotifier<int>(0);
  static const _key = 'suggest_style_v1';

  static Future<void> load() async {
    try {
      style.value = ((await SharedPreferences.getInstance()).getInt(_key) ?? 0).clamp(0, 3);
    } catch (_) {}
  }

  static void set(int v) {
    v = v.clamp(0, 3);
    if (v == style.value) return;
    style.value = v;
    SharedPreferences.getInstance().then((p) => p.setInt(_key, v)).catchError((_) => false);
  }
}

/// بيانات الاقتراحات: السطر المكتوب، البحث السابق المطابق، الأقسام، المنتجات (حتى 6) والعدد الكلي
class SuggestData {
  SuggestData({
    required this.text,
    required this.past,
    required this.categories,
    required this.products,
    required this.total,
    required this.onSubmit,
    required this.onFill,
    required this.onCategory,
    required this.onProduct,
    this.loading = false,
    this.onRetry,
  });

  final String text;
  final List<String> past;
  final List<Map<String, dynamic>> categories;
  final List<Product> products;
  final int total;
  final ValueChanged<String> onSubmit;
  final ValueChanged<String> onFill;
  final ValueChanged<Map<String, dynamic>> onCategory;
  final ValueChanged<Product> onProduct;

  /// الاقتراحات لم تصل بعد لهذا النص
  final bool loading;

  /// انقطع الاتصال: سطر صغير بزر إعادة المحاولة مكان المؤشر (null = ما فيه خطأ)
  final VoidCallback? onRetry;
}

class SearchSuggestions extends StatelessWidget {
  const SearchSuggestions({
    super.key,
    required this.style,
    required this.d,
    required this.listMode,
    required this.onView,
  });

  final int style;
  final SuggestData d;
  final bool listMode;
  final VoidCallback onView;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final side = wideSide(context, 820, 12);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.25,
      child: switch (style) {
        2 => _amazon(context, side, bottom),
        3 => _bold(context, side, bottom),
        _ => _chips(context, side, bottom),
      },
    );
  }

  int get _count => d.total > 0 ? d.total : d.products.length;

  // ───────────────────────── 1) الشرائح والبطاقات
  Widget _chips(BuildContext context, double side, double bottom) {
    final dark = AppColors.dark;
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.fromLTRB(side, 14, side, bottom + 20),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _Chip(
              icon: Icons.search_rounded,
              label: tr('ابحث عن «{0}»', [d.text]),
              fg: dark ? const Color(0xFF131921) : Colors.white,
              bg: dark ? const Color(0xFFFFD814) : const Color(0xFF131921),
              onTap: () => d.onSubmit(d.text),
            ),
            for (final h in d.past) _Chip(icon: Icons.history_rounded, label: h, onTap: () => d.onSubmit(h)),
            for (final c in d.categories)
              _Chip(
                icon: Icons.category_outlined,
                label: toS(c['name']),
                tag: tr('قسم'),
                outlined: true,
                onTap: () => d.onCategory(c),
              ),
          ],
        ),
        if (d.loading) const _Loading(),
        if (d.onRetry != null) SuggestFailed(onRetry: d.onRetry!),
        if (d.products.isNotEmpty) ...[
          const SizedBox(height: 18),
          Row(
            children: [
              Container(
                width: 4,
                height: 20,
                decoration: BoxDecoration(color: const Color(0xFFFFC107), borderRadius: BorderRadius.circular(2)),
              ),
              const SizedBox(width: 8),
              Text(
                tr('منتجات مطابقة'),
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.text),
              ),
              const SizedBox(width: 6),
              Text(
                '($_count)',
                style: TextStyle(fontSize: 13, color: AppColors.muted, fontWeight: FontWeight.w600),
              ),
              const Spacer(),
              _PillToggle(list: listMode, onView: onView),
            ],
          ),
          const SizedBox(height: 12),
          if (listMode)
            for (final p in d.products)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _CardShell(
                  onTap: () => d.onProduct(p),
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Row(
                      children: [
                        _ImageBox(p, size: 88, radius: 14),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _Stock(p),
                              const SizedBox(height: 6),
                              _Name(p, d.text, lines: 2),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Expanded(
                                    child: PriceView(price: p.price, old: p.old, size: 15.5),
                                  ),
                                  _AddPill(p, height: 34),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              )
          else
            _Grid(
              children: [
                for (final p in d.products)
                  _CardShell(
                    onTap: () => d.onProduct(p),
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Stack(
                              children: [
                                Positioned.fill(child: _ImageBox(p, radius: 12)),
                                PositionedDirectional(top: 6, start: 6, child: UnderNew(p, child: _Stock(p))),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          _Name(p, d.text, lines: 2, fixed: true),
                          const SizedBox(height: 4),
                          PriceView(price: p.price, old: p.old, size: 15),
                          const SizedBox(height: 8),
                          _AddPill(p, height: 36, wide: true),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          const SizedBox(height: 8),
          _Tap(
            onTap: () => d.onSubmit(d.text),
            child: Container(
              height: 52,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(26),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: dark
                      ? const [Color(0xFF2A3442), Color(0xFF1C2430)]
                      : const [Color(0xFF2A3442), Color(0xFF131921)],
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    tr('عرض كل النتائج ({0})', ['$_count']),
                    style: const TextStyle(color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.arrow_forward_rounded, color: Color(0xFFFFD814), size: 20),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  // ───────────────────────── 2) أمازون المرتب
  Widget _amazon(BuildContext context, double side, double bottom) {
    final rows = <Widget>[
      _Row2(icon: Icons.search_rounded, text: d.text, query: d.text, strong: true, onTap: () => d.onSubmit(d.text)),
      for (final h in d.past)
        _Row2(
          icon: Icons.history_rounded,
          text: h,
          query: d.text,
          onTap: () => d.onSubmit(h),
          onFill: () => d.onFill(h),
        ),
      for (final c in d.categories)
        _Row2(
          icon: Icons.category_outlined,
          text: toS(c['name']),
          query: d.text,
          tag: tr('قسم'),
          onTap: () => d.onCategory(c),
        ),
    ];
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.fromLTRB(side, 12, side, bottom + 20),
      children: [
        _Box(children: rows),
        if (d.loading) const _Loading(),
        if (d.onRetry != null) SuggestFailed(onRetry: d.onRetry!),
        if (d.products.isNotEmpty) ...[
          const SizedBox(height: 16),
          Row(
            children: [
              const SizedBox(width: 4),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: tr('النتائج المقترحة'),
                        style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: AppColors.text),
                      ),
                      TextSpan(
                        text: '  ·  ${tr('{0} منتج', ['$_count'])}',
                        style: TextStyle(fontSize: 12.5, color: AppColors.muted, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ),
              _IconToggle(list: listMode, onView: onView),
            ],
          ),
          const SizedBox(height: 10),
          if (listMode)
            _Box(
              children: [
                for (final p in d.products)
                  CalmTap(
                    child: InkWell(
                      onTap: () => d.onProduct(p),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _ImageBox(p, size: 96, radius: 10, border: true),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _Name(p, d.text, lines: 2, size: 14.5),
                                  if (p.brand.isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(p.brand, style: TextStyle(fontSize: 12, color: AppColors.muted)),
                                  ],
                                  const SizedBox(height: 6),
                                  PriceView(price: p.price, old: p.old, size: 17),
                                  const SizedBox(height: 4),
                                  _StockText(p),
                                  const SizedBox(height: 8),
                                  Align(alignment: AlignmentDirectional.centerEnd, child: _AmazonAdd(p)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            )
          else
            _Grid(
              aspect: 0.56,
              children: [
                for (final p in d.products)
                  _CardShell(
                    radius: 12,
                    onTap: () => d.onProduct(p),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: _ImageBox(p, radius: 8)),
                          const SizedBox(height: 8),
                          _Name(p, d.text, lines: 2, fixed: true, size: 13.5),
                          const SizedBox(height: 4),
                          PriceView(price: p.price, old: p.old, size: 16),
                          const SizedBox(height: 3),
                          _StockText(p),
                          const SizedBox(height: 8),
                          SizedBox(width: double.infinity, child: _AmazonAdd(p)),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          const SizedBox(height: 14),
          AmazonButton(
            label: tr('عرض كل النتائج لـ «{0}»', [d.text]),
            icon: Icons.search_rounded,
            height: 48,
            onTap: () => d.onSubmit(d.text),
          ),
        ],
      ],
    );
  }

  // ───────────────────────── 3) العصري الجريء
  Widget _bold(BuildContext context, double side, double bottom) {
    final dark = AppColors.dark;
    final all = d.products.isNotEmpty; // زر «عرض كل النتائج»
    return Stack(
      children: [
        // مكان الزر العائم محجوز تحت القائمة: لا يغطي أزرار «أضف» في أي مكان من التمرير
        Padding(
          padding: EdgeInsets.only(bottom: all ? bottom + 70 : 0),
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.only(bottom: all ? 14 : bottom + 20),
            children: [
              // شريط اقتراحات سريع بخلفية متدرجة
              Container(
                padding: EdgeInsets.fromLTRB(0, 14, 0, 14),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: dark ? [AppColors.card, AppColors.page] : const [Color(0xFFFFF7D6), Color(0xFFEEF0F2)],
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: side + 4),
                      child: Text(
                        tr('اقتراحات سريعة'),
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.muted,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 40,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: EdgeInsets.symmetric(horizontal: side),
                        children: [
                          _BoldPill(
                            icon: Icons.search_rounded,
                            label: d.text,
                            hot: true,
                            onTap: () => d.onSubmit(d.text),
                          ),
                          for (final h in d.past)
                            _BoldPill(icon: Icons.history_rounded, label: h, onTap: () => d.onSubmit(h)),
                        ],
                      ),
                    ),
                    if (d.categories.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 58,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          padding: EdgeInsets.symmetric(horizontal: side),
                          children: [
                            for (final c in d.categories) _CatCard(name: toS(c['name']), onTap: () => d.onCategory(c)),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (d.loading) const _Loading(),
              if (d.onRetry != null) SuggestFailed(onRetry: d.onRetry!),
              if (d.products.isNotEmpty)
                Padding(
                  padding: EdgeInsets.fromLTRB(side, 14, side, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Text(
                            tr('المنتجات'),
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: AppColors.text),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFD814),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '$_count',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF0F1111),
                              ),
                            ),
                          ),
                          const Spacer(),
                          _LabelToggle(list: listMode, onView: onView),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (listMode)
                        for (final p in d.products)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _CardShell(
                              radius: 18,
                              onTap: () => d.onProduct(p),
                              child: Padding(
                                padding: const EdgeInsets.all(10),
                                child: Row(
                                  children: [
                                    SizedBox(
                                      width: 92,
                                      height: 92,
                                      child: Stack(
                                        children: [
                                          Positioned.fill(child: _ImageBox(p, radius: 14)),
                                          PositionedDirectional(
                                            top: 5,
                                            start: 5,
                                            child: UnderNew(p, dy: 1, child: _StockSolid(p)),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          _Name(p, d.text, lines: 2, size: 14, weight: FontWeight.w700),
                                          const SizedBox(height: 8),
                                          PriceView(price: p.price, old: p.old, size: 16),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    _AddCircle(p, label: true),
                                  ],
                                ),
                              ),
                            ),
                          )
                      else
                        _Grid(
                          aspect: 0.64,
                          children: [
                            for (final p in d.products)
                              _CardShell(
                                radius: 20,
                                onTap: () => d.onProduct(p),
                                child: Padding(
                                  padding: const EdgeInsets.all(8),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: Stack(
                                          clipBehavior: Clip.none,
                                          children: [
                                            Positioned.fill(child: _ImageBox(p, radius: 16)),
                                            PositionedDirectional(
                                              top: 7,
                                              start: 7,
                                              child: UnderNew(p, child: _StockSolid(p)),
                                            ),
                                            PositionedDirectional(
                                              bottom: -16,
                                              end: 6,
                                              child: _AddCircle(p, label: true),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: 18),
                                      _Name(p, d.text, lines: 2, fixed: true, size: 13.5, weight: FontWeight.w700),
                                      const SizedBox(height: 4),
                                      PriceView(price: p.price, old: p.old, size: 16),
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
          ),
        ),
        // زر «عرض كل النتائج» عائم فوق الشريط السفلي
        if (all)
          PositionedDirectional(
            start: side + 30,
            end: side + 30,
            bottom: bottom + 12,
            child: _Tap(
              onTap: () => d.onSubmit(d.text),
              child: Container(
                height: 50,
                decoration: BoxDecoration(
                  color: dark ? const Color(0xFFFFD814) : const Color(0xFF131921),
                  borderRadius: BorderRadius.circular(25),
                  boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 16, offset: Offset(0, 6))],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.manage_search_rounded,
                      size: 21,
                      color: dark ? const Color(0xFF131921) : const Color(0xFFFFD814),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      tr('عرض كل النتائج'),
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: dark ? const Color(0xFF131921) : Colors.white,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: dark ? const Color(0xFF131921) : const Color(0xFFFFD814),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '$_count',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: dark ? Colors.white : const Color(0xFF0F1111),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// ───────────────────────── عناصر مشتركة

class _Tap extends StatefulWidget {
  const _Tap({required this.child, required this.onTap});
  final Widget child;
  final VoidCallback onTap;
  @override
  State<_Tap> createState() => _TapState();
}

class _TapState extends State<_Tap> {
  bool _down = false;
  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTapDown: (_) => setState(() => _down = true),
    onTapCancel: () => setState(() => _down = false),
    onTapUp: (_) => setState(() => _down = false),
    onTap: widget.onTap,
    child: AnimatedScale(scale: _down ? 0.96 : 1, duration: const Duration(milliseconds: 110), child: widget.child),
  );
}

class _Grid extends StatelessWidget {
  const _Grid({required this.children, this.aspect = 0.58});
  final List<Widget> children;
  final double aspect;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final cols = productColumns(c.maxWidth + 24);
      return GridView.count(
        crossAxisCount: cols,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: aspect,
        children: children,
      );
    },
  );
}

class _CardShell extends StatelessWidget {
  const _CardShell({required this.child, required this.onTap, this.radius = 16});
  final Widget child;
  final VoidCallback onTap;
  final double radius;
  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.card,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: BorderSide(color: AppColors.dark ? AppColors.border : const Color(0xFFE6E8EB)),
    ),
    elevation: AppColors.dark ? 0 : 1,
    shadowColor: const Color(0x1A000000),
    child: CalmTap(
      child: InkWell(onTap: onTap, child: child),
    ),
  );
}

class _Box extends StatelessWidget {
  const _Box({required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) {
        rows.add(Divider(height: 1, thickness: 1, color: AppColors.dark ? AppColors.border : const Color(0xFFEEF0F2)));
      }
      rows.add(children[i]);
    }
    return Material(
      color: AppColors.card,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: AppColors.dark ? AppColors.border : const Color(0xFFE3E6E6)),
      ),
      child: Column(children: rows),
    );
  }
}

class _ImageBox extends StatelessWidget {
  const _ImageBox(this.p, {this.size, this.radius = 12, this.border = false});
  final Product p;
  final double? size;
  final double radius;
  final bool border;
  @override
  Widget build(BuildContext context) => Stack(
    fit: size == null ? StackFit.expand : StackFit.loose,
    children: [
      _box(),
      PositionedDirectional(top: 6, start: 6, child: NewBadge.of(p)),
    ],
  );

  Widget _box() => Container(
    width: size,
    height: size,
    padding: const EdgeInsets.all(6),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(radius),
      border: border || !AppColors.dark ? Border.all(color: const Color(0xFFEEF0F2)) : null,
    ),
    child: NetImage(p.image, decode: NetImage.card),
  );
}

class _Name extends StatelessWidget {
  const _Name(this.p, this.q, {this.lines = 2, this.fixed = false, this.size = 13.5, this.weight = FontWeight.w600});
  final Product p;
  final String q;
  final int lines;
  final bool fixed;
  final double size;
  final FontWeight weight;
  @override
  Widget build(BuildContext context) {
    final t = p.name;
    final base = TextStyle(fontSize: size, height: 1.35, fontWeight: weight, color: AppColors.text);
    final i = q.isEmpty ? -1 : t.toLowerCase().indexOf(q.toLowerCase());
    final w = Text.rich(
      i < 0
          ? TextSpan(text: t, style: base)
          : TextSpan(
              style: base,
              children: [
                TextSpan(text: t.substring(0, i)),
                TextSpan(
                  text: t.substring(i, i + q.length),
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    backgroundColor: AppColors.dark ? const Color(0x33FFD814) : const Color(0x4DFFE14D),
                  ),
                ),
                TextSpan(text: t.substring(i + q.length)),
              ],
            ),
      maxLines: lines,
      overflow: TextOverflow.ellipsis,
    );
    if (!fixed) return w;
    final h = size * 1.35 * lines * MediaQuery.textScalerOf(context).scale(1);
    return SizedBox(
      height: h + 1,
      child: Align(alignment: AlignmentDirectional.topStart, child: w),
    );
  }
}

/// حالة المخزون: «متوفر» أخضر أنيق، «حجز مسبق» برتقالي، «نفدت الكمية» رمادي
({String label, Color fg, Color bg, IconData icon}) _stockOf(Product p) {
  final dark = AppColors.dark;
  if (p.inStock) {
    return (
      label: tr('متوفر'),
      fg: dark ? const Color(0xFF6EE7B7) : const Color(0xFF067D62),
      bg: dark ? const Color(0xFF134E3F) : const Color(0xFFE3F6EE),
      icon: Icons.check_circle_rounded,
    );
  }
  if (p.isPreorder) {
    return (
      label: tr('حجز مسبق'),
      fg: dark ? const Color(0xFFFFC58A) : const Color(0xFFB45309),
      bg: dark ? const Color(0xFF4A2E12) : const Color(0xFFFFF1DE),
      icon: Icons.schedule_rounded,
    );
  }
  return (
    label: tr('نفدت الكمية'),
    fg: dark ? const Color(0xFFB8BEC6) : const Color(0xFF6B7280),
    bg: dark ? const Color(0xFF2A313B) : const Color(0xFFF0F1F3),
    icon: Icons.remove_circle_outline_rounded,
  );
}

class _Stock extends StatelessWidget {
  const _Stock(this.p);
  final Product p;
  @override
  Widget build(BuildContext context) {
    final s = _stockOf(p);
    return Container(
      padding: const EdgeInsets.fromLTRB(7, 3, 8, 3),
      decoration: BoxDecoration(color: s.bg, borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: s.fg, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            s.label,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: s.fg, height: 1.2),
          ),
        ],
      ),
    );
  }
}

class _StockText extends StatelessWidget {
  const _StockText(this.p);
  final Product p;
  @override
  Widget build(BuildContext context) {
    final s = _stockOf(p);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(s.icon, size: 14, color: s.fg),
        const SizedBox(width: 4),
        Text(
          p.inStock ? tr('متوفر في المخزون') : s.label,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: s.fg),
        ),
      ],
    );
  }
}

class _StockSolid extends StatelessWidget {
  const _StockSolid(this.p);
  final Product p;
  @override
  Widget build(BuildContext context) {
    final s = _stockOf(p);
    final solid = p.inStock
        ? const Color(0xFF12A150)
        : (p.isPreorder ? const Color(0xFFE77600) : const Color(0xFF6B7280));
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 3, 8, 3),
      decoration: BoxDecoration(
        color: solid,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [BoxShadow(color: Color(0x26000000), blurRadius: 4, offset: Offset(0, 1))],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(s.icon, size: 12, color: Colors.white),
          const SizedBox(width: 3),
          Text(
            s.label,
            style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Colors.white, height: 1.2),
          ),
        ],
      ),
    );
  }
}

void _add(BuildContext context, Product p) {
  if (!p.canBuy) return;
  addFromCard(context, p);
}

/// زر «أضف» أصفر (التصميم 1)
class _AddPill extends StatelessWidget {
  const _AddPill(this.p, {this.height = 34, this.wide = false});
  final Product p;
  final double height;
  final bool wide;
  @override
  Widget build(BuildContext context) {
    final ok = p.canBuy;
    return _Tap(
      onTap: () => _add(context, p),
      child: Container(
        height: height,
        width: wide ? double.infinity : null,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(height / 2),
          gradient: ok
              ? const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFFFE14D), Color(0xFFFFD814)],
                )
              : null,
          color: ok ? null : AppColors.soft,
          border: Border.all(color: ok ? const Color(0xFFF2C200) : AppColors.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              ok ? Icons.add_shopping_cart_rounded : Icons.block_rounded,
              size: 17,
              color: ok ? const Color(0xFF0F1111) : AppColors.muted,
            ),
            const SizedBox(width: 6),
            Text(
              ok
                  ? (p.isPreorder
                        ? tr('احجز')
                        : p.options
                        ? tr('الخيارات')
                        : tr('أضف'))
                  : tr('غير متوفر'),
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: ok ? const Color(0xFF0F1111) : AppColors.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// زر «أضف للسلة» بأسلوب أمازون (التصميم 2)
class _AmazonAdd extends StatelessWidget {
  const _AmazonAdd(this.p);
  final Product p;
  @override
  Widget build(BuildContext context) {
    final ok = p.canBuy;
    return _Tap(
      onTap: () => _add(context, p),
      child: Container(
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: ok ? const Color(0xFFFFD814) : AppColors.soft,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: ok ? const Color(0xFFFCD200) : AppColors.border),
        ),
        child: Text(
          ok
              ? (p.isPreorder
                    ? tr('احجز الآن')
                    : p.options
                    ? tr('عرض الخيارات')
                    : tr('أضف للسلة'))
              : tr('غير متوفر حالياً'),
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: ok ? const Color(0xFF0F1111) : AppColors.muted,
          ),
        ),
      ),
    );
  }
}

/// زر «+» دائري كحلي (التصميم 3)، ومع label = كبسولة «أضف»
class _AddCircle extends StatelessWidget {
  const _AddCircle(this.p, {this.label = false});
  final Product p;
  final bool label;
  @override
  Widget build(BuildContext context) {
    final ok = p.canBuy;
    final dark = AppColors.dark;
    final bg = !ok ? AppColors.soft : (dark ? const Color(0xFFFFD814) : const Color(0xFF131921));
    final fg = !ok ? AppColors.muted : (dark ? const Color(0xFF131921) : Colors.white);
    return _Tap(
      onTap: () => _add(context, p),
      child: Container(
        height: label ? 40 : 38,
        width: label ? null : 38,
        padding: label ? const EdgeInsets.symmetric(horizontal: 14) : null,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: dark ? Colors.transparent : Colors.white, width: label ? 0 : 2),
          boxShadow: ok ? const [BoxShadow(color: Color(0x33000000), blurRadius: 8, offset: Offset(0, 3))] : null,
        ),
        child: label
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.add_rounded, size: 19, color: fg),
                  const SizedBox(width: 3),
                  Text(
                    !ok
                        ? tr('نفدت')
                        : p.options
                        ? tr('الخيارات')
                        : tr('أضف'),
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: fg),
                  ),
                ],
              )
            : Icon(ok ? Icons.add_rounded : Icons.block_rounded, size: 22, color: fg),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.icon,
    required this.label,
    required this.onTap,
    this.fg,
    this.bg,
    this.tag,
    this.outlined = false,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? fg;
  final Color? bg;
  final String? tag;
  final bool outlined;
  @override
  Widget build(BuildContext context) {
    final f = fg ?? AppColors.text;
    return _Tap(
      onTap: onTap,
      child: Container(
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: bg ?? (outlined ? AppColors.card : (AppColors.dark ? AppColors.soft : const Color(0xFFF2F3F5))),
          borderRadius: BorderRadius.circular(19),
          border: outlined ? Border.all(color: AppColors.dark ? AppColors.border : const Color(0xFFDDE1E5)) : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 17, color: fg ?? AppColors.muted),
            const SizedBox(width: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 220),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: f),
              ),
            ),
            if (tag != null) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(color: const Color(0x1A007185), borderRadius: BorderRadius.circular(8)),
                child: Text(
                  tag!,
                  style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: AppColors.link),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Row2 extends StatelessWidget {
  const _Row2({
    required this.icon,
    required this.text,
    required this.query,
    required this.onTap,
    this.strong = false,
    this.tag,
    this.onFill,
  });
  final IconData icon;
  final String text;
  final String query;
  final VoidCallback onTap;
  final bool strong;
  final String? tag;
  final VoidCallback? onFill;
  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final base = TextStyle(fontSize: 15, color: AppColors.text, fontWeight: strong ? FontWeight.w800 : FontWeight.w500);
    final i = strong ? -1 : text.toLowerCase().indexOf(query.toLowerCase());
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        height: 52,
        child: Row(
          children: [
            const SizedBox(width: 12),
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: strong ? const Color(0x1A007185) : (AppColors.dark ? AppColors.soft : const Color(0xFFF2F3F5)),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 18, color: strong ? AppColors.link : AppColors.muted),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text.rich(
                i < 0
                    ? TextSpan(text: text, style: base)
                    : TextSpan(
                        style: base,
                        children: [
                          TextSpan(text: text.substring(0, i)),
                          TextSpan(
                            text: text.substring(i, i + query.length),
                            style: const TextStyle(fontWeight: FontWeight.w900),
                          ),
                          TextSpan(text: text.substring(i + query.length)),
                        ],
                      ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (tag != null)
              Container(
                margin: const EdgeInsetsDirectional.only(end: 12),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(color: const Color(0x1A007185), borderRadius: BorderRadius.circular(8)),
                child: Text(
                  tag!,
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.link),
                ),
              )
            else if (onFill != null)
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: onFill,
                icon: Icon(rtl ? Icons.north_east_rounded : Icons.north_west_rounded, size: 19, color: AppColors.muted),
              )
            else
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 14),
                child: Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.muted),
              ),
          ],
        ),
      ),
    );
  }
}

class _BoldPill extends StatelessWidget {
  const _BoldPill({required this.icon, required this.label, required this.onTap, this.hot = false});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool hot;
  @override
  Widget build(BuildContext context) {
    final dark = AppColors.dark;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: _Tap(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: hot ? const Color(0xFFFFD814) : AppColors.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: hot ? const Color(0xFFF2C200) : (dark ? AppColors.border : const Color(0xFFE6E8EB)),
            ),
            boxShadow: dark ? null : const [BoxShadow(color: Color(0x0F000000), blurRadius: 6, offset: Offset(0, 2))],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 17, color: hot ? const Color(0xFF0F1111) : AppColors.muted),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: hot ? const Color(0xFF0F1111) : AppColors.text,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CatCard extends StatelessWidget {
  const _CatCard({required this.name, required this.onTap});
  final String name;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final dark = AppColors.dark;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: _Tap(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsetsDirectional.fromSTEB(8, 8, 14, 8),
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: dark ? AppColors.border : const Color(0xFFE6E8EB)),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  gradient: const LinearGradient(colors: [Color(0xFF2A3442), Color(0xFF131921)]),
                ),
                child: const Icon(Icons.category_rounded, size: 20, color: Color(0xFFFFD814)),
              ),
              const SizedBox(width: 10),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: AppColors.text),
                  ),
                  Text(tr('تصفح القسم'), style: TextStyle(fontSize: 11, color: AppColors.muted)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// مفتاح شبكة/قائمة: كبسولة بأيقونتين (1)
class _PillToggle extends StatelessWidget {
  const _PillToggle({required this.list, required this.onView});
  final bool list;
  final VoidCallback onView;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(
      color: AppColors.dark ? AppColors.soft : const Color(0xFFE9EBEE),
      borderRadius: BorderRadius.circular(19),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final forList in [false, true])
          GestureDetector(
            onTap: () {
              if (list == forList) return;
              HapticFeedback.selectionClick();
              onView();
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 38,
              height: 32,
              decoration: BoxDecoration(
                color: list == forList ? AppColors.card : Colors.transparent,
                borderRadius: BorderRadius.circular(16),
                boxShadow: list == forList && !AppColors.dark
                    ? const [BoxShadow(color: Color(0x1A000000), blurRadius: 4)]
                    : null,
              ),
              child: Icon(
                forList ? Icons.view_agenda_outlined : Icons.grid_view_rounded,
                size: 17,
                color: list == forList ? AppColors.text : AppColors.muted,
              ),
            ),
          ),
      ],
    ),
  );
}

/// مفتاح شبكة/قائمة: مربعان منفصلان (2)
class _IconToggle extends StatelessWidget {
  const _IconToggle({required this.list, required this.onView});
  final bool list;
  final VoidCallback onView;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final forList in [false, true])
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 6),
          child: GestureDetector(
            onTap: () {
              if (list == forList) return;
              HapticFeedback.selectionClick();
              onView();
            },
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: list == forList ? (AppColors.dark ? AppColors.soft : const Color(0xFFE7F4F6)) : AppColors.card,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: list == forList
                      ? AppColors.link
                      : (AppColors.dark ? AppColors.border : const Color(0xFFDDE1E5)),
                ),
              ),
              child: Icon(
                forList ? Icons.view_agenda_outlined : Icons.grid_view_rounded,
                size: 18,
                color: list == forList ? AppColors.link : AppColors.muted,
              ),
            ),
          ),
        ),
    ],
  );
}

/// مفتاح شبكة/قائمة بالأسماء (3)
class _LabelToggle extends StatelessWidget {
  const _LabelToggle({required this.list, required this.onView});
  final bool list;
  final VoidCallback onView;
  @override
  Widget build(BuildContext context) {
    final dark = AppColors.dark;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: dark ? AppColors.border : const Color(0xFFE6E8EB)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final forList in [false, true])
            GestureDetector(
              onTap: () {
                if (list == forList) return;
                HapticFeedback.selectionClick();
                onView();
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                height: 32,
                padding: const EdgeInsets.symmetric(horizontal: 11),
                decoration: BoxDecoration(
                  color: list == forList
                      ? (dark ? const Color(0xFFFFD814) : const Color(0xFF131921))
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Icon(
                      forList ? Icons.view_agenda_outlined : Icons.grid_view_rounded,
                      size: 15,
                      color: list == forList ? (dark ? const Color(0xFF131921) : Colors.white) : AppColors.muted,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      forList ? tr('قائمة') : tr('شبكة'),
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: list == forList ? (dark ? const Color(0xFF131921) : Colors.white) : AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// الاقتراحات ما وصلت (انقطع الاتصال): كلام صغير وزر، وصف «ابحث عن» والبحث السابق يبقون فوقه
class SuggestFailed extends StatelessWidget {
  const SuggestFailed({super.key, required this.onRetry});
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
    child: Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(tr('ما قدرنا نحمّل الاقتراحات.'), style: TextStyle(fontSize: 13, color: AppColors.muted)),
        TextButton(
          onPressed: onRetry,
          style: TextButton.styleFrom(foregroundColor: AppColors.link),
          child: Text(tr('إعادة المحاولة'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
        ),
      ],
    ),
  );
}

class _Loading extends StatelessWidget {
  const _Loading();
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 18),
    child: Center(
      child: SizedBox(
        width: 20,
        height: 20,
        child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.muted.withValues(alpha: 0.6)),
      ),
    ),
  );
}
