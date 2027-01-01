import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import '../core/links.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../core/touch_feel.dart';
import '../screens/listing_screen.dart';
import 'common.dart';

/// «مربعات صغيرة» (strip-box، 1.0.38): أقسام الرئيسية في بطاقات مربعة بعدد الصفوف المختار من لوحة التحكم.
/// متحرك: تُسحب يمين ويسار وتحتها نقاط. ثابت: ما زاد عن الصفوف يوصله العميل من «عرض الكل».
/// نفس الموقع (matjari: ‏HomeSectionController::boxLay وhome.js و.cst-strip-box): أي تغيير في الاثنين.
class CategorySquares extends StatefulWidget {
  const CategorySquares({
    super.key,
    required this.items,
    required this.full,
    required this.rows,
    required this.grid,
    this.pad = 12,
  });

  final List<Map<String, dynamic>> items;

  /// عرض القسم (من LayoutBuilder)
  final double full;
  final int rows;
  final bool grid;

  /// بُعد البطاقات عن طرف القسم: 14 داخل الصندوق
  final double pad;

  /// أعمدة الثابت: 3 للجوال الصغير، 4، 6 للجوال بالعرض، 8 للآيباد، 11 (تقل حتى تمتلئ الصفوف)
  static int fixedCols(double full, int columns) => switch (full) {
    < 360 => 3,
    < 600 => 4,
    < 768 => 6,
    < 1100 => columns.clamp(6, 8),
    _ => columns.clamp(8, 11),
  };

  /// كم بطاقة تظهر في المتحرك: الكسر = طرف البطاقة التالية، فيعرف العميل أن الصف يُسحب
  static double swipeCols(double full, int columns) => switch (full) {
    < 360 => columns.toDouble().clamp(3, 3.3),
    < 600 => columns.toDouble().clamp(3, 3.45),
    < 768 => columns.toDouble().clamp(5, 6.4),
    < 1100 => columns.toDouble().clamp(6, 8.4),
    _ => columns.toDouble().clamp(8, 11.5),
  };

  @override
  State<CategorySquares> createState() => _CategorySquaresState();
}

class _CategorySquaresState extends State<CategorySquares> {
  /// مكان السحب من 0 إلى 1 (للنقاط فقط، بدون إعادة بناء البطاقات)
  final _at = ValueNotifier<double>(0);

  @override
  void dispose() {
    _at.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final full = widget.full, items = widget.items, grid = widget.grid;
    final rows = widget.rows > 0 ? widget.rows : (grid ? 0 : 2);
    final columns = rows == 0 ? items.length : (items.length / rows).ceil();
    final big = full >= 600;
    final gap = big ? 10.0 : 7.0;
    final inner = full - widget.pad * 2;
    final n = CategorySquares.fixedCols(full, columns);
    final m = CategorySquares.swipeCols(full, columns);
    final w = grid ? (inner - gap * (n - 1)) / n : (inner - gap * (m.ceil() - 1)) / m;
    final text = DefaultTextStyle.of(context).style.merge(
      TextStyle(
        fontSize: full >= 1100 ? 13 : (big ? 12 : (full < 360 ? 11 : 11.5)),
        height: 1.25,
        fontWeight: FontWeight.w600,
        color: AppColors.text,
      ),
    );
    // البطاقة مربعة، وتطول فقط مع الخط المكبّر حتى تبقى الصورة واضحة
    final pv = big ? 8.0 : 6.0, ph = big ? 5.0 : 4.0;
    final line = TextPainter(
      text: TextSpan(text: 'سم', style: text),
      textDirection: TextDirection.rtl,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final h = math.max(w, pv * 2 + 4 + 2 + line.height * 2 + w * 0.36).ceilToDouble();
    line.dispose();

    Widget card(int i) => SizedBox(
      width: w,
      height: h,
      child: _Square(
        item: items[i],
        text: text,
        pad: EdgeInsets.symmetric(horizontal: ph, vertical: pv),
      ),
    );

    if (grid) {
      final shown = rows == 0 ? items.length : math.min(items.length, rows * n);
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: widget.pad),
        child: Wrap(
          spacing: gap - 0.01, // حتى لا ينزل آخر عمود لسطر جديد من كسور القسمة
          runSpacing: gap,
          children: [for (var i = 0; i < shown; i++) card(i)],
        ),
      );
    }
    final content = columns * w + (columns - 1) * gap + widget.pad * 2;
    final pages = content > full + 4 ? math.max(2, (content / full - 0.15).ceil()) : 0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: h * rows + gap * (rows - 1),
          child: NotificationListener<ScrollUpdateNotification>(
            onNotification: (s) {
              final max = s.metrics.maxScrollExtent;
              if (s.metrics.axis == Axis.horizontal) _at.value = max > 0 ? (s.metrics.pixels / max).clamp(0, 1) : 0;
              return false;
            },
            child: ListView.separated(
              key: ValueKey('squares-$w-$rows'), // تغيّر العرض = مكان البطاقات من جديد
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(horizontal: widget.pad),
              physics: const BouncingScrollPhysics(), // سحب حر مثل باقي أشكال الشريط
              itemCount: columns,
              separatorBuilder: (_, _) => SizedBox(width: gap),
              itemBuilder: (_, c) => Column(
                children: [
                  for (var r = 0; r < rows; r++) ...[
                    if (r > 0) SizedBox(height: gap),
                    if (c * rows + r < items.length) card(c * rows + r),
                  ],
                ],
              ),
            ),
          ),
        ),
        if (pages > 0)
          ValueListenableBuilder<double>(
            valueListenable: _at,
            builder: (_, at, _) => SquaresDots(count: pages, index: (at * (pages - 1)).round()),
          ),
      ],
    );
  }
}

/// العنوان و«عرض الكل» (يفتح كل المنتجات)
class SquaresHeader extends StatelessWidget {
  const SquaresHeader({super.key, required this.title, this.bar = false});

  final String title;

  /// الصندوق «عنوان في شريط»: كحلي والكلام أبيض
  final bool bar;

  @override
  Widget build(BuildContext context) {
    final more = bar ? Colors.white : (AppColors.dark ? const Color(0xFFA5AEB8) : const Color(0xFF565F68));
    return Container(
      color: bar ? (AppColors.dark ? const Color(0xFF2A3A4E) : const Color(0xFF232F3E)) : null,
      margin: EdgeInsets.only(bottom: bar ? 14 : 7),
      padding: EdgeInsetsDirectional.fromSTEB(14, bar ? 2 : 8, 3, bar ? 2 : 0),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                height: 1.4,
                color: bar ? Colors.white : null,
              ),
            ),
          ),
          InkWell(
            borderRadius: BorderRadius.circular(99),
            onTap: () => openListing(context, ListingKind.all, '', title: tr('كل المنتجات')),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(tr('عرض الكل'), style: TextStyle(fontSize: 13.5, height: 1.3, color: more)),
                  Icon(Icons.chevron_right, size: 22, color: more), // تنعكس مع اتجاه اللغة
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// النقاط تحت الصفوف: المختارة صفراء أعرض
class SquaresDots extends StatelessWidget {
  const SquaresDots({super.key, required this.count, required this.index});

  final int count;
  final int index;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < count; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              margin: const EdgeInsets.symmetric(horizontal: 2.5),
              width: i == index ? 20 : 6,
              height: 6,
              decoration: BoxDecoration(
                color: i == index
                    ? const Color(0xFFFADB3F)
                    : (AppColors.dark ? const Color(0xFF47515C) : const Color(0xFFCBD1D7)),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
        ],
      ),
    ),
  );
}

class _Square extends StatelessWidget {
  const _Square({required this.item, required this.text, required this.pad});

  final Map<String, dynamic> item;
  final TextStyle text;
  final EdgeInsets pad;

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.dark;
    final img = toS(item['thumb']).isNotEmpty ? toS(item['thumb']) : toS(item['image']);
    final name = toS(item['name']).trim();
    return CalmTap(
      child: Semantics(
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => openLink(context, toS(item['link'])),
          child: Container(
            padding: pad,
            decoration: BoxDecoration(
              color: dark ? const Color(0xFF1D2229) : Colors.white,
              border: Border.all(color: dark ? const Color(0xFF2D343D) : const Color(0xFFE3E7EB)),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  // في الليلي الصورة على أبيض، لأن خلفية صور الأقسام بيضاء
                  child: Container(
                    padding: const EdgeInsets.all(4), // نفس المتجر: فراغ حول الصورة حتى لا تلصق بالاسم والإطار
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(7)),
                    clipBehavior: Clip.antiAlias,
                    child: img.isEmpty
                        ? Center(
                            child: FittedBox(
                              child: Text(
                                name.isEmpty ? '' : name.characters.first,
                                style: const TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF5B6470),
                                ),
                              ),
                            ),
                          )
                        : NetImage(img, decode: NetImage.logo),
                  ),
                ),
                const SizedBox(height: 4),
                Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: text),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
