import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/account_data.dart';
import '../core/api.dart';
import '../core/config.dart';
import '../core/i18n.dart';
import '../core/links.dart';
import '../core/local_store.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/account_designs.dart';
import '../widgets/account_orders.dart';
import '../widgets/common.dart';
import '../widgets/confetti.dart';
import '../widgets/delivery_feedback.dart';
import '../widgets/order_extras.dart';
import '../widgets/warranty.dart';
import '../widgets/order_requests.dart';
import 'product_screen.dart';
import '../widgets/keyboard.dart';

part 'order_designs.dart';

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
    'shipped' => AppColors.info,
    'processing' => AppColors.dark ? const Color(0xFFFF9A52) : const Color(0xFFC45500),
    'cancelled' || 'refunded' => AppColors.sale,
    'on_hold' => AppColors.dark ? const Color(0xFFE3C545) : const Color(0xFF8A6D00),
    _ => AppColors.icon,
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
  const _Timeline({required this.status, required this.label, required this.history});

  final String status;

  /// اسم الحالة من الخادم (status_ar)
  final String label;
  final List<Map<String, dynamic>> history;

  static List<(String, String)> get _steps => [
    ('new', tr('تم الطلب')),
    ('processing', tr('جاري التجهيز')),
    ('shipped', tr('تم الشحن')),
    ('completed', tr('تم التوصيل')),
  ];

  @override
  Widget build(BuildContext context) {
    if (status == 'cancelled' || status == 'refunded' || status == 'on_hold') {
      final last = history.isEmpty ? null : history.last;
      // طلب بدون سجل حالات: اسم الحالة من الطلب نفسه، وليس المفتاح الإنجليزي
      final name = [
        toS(last?['status_ar']),
        label,
        switch (status) {
          'cancelled' => tr('ملغي'),
          'refunded' => tr('مسترجع'),
          _ => tr('معلّق'),
        },
      ].firstWhere((s) => s.isNotEmpty);
      return Row(
        children: [
          Icon(
            status == 'on_hold' ? Icons.pause_circle_outline : Icons.cancel_outlined,
            color: StatusChip.colorOf(status),
          ),
          const SizedBox(width: 8),
          Text(
            name,
            style: TextStyle(fontWeight: FontWeight.w700, color: StatusChip.colorOf(status)),
          ),
          const Spacer(),
          if (last != null) Text(orderDate(toS(last['at'])), style: TextStyle(color: AppColors.muted, fontSize: 12)),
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
                        color: i <= reached ? AppColors.green : AppColors.card,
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
                          Text(at(_steps[i].$1)!, style: TextStyle(color: AppColors.muted, fontSize: 12)),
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

/// آخر نسخة من الطلب وحالة تقييم منتجاته
typedef OrderReload = Future<({Map<String, dynamic> order, Map<String, String> reviews})> Function();

/// تفاصيل طلب (بعد الطلب مباشرة، أو من «طلباتي»)
class OrderScreen extends StatefulWidget {
  const OrderScreen({
    super.key,
    required this.order,
    this.justPlaced = false,
    this.reviews = const {},
    this.viewN,
    this.viewK,
    this.invoicePath,
    this.reload,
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

  /// من أين تتحدث الصفحة: طلب من الحساب يجيب حالة التقييمات معه. بدونه تتحدث برابط الطلب ([viewN] و[viewK])
  final OrderReload? reload;

  /// الرجوع للتطبيق يحدّث الصفحة إذا مر على آخر تحديث هذا الوقت
  @visibleForTesting
  static Duration resumeGap = const Duration(seconds: 30);

  @override
  State<OrderScreen> createState() => _OrderScreenState();
}

class _OrderScreenState extends State<OrderScreen> with WidgetsBindingObserver {
  /// بطاقة الحالة (زر «تتبع الطلب» ينزل لها). لكل صفحة مفتاحها: صفحتين طلب ممكن تكونون فوق بعض
  final _statusKey = GlobalKey();
  late Map<String, dynamic> _order = widget.order;
  late Map<String, String> _reviews = widget.reviews;

  /// رد بدأ قبل إلغاء أو إرجاع أو تحديث أحدث: أقدم من اللي على الشاشة
  int _version = 0;
  DateTime _asked = DateTime.now();

  /// الصفحة ظاهرة (ما فوقها صفحة أو نافذة)
  bool _current = true;

  /// تتحدث أول ما ترجع ظاهرة: بعد كتابة تقييم، أو رجوع للتطبيق وفوقها نافذة
  bool _stale = false;

  bool get justPlaced => widget.justPlaced;
  String? get viewN => widget.viewN;
  String? get viewK => widget.viewK;
  String? get invoicePath => widget.invoicePath;
  Map<String, String> get reviews => _reviews;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final now = ModalRoute.isCurrentOf(context) ?? true;
    if (now && !_current && _stale) _refresh();
    _current = now;
  }

  /// الرجوع للتطبيق: حالة الطلب قد تغيّرت وهو مغلق
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || DateTime.now().difference(_asked) < OrderScreen.resumeGap) return;
    if (_current) {
      _refresh();
    } else {
      _stale = true;
    }
  }

  bool get _canRefresh => widget.reload != null || _keys != null;

  /// آخر حالة للطلب من نفس مصدر فتحه. إذا ما وصلت يبقى المعروض، والرسالة تظهر للسحب باليد فقط
  Future<void> _refresh({bool byHand = false}) async {
    _stale = false;
    final keys = _keys;
    if (!_canRefresh) return;
    final v = ++_version;
    _asked = DateTime.now();
    try {
      Map<String, dynamic>? order;
      Map<String, String>? reviews;
      if (widget.reload case final reload?) {
        final r = await reload();
        (order, reviews) = (r.order, r.reviews);
      } else if (byHand) {
        order = await fetchOrderView(context, keys!.n, keys.k); // رابط قديم: يطلب الجوال أو البريد مثل أول فتح
      } else {
        final r = await Api.instance.get('orders/view', query: {'n': keys!.n, 'k': keys.k});
        order = Map<String, dynamic>.from(r['order'] as Map);
      }
      if (order == null || !mounted || v != _version) return;
      setState(() {
        _order = order!;
        _reviews = reviews ?? _reviews;
      });
    } catch (e) {
      if (byHand && mounted) toast(context, e.toString());
    }
  }

  /// صفحة المنتج لكتابة التقييم (لوحة المفاتيح ما ترجع تنفتح بعد الرجوع للطلب)
  void _rate(String slug) {
    hideKeyboard();
    _stale = true;
    openProduct(context, slug, writeReview: true);
  }

  /// مفتاح رابط الطلب (للإلغاء والإرجاع)
  ({String n, String k})? get _keys {
    if ((viewK ?? '').isNotEmpty) return (n: viewN ?? toS(_order['number']), k: viewK!);
    final k = orderKeys(invoicePath) ?? orderKeys(toS(_order['invoice_pdf_url'])) ?? orderKeys(toS(_order['url']));
    return k == null ? null : (n: k.n, k: k.k);
  }

  void _show(Map<String, dynamic> x) {
    _version++;
    setState(() => _order = x);
  }

  /// رد الخادم بعد إلغاء أو إرجاع أو تقييم التوصيل
  void _update(Map<String, dynamic> x) {
    _show(x);
    AccountData.instance.refreshOrders();
  }

  @override
  Widget build(BuildContext context) {
    if (AccountDesigns.on && !justPlaced) return _designed(context);
    final o = _order;
    final items = toList(o['items']);
    final addr = o['address'] is Map ? Map<String, dynamic>.from(o['address'] as Map) : <String, dynamic>{};
    final delivery = o['delivery'] is Map ? Map<String, dynamic>.from(o['delivery'] as Map) : null;
    final status = toS(o['status']);
    final shipment = status == 'cancelled' || status == 'refunded' ? null : ShipmentBox.of(o['shipment']);
    final canPdf = (viewK ?? '').isNotEmpty || orderKeys(invoicePath) != null;
    final pickup = addr['pickup'] == true;
    final keys = _keys;
    final addressLine = [
      addr['country_name'],
      addr['governorate'],
      addr['city'],
      addr['area'],
      if (addr['block'] != null) tr('قطعة {0}', [addr['block']]),
      if (addr['street'] != null) tr('شارع {0}', [addr['street']]),
      if (addr['avenue'] != null) tr('جادة {0}', [addr['avenue']]),
      if (addr['building'] != null) tr('منزل {0}', [addr['building']]),
    ].where((x) => x != null && '$x'.isNotEmpty).join(tr('، '));

    final list = ListView(
      padding: EdgeInsets.symmetric(horizontal: wideSide(context, 760, 12), vertical: 12),
      children: [
        if (justPlaced)
          _PlacedHeader(
            number: toS(o['number']),
            onTrack: () {
              final c = _statusKey.currentContext;
              if (c != null) {
                Scrollable.ensureVisible(c, duration: const Duration(milliseconds: 400), alignment: 0.05);
              }
            },
          ),
        if (justPlaced) const SizedBox(height: 12),
        // «قيّم طلبك»: بعد التوصيل، إذا بقي منتج لم يقيّمه العميل (الإشعار يفتح هذه الصفحة)
        if (_toRate(items) case final left? when left.isNotEmpty) ...[
          _RateOrderCard(count: left.length, onTap: () => _rate(left.first)),
          const SizedBox(height: 12),
        ],
        // «كيف كانت تجربة التوصيل؟» 😊 😐 😞 (مرة واحدة بعد اكتمال الطلب، النتيجة في لوحة التحكم)
        if (keys != null && o['delivery_feedback'] is Map)
          if (DeliveryFeedbackCard.wanted(o['delivery_feedback'] as Map, status)) ...[
            DeliveryFeedbackCard(
              key: const ValueKey('feedback'), // التحديث ما يمسح ملاحظة يكتبها العميل
              data: Map<String, dynamic>.from(o['delivery_feedback'] as Map),
              n: keys.n,
              k: keys.k,
              onSaved: _show,
            ),
            const SizedBox(height: 12),
          ],
        Card(
          key: _statusKey,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(tr('حالة الطلب'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    const Spacer(),
                    StatusChip(status: toS(o['status']), label: toS(o['status_ar'])),
                  ],
                ),
                const SizedBox(height: 16),
                _Timeline(status: toS(o['status']), label: toS(o['status_ar']), history: toList(o['history'])),
                if (shipment != null) ...[ShipmentBox(shipment: shipment), const SizedBox(height: 8)],
                const Divider(),
                _row(tr('تاريخ الطلب'), orderDate(toS(o['created_at']))),
                _row(tr('طريقة الدفع'), toS(o['payment_label'])),
                _row(tr('حالة الدفع'), toS(o['payment_status_ar'])),
                if (delivery != null)
                  _row(
                    tr('التوصيل'),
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
                Text(tr('المنتجات'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                for (final i in items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            SizedBox(width: 56, height: 56, child: NetImage(toS(i['image']), decode: NetImage.card)),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(orderItemName(i), maxLines: 3, overflow: TextOverflow.ellipsis),
                                  if (i['preorder'] == true)
                                    Text(
                                      tr('حجز مسبق — يُشحن عند توفره'),
                                      style: TextStyle(
                                        color: AppColors.warn,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  Text(
                                    '${kwd(toD(i['price']))} × ${toI(i['qty'])}',
                                    style: TextStyle(color: AppColors.muted, fontSize: 12.5),
                                  ),
                                  ..._serialLines(i),
                                  if (reviews[toS(i['slug'])] != null) _reviewLink(context, toS(i['slug'])),
                                ],
                              ),
                            ),
                            Text(kwd(toD(i['total'])), style: const TextStyle(fontWeight: FontWeight.w700)),
                          ],
                        ),
                        ?_warrantyCard(i),
                      ],
                    ),
                  ),
                const Divider(),
                _row(tr('المجموع الفرعي'), kwd(toD(o['subtotal']))),
                if (toD(o['discount']) > 0)
                  _row(
                    toS(o['coupon']).isEmpty ? tr('الخصم') : tr('الخصم ({0})', [toS(o['coupon'])]),
                    '- ${kwd(toD(o['discount']))}',
                  ),
                _row(tr('التوصيل'), toD(o['shipping_fee']) == 0 ? tr('مجاني') : kwd(toD(o['shipping_fee']))),
                _row(tr('الإجمالي'), kwd(toD(o['total'])), bold: true),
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
                Text(
                  pickup ? tr('الاستلام من المحل') : tr('عنوان التوصيل'),
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Text(toS(addr['recipient'])),
                Text(toS(addr['phone']), textDirection: TextDirection.ltr),
                const SizedBox(height: 4),
                if (pickup) ...[
                  Text(toS(delivery?['address']), style: const TextStyle(height: 1.5)),
                  if (toS(delivery?['map_url']).isNotEmpty)
                    TextButton.icon(
                      style: TextButton.styleFrom(foregroundColor: AppColors.link, padding: EdgeInsets.zero),
                      onPressed: () => openExternal(toS(delivery?['map_url'])),
                      icon: const Icon(Icons.map_outlined, size: 18),
                      label: Text(tr('الموقع على الخريطة')),
                    ),
                ] else
                  Text(addressLine, style: const TextStyle(height: 1.5)),
              ],
            ),
          ),
        ),
        if (keys != null) ...[
          const SizedBox(height: 12),
          OrderRequestsBox(order: o, n: keys.n, k: keys.k, onChanged: _show),
        ],
        if (justPlaced) ...[
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
            child: Text(tr('متابعة التسوق')),
          ),
        ],
      ],
    );
    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(child: Text(tr('الطلب {0}', [toS(o['number'])]), overflow: TextOverflow.ellipsis)),
            if (toS(o['number']).isNotEmpty) CopyButton(text: toS(o['number']), onDark: AppColors.dark),
          ],
        ),
      ),
      body: TapToHideKeyboard(
        child: _canRefresh
            ? RefreshIndicator(color: AppColors.orange, onRefresh: () => _refresh(byHand: true), child: list)
            : list,
      ),
    );
  }

  /// منتجات الطلب المكتمل التي لم يقيّمها العميل بعد (بدون تكرار)
  List<String>? _toRate(List<Map<String, dynamic>> items) {
    if (reviews.isEmpty) return null;
    return {
      for (final i in items)
        if (reviews[toS(i['slug'])] == 'can') toS(i['slug']),
    }.toList();
  }

  /// «قيّم المنتج» أو حالة تقييم العميل له (مثل صفحة طلباتي في الموقع)
  Widget _reviewLink(BuildContext context, String slug) {
    final (label, icon, color) = switch (reviews[slug]) {
      'pending' => (tr('تقييمك قيد المراجعة'), Icons.hourglass_top_rounded, AppColors.muted),
      'approved' => (tr('تم نشر تقييمك'), Icons.check_circle_outline_rounded, AppColors.green),
      'rejected' => (tr('لم يُنشر تقييمك · عدّله'), Icons.edit_outlined, AppColors.sale),
      _ => (tr('قيّم المنتج'), Icons.star_outline_rounded, AppColors.link),
    };
    return InkWell(
      onTap: () => _rate(slug),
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

  /// IMEI / السيريال والضمان لكل منتج (يكتبها المتجر من لوحة التحكم)
  List<Widget> _serialLines(dynamic i) {
    final serials = i is Map && i['serials'] is List
        ? (i['serials'] as List).map(toS).where((s) => s.isNotEmpty).toList()
        : [];
    return [
      if (serials.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(text: '${tr('IMEI / سيريال')}: '),
                TextSpan(
                  text: serials.join(tr('، ')),
                  style: const TextStyle(fontWeight: FontWeight.w700, fontFeatures: [FontFeature.tabularFigures()]),
                ),
              ],
            ),
            style: TextStyle(fontSize: 12, color: AppColors.text),
          ),
        ),
    ];
  }

  /// بطاقة الضمان تحت المنتج (بعد IMEI): ساري/منتهي ومن تاريخ إلى تاريخ
  Widget? _warrantyCard(dynamic i) {
    final months = i is Map ? toI(i['warranty_months']) : 0;
    if (months <= 0) return null;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: OrderWarrantyCard(months: months, start: toS(i['warranty_start']), until: toS(i['warranty_until'])),
    );
  }

  Widget _row(String a, String b, {bool bold = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 110,
          child: Text(a, style: TextStyle(color: AppColors.muted)),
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
    if (_opening != null) return; // طلب ثاني والأول يتحمل: ما ينفتحون فوق بعض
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
    if (AccountDesigns.on) {
      final list = orders == null || orders.isEmpty;
      return AcPage(
        width: 760,
        title: Text(tr('طلباتي على هذا الجهاز')),
        count: list ? 1 : orders.length,
        item: (_, i) {
          if (orders == null) return AcLoad(onRetry: () async {});
          if (orders.isEmpty) {
            return AcEmpty(
              icon: 'box',
              title: tr('لا توجد طلبات من هذا الجهاز بعد.'),
              action: tr('تسوق الآن'),
              onAction: () {
                Navigator.of(context).popUntil((r) => r.isFirst);
                openHomeTab(context);
              },
            );
          }
          return AcOrderCard(
            key: ValueKey(toS(orders[i]['n'])),
            order: AcOrder(orders[i]),
            open: () => _open(orders[i]),
            last: i == orders.length - 1,
          );
        },
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(tr('طلباتي'))),
      body: orders == null
          ? const LoadingView()
          : orders.isEmpty
          ? Center(
              child: Text(tr('لا توجد طلبات من هذا الجهاز بعد.'), style: TextStyle(color: AppColors.muted)),
            )
          : ListView.separated(
              padding: EdgeInsets.symmetric(horizontal: wideSide(context, 760, 12), vertical: 12),
              itemCount: orders.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                final o = orders[i];
                return Card(
                  child: ListTile(
                    leading: Icon(Icons.receipt_long_outlined, color: AppColors.orange),
                    title: Row(
                      children: [
                        Flexible(
                          child: Text(
                            tr('الطلب {0}', [toS(o['n'])]),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        CopyButton(text: toS(o['n'])),
                      ],
                    ),
                    subtitle: Text(tr('{0} · {1} منتج', [orderDate(toS(o['created_at'])), toI(o['count'])])),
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

/// رأس صفحة «تم الطلب»: علامة ✓ بحركة، رقم الطلب كبير مع نسخ، وزرّان
class _PlacedHeader extends StatefulWidget {
  const _PlacedHeader({required this.number, required this.onTrack});
  final String number;
  final VoidCallback onTrack;

  @override
  State<_PlacedHeader> createState() => _PlacedHeaderState();
}

class _PlacedHeaderState extends State<_PlacedHeader> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..forward();

  @override
  void initState() {
    super.initState();
    HapticFeedback.mediumImpact();
    // احتفال 🎉 قصاصات ملوّنة مع ظهور ✓، واهتزاز ثانٍ خفيف (0.11.51)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      showConfetti(context);
      Future.delayed(const Duration(milliseconds: 260), HapticFeedback.lightImpact);
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pop = CurvedAnimation(
      parent: _c,
      curve: const Interval(0, 0.7, curve: Curves.elasticOut),
    );
    final ring = CurvedAnimation(
      parent: _c,
      curve: const Interval(0.1, 1, curve: Curves.easeOut),
    );
    final green = AppColors.green;
    return Material(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(20),
      elevation: 0,
      shadowColor: Colors.black12,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 26, 18, 18),
        child: Column(
          children: [
            SizedBox(
              width: 120,
              height: 120,
              child: AnimatedBuilder(
                animation: _c,
                builder: (context, _) => Stack(
                  alignment: Alignment.center,
                  children: [
                    // حلقة تتوسع وتتلاشى
                    Transform.scale(
                      scale: 0.6 + ring.value * 0.4,
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: green.withValues(alpha: 0.16 * (1 - ring.value * 0.5)),
                        ),
                      ),
                    ),
                    Transform.scale(
                      scale: pop.value,
                      child: Container(
                        width: 78,
                        height: 78,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [green.withValues(alpha: 0.85), green],
                          ),
                          boxShadow: [
                            BoxShadow(color: green.withValues(alpha: 0.35), blurRadius: 18, offset: const Offset(0, 8)),
                          ],
                        ),
                        child: const Icon(Icons.check_rounded, color: Colors.white, size: 48),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(tr('تم استلام طلبك بنجاح!'), style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(tr('شكراً لتسوقك من ملك المستقبل'), style: TextStyle(color: AppColors.muted)),
            const SizedBox(height: 16),
            // رقم الطلب كبير: الضغط ينسخه ويظهر ✓ «تم النسخ» لمدة ثانيتين (0.11.41)
            Copyable(
              text: widget.number,
              builder: (context, copied) {
                final ok = AppColors.dark ? const Color(0xFF6EE7A8) : const Color(0xFF12A150);
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  decoration: BoxDecoration(
                    color: copied ? ok.withValues(alpha: AppColors.dark ? 0.14 : 0.08) : AppColors.soft,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: copied ? ok.withValues(alpha: 0.4) : AppColors.border),
                  ),
                  child: Column(
                    children: [
                      Text(
                        copied ? tr('تم النسخ') : tr('رقم الطلب'),
                        style: TextStyle(
                          color: copied ? ok : AppColors.muted,
                          fontSize: 12.5,
                          fontWeight: copied ? FontWeight.w700 : FontWeight.w400,
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            widget.number,
                            textDirection: TextDirection.ltr,
                            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: 2),
                          ),
                          const SizedBox(width: 8),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 180),
                            child: Icon(
                              copied ? Icons.check_circle_rounded : Icons.copy_rounded,
                              key: ValueKey(copied),
                              size: copied ? 20 : 18,
                              color: copied ? ok : AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            Text(
              tr('أرسلنا تأكيد الطلب والفاتورة إلى بريدك الإلكتروني.'),
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.muted, fontSize: 13),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48), shape: const StadiumBorder()),
                    onPressed: widget.onTrack,
                    icon: const Icon(Icons.local_shipping_outlined, size: 20),
                    label: Text(tr('تتبع طلبي')),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(minimumSize: const Size(0, 48), shape: const StadiumBorder()),
                    onPressed: () {
                      Navigator.of(context).popUntil((r) => r.isFirst);
                      openHomeTab(context);
                    },
                    child: Text(tr('متابعة التسوق'), style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// بطاقة «قيّم طلبك ⭐» أعلى تفاصيل الطلب المكتمل: الضغط يفتح نموذج التقييم لأول منتج لم يُقيَّم
class _RateOrderCard extends StatelessWidget {
  const _RateOrderCard({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.dark;
    return Material(
      color: dark ? const Color(0xFF2B2410) : const Color(0xFFFFF8E1),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: dark ? const Color(0xFF5C4A12) : const Color(0xFFFFE08A)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(colors: [Color(0xFFFFE14D), Color(0xFFFFB300)]),
                ),
                child: const Icon(Icons.star_rounded, color: Color(0xFF0F1111), size: 28),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr('كيف كان طلبك؟ قيّمه ⭐'),
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.text),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      count == 1
                          ? tr('قيّم المنتج بضغطة وساعد غيرك يختار.')
                          : tr('{0} منتجات بانتظار تقييمك — ساعد غيرك يختار.', [count]),
                      style: TextStyle(fontSize: 12.5, color: AppColors.muted),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var i = 0; i < 5; i++)
                          const Icon(Icons.star_outline_rounded, size: 22, color: Color(0xFFFFA41C)),
                      ],
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: AppColors.muted),
            ],
          ),
        ),
      ),
    );
  }
}
