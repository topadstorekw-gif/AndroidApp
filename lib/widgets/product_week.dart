import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../core/touch_feel.dart';
import '../screens/product_screen.dart';
import 'card_designs.dart';
import 'common.dart';
import 'product_week_hero.dart';

/// «منتج الأسبوع» في الرئيسية: منتج أو أكثر يختارها المالك من لوحة التحكم ← التطبيق،
/// بطاقة كبيرة بعدّاد حتى نهاية العرض (/api/home ← product_week {title, note, ends_at, product, products?}).
/// أكثر من منتج: تمرير يمين/يسار داخل البطاقة + زرّا أسهم على الجانبين + نقاط تحت البطاقة.
class ProductWeekCard extends StatefulWidget {
  const ProductWeekCard({super.key, required this.data});

  final Map<String, dynamic> data;

  /// null إذا لا يوجد منتج للأسبوع
  static Widget? maybe(Object? raw) {
    if (raw is! Map || raw['product'] is! Map) return null;
    final data = Map<String, dynamic>.from(raw);
    // الشكل من لوحة التحكم: hero = البطاقة الصفراء؛ غير معروف أو خادم قديم = الشكل الحالي
    return data['style'] == 'hero' ? ProductWeekHero(data: data) : ProductWeekCard(data: data);
  }

  @override
  State<ProductWeekCard> createState() => _ProductWeekCardState();
}

class _ProductWeekCardState extends State<ProductWeekCard> {
  Timer? _t;
  late final List<Product> _items = () {
    final list = [for (final x in toList(widget.data['products'])) Product.fromJson(x)];
    return list.isEmpty ? [Product.fromJson(Map<String, dynamic>.from(widget.data['product'] as Map))] : list;
  }();
  late final DateTime? _ends = DateTime.tryParse(toS(widget.data['ends_at']));
  final _pages = PageController();
  int _index = 0;

  /// الباقي على نهاية العرض: يسمعه العدّاد وحده، حتى لا تنبني البطاقة كلها كل ثانية
  final _left = ValueNotifier<Duration>(Duration.zero);

  bool get _ended => _ends != null && _left.value.isNegative;

  @override
  void initState() {
    super.initState();
    final ends = _ends;
    if (ends == null) return;
    _left.value = ends.difference(DateTime.now());
    if (_ended) return;
    _t = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      final left = ends.difference(DateTime.now());
      if (left.isNegative) {
        t.cancel();
        setState(() => _left.value = left); // انتهى العرض: تختفي البطاقة
        return;
      }
      // تبويب ثاني أو صفحة فوقها: لا يشتغل وهو مخفي، ويرجع للوقت الصحيح لما يظهر
      if (TickerMode.valuesOf(context).enabled && Visibility.of(context)) _left.value = left;
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    _left.dispose();
    _pages.dispose();
    super.dispose();
  }

  void _go(int i) {
    if (i < 0 || i >= _items.length) return;
    HapticFeedback.selectionClick();
    _pages.animateToPage(i, duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    if (_ended) return const SizedBox.shrink(); // انتهى العرض
    final title = toS(widget.data['title']).isEmpty ? tr('منتج الأسبوع') : toS(widget.data['title']);
    final note = toS(widget.data['note']);
    final dark = AppColors.dark;
    final multi = _items.length > 1;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    // ارتفاع ثابت للصفحات (PageView يحتاجه) حسب تكبير الخط
    final sc = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);
    final textH =
        sc.scale(15.5) * 1.35 * 2 +
        (note.isNotEmpty ? 4 + sc.scale(12.5) * 1.35 * 2 : 0) +
        6 +
        sc.scale(20) * 1.45 +
        (_items.any((p) => p.onSale) ? sc.scale(14.4) * 1.5 : 0) + // السعر القديم ينزل لسطر ثانٍ
        10 +
        42 +
        6;
    const image = 128.0;
    final bodyH = 24 + (textH > image ? textH : image) + 2;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 0),
      child: Column(
        children: [
          Container(
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: dark ? const Color(0xFF5A4A1A) : const Color(0xFFF2C200), width: 1.2),
              boxShadow: AppShadow.soft,
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // الشريط العلوي: أصفر زر «تسوّق الآن» + العنوان + العدّاد
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFFFFE14D), Color(0xFFFFD814)],
                    ),
                    border: Border(bottom: BorderSide(color: Color(0xFFF2C200))),
                  ),
                  child: Row(
                    children: [
                      const Text('⭐', style: TextStyle(fontSize: 18)),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Color(0xFF0F1111)),
                        ),
                      ),
                      if (_ends != null)
                        ValueListenableBuilder<Duration>(
                          valueListenable: _left,
                          builder: (_, left, _) => _Countdown(left: left),
                        ),
                    ],
                  ),
                ),
                if (!multi)
                  CalmTap(
                    child: _WeekItem(
                      product: _items.first,
                      note: note,
                      image: image,
                      padding: const EdgeInsets.all(12),
                    ),
                  )
                else
                  MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.3,
                    child: SizedBox(
                      height: bodyH,
                      child: Stack(
                        children: [
                          PageView.builder(
                            controller: _pages,
                            itemCount: _items.length,
                            onPageChanged: (i) => setState(() => _index = i),
                            itemBuilder: (context, i) => CalmTap(
                              child: _WeekItem(
                                product: _items[i],
                                note: note,
                                image: image,
                                // سهم جهة الصورة فوق طرفها، وجهة الكلام مساحة صغيرة فقط
                                padding: const EdgeInsetsDirectional.fromSTEB(12, 12, 36, 12),
                                fill: true,
                              ),
                            ),
                          ),
                          if (multi) ...[
                            // الأسهم: اليسار = التالي بالعربي (الصفحة التالية تأتي من اليسار)
                            Positioned(
                              left: 4,
                              top: 0,
                              bottom: 0,
                              child: Center(
                                child: _Arrow(
                                  icon: Icons.chevron_left_rounded,
                                  enabled: rtl ? _index < _items.length - 1 : _index > 0,
                                  onTap: () => _go(rtl ? _index + 1 : _index - 1),
                                ),
                              ),
                            ),
                            Positioned(
                              right: 4,
                              top: 0,
                              bottom: 0,
                              child: Center(
                                child: _Arrow(
                                  icon: Icons.chevron_right_rounded,
                                  enabled: rtl ? _index > 0 : _index < _items.length - 1,
                                  onTap: () => _go(rtl ? _index - 1 : _index + 1),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (multi)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < _items.length; i++)
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _go(i),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2.5, vertical: 4),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeOutCubic,
                          width: i == _index ? 22 : 7,
                          height: 7,
                          decoration: BoxDecoration(
                            gradient: i == _index
                                ? const LinearGradient(colors: [Color(0xFFFFC107), Color(0xFFFF9900)])
                                : null,
                            color: i == _index ? null : (dark ? const Color(0xFF3A4450) : const Color(0xFFC9CDD2)),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// صفحة منتج واحد داخل البطاقة
class _WeekItem extends StatefulWidget {
  const _WeekItem({
    required this.product,
    required this.note,
    required this.image,
    required this.padding,
    this.fill = false,
  });

  final Product product;

  /// داخل التمرير (ارتفاع ثابت): زر «تسوّق الآن» في الأسفل دائماً فتتساوى الصفحات
  final bool fill;
  final String note;
  final double image;
  final EdgeInsetsGeometry padding;

  @override
  State<_WeekItem> createState() => _WeekItemState();
}

class _WeekItemState extends State<_WeekItem> {
  bool _pressed = false;

  void _open() => openProduct(context, widget.product.slug, preview: widget.product);

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    final dark = AppColors.dark;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: _open,
      child: AnimatedScale(
        scale: _pressed ? 0.98 : 1,
        duration: const Duration(milliseconds: 120),
        child: Padding(
          padding: widget.padding,
          child: Row(
            crossAxisAlignment: widget.fill ? CrossAxisAlignment.stretch : CrossAxisAlignment.start,
            children: [
              // الصورة على أبيض حتى في الوضع الليلي
              Align(
                alignment: AlignmentDirectional.topStart,
                widthFactor: 1,
                heightFactor: 1,
                child: SizedBox(
                  width: widget.image,
                  height: widget.image,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: dark ? Colors.transparent : const Color(0xFFECEEF0)),
                          ),
                          padding: const EdgeInsets.all(8),
                          child: NetImage(p.image),
                        ),
                      ),
                      PositionedDirectional(top: 6, start: 6, child: NewBadge.of(p)),
                      if (p.discountPercent > 0)
                        PositionedDirectional(
                          top: 6,
                          start: 6,
                          child: UnderNew(
                            p,
                            dy: 0,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                              decoration: BoxDecoration(
                                color: const Color(0xFFC7253E),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                tr('خصم {0}%', [p.discountPercent]),
                                style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: widget.fill ? MainAxisSize.max : MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.text,
                        height: 1.35,
                      ),
                    ),
                    if (widget.note.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        widget.note,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12.5, color: AppColors.muted, height: 1.35),
                      ),
                    ],
                    const SizedBox(height: 6),
                    PriceView(price: p.price, old: p.old, size: 20),
                    if (widget.fill) const Spacer() else const SizedBox(height: 10),
                    AmazonButton(
                      label: tr('تسوّق الآن'),
                      trailingIcon: Icons.arrow_forward_rounded,
                      height: 42,
                      onTap: _open,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// زر سهم دائري على جانب البطاقة
class _Arrow extends StatelessWidget {
  const _Arrow({required this.icon, required this.enabled, required this.onTap});

  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.dark;
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 200),
      opacity: enabled ? 1 : 0.35,
      child: Material(
        color: dark ? const Color(0xFF2A323D) : Colors.white,
        shape: CircleBorder(side: BorderSide(color: dark ? const Color(0xFF3A434F) : const Color(0xFFE3E6E6))),
        elevation: enabled ? 2 : 0,
        shadowColor: const Color(0x33000000),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: enabled ? onTap : null,
          child: SizedBox(
            width: 30,
            height: 30,
            // أيقونات chevron تنعكس تلقائياً بالعربي — نثبّتها: الزر الأيسر «‹» والأيمن «›» (للخارج)
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Icon(icon, size: 22, color: dark ? const Color(0xFFE6E8EB) : const Color(0xFF131921)),
            ),
          ),
        ),
      ),
    );
  }
}

/// «ينتهي خلال 3 يوم 04:12:09»
class _Countdown extends StatelessWidget {
  const _Countdown({required this.left});

  final Duration left;

  @override
  Widget build(BuildContext context) {
    const fg = Color(0xFF0F1111);
    String two(int n) => n.toString().padLeft(2, '0');
    final d = left.inDays;
    final time = '${two(left.inHours % 24)}:${two(left.inMinutes % 60)}:${two(left.inSeconds % 60)}';
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.timer_outlined, size: 15, color: fg),
        const SizedBox(width: 4),
        if (d > 0) ...[
          Text(
            tr('{0} يوم', [d]),
            style: TextStyle(color: fg, fontSize: 12.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(width: 5),
        ],
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(color: const Color(0xFF131921), borderRadius: BorderRadius.circular(8)),
          child: Text(
            time,
            textDirection: TextDirection.ltr,
            style: TextStyle(
              color: Colors.white,
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
              height: 1.2,
            ),
          ),
        ),
      ],
    );
  }
}
