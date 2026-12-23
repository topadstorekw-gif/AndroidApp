import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import '../core/links.dart';
import '../core/models.dart';
import '../core/theme.dart';
import 'common.dart';
import 'product_styles.dart';
import 'product_views.dart';

/// قسم «منتجات بتبويبات» في الرئيسية (sections[].type = tabs): كبسولات أقسام، والمختار تظهر منتجاته
/// بطريقة العرض من لوحة التحكم (view: carousel | grid | featured | list | spot، وغيرها شبكة) وشكل البطاقات (style، مع المتحرك والشبكة فقط)، وتحتها «عرض كل {القسم}». التبويب المختار يبقى عند النزول والرجوع وعند تحديث الصفحة.
class CategoryTabs extends StatefulWidget {
  const CategoryTabs({super.key, required this.section});

  final Map<String, dynamic> section;

  @override
  State<CategoryTabs> createState() => _CategoryTabsState();
}

class _Tab {
  _Tab(Map<String, dynamic> j)
    : id = toI(j['id']),
      name = toS(j['name']),
      link = toS(j['link']),
      products = toList(j['products']).map(Product.fromJson).toList();

  final int id;
  final String name;
  final String link;
  final List<Product> products;
}

class _CategoryTabsState extends State<CategoryTabs> with AutomaticKeepAliveClientMixin {
  late List<_Tab> _tabs;
  int? _selected;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _read();
  }

  @override
  void didUpdateWidget(CategoryTabs old) {
    super.didUpdateWidget(old);
    if (old.section != widget.section) _read();
  }

  void _read() => _tabs = toList(widget.section['tabs']).map(_Tab.new).where((t) => t.products.isNotEmpty).toList();

  void _pick(BuildContext chip, _Tab t, Duration motion) {
    HapticFeedback.selectionClick();
    setState(() => _selected = t.id);
    // الكبسولة المختارة تنتقل لوسط الشريط فيظهر اللي بعدها (الشريط فقط، بدون تحريك الصفحة)
    final box = chip.findRenderObject();
    if (box != null) Scrollable.maybeOf(chip)?.position.ensureVisible(box, alignment: 0.5, duration: motion);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_tabs.isEmpty) return const SizedBox.shrink();
    final t = _tabs.where((x) => x.id == _selected).firstOrNull ?? _tabs.first;
    final title = toS(widget.section['title']).trim();
    // التبويبات لها خمس طرق عرض فقط (TAB_VIEWS في المتجر)، وغيرها = الشبكة
    final v = toS(widget.section['view']);
    final view = const {'carousel', 'featured', 'list', 'spot'}.contains(v) ? v : 'grid';
    // شكل بطاقات المنتجات (style) مثل أقسام المنتجات: للصف والشبكة فقط، وغير المعروف أو الخادم القديم = العادي
    final style = toS(widget.section['style']);
    final styled = (view == 'carousel' || view == 'grid') && StyledProducts.has(style);
    final panel = psPanel(styled ? style : null);
    final navy = panel.gradient != null; // القسم كله كحلي
    final still = MediaQuery.disableAnimationsOf(context);
    final motion = still ? Duration.zero : const Duration(milliseconds: 240);
    // المفتاح يبدأ كل تبويب من أول منتج (بدون مكان التمرير السابق)
    final products = TweenAnimationBuilder<double>(
      key: ValueKey(t.id),
      tween: Tween(begin: still ? 1 : 0.25, end: 1),
      duration: motion,
      builder: (_, v, child) => Opacity(opacity: v, child: child),
      child: styled
          ? StyledProducts(style: style, grid: view == 'grid', products: t.products)
          : ProductViews(view: view, products: t.products),
    );
    return Container(
      decoration: panel.box,
      margin: const EdgeInsets.only(top: 14),
      padding: EdgeInsets.only(top: title.isEmpty ? 14 : 0, bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title.isNotEmpty) ...[SectionHeader(title: title, color: panel.title), const SizedBox(height: 6)],
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
            child: Row(
              children: [
                for (final (i, x) in _tabs.indexed) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Builder(
                    builder: (chip) => PillChip(
                      label: x.name,
                      selected: identical(x, t),
                      height: 40,
                      onNavy: navy,
                      onTap: () => _pick(chip, x, motion),
                    ),
                  ),
                ],
              ],
            ),
          ),
          // الارتفاع يتغيّر بنعومة بين التبويبات (إلا إذا أوقف العميل الحركة في جهازه)
          if (still)
            products
          else
            AnimatedSize(duration: motion, curve: Curves.easeOutCubic, alignment: Alignment.topCenter, child: products),
          if (t.link.isNotEmpty)
            Center(
              child: Container(
                constraints: const BoxConstraints(maxWidth: 460),
                padding: const EdgeInsets.fromLTRB(12, 2, 12, 0),
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(46),
                    foregroundColor: panel.title ?? AppColors.text,
                    side: BorderSide(color: navy ? const Color(0xFF4A5A6E) : AppColors.border),
                    shape: const StadiumBorder(),
                  ),
                  onPressed: () => openLink(context, t.link),
                  child: Text(
                    tr('عرض كل {0}', [t.name]),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
