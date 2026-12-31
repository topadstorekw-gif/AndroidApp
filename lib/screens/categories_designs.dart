import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/i18n.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import 'listing_screen.dart';

/// أشكال صفحة الأقسام: 0 = الأساسي، 1–6 تصاميم جديدة (كل تصميم فيه الأقسام والعلامات) — يختارها المالك من لوحة التحكم
class CategoryDesigns {
  CategoryDesigns._();

  static final style = ValueNotifier<int>(0);
  static const _key = 'cats_style_v1';

  static Future<void> load() async {
    try {
      style.value = ((await SharedPreferences.getInstance()).getInt(_key) ?? 0).clamp(0, 6);
    } catch (_) {}
  }

  /// من لوحة التحكم ← التطبيق (settings/public.app.cats_style)، ويُحفظ في الجهاز حتى يظهر من أول فتح
  static void set(int v) {
    v = v.clamp(0, 6);
    if (v == style.value) return;
    style.value = v;
    SharedPreferences.getInstance().then((p) => p.setInt(_key, v)).catchError((_) => false);
  }

  /// تكبير الخط من إعدادات الجوال يُحدّ قليلاً حتى لا تطلع الأسماء من البطاقات
  /// [onRefresh]: السحب للتحديث (الشكل 1 في عموده الكبير فقط)
  static Widget build(
    BuildContext context,
    int v,
    List<Category> cats,
    List<Brand> brands, {
    Future<void> Function()? onRefresh,
  }) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1.2,
    child: v == 1
        ? _C1(cats, brands, onRefresh)
        : _pull(onRefresh, switch (v) {
            2 => _C2(cats, brands),
            3 => _C3(cats, brands),
            4 => _C4(cats, brands),
            5 => _C5(cats, brands),
            _ => _C6(cats, brands),
          }),
  );

  static Widget _pull(Future<void> Function()? onRefresh, Widget page) =>
      onRefresh == null ? page : RefreshIndicator(color: AppColors.orange, onRefresh: onRefresh, child: page);

  /// لون خلفية الصفحة لكل تصميم
  static Color background(int v) => switch (v) {
    1 => AppColors.card,
    3 => AppColors.page,
    _ => AppColors.card,
  };
}

const _ink = Color(0xFF0F1111);
const _navy = Color(0xFF131921);
const _amber = Color(0xFFFFC107);
const _mutedC = Color(0xFF62686A);

/// ألوان فاتحة هادئة للأقسام
const _pastels = [
  Color(0xFFFFF3D1),
  Color(0xFFE3F1FF),
  Color(0xFFE4F6EA),
  Color(0xFFFFE6E8),
  Color(0xFFEEE8FF),
  Color(0xFFDDF6F3),
  Color(0xFFFFE9D9),
  Color(0xFFE9EEF5),
];
Color _pastel(int i) => _pastels[i % _pastels.length];

Color _brandColor(Brand b, [Color fallback = const Color(0xFFFF9900)]) {
  final h = b.color.replaceAll('#', '');
  final v = int.tryParse(h.length == 6 ? 'FF$h' : h, radix: 16);
  return v == null ? fallback : Color(v);
}

void _openCat(BuildContext c, Category x) => openListing(c, ListingKind.category, x.slug, title: x.name);
void _openBrand(BuildContext c, Brand b) => openListing(c, ListingKind.brand, b.slug);
String _bName(Brand b) => L.en || b.nameAr.isEmpty ? b.name : b.nameAr;

/// الآيباد/التابلت: عدد الأعمدة يزيد مع العرض حتى تبقى البطاقات بنفس حجمها على الجوال (base أعمدة في عرض phone)
int _fit(double width, int base, double phone) => (width / (phone / base)).floor().clamp(base, base * 3);
double _w(BuildContext c) => MediaQuery.sizeOf(c).width;

/// صورة القسم فوق لون: نضرب بكسلات الصورة باللون حتى تختفي خلفيتها البيضاء وتندمج مع البطاقة.
/// لا تستخدم ColorFiltered هنا: على الآيفون (Impeller) طبقته بلا حدود فيغطي اللون الشاشة كلها.
Widget _tinted(String img, Color bg, {BoxFit fit = BoxFit.contain}) => ClipRect(
  child: NetImage(
    img,
    fit: fit,
    width: double.infinity,
    height: double.infinity,
    color: bg,
    colorBlendMode: BlendMode.multiply,
  ),
);

/// شعار العلامة في مربع بزوايا
Widget _logo(Brand b, double size, {double radius = 14, Color? border}) => Container(
  width: size,
  height: size,
  clipBehavior: Clip.antiAlias,
  decoration: BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: border ?? const Color(0xFFE6E8EB)),
  ),
  child: b.logo.isEmpty
      ? Center(
          child: Text(
            b.name,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: _ink),
          ),
        )
      : NetImage(b.logo, decode: NetImage.logo, fit: BoxFit.cover, width: size, height: size),
);

/// عنوان قسم بخط أصفر (مثل الرئيسية)
class _Head extends StatelessWidget {
  const _Head(this.title, {this.count, this.light = false});
  final String title;
  final String? count;
  final bool light;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      children: [
        Container(
          width: 4,
          height: 20,
          decoration: BoxDecoration(color: _amber, borderRadius: BorderRadius.circular(2)),
        ),
        const SizedBox(width: 8),
        Text(
          title,
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: light ? Colors.white : AppColors.text),
        ),
        const Spacer(),
        if (count != null)
          Text(count!, style: TextStyle(fontSize: 12.5, color: light ? const Color(0xFFB4BCC6) : AppColors.muted)),
      ],
    ),
  );
}

// ═════════════════════════ 1 · القائمة الجانبية: الأقسام عمود على الجنب، والمختار يعرض بطاقته والعلامات
class _C1 extends StatefulWidget {
  const _C1(this.cats, this.brands, this.onRefresh);
  final List<Category> cats;
  final List<Brand> brands;
  final Future<void> Function()? onRefresh;

  @override
  State<_C1> createState() => _C1State();
}

class _C1State extends State<_C1> {
  int _sel = 0;

  static const _shop = TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w700);

  /// عرض زر «تسوق الكل»: الاسم والسهم والحشوة
  static double _buttonWidth(BuildContext context) {
    final t = TextPainter(
      text: TextSpan(text: tr('تسوق الكل'), style: DefaultTextStyle.of(context).style.merge(_shop)),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final w = t.width;
    t.dispose();
    return w.ceilToDouble() + 28 + 4 + 16;
  }

  @override
  Widget build(BuildContext context) {
    final cats = widget.cats;
    if (cats.isEmpty) return CategoryDesigns._pull(widget.onRefresh, ListView());
    if (_sel >= cats.length) _sel = 0;
    final c = cats[_sel];
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Row(
      children: [
        Container(
          width: 98,
          color: AppColors.soft,
          child: ListView.builder(
            padding: EdgeInsets.only(bottom: bottom + 12),
            itemCount: cats.length,
            itemBuilder: (context, i) {
              final on = i == _sel;
              return GestureDetector(
                onTap: () => setState(() => _sel = i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.fromLTRB(6, 12, 6, 12),
                  decoration: BoxDecoration(
                    color: on ? AppColors.card : Colors.transparent,
                    border: BorderDirectional(start: BorderSide(color: on ? _amber : Colors.transparent, width: 4)),
                  ),
                  child: Column(
                    children: [
                      Container(
                        width: 50,
                        height: 50,
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: on ? _pastel(i) : Colors.white,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: _tinted(cats[i].image, on ? _pastel(i) : Colors.white),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        cats[i].name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.25,
                          color: on ? AppColors.text : AppColors.muted,
                          fontWeight: on ? FontWeight.w800 : FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        Expanded(
          child: CategoryDesigns._pull(
            widget.onRefresh,
            ListView(
              padding: EdgeInsets.fromLTRB(12, 12, 12, bottom + 16),
              children: [
                // بطاقة القسم المختار (على الآيباد لا تتمدد أكثر من 620)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 620),
                    child: GestureDetector(
                      onTap: () => _openCat(context, c),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 170),
                        decoration: BoxDecoration(color: _pastel(_sel), borderRadius: BorderRadius.circular(20)),
                        padding: const EdgeInsetsDirectional.fromSTEB(16, 16, 8, 16),
                        child: LayoutBuilder(
                          builder: (context, k) {
                            // جوال صغير: الصورة تضيق حتى يبان «تسوق الكل» كاملاً
                            final pic = (k.maxWidth - _buttonWidth(context)).clamp(48.0, 104.0);
                            return Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        c.name,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: _ink),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        tr('أحدث المنتجات بأفضل الأسعار'),
                                        style: const TextStyle(fontSize: 12, color: _mutedC),
                                      ),
                                      const SizedBox(height: 12),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                        decoration: BoxDecoration(
                                          color: _navy,
                                          borderRadius: BorderRadius.circular(20),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Flexible(
                                              child: Text(
                                                tr('تسوق الكل'),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: _shop,
                                              ),
                                            ),
                                            const SizedBox(width: 4),
                                            const Icon(Icons.arrow_forward_rounded, color: _amber, size: 16),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                SizedBox(width: pic, height: 120, child: _tinted(c.image, _pastel(_sel))),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                if (widget.brands.isNotEmpty) ...[
                  _Head(tr('العلامات التجارية'), count: '${widget.brands.length}'),
                  GridView.count(
                    padding: EdgeInsets.zero,
                    crossAxisCount: _fit(_w(context) - 98, 3, 292),
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 10,
                    childAspectRatio: 0.78,
                    children: [
                      for (final b in widget.brands)
                        GestureDetector(
                          onTap: () => _openBrand(context, b),
                          child: Column(
                            children: [
                              Expanded(
                                child: LayoutBuilder(
                                  builder: (_, k) =>
                                      Center(child: _logo(b, k.maxWidth < k.maxHeight ? k.maxWidth : k.maxHeight)),
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                _bName(b),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ═════════════════════════ 2 · البطاقات الملوّنة: بطاقتان بالسطر بألوان هادئة، والعلامات شبكة: 4 بالسطر وأكثر على الآيباد (1.0.17)
class _C2 extends StatelessWidget {
  const _C2(this.cats, this.brands);
  final List<Category> cats;
  final List<Brand> brands;

  static const _name = TextStyle(fontSize: 15.5, height: 1.3, fontWeight: FontWeight.w800, color: _ink);

  /// ارتفاع اسم القسم (سطر أو سطرين) حتى تبدأ الصورة تحته مباشرة
  static double _nameHeight(BuildContext context, String name, double cardW) {
    final t = TextPainter(
      text: TextSpan(text: name, style: DefaultTextStyle.of(context).style.merge(_name)),
      maxLines: 2,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: math.max(0, cardW - 26));
    final h = t.height;
    t.dispose();
    return h;
  }

  @override
  Widget build(BuildContext context) {
    final cols = _fit(_w(context), 2, 390);
    final cardW = (_w(context) - 28 - 12 * (cols - 1)) / cols;
    return ListView(
      padding: EdgeInsets.fromLTRB(0, 16, 0, 16 + MediaQuery.paddingOf(context).bottom),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: _Head(tr('أقسام المتجر'), count: tr('{0} قسم', [cats.length])),
        ),
        GridView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            // أقصر من قبل (كانت 1.02) حتى تقرب الصورة من الاسم (طلب المالك، 1.0.17)، ومع الخط الكبير تكفي سطرين والسهم
            mainAxisExtent: math.max(cardW / 1.2, 64 + _nameHeight(context, 'س\nس', cardW)),
          ),
          children: [
            for (var i = 0; i < cats.length; i++)
              GestureDetector(
                onTap: () => _openCat(context, cats[i]),
                child: Container(
                  decoration: BoxDecoration(color: _pastel(i), borderRadius: BorderRadius.circular(22)),
                  clipBehavior: Clip.antiAlias,
                  child: LayoutBuilder(
                    builder: (context, k) {
                      final side = math.min(
                        k.maxWidth - 40,
                        k.maxHeight - 13 - _nameHeight(context, cats[i].name, k.maxWidth),
                      );
                      return Stack(
                        children: [
                          PositionedDirectional(
                            end: -8,
                            bottom: -6,
                            width: side,
                            height: side,
                            child: _tinted(cats[i].image, _pastel(i)),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(13),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(cats[i].name, maxLines: 2, overflow: TextOverflow.ellipsis, style: _name),
                                const Spacer(),
                                Container(
                                  width: 32,
                                  height: 32,
                                  decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                                  child: const Icon(Icons.arrow_forward_rounded, size: 17, color: _ink),
                                ),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
          ],
        ),
        if (brands.isNotEmpty) ...[
          const SizedBox(height: 22),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: _Head(tr('العلامات التجارية'), count: tr('{0} علامة', [brands.length])),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: LayoutBuilder(
              builder: (context, k) {
                const gap = 10.0;
                final n = (_w(context) / 98).floor().clamp(4, 12);
                final size = ((k.maxWidth - gap * (n - 1)) / n * 10).floorToDouble() / 10;
                return Wrap(spacing: gap, runSpacing: 14, children: [for (final b in brands) _BrandTile2(b, size)]);
              },
            ),
          ),
        ],
      ],
    );
  }
}

// ═════════════════════════ 3 · القائمة الأنيقة: كل قسم سطر أبيض بصورة ملوّنة وسهم، والعلامات بطاقات بشريط بلونها
class _C3 extends StatelessWidget {
  const _C3(this.cats, this.brands);
  final List<Category> cats;
  final List<Brand> brands;

  @override
  Widget build(BuildContext context) => ListView(
    // الآيباد: بعرض 760 في الوسط
    padding: EdgeInsets.fromLTRB(
      wideSide(context, 760, 14),
      16,
      wideSide(context, 760, 14),
      16 + MediaQuery.paddingOf(context).bottom,
    ),
    children: [
      _Head(tr('أقسام المتجر'), count: tr('{0} قسم', [cats.length])),
      for (var i = 0; i < cats.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Material(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(18),
            shadowColor: const Color(0x22000000),
            elevation: 2,
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => _openCat(context, cats[i]),
              child: Padding(
                padding: const EdgeInsets.all(9),
                child: Row(
                  children: [
                    Container(
                      width: 62,
                      height: 62,
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(color: _pastel(i), borderRadius: BorderRadius.circular(14)),
                      child: _tinted(cats[i].image, _pastel(i)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            cats[i].name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 2),
                          Text(tr('تصفّح المنتجات'), style: TextStyle(fontSize: 12, color: AppColors.muted)),
                        ],
                      ),
                    ),
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF3D1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.arrow_forward_rounded, size: 18, color: Color(0xFFE77600)),
                    ),
                    const SizedBox(width: 4),
                  ],
                ),
              ),
            ),
          ),
        ),
      if (brands.isNotEmpty) ...[
        const SizedBox(height: 14),
        _Head(tr('العلامات التجارية'), count: tr('{0} علامة', [brands.length])),
        GridView.count(
          padding: EdgeInsets.zero,
          crossAxisCount: _fit(_w(context) - 2 * wideSide(context, 760, 14), 3, 362),
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 0.74,
          children: [
            for (final b in brands)
              Material(
                color: AppColors.card,
                borderRadius: BorderRadius.circular(18),
                elevation: 2,
                shadowColor: const Color(0x22000000),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => _openBrand(context, b),
                  child: Column(
                    children: [
                      Container(height: 5, color: _brandColor(b)),
                      const SizedBox(height: 12),
                      _logo(b, 62, radius: 16),
                      const SizedBox(height: 8),
                      Text(
                        _bName(b),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                      ),
                      Text(
                        b.count > 0 ? tr('{0} منتج', [b.count]) : tr('قريباً'),
                        style: TextStyle(fontSize: 11.5, color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    ],
  );
}

// ═════════════════════════ 4 · البنتو: مربعات بأحجام مختلفة (كبير، ونصّين، وطويل مع اثنين)، والعلامات في صندوق كحلي
class _C4 extends StatelessWidget {
  const _C4(this.cats, this.brands);
  final List<Category> cats;
  final List<Brand> brands;

  Widget _tile(BuildContext context, int i, {bool big = false}) {
    final badge = big && i == 0;
    final c = cats[i];
    final bg = _pastel(i);
    return GestureDetector(
      onTap: () => _openCat(context, c),
      child: Container(
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
        clipBehavior: Clip.antiAlias,
        padding: const EdgeInsets.all(12),
        child: big
            ? Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (badge) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(color: _navy, borderRadius: BorderRadius.circular(8)),
                            child: Text(
                              tr('الأكثر طلباً'),
                              style: const TextStyle(color: _amber, fontSize: 11, fontWeight: FontWeight.w800),
                            ),
                          ),
                          const SizedBox(height: 8),
                        ],
                        Flexible(
                          child: Text(
                            c.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 21,
                              height: 1.25,
                              fontWeight: FontWeight.w800,
                              color: _ink,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Text(
                              tr('اكتشف الآن'),
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFFE77600),
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(Icons.arrow_forward_rounded, size: 16, color: Color(0xFFE77600)),
                          ],
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: 150, child: _tinted(c.image, bg)),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    c.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14.5, height: 1.25, fontWeight: FontWeight.w800, color: _ink),
                  ),
                  const SizedBox(height: 4),
                  Expanded(child: _tinted(c.image, bg)),
                ],
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const gap = 10.0;
    final rows = <Widget>[];
    var i = 0;
    var pattern = 0;
    while (i < cats.length) {
      final left = cats.length - i;
      if (pattern % 3 == 0) {
        rows.add(SizedBox(height: 168, child: _tile(context, i, big: true)));
        i += 1;
      } else if (pattern % 3 == 1 || left < 3) {
        final n = left >= 2 ? 2 : 1;
        rows.add(
          SizedBox(
            height: 150,
            child: Row(
              children: [
                for (var k = 0; k < n; k++) ...[
                  if (k > 0) const SizedBox(width: gap),
                  Expanded(child: _tile(context, i + k)),
                ],
              ],
            ),
          ),
        );
        i += n;
      } else {
        rows.add(
          SizedBox(
            height: 260,
            child: Row(
              children: [
                Expanded(child: _tile(context, i)),
                const SizedBox(width: gap),
                Expanded(
                  child: Column(
                    children: [
                      Expanded(child: _tile(context, i + 1)),
                      const SizedBox(height: gap),
                      Expanded(child: _tile(context, i + 2)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
        i += 3;
      }
      rows.add(const SizedBox(height: gap));
      pattern++;
    }
    return ListView(
      // الآيباد: بعرض 760 في الوسط
      padding: EdgeInsets.fromLTRB(
        wideSide(context, 760, 14),
        16,
        wideSide(context, 760, 14),
        16 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        _Head(tr('أقسام المتجر'), count: tr('{0} قسم', [cats.length])),
        ...rows,
        if (brands.isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF232F3E), _navy],
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Head(tr('العلامات التجارية'), count: tr('{0} علامة', [brands.length]), light: true),
                SizedBox(
                  height: 2 * 96 + 10,
                  child: GridView.count(
                    padding: EdgeInsets.zero,
                    scrollDirection: Axis.horizontal,
                    crossAxisCount: 2,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 96 / 76,
                    children: [
                      for (final b in brands)
                        GestureDetector(
                          onTap: () => _openBrand(context, b),
                          child: Column(
                            children: [
                              _logo(b, 64, radius: 16, border: const Color(0x33FFFFFF)),
                              const SizedBox(height: 6),
                              Text(
                                _bName(b),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

// ═════════════════════════ 5 · التبويبات: بحث + زرّين «الأقسام / العلامات» بكبسولة صفراء متحركة
class _C5 extends StatefulWidget {
  const _C5(this.cats, this.brands);
  final List<Category> cats;
  final List<Brand> brands;

  @override
  State<_C5> createState() => _C5State();
}

class _C5State extends State<_C5> {
  int _tab = 0;
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final q = _q.trim().toLowerCase();
    final cats = widget.cats.where((c) => q.isEmpty || c.name.toLowerCase().contains(q)).toList();
    final brands = widget.brands
        .where((b) => q.isEmpty || b.name.toLowerCase().contains(q) || b.nameAr.contains(q))
        .toList();
    return ListView(
      padding: EdgeInsets.fromLTRB(14, 14, 14, 16 + MediaQuery.paddingOf(context).bottom),
      children: [
        // البحث
        Container(
          height: 46,
          decoration: BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(23)),
          child: Row(
            children: [
              const SizedBox(width: 14),
              Icon(Icons.search_rounded, color: AppColors.muted, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  onChanged: (v) => setState(() => _q = v),
                  decoration: InputDecoration(
                    hintText: tr('ابحث عن قسم أو علامة…'),
                    hintStyle: TextStyle(color: AppColors.muted, fontSize: 14.5),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // التبويبان
        Container(
          height: 48,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(color: _navy, borderRadius: BorderRadius.circular(24)),
          child: LayoutBuilder(
            builder: (context, k) => Stack(
              children: [
                AnimatedAlign(
                  duration: const Duration(milliseconds: 280),
                  curve: Curves.easeOutCubic,
                  alignment: _tab == 0 ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
                  child: Container(
                    width: k.maxWidth / 2,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      gradient: const LinearGradient(colors: [Color(0xFFFFE47A), _amber]),
                    ),
                  ),
                ),
                Row(
                  children: [
                    for (final (i, t) in [
                      (0, tr('الأقسام ({0})', [widget.cats.length])),
                      (1, tr('العلامات ({0})', [widget.brands.length])),
                    ])
                      Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => setState(() => _tab = i),
                          child: Center(
                            child: AnimatedDefaultTextStyle(
                              duration: const Duration(milliseconds: 200),
                              style: TextStyle(
                                fontFamily: DefaultTextStyle.of(context).style.fontFamily,
                                color: _tab == i ? _ink : const Color(0xFFD5DBE1),
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                              ),
                              child: Text(t),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          child: _tab == 0
              ? GridView.count(
                  padding: EdgeInsets.zero,
                  key: const ValueKey('c'),
                  crossAxisCount: _fit(_w(context), 3, 390),
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 14,
                  crossAxisSpacing: 10,
                  childAspectRatio: 0.76,
                  children: [
                    for (var i = 0; i < cats.length; i++)
                      GestureDetector(
                        onTap: () => _openCat(context, cats[i]),
                        child: Column(
                          children: [
                            Expanded(
                              child: Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(22),
                                  color: _pastel(widget.cats.indexOf(cats[i])),
                                ),
                                child: _tinted(cats[i].image, _pastel(widget.cats.indexOf(cats[i]))),
                              ),
                            ),
                            const SizedBox(height: 7),
                            Text(
                              cats[i].name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 13, height: 1.25, fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                      ),
                  ],
                )
              : GridView.count(
                  padding: EdgeInsets.zero,
                  key: const ValueKey('b'),
                  crossAxisCount: _fit(_w(context), 2, 390),
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1.5,
                  children: [
                    for (final b in brands)
                      GestureDetector(
                        onTap: () => _openBrand(context, b),
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: _brandColor(b).withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: _brandColor(b).withValues(alpha: 0.35)),
                          ),
                          child: Row(
                            children: [
                              _logo(b, 54, radius: 14),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      _bName(b),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                                    ),
                                    Text(
                                      b.count > 0 ? tr('{0} منتج', [b.count]) : tr('قريباً'),
                                      style: TextStyle(fontSize: 11.5, color: AppColors.muted),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

// ═════════════════════════ 6 · الشرائح: الأقسام كبسولات بصورة صغيرة (سطرين)، والعلامات بانرات عريضة بلون كل علامة
class _C6 extends StatelessWidget {
  const _C6(this.cats, this.brands);
  final List<Category> cats;
  final List<Brand> brands;

  @override
  Widget build(BuildContext context) => ListView(
    // الآيباد: بعرض 760 في الوسط
    padding: EdgeInsets.fromLTRB(
      wideSide(context, 760, 14),
      16,
      wideSide(context, 760, 14),
      16 + MediaQuery.paddingOf(context).bottom,
    ),
    children: [
      _Head(tr('أقسام المتجر'), count: tr('{0} قسم', [cats.length])),
      GridView.count(
        padding: EdgeInsets.zero,
        crossAxisCount: _fit(_w(context) - 2 * wideSide(context, 760, 14), 2, 362),
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 2.75,
        children: [
          for (var i = 0; i < cats.length; i++)
            Material(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(32),
              child: InkWell(
                borderRadius: BorderRadius.circular(32),
                onTap: () => _openCat(context, cats[i]),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(32),
                    border: Border.all(color: AppColors.dark ? AppColors.border : const Color(0xFFE3E6E6)),
                  ),
                  padding: const EdgeInsetsDirectional.fromSTEB(5, 5, 12, 5),
                  child: Row(
                    children: [
                      AspectRatio(
                        aspectRatio: 1,
                        child: Container(
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(color: _pastel(i), shape: BoxShape.circle),
                          child: ClipOval(child: _tinted(cats[i].image, _pastel(i))),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          cats[i].name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13, height: 1.2, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
      if (brands.isNotEmpty) ...[
        const SizedBox(height: 22),
        _Head(tr('العلامات التجارية'), count: tr('{0} علامة', [brands.length])),
        for (final b in brands)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: GestureDetector(
              onTap: () => _openBrand(context, b),
              child: Container(
                height: 82,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  gradient: LinearGradient(
                    begin: AlignmentDirectional.centerStart,
                    end: AlignmentDirectional.centerEnd,
                    colors: [_brandColor(b).withValues(alpha: 0.16), _brandColor(b).withValues(alpha: 0.03)],
                  ),
                  border: Border.all(color: _brandColor(b).withValues(alpha: 0.25)),
                ),
                child: Row(
                  children: [
                    _logo(b, 62, radius: 16),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            b.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.text),
                          ),
                          if (b.nameAr.isNotEmpty && !L.en)
                            Text(
                              b.nameAr,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12, color: AppColors.muted),
                            ),
                        ],
                      ),
                    ),
                    if (b.count > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
                        child: Text(
                          tr('{0} منتج', [b.count]),
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: _ink),
                        ),
                      ),
                    const SizedBox(width: 6),
                    Icon(Icons.arrow_forward_rounded, size: 18, color: _brandColor(b, _ink)),
                  ],
                ),
              ),
            ),
          ),
      ],
    ],
  );
}

/// بطاقة علامة في الشكل 2 (0.11.31، طلب المالك): لون العلامة خفيف جداً كخلفية مع إطار رفيع هادئ وظل بالكاد يُرى،
/// والشعار في مربع أبيض بزوايا داخل البطاقة بمسافة أمان من الأطراف (بدل التدرّج والتوهج الصاخب)
class _BrandTile2 extends StatefulWidget {
  const _BrandTile2(this.brand, this.size);
  final Brand brand;

  /// عرض البطاقة: نفس التصميم (المقاس الأصلي 84) بنسبته مع عرض الخانة
  final double size;

  @override
  State<_BrandTile2> createState() => _BrandTile2State();
}

class _BrandTile2State extends State<_BrandTile2> {
  bool _down = false;

  void _press(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.brand;
    final f = widget.size / 84;
    final dark = AppColors.dark;
    final c = _brandColor(b, const Color(0xFF8A94A6));
    final bg = Color.lerp(AppColors.card, c, dark ? 0.16 : 0.08)!;
    return GestureDetector(
      onTap: () => _openBrand(context, b),
      onTapDown: (_) => _press(true),
      onTapUp: (_) => _press(false),
      onTapCancel: () => _press(false),
      child: AnimatedScale(
        scale: _down ? 0.96 : 1,
        duration: const Duration(milliseconds: 110),
        child: SizedBox(
          width: widget.size,
          child: Column(
            children: [
              Container(
                width: widget.size,
                height: widget.size,
                padding: EdgeInsets.all(11 * f),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(22 * f),
                  border: Border.all(color: c.withValues(alpha: dark ? 0.30 : 0.16)),
                  boxShadow: dark
                      ? null
                      : const [BoxShadow(color: Color(0x0D000000), blurRadius: 8, offset: Offset(0, 3))],
                ),
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: Colors.white, // الشعارات مصممة على أبيض (حتى في الليلي)
                    borderRadius: BorderRadius.circular(15 * f),
                    border: Border.all(color: dark ? const Color(0x00000000) : const Color(0xFFEDEFF1)),
                  ),
                  padding: const EdgeInsets.all(4),
                  alignment: Alignment.center,
                  child: b.logo.isEmpty
                      ? Text(
                          b.name,
                          maxLines: 2,
                          textAlign: TextAlign.center,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 11.5, color: _ink),
                        )
                      : ClipRRect(
                          borderRadius: BorderRadius.circular(11 * f),
                          child: NetImage(
                            b.logo,
                            decode: NetImage.logo,
                            fit: BoxFit.contain,
                            width: double.infinity,
                            height: double.infinity,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _bName(b),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.text),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
