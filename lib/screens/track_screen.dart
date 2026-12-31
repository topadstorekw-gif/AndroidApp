import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/account_designs.dart';
import '../widgets/account_orders.dart';
import '../widgets/common.dart';
import '../widgets/forms.dart';
import '../widgets/order_extras.dart';
import 'order_screen.dart';
import '../widgets/keyboard.dart';

/// «تتبع طلبك» مثل صفحة /track في الموقع:
/// برقم الطلب + الجوال أو البريد، أو بدون رقم الطلب برمز تحقق يصل على واتساب أو البريد
class TrackOrderScreen extends StatefulWidget {
  const TrackOrderScreen({super.key, this.number});

  final String? number;

  @override
  State<TrackOrderScreen> createState() => _TrackOrderScreenState();
}

class _TrackOrderScreenState extends State<TrackOrderScreen> {
  late final _order = TextEditingController(text: widget.number ?? '');
  final _contact = TextEditingController();
  final _contact2 = TextEditingController();
  final _code = TextEditingController();

  bool _withNumber = true;
  bool _busy = false;
  String? _error;
  String? _info;
  bool _codeSent = false;
  List<Map<String, dynamic>>? _orders;
  String? _opening;

  @override
  void dispose() {
    for (final c in [_order, _contact, _contact2, _code]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _run(Future<void> Function() job) async {
    hideKeyboard();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await job();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.fields.values.firstOrNull ?? e.message);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _lookup() => _run(() async {
    final r = await Api.instance.post('track-order/lookup', {
      'order': _order.text.trim(),
      'contact': _contact.text.trim(),
    });
    setState(() => _orders = toList(r['orders']));
  });

  Future<void> _send() => _run(() async {
    final r = await Api.instance.post('track-order/send', {'contact': _contact2.text.trim()});
    setState(() {
      _codeSent = true;
      _info = toS(r['message']);
    });
  });

  Future<void> _verify() => _run(() async {
    final r = await Api.instance.post('track-order/verify', {
      'contact': _contact2.text.trim(),
      'code': _code.text.trim(),
    });
    setState(() {
      _orders = toList(r['orders']);
      _info = null;
    });
  });

  Future<void> _open(Map<String, dynamic> o) async {
    final keys = orderKeys(toS(o['url']));
    if (keys == null || _opening != null) return; // طلب ثاني والأول يتحمل: ما ينفتحون فوق بعض
    setState(() => _opening = toS(o['number']));
    try {
      final order = await fetchOrderView(context, keys.n, keys.k);
      if (order == null || !mounted) return;
      unawaited(
        Navigator.of(context)
            .push(
              MaterialPageRoute<void>(
                builder: (_) => OrderScreen(order: order, viewN: keys.n, viewK: keys.k),
              ),
            )
            .then((_) => _renew(toS(o['number']), keys.n, keys.k)),
      );
    } catch (e) {
      if (mounted) toast(context, e.toString());
    } finally {
      if (mounted) setState(() => _opening = null);
    }
  }

  /// بعد الرجوع من الطلب: حالته في النتائج مثل اللي في صفحته. بنفس رابط الطلب، لأن رمز التحقق يُستعمل مرة وحدة
  Future<void> _renew(String number, String n, String k) async {
    if (!mounted) return;
    try {
      final now = toMap((await Api.instance.get('orders/view', query: {'n': n, 'k': k}))['order']);
      final status = toS(now['status']);
      if (!mounted || status.isEmpty) return;
      final off = status == 'cancelled' || status == 'refunded';
      setState(() {
        _orders = _orders
            ?.map(
              (o) => toS(o['number']) != number
                  ? o
                  : {
                      ...o,
                      'status': status,
                      'status_ar': now['status_ar'],
                      'total': now['total'] ?? o['total'],
                      'shipment': off ? null : now['shipment'],
                    },
            )
            .toList();
      });
    } catch (_) {
      // تبقى النتائج كما هي
    }
  }

  @override
  Widget build(BuildContext context) {
    final orders = _orders;
    if (AccountDesigns.on) return _designed(orders);
    return Scaffold(
      appBar: AppBar(title: Text(tr('تتبع طلبك'))),
      body: TapToHideKeyboard(
        child: ListView(
          padding: EdgeInsets.symmetric(horizontal: wideSide(context, 720, 12), vertical: 12),
          children: [
            if (orders != null) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      orders.isEmpty ? tr('لا توجد طلبات') : tr('طلباتك ({0})', [orders.length]),
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                    ),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(foregroundColor: AppColors.link),
                    onPressed: () => setState(() {
                      _orders = null;
                      _codeSent = false;
                      _code.clear();
                    }),
                    child: Text(tr('بحث جديد')),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              for (final o in orders) _orderCard(o),
            ] else
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        tr('اعرف حالة طلبك ورقم تتبع الشحنة'),
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 12),
                      SegmentedButton<bool>(
                        showSelectedIcon: false,
                        segments: [
                          ButtonSegment(value: true, label: Text(tr('برقم الطلب'))),
                          ButtonSegment(value: false, label: Text(tr('بدون رقم الطلب'))),
                        ],
                        selected: {_withNumber},
                        onSelectionChanged: (v) => setState(() {
                          _withNumber = v.first;
                          _error = null;
                          _info = null;
                        }),
                      ),
                      const SizedBox(height: 16),
                      FormMessage(_error),
                      FormMessage(_info, success: true),
                      if (_withNumber) ..._numberForm() else ..._codeForm(),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _mode(bool number) => setState(() {
    _withNumber = number;
    _error = null;
    _info = null;
  });

  Widget _designed(List<Map<String, dynamic>>? orders) => AcPage(
    title: Text(tr('تتبع طلبك')),
    children: orders == null
        ? [
            acPad(
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_withNumber) txm(tr('اعرف حالة طلبك ورقم تتبع الشحنة')),
                  if (_withNumber) const SizedBox(height: 14),
                  FormMessage(_error),
                  FormMessage(_info, success: true),
                  if (_withNumber) ..._numberForm() else ..._codeForm(),
                  const SizedBox(height: 9),
                  AcButton(
                    _withNumber ? tr('ما عندي رقم الطلب') : tr('عندي رقم الطلب'),
                    kind: AcKind.alt,
                    onTap: _busy ? null : () => _mode(!_withNumber),
                  ),
                ],
              ),
            ),
          ]
        : [
            acPad(
              Row(
                children: [
                  Expanded(
                    child: tx(
                      orders.isEmpty ? tr('لا توجد طلبات') : tr('طلباتك ({0})', [orders.length]),
                      size: 17,
                      w: w7,
                    ),
                  ),
                  AcLink(
                    tr('بحث جديد'),
                    onTap: () => setState(() {
                      _orders = null;
                      _codeSent = false;
                      _code.clear();
                    }),
                  ),
                ],
              ),
              bottom: 6,
            ),
            for (final (i, o) in orders.indexed) ...[
              AcOrderCard(
                key: ValueKey(toS(o['number'])),
                order: AcOrder(o),
                open: () => _open(o),
                last: i == orders.length - 1,
              ),
              if (AcOrder(o).shipment != null)
                AcBox(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  // الشكل 4: زر «تتبع الطلب» موجود في البطاقة
                  children: [AcShip(AcOrder(o), link: Ac.d != 4)],
                ),
            ],
          ],
  );

  List<Widget> _numberForm() => [
    AppField(
      controller: _order,
      label: tr('رقم الطلب'),
      hint: tr('مثال: 482915'),
      keyboard: TextInputType.number,
      ltr: true,
      action: TextInputAction.next,
    ),
    AppField(
      controller: _contact,
      label: tr('الجوال أو البريد المستخدم في الطلب'),
      hint: tr('9xxxxxxx أو name@email.com'),
      keyboard: TextInputType.emailAddress,
      ltr: true,
    ),
    BusyButton(label: tr('تتبع الطلب'), busy: _busy, onPressed: _lookup),
  ];

  List<Widget> _codeForm() => [
    Padding(
      padding: EdgeInsets.only(bottom: 12),
      child: Text(
        tr('نسيت رقم الطلب؟ أدخل جوالك أو بريدك وسنرسل لك رمز تحقق (واتساب للجوال) لعرض كل طلباتك.'),
        style: TextStyle(color: AccountDesigns.on ? Ac.muted : AppColors.muted, height: 1.5),
      ),
    ),
    AppField(
      controller: _contact2,
      label: tr('الجوال أو البريد الإلكتروني'),
      hint: tr('9xxxxxxx أو name@email.com'),
      keyboard: TextInputType.emailAddress,
      ltr: true,
    ),
    if (_codeSent) ...[
      AppField(
        controller: _code,
        label: tr('رمز التحقق (6 أرقام)'),
        keyboard: TextInputType.number,
        ltr: true,
        autofill: const [AutofillHints.oneTimeCode],
      ),
      BusyButton(label: tr('تأكيد الرمز'), busy: _busy, onPressed: _verify),
      TextButton(
        style: TextButton.styleFrom(foregroundColor: AccountDesigns.on ? Ac.text : AppColors.link),
        onPressed: _busy ? null : _send,
        child: Text(tr('إرسال رمز جديد')),
      ),
    ] else
      BusyButton(label: tr('إرسال الرمز'), busy: _busy, onPressed: _send),
  ];

  Widget _orderCard(Map<String, dynamic> o) {
    final n = toS(o['number']);
    final ship = ShipmentBox.of(o['shipment']);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _open(o),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(tr('الطلب {0}', [n]), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  CopyButton(text: n),
                  const Spacer(),
                  StatusChip(status: toS(o['status']), label: toS(o['status_ar'])),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      tr('{0} · {1} منتج', [orderDate(toS(o['created_at'])), toI(o['items'])]),
                      style: TextStyle(color: AppColors.muted, fontSize: 12.5),
                    ),
                  ),
                  if (_opening == n)
                    const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  else
                    Text(kwd(toD(o['total'])), style: const TextStyle(fontWeight: FontWeight.w700)),
                ],
              ),
              if (ship != null) ...[const SizedBox(height: 10), ShipmentBox(shipment: ship, compact: true)],
              const SizedBox(height: 6),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Text(tr('عرض التفاصيل ←'), style: TextStyle(color: AppColors.link, fontSize: 13)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
