import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/cart.dart';
import '../core/discount.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/store_settings.dart';
import '../core/theme.dart';
import 'forms.dart';
import 'keyboard.dart';

/// الآيباد بالعرض: السلة والدفع بعمودين (المنتجات أو الخانات، وبجانبها الملخص والزر).
/// الآيباد بالطول والجوال (ولو بالعرض) كما هما
bool twoColumns(BuildContext context) {
  final s = MediaQuery.sizeOf(context);
  return s.width >= 1000 && s.width > s.height;
}

/// تنبيه «خارج أوقات عمل التوصيل» أعلى السلة وصفحة الدفع (نفس شكل الموقع)
/// يختفي أو يظهر تلقائياً عند بداية/نهاية الفترة إذا بقيت الشاشة مفتوحة
class DeliveryNotice extends StatefulWidget {
  const DeliveryNotice({super.key, required this.data, required this.country, required this.cart, this.onExpired});

  final DeliveryNoticeData? data;
  final String country;
  final bool cart;

  /// انتهت الفترة: إعادة تحميل الإعدادات (لمعرفة الفترة التالية)
  final VoidCallback? onExpired;

  @override
  State<DeliveryNotice> createState() => _DeliveryNoticeState();
}

class _DeliveryNoticeState extends State<DeliveryNotice> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _schedule();
  }

  @override
  void didUpdateWidget(covariant DeliveryNotice old) {
    super.didUpdateWidget(old);
    if (old.data != widget.data) _schedule();
  }

  void _schedule() {
    _timer?.cancel();
    final d = widget.data;
    if (d == null || !d.enabled) return;
    final wait = d.flipAt.difference(DateTime.now());
    if (wait.isNegative) return;
    _timer = Timer(wait + const Duration(seconds: 1), () {
      if (!mounted) return;
      setState(() {});
      widget.onExpired?.call();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    if (d == null || !d.visibleFor(widget.country, cart: widget.cart)) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.warnBg,
        border: Border.all(color: const Color(0xFFF5C26B)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(Icons.schedule, size: 20, color: Color(0xFFC77700)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              d.message,
              style: const TextStyle(color: Color(0xFF7A4A00), fontSize: 14, fontWeight: FontWeight.w600, height: 1.6),
            ),
          ),
        ],
      ),
    );
  }
}

/// خانة كود الخصم (تختفي تماماً إذا أوقفها المدير من لوحة التحكم)
class CouponBox extends StatefulWidget {
  const CouponBox({super.key, required this.discount, this.country, this.phone, this.email});

  final DiscountState discount;
  final String? country;
  final String? Function()? phone;
  final String? Function()? email;

  @override
  State<CouponBox> createState() => _CouponBoxState();
}

class _CouponBoxState extends State<CouponBox> {
  final _ctrl = TextEditingController();
  String? _err;
  bool _busy = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _apply() async {
    hideKeyboard();
    setState(() {
      _busy = true;
      _err = null;
    });
    final e = await widget.discount.applyCode(
      context.read<Cart>(),
      _ctrl.text,
      country: widget.country,
      phone: widget.phone?.call(),
      email: widget.email?.call(),
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _err = e;
      if (e == null) _ctrl.clear();
    });
  }

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: widget.discount, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final d = widget.discount;
    final cart = context.watch<Cart>();
    if (!d.codesEnabled) return const SizedBox.shrink();
    final c = d.coupon;
    final serverErr = cart.coupon.isNotEmpty && c == null ? d.error : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (c != null)
          Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
            decoration: BoxDecoration(
              color: AppColors.successBg,
              border: Border.all(color: const Color(0xFF9FD3C2)),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Icon(Icons.local_offer_outlined, color: AppColors.success, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: tr('تم تطبيق ')),
                        TextSpan(
                          text: toS(c['code']),
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        TextSpan(text: ': ${toS(c['title'])}'),
                        if (toS(c['label']).isNotEmpty && c['label'] != c['title']) TextSpan(text: ' (${c['label']})'),
                      ],
                    ),
                    style: TextStyle(color: AppColors.success, fontWeight: FontWeight.w600, height: 1.4),
                  ),
                ),
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: AppColors.link),
                  onPressed: () => d.removeCode(
                    cart,
                    country: widget.country,
                    phone: widget.phone?.call(),
                    email: widget.email?.call(),
                  ),
                  child: Text(tr('إزالة')),
                ),
              ],
            ),
          )
        else ...[
          FieldLabel(tr('كود الخصم')),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  controller: _ctrl,
                  selectionControls: pageDragControls(_ctrl),
                  textDirection: TextDirection.ltr,
                  textAlign: TextAlign.left,
                  textCapitalization: TextCapitalization.characters,
                  autocorrect: false,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _apply(),
                  style: const TextStyle(fontSize: 16),
                  decoration: siteDecoration(hint: tr('أدخل الكود')),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 48,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(84, 48),
                    backgroundColor: AppColors.dark ? AppColors.accentDark : AppColors.nav,
                    foregroundColor: AppColors.dark ? AppColors.onAccent : Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: _busy ? null : _apply,
                  child: _busy
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white),
                        )
                      : Text(tr('تطبيق')),
                ),
              ),
            ],
          ),
          if ((_err ?? serverErr) != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(_err ?? serverErr!, style: const TextStyle(color: Color(0xFFB12704), fontSize: 12.5)),
                  ),
                  if (_err == null && serverErr != null)
                    TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.link,
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: () => d.removeCode(cart, country: widget.country),
                      child: Text(tr('إزالة')),
                    ),
                ],
              ),
            ),
          if (d.failed && cart.coupon.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    tr('تعذّر التحقق من كود الخصم {0}. أعد المحاولة أو أزل الكود.', [cart.coupon]),
                    style: const TextStyle(color: Color(0xFFB12704), fontSize: 12.5),
                  ),
                  Wrap(
                    children: [
                      for (final (label, onTap) in [
                        (
                          tr('إعادة المحاولة'),
                          () => d.refresh(
                            cart,
                            country: widget.country,
                            phone: widget.phone?.call(),
                            email: widget.email?.call(),
                            now: true,
                            force: true,
                          ),
                        ),
                        (
                          tr('إزالة'),
                          () => unawaited(
                            d.removeCode(
                              cart,
                              country: widget.country,
                              phone: widget.phone?.call(),
                              email: widget.email?.call(),
                            ),
                          ),
                        ),
                      ])
                        TextButton(
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.link,
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: d.loading ? null : onTap,
                          child: Text(label),
                        ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }
}

/// سطر العرض التلقائي (عرض بدون كود) في الملخص
class OfferLine extends StatelessWidget {
  const OfferLine({super.key, required this.discount});
  final DiscountState discount;

  @override
  Widget build(BuildContext context) {
    final o = discount.coupon == null ? discount.offer : null;
    if (o == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Icon(Icons.celebration_outlined, size: 18, color: AppColors.success),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              [
                toS(o['title']),
                if (toS(o['label']).isNotEmpty && o['label'] != o['title']) toS(o['label']),
              ].join(' — '),
              style: TextStyle(color: AppColors.success, fontWeight: FontWeight.w600, fontSize: 13.5),
            ),
          ),
        ],
      ),
    );
  }
}

/// «الحد الأدنى للطلب … أضف منتجات بقيمة …»
class MinOrderNote extends StatelessWidget {
  const MinOrderNote({super.key, required this.min, required this.subtotal});

  final double min;
  final double subtotal;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 10),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.warnBg,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: AppColors.dark ? const Color(0xFF6B5420) : const Color(0xFFF5D38A)),
    ),
    child: Row(
      children: [
        Icon(Icons.info_outline, color: AppColors.warn),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            tr('الحد الأدنى للطلب {0} — أضف منتجات بقيمة {1} لإتمام الطلب.', [kwd(min), kwd(min - subtotal)]),
            style: TextStyle(color: AppColors.text, height: 1.5, fontSize: 13.5),
          ),
        ),
      ],
    ),
  );
}
