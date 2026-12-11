import 'package:material_ui/material_ui.dart';

import '../core/local_store.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import '../widgets/order_extras.dart';
import 'product_screen.dart';

String orderDate(String iso) {
  final d = DateTime.tryParse(iso.contains('T') || iso.isEmpty ? iso : '${iso.replaceFirst(' ', 'T')}Z')?.toLocal();
  if (d == null) return '';
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.year}/${two(d.month)}/${two(d.day)} - ${two(d.hour)}:${two(d.minute)}';
}

/// لون حالة الطلب
class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.status, required this.label});

  final String status;
  final String label;

  static Color colorOf(String s) => switch (s) {
    'completed' => AppColors.green,
    'shipped' => const Color(0xFF0066C0),
    'processing' => const Color(0xFFC45500),
    'cancelled' || 'refunded' => AppColors.sale,
    'on_hold' => const Color(0xFF8A6D00),
    _ => AppColors.nav,
  };

  @override
  Widget build(BuildContext context) {
    final c = colorOf(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(20)),
      child: Text(
        label,
        style: TextStyle(color: c, fontWeight: FontWeight.w700, fontSize: 12.5),
      ),
    );
  }
}

/// مراحل الطلب
class _Timeline extends StatelessWidget {
  const _Timeline({required this.status, required this.history});

  final String status;
  final List<Map<String, dynamic>> history;

  static const _steps = [
    ('new', 'تم الطلب'),
    ('processing', 'جاري التجهيز'),
    ('shipped', 'تم الشحن'),
    ('completed', 'تم التوصيل'),
  ];

  @override
  Widget build(BuildContext context) {
    if (status == 'cancelled' || status == 'refunded' || status == 'on_hold') {
      final last = history.isEmpty ? null : history.last;
      return Row(
        children: [
          Icon(
            status == 'on_hold' ? Icons.pause_circle_outline : Icons.cancel_outlined,
            color: StatusChip.colorOf(status),
          ),
          const SizedBox(width: 8),
          Text(
            toS(last?['status_ar']).isEmpty ? status : toS(last?['status_ar']),
            style: TextStyle(fontWeight: FontWeight.w700, color: StatusChip.colorOf(status)),
          ),
          const Spacer(),
          if (last != null)
            Text(orderDate(toS(last['at'])), style: const TextStyle(color: AppColors.muted, fontSize: 12)),
        ],
      );
    }
    final reached = _steps.indexWhere((s) => s.$1 == status);
    String? at(String st) {
      final h = history.where((h) => h['status'] == st);
      return h.isEmpty ? null : orderDate(toS(h.last['at']));
    }

    return Column(
      children: [
        for (var i = 0; i < _steps.length; i++)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Column(
                  children: [
                    Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i <= reached ? AppColors.green : Colors.white,
                        border: Border.all(color: i <= reached ? AppColors.green : AppColors.border, width: 2),
                      ),
                      child: i <= reached ? const Icon(Icons.check, size: 14, color: Colors.white) : null,
                    ),
                    if (i < _steps.length - 1)
                      Expanded(child: Container(width: 2, color: i < reached ? AppColors.green : AppColors.border)),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 18),
                    child: Row(
                      children: [
                        Text(
                          _steps[i].$2,
                          style: TextStyle(
                            fontWeight: i == reached ? FontWeight.w700 : FontWeight.w500,
                            color: i <= reached ? AppColors.text : AppColors.muted,
                          ),
                        ),
                        const Spacer(),
                        if (at(_steps[i].$1) != null)
                          Text(at(_steps[i].$1)!, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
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

/// تفاصيل طلب (بعد الطلب مباشرة، أو من «طلباتي»)
class OrderScreen extends StatelessWidget {
  const OrderScreen({
    super.key,
    required this.order,
    this.justPlaced = false,
    this.reviews = const {},
    this.viewN,
    this.viewK,
    this.invoicePath,
  });

  final Map<String, dynamic> order;
  final bool justPlaced;

  /// رقم الطلب ومفتاحه (لتحميل الفاتورة PDF)
  final String? viewN;
  final String? viewK;

  /// invoice_pdf_url من «طلباتي» إن وُجد
  final String? invoicePath;

  /// للطلب المكتمل: حالة تقييم كل منتج (رابط المنتج ← can / pending / approved / rejected)
  final Map<String, String> reviews;

  @override
  Widget build(BuildContext context) {
    final o = order;
    final items = toList(o['items']);
    final addr = o['address'] is Map ? Map<String, dynamic>.from(o['address'] as Map) : <String, dynamic>{};
    final delivery = o['delivery'] is Map ? Map<String, dynamic>.from(o['delivery'] as Map) : null;
    final status = toS(o['status']);
    final shipment = status == 'cancelled' || status == 'refunded' ? null : ShipmentBox.of(o['shipment']);
    final canPdf = (viewK ?? '').isNotEmpty || orderKeys(invoicePath) != null;
    final addressLine = [
      addr['country_name'],
      addr['governorate'],
      addr['city'],
      addr['area'],
      if (addr['block'] != null) 'قطعة ${addr['block']}',
      if (addr['street'] != null) 'شارع ${addr['street']}',
      if (addr['avenue'] != null) 'جادة ${addr['avenue']}',
      if (addr['building'] != null) 'منزل ${addr['building']}',
    ].where((x) => x != null && '$x'.isNotEmpty).join('، ');

    return Scaffold(
      appBar: AppBar(title: Text('الطلب ${toS(o['number'])}')),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          if (justPlaced)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  children: [
                    const Icon(Icons.check_circle, color: AppColors.green, size: 64),
                    const SizedBox(height: 10),
                    const Text('تم استلام طلبك بنجاح!', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    Text('رقم الطلب: ${toS(o['number'])}', style: const TextStyle(fontSize: 16)),
                    const SizedBox(height: 6),
                    const Text(
                      'أرسلنا تأكيد الطلب والفاتورة إلى بريدك الإلكتروني.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.muted),
                    ),
                  ],
                ),
              ),
            ),
          if (justPlaced) const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text('حالة الطلب', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                      const Spacer(),
                      StatusChip(status: toS(o['status']), label: toS(o['status_ar'])),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _Timeline(status: toS(o['status']), history: toList(o['history'])),
                  if (shipment != null) ...[ShipmentBox(shipment: shipment), const SizedBox(height: 8)],
                  const Divider(),
                  _row('تاريخ الطلب', orderDate(toS(o['created_at']))),
                  _row('طريقة الدفع', toS(o['payment_label'])),
                  _row('حالة الدفع', toS(o['payment_status_ar'])),
                  if (delivery != null)
                    _row(
                      'التوصيل',
                      [toS(delivery['label']), toS(delivery['eta'])].where((s) => s.isNotEmpty).join(' · '),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('المنتجات', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 10),
                  for (final i in items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        children: [
                          SizedBox(width: 56, height: 56, child: NetImage(toS(i['image']))),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(toS(i['name']), maxLines: 2, overflow: TextOverflow.ellipsis),
                                Text(
                                  '${kwd(toD(i['price']))} × ${toI(i['qty'])}',
                                  style: const TextStyle(color: AppColors.muted, fontSize: 12.5),
                                ),
                                if (reviews[toS(i['slug'])] != null) _reviewLink(context, toS(i['slug'])),
                              ],
                            ),
                          ),
                          Text(kwd(toD(i['total'])), style: const TextStyle(fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                  const Divider(),
                  _row('المجموع الفرعي', kwd(toD(o['subtotal']))),
                  if (toD(o['discount']) > 0)
                    _row(
                      toS(o['coupon']).isEmpty ? 'الخصم' : 'الخصم (${toS(o['coupon'])})',
                      '- ${kwd(toD(o['discount']))}',
                    ),
                  _row('التوصيل', toD(o['shipping_fee']) == 0 ? 'مجاني' : kwd(toD(o['shipping_fee']))),
                  _row('الإجمالي', kwd(toD(o['total'])), bold: true),
                  if (!justPlaced && items.isNotEmpty) ...[const SizedBox(height: 10), ReorderButton(items: items)],
                  if (canPdf) ...[
                    const SizedBox(height: 10),
                    InvoicePdfButton(number: viewN ?? toS(o['number']), k: viewK ?? '', path: invoicePath),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('عنوان التوصيل', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Text(toS(addr['recipient'])),
                  Text(toS(addr['phone']), textDirection: TextDirection.ltr),
                  const SizedBox(height: 4),
                  Text(addressLine, style: const TextStyle(height: 1.5)),
                ],
              ),
            ),
          ),
          if (justPlaced) ...[
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
              child: const Text('متابعة التسوق'),
            ),
          ],
        ],
      ),
    );
  }

  /// «قيّم المنتج» أو حالة تقييم العميل له (مثل صفحة طلباتي في الموقع)
  Widget _reviewLink(BuildContext context, String slug) {
    final (label, icon, color) = switch (reviews[slug]) {
      'pending' => ('تقييمك قيد المراجعة', Icons.hourglass_top_rounded, AppColors.muted),
      'approved' => ('تم نشر تقييمك', Icons.check_circle_outline_rounded, AppColors.green),
      'rejected' => ('لم يُنشر تقييمك · عدّله', Icons.edit_outlined, AppColors.sale),
      _ => ('قيّم المنتج', Icons.star_outline_rounded, AppColors.link),
    };
    return InkWell(
      onTap: () => openProduct(context, slug, writeReview: true),
      child: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(color: color, fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(String a, String b, {bool bold = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 110,
          child: Text(a, style: const TextStyle(color: AppColors.muted)),
        ),
        Expanded(
          child: Text(
            b,
            textAlign: TextAlign.end,
            style: TextStyle(fontWeight: bold ? FontWeight.w700 : FontWeight.w600, fontSize: bold ? 16 : 14),
          ),
        ),
      ],
    ),
  );
}

/// الطلبات التي أُرسلت من هذا الجهاز
class MyOrdersScreen extends StatefulWidget {
  const MyOrdersScreen({super.key});

  @override
  State<MyOrdersScreen> createState() => _MyOrdersScreenState();
}

class _MyOrdersScreenState extends State<MyOrdersScreen> {
  List<Map<String, dynamic>>? _orders;
  String? _opening;

  @override
  void initState() {
    super.initState();
    LocalStore.orders().then((o) {
      if (mounted) setState(() => _orders = o);
    });
  }

  Future<void> _open(Map<String, dynamic> o) async {
    setState(() => _opening = toS(o['n']));
    try {
      final order = await fetchOrderView(context, toS(o['n']), toS(o['k']));
      if (order == null || !mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => OrderScreen(order: order, viewN: toS(o['n']), viewK: toS(o['k'])),
        ),
      );
    } catch (e) {
      if (mounted) toast(context, e.toString());
    } finally {
      if (mounted) setState(() => _opening = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final orders = _orders;
    return Scaffold(
      appBar: AppBar(title: const Text('طلباتي')),
      body: orders == null
          ? const LoadingView()
          : orders.isEmpty
          ? const Center(
              child: Text('لا توجد طلبات من هذا الجهاز بعد.', style: TextStyle(color: AppColors.muted)),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(12),
              itemCount: orders.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                final o = orders[i];
                return Card(
                  child: ListTile(
                    leading: const Icon(Icons.receipt_long_outlined, color: AppColors.orange),
                    title: Text('الطلب ${toS(o['n'])}', style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text('${orderDate(toS(o['created_at']))} · ${toI(o['count'])} منتج'),
                    trailing: _opening == o['n']
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                        : Text(kwd(toD(o['total'])), style: const TextStyle(fontWeight: FontWeight.w700)),
                    onTap: () => _open(o),
                  ),
                );
              },
            ),
    );
  }
}
