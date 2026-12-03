import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/local_store.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

String _date(String iso) {
  final d = DateTime.tryParse(iso)?.toLocal();
  if (d == null) return '';
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.year}/${two(d.month)}/${two(d.day)} - ${two(d.hour)}:${two(d.minute)}';
}

/// تفاصيل طلب (بعد الطلب مباشرة، أو من «طلباتي»)
class OrderScreen extends StatelessWidget {
  const OrderScreen({super.key, required this.order, this.justPlaced = false});

  final Map<String, dynamic> order;
  final bool justPlaced;

  @override
  Widget build(BuildContext context) {
    final o = order;
    final items = toList(o['items']);
    final addr = o['address'] is Map ? Map<String, dynamic>.from(o['address'] as Map) : <String, dynamic>{};
    final delivery = o['delivery'] is Map ? Map<String, dynamic>.from(o['delivery'] as Map) : null;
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
                    const Text('تم استلام طلبك بنجاح!', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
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
                  _row('حالة الطلب', toS(o['status_ar'])),
                  _row('تاريخ الطلب', _date(toS(o['created_at']))),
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
                  const Text('المنتجات', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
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
                              ],
                            ),
                          ),
                          Text(kwd(toD(i['total'])), style: const TextStyle(fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                  const Divider(),
                  _row('المجموع الفرعي', kwd(toD(o['subtotal']))),
                  if (toD(o['discount']) > 0) _row('الخصم', '- ${kwd(toD(o['discount']))}'),
                  _row('التوصيل', toD(o['shipping_fee']) == 0 ? 'مجاني' : kwd(toD(o['shipping_fee']))),
                  _row('الإجمالي', kwd(toD(o['total'])), bold: true),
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
                  const Text('عنوان التوصيل', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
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
            style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w600, fontSize: bold ? 16 : 14),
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
      final r = await Api.instance.get('orders/view', query: {'n': o['n'], 'k': o['k']});
      if (!mounted) return;
      Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => OrderScreen(order: Map<String, dynamic>.from(r['order'] as Map))));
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
                    title: Text('الطلب ${toS(o['n'])}', style: const TextStyle(fontWeight: FontWeight.w800)),
                    subtitle: Text('${_date(toS(o['created_at']))} · ${toI(o['count'])} منتج'),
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
