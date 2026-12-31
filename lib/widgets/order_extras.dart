import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/api.dart';
import '../core/cart.dart';
import '../core/i18n.dart';
import '../core/links.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../screens/cart_screen.dart';
import 'account_designs.dart';
import 'common.dart';
import 'forms.dart';
import 'keyboard.dart';

/// رقم الطلب ومفتاحه من رابط الطلب (/order?n=…&k=… أو رابط الفاتورة)
({String n, String k})? orderKeys(String? url) {
  final u = toS(url);
  if (u.isEmpty) return null;
  final uri = Uri.tryParse(u.startsWith('http') ? u : 'https://x/${u.replaceFirst(RegExp(r'^/+'), '')}');
  final n = uri?.queryParameters['n'] ?? '';
  final k = uri?.queryParameters['k'] ?? '';
  return n.isEmpty || k.isEmpty ? null : (n: n, k: k);
}

/// فتح تفاصيل طلب برابطه الخاص. الرابط يعمل 24 ساعة فقط؛ بعدها نطلب الجوال أو البريد المستخدم في الطلب
/// (POST track-order/lookup يمنح هذا الجهاز إذناً لمدة 12 ساعة) ثم نعيد المحاولة.
/// يرجع الطلب أو null إذا ألغى العميل.
Future<Map<String, dynamic>?> fetchOrderView(BuildContext context, String n, String k) async {
  try {
    final r = await Api.instance.get('orders/view', query: {'n': n, 'k': k});
    return Map<String, dynamic>.from(r['order'] as Map);
  } on ApiException catch (e) {
    if (e.code != 'order_link_expired' || !context.mounted) rethrow;
    final ok = AccountDesigns.on
        ? await acSheet<bool>(context, (_) => _VerifySheet(number: n, message: e.message))
        : await showModalBottomSheet<bool>(
            context: context,
            isScrollControlled: true,
            backgroundColor: AppColors.card,
            shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
            builder: (_) => TapToHideKeyboard(
              child: _VerifySheet(number: n, message: e.message),
            ),
          );
    if (ok != true) return null;
    final r = await Api.instance.get('orders/view', query: {'n': n, 'k': k});
    return Map<String, dynamic>.from(r['order'] as Map);
  }
}

class _VerifySheet extends StatefulWidget {
  const _VerifySheet({required this.number, required this.message});
  final String number;
  final String message;

  @override
  State<_VerifySheet> createState() => _VerifySheetState();
}

class _VerifySheetState extends State<_VerifySheet> {
  final _contact = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _contact.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Api.instance.post('track-order/lookup', {'order': widget.number, 'contact': _contact.text.trim()});
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AcScope.on(context) ? _designed() : _classic(context);

  Widget _designed() => AcSheetBody(
    children: [
      tx(orderNo(widget.number), size: 18, w: w7),
      const SizedBox(height: 4),
      txm(widget.message),
      const SizedBox(height: 14),
      FormMessage(_error),
      AppField(
        controller: _contact,
        label: tr('الجوال أو البريد المستخدم في الطلب'),
        hint: tr('9xxxxxxx أو name@email.com'),
        keyboard: TextInputType.emailAddress,
        ltr: true,
      ),
      BusyButton(label: tr('عرض الطلب'), busy: _busy, onPressed: _submit),
    ],
  );

  Widget _classic(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(18, 18, 18, 18 + MediaQuery.viewInsetsOf(context).bottom),
    child: SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.lock_outline, color: AppColors.nav),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  tr('الطلب {0}', [widget.number]),
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(widget.message, style: TextStyle(color: AppColors.muted, height: 1.5)),
          const SizedBox(height: 14),
          FormMessage(_error),
          AppField(
            controller: _contact,
            label: tr('الجوال أو البريد المستخدم في الطلب'),
            hint: tr('9xxxxxxx أو name@email.com'),
            keyboard: TextInputType.emailAddress,
            ltr: true,
          ),
          const SizedBox(height: 14),
          BusyButton(label: tr('عرض الطلب'), busy: _busy, onPressed: _submit),
        ],
      ),
    ),
  );
}

/// تحميل الفاتورة داخل التطبيق (بنفس الجلسة) ثم نافذة المشاركة/الحفظ. [context] للزر نفسه (مكان النافذة على الآيباد)
Future<void> shareInvoice(BuildContext context, {required String number, required String k, String? path}) async {
  final box = context.findRenderObject() as RenderBox?;
  final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
  try {
    final keys = orderKeys(path);
    final bytes = await Api.instance.download(
      'orders/invoice.pdf',
      query: {'n': keys?.n ?? number, 'k': keys?.k ?? k, 'download': 1},
    );
    if (!context.mounted) return;
    if (bytes == null) {
      toast(context, tr('تعذّر تحميل الفاتورة. حاول مرة أخرى.'));
      return;
    }
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/invoice-$number.pdf');
    await file.writeAsBytes(bytes, flush: true);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'application/pdf', name: 'invoice-$number.pdf')],
        title: tr('فاتورة الطلب {0}', [number]),
        sharePositionOrigin: origin,
      ),
    );
  } catch (e) {
    if (context.mounted) toast(context, e.toString());
  }
}

/// زر «الفاتورة PDF»: يحمّلها داخل التطبيق (بنفس الجلسة) ثم يفتح نافذة المشاركة/الحفظ
class InvoicePdfButton extends StatefulWidget {
  const InvoicePdfButton({super.key, required this.number, required this.k, this.path});

  final String number;
  final String k;

  /// المسار من الخادم (invoice_pdf_url) إن وُجد
  final String? path;

  @override
  State<InvoicePdfButton> createState() => _InvoicePdfButtonState();
}

class _InvoicePdfButtonState extends State<InvoicePdfButton> {
  bool _busy = false;

  Future<void> _download() async {
    setState(() => _busy = true);
    await shareInvoice(context, number: widget.number, k: widget.k, path: widget.path);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    style: OutlinedButton.styleFrom(
      foregroundColor: AppColors.text,
      minimumSize: const Size.fromHeight(46),
      side: BorderSide(color: AppColors.border),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    onPressed: _busy ? null : _download,
    icon: _busy
        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
        : const Icon(Icons.picture_as_pdf_outlined, color: Color(0xFFC62828)),
    label: Text(_busy ? tr('جاري تحميل الفاتورة…') : tr('تحميل الفاتورة PDF')),
  );
}

/// الشحن: مع مندوب المتجر، أو شركة الشحن + رقم التتبع + زر «تتبع الشحنة»
class ShipmentBox extends StatelessWidget {
  const ShipmentBox({super.key, required this.shipment, this.compact = false});

  final Map<String, dynamic> shipment;
  final bool compact;

  static Map<String, dynamic>? of(Object? raw) => raw is Map ? Map<String, dynamic>.from(raw) : null;

  @override
  Widget build(BuildContext context) {
    final s = shipment;
    final courier = s['is_courier'] == true;
    final number = toS(s['tracking_number']);
    final url = toS(s['tracking_url']);
    return Container(
      padding: EdgeInsets.all(compact ? 10 : 12),
      decoration: BoxDecoration(
        color: AppColors.infoBg,
        border: Border.all(color: const Color(0xFFB6D4F5)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(courier ? Icons.delivery_dining_outlined : Icons.local_shipping_outlined, color: AppColors.info),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  courier ? tr('الشحن مع مندوب المتجر') : tr('شركة الشحن: {0}', [toS(s['carrier_name'])]),
                  style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.infoText),
                ),
              ),
            ],
          ),
          if (number.isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Text(tr('رقم التتبع: '), style: TextStyle(color: AppColors.muted)),
                Flexible(
                  child: SelectableText(
                    number,
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: 0.5),
                  ),
                ),
                IconButton(
                  tooltip: tr('نسخ رقم التتبع'),
                  visualDensity: VisualDensity.compact,
                  icon: Icon(Icons.copy_rounded, size: 18, color: AppColors.link),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: number));
                    if (context.mounted) toast(context, tr('تم نسخ رقم التتبع'));
                  },
                ),
              ],
            ),
          ],
          if (url.isNotEmpty) ...[
            const SizedBox(height: 6),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.info,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(42),
              ),
              onPressed: () => openExternal(url),
              icon: const Icon(Icons.open_in_new, size: 18),
              label: Text(tr('تتبع الشحنة')),
            ),
          ],
        ],
      ),
    );
  }
}

/// اسم المنتج في الطلب ومعه الخيار: «هاتف — أزرق / 16 رام»
String orderItemName(Map<String, dynamic> i) =>
    toS(i['variant']).isEmpty ? toS(i['name']) : '${toS(i['name'])} — ${toS(i['variant'])}';

/// يضيف منتجات الطلب للسلة بالأسعار والمخزون الحالي، ويذكر غير المتوفر، ثم يفتح السلة.
/// [onAdded] بعد انتهاء الإضافة وقبل فتح أي نافذة
Future<void> reorderItems(BuildContext context, List<Map<String, dynamic>> items, {VoidCallback? onAdded}) async {
  final cart = context.read<Cart>();
  var added = 0;
  final missing = <String>[];
  for (final i in items) {
    final slug = toS(i['slug']).isNotEmpty ? toS(i['slug']) : toS(i['product_slug']);
    final name = orderItemName(i);
    if (slug.isEmpty) {
      missing.add(name);
      continue;
    }
    try {
      final d = await Api.instance.get('products/${Uri.encodeComponent(slug)}');
      var full = ProductDetail.fromJson(Map<String, dynamic>.from(d['product'] as Map));
      // منتج له خيارات: نفس اللون الذي اشتراه، وإذا انحذف نعتبره غير متوفر
      final variant = full.options?.variants.where((v) => v.name == toS(i['variant'])).firstOrNull;
      if (full.options != null && variant == null) {
        missing.add(name);
        continue;
      }
      if (variant != null) full = full.choose(variant.id);
      final p = full.toCart();
      final n = p.inStock ? cart.add(p, toI(i['qty']).clamp(1, 99)) : 0;
      if (n > 0) {
        added += n;
      } else {
        missing.add(name);
      }
    } catch (_) {
      missing.add(name);
    }
  }
  onAdded?.call();
  if (!context.mounted) return;
  if (missing.isNotEmpty) {
    await showDialog<void>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(added > 0 ? tr('أضفنا المتوفر للسلة') : tr('المنتجات غير متوفرة حالياً')),
        content: Text(
          tr('غير متوفر الآن:\n{0}', [missing.map((m) => '• $m').join('\n')]),
          style: const TextStyle(height: 1.6),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(d), child: Text(tr('حسناً')))],
      ),
    );
    if (!context.mounted) return;
  }
  if (added > 0) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CartScreen()));
  }
}

/// «اطلب مرة ثانية»: يضيف منتجات الطلب للسلة بالأسعار والمخزون الحالي، ثم يفتح السلة
class ReorderButton extends StatefulWidget {
  const ReorderButton({super.key, required this.items});

  /// منتجات الطلب: slug + qty (+ name)
  final List<Map<String, dynamic>> items;

  @override
  State<ReorderButton> createState() => _ReorderButtonState();
}

class _ReorderButtonState extends State<ReorderButton> {
  bool _busy = false;

  Future<void> _reorder() async {
    setState(() => _busy = true);
    await reorderItems(
      context,
      widget.items,
      onAdded: () {
        if (mounted) setState(() => _busy = false);
      },
    );
  }

  @override
  Widget build(BuildContext context) => FilledButton.icon(
    style: FilledButton.styleFrom(
      minimumSize: const Size.fromHeight(46),
      backgroundColor: AppColors.accent,
      foregroundColor: AppColors.onAccent,
    ),
    onPressed: _busy || widget.items.isEmpty ? null : _reorder,
    icon: _busy
        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
        : const Icon(Icons.replay_rounded),
    label: Text(_busy ? tr('جاري الإضافة للسلة…') : tr('اطلب مرة ثانية')),
  );
}
