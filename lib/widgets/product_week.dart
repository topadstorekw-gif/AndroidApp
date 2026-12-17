import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../screens/product_screen.dart';
import 'common.dart';

/// «منتج الأسبوع» في الرئيسية: منتج يختاره المالك من لوحة التحكم ← التطبيق،
/// بطاقة كبيرة بعدّاد حتى نهاية العرض (/api/home ← product_week {title, note, ends_at, product}).
class ProductWeekCard extends StatefulWidget {
  const ProductWeekCard({super.key, required this.data});

  final Map<String, dynamic> data;

  /// null إذا لا يوجد منتج للأسبوع
  static Widget? maybe(Object? raw) {
    if (raw is! Map || raw['product'] is! Map) return null;
    return ProductWeekCard(data: Map<String, dynamic>.from(raw));
  }

  @override
  State<ProductWeekCard> createState() => _ProductWeekCardState();
}

class _ProductWeekCardState extends State<ProductWeekCard> {
  Timer? _t;
  late final Product _p = Product.fromJson(Map<String, dynamic>.from(widget.data['product'] as Map));
  late final DateTime? _ends = DateTime.tryParse(toS(widget.data['ends_at']));
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    if (_ends != null) {
      _t = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  void _open() => openProduct(context, _p.slug, preview: _p);

  @override
  Widget build(BuildContext context) {
    final left = _ends?.difference(DateTime.now());
    if (left != null && left.isNegative) return const SizedBox.shrink(); // انتهى العرض
    final p = _p;
    final title = toS(widget.data['title']).isEmpty ? tr('منتج الأسبوع') : toS(widget.data['title']);
    final note = toS(widget.data['note']);
    final dark = AppColors.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 0),
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: _open,
        child: AnimatedScale(
          scale: _pressed ? 0.98 : 1,
          duration: const Duration(milliseconds: 120),
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: dark ? const Color(0xFF5A4A1A) : const Color(0xFFFFE08A), width: 1.2),
              boxShadow: AppShadow.soft,
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // الشريط العلوي: العنوان + العدّاد
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: dark
                          ? const [Color(0xFF3A2F10), Color(0xFF2A2412)]
                          : const [Color(0xFFFFF4CC), Color(0xFFFFE9A8)],
                    ),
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
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: dark ? const Color(0xFFFFE08A) : const Color(0xFF131921),
                          ),
                        ),
                      ),
                      if (left != null) _Countdown(left: left),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // الصورة على أبيض حتى في الوضع الليلي
                      SizedBox(
                        width: 128,
                        height: 128,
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
                            if (p.discountPercent > 0)
                              PositionedDirectional(
                                top: 6,
                                start: 6,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFC7253E),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    tr('خصم {0}%', [p.discountPercent]),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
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
                            if (note.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                note,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 12.5, color: AppColors.muted, height: 1.35),
                              ),
                            ],
                            const SizedBox(height: 6),
                            PriceView(price: p.price, old: p.old, size: 20),
                            const SizedBox(height: 10),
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
              ],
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
    final dark = AppColors.dark;
    final fg = dark ? const Color(0xFFFFE08A) : const Color(0xFF131921);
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
          decoration: BoxDecoration(
            color: dark ? const Color(0x33FFE08A) : const Color(0xFF131921),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            time,
            textDirection: TextDirection.ltr,
            style: TextStyle(
              color: dark ? const Color(0xFFFFE08A) : Colors.white,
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
