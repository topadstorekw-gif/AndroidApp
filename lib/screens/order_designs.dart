part of 'order_screen.dart';

/// صفحة الطلب بأشكال «حسابي» 1–6 (1.0.29): الأشكال 1–4 بطاقات، 5 قصة الطلب على خط الزمن، 6 فاتورة وحدة.
/// بعد الدفع مباشرة (justPlaced) تبقى صفحة «تم الطلب» كما هي.
extension _AcOrderPage on _OrderScreenState {
  Map<String, dynamic> get _addr => toMap(_order['address']);
  Map<String, dynamic> get _way => toMap(_order['delivery']);
  bool get _pickup => _addr['pickup'] == true;
  List<Map<String, dynamic>> get _items => toList(_order['items']);

  Widget _designed(BuildContext context) {
    final o = AcOrder(_order);
    final notices = _notices();
    return AcPage(
      width: 760,
      onRefresh: _canRefresh ? () => _refresh(byHand: true) : null,
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: Text(orderNo(o.number), overflow: TextOverflow.ellipsis)),
          if (o.number.isNotEmpty)
            Copyable(
              text: o.number,
              builder: (context, done) => Semantics(
                button: true,
                label: tr('نسخ رقم الطلب'),
                child: SizedBox.square(
                  dimension: 44,
                  child: Center(
                    child: done
                        ? Icon(Icons.check_rounded, size: 20, color: Ac.ok)
                        : const AcIcon('copy', size: 19, plain: true),
                  ),
                ),
              ),
            ),
        ],
      ),
      children: [
        for (final n in notices) KeyedSubtree(key: n.key, child: acPad(n, bottom: 12)),
        ...switch (Ac.d) {
          5 => _story(o),
          6 => _paper(o),
          _ => _cards(o),
        },
        const SizedBox(height: 18),
        acPad(
          Center(
            child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 560), child: _actions()),
          ),
        ),
      ],
    );
  }

  /// الإرجاع، سبب الإلغاء، فشل الدفع، تقييم المنتجات، تجربة التوصيل
  List<Widget> _notices() {
    final o = _order;
    final status = toS(o['status']);
    final reason = toS(o['cancel_reason']);
    final keys = _keys;
    final left = _toRate(_items) ?? const [];
    return [
      for (final r in toList(o['returns']))
        AcNote(
          title: tr('{0}: {1}', [
            tr('طلب {0}', [tr(toS(r['type_ar']))]),
            tr(toS(r['status_ar'])),
          ]),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (toS(r['reason_ar']).isNotEmpty) tx(tr('السبب: {0}', [tr(toS(r['reason_ar']))])),
              if (toS(r['admin_note']).isNotEmpty) tx(tr('رد المتجر: {0}', [toS(r['admin_note'])])),
            ],
          ),
        ),
      if (reason.isNotEmpty) AcNote(title: tr('ألغيت الطلب'), text: tr('السبب: {0}', [tr(reason)])),
      if (status == 'on_hold' && toS(o['payment_status']) == 'failed')
        AcNote(
          title: tr('الدفع ما اكتمل'),
          text: o['can_cancel'] == true
              ? tr('طلبك معلّق، تواصل معنا أو الغِه واطلب من جديد.')
              : tr('طلبك معلّق، تواصل معنا.'),
        ),
      if (left.isNotEmpty)
        AcNote(
          title: tr('كيف كان طلبك؟'),
          child: AcLink(tr('قيّم المنتج'), under: true, onTap: () => _rate(left.first)),
        ),
      if (keys != null &&
          o['delivery_feedback'] is Map &&
          DeliveryFeedbackCard.wanted(toMap(o['delivery_feedback']), status))
        // المفتاح: التحديث ما يمسح ملاحظة يكتبها العميل
        DeliveryFeedbackCard(
          key: const ValueKey('feedback'),
          data: toMap(o['delivery_feedback']),
          n: keys.n,
          k: keys.k,
          onSaved: _update,
        ),
    ];
  }

  // ===== 1–4 =====

  List<Widget> _cards(AcOrder o) => [
    AcBox(
      padding: _in,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AcEnds(tx(tr('حالة الطلب'), w: w6), o.dot()),
            const SizedBox(height: 12),
            AcTimeline(o, pickup: _pickup),
          ],
        ),
      ],
    ),
    AcBox(
      top: 12,
      padding: const EdgeInsets.symmetric(vertical: 5),
      children: [
        AcKvs([AcKv(tr('تاريخ الطلب'), acFull(o.created)), ..._payRows(o), ..._shipRows(o)]),
      ],
    ),
    ?_trackButton(o),
    if (_note.isNotEmpty) acPad(AcNote(title: tr('ملاحظتك على الطلب'), text: _note), top: 12),
    acSec(tr('المنتجات')),
    AcBox(
      indent: 0,
      children: [for (final i in _items) Padding(padding: _in, child: _item(i))],
    ),
    acSec(tr('الحساب')),
    AcBox(padding: const EdgeInsets.only(top: 5), children: [AcKvs(_money)]),
    acSec(_addressTitle),
    AcBox(padding: _in, children: [_address()]),
  ];

  EdgeInsets get _in => EdgeInsets.symmetric(horizontal: Ac.side, vertical: 14);
  String get _note => toS(_order['notes']);
  String get _addressTitle => _pickup ? tr('الاستلام من المحل') : tr('عنوان التوصيل');

  List<AcKv> _payRows(AcOrder o) => [
    if (o.payment.isNotEmpty) AcKv(tr('طريقة الدفع'), o.payment),
    if (o.paid.isNotEmpty) AcKv(tr('حالة الدفع'), o.paid, bad: o.payFailed),
  ];

  List<AcKv> _shipRows(AcOrder o) {
    final s = o.shipment;
    final way = [toS(_way['label']), toS(_way['eta'])].where((x) => x.isNotEmpty).map(tr).join(' · ');
    return [
      if (way.isNotEmpty) AcKv(tr('طريقة التوصيل'), way),
      if (s != null) ...[
        AcKv(
          tr('شركة الشحن'),
          s['is_courier'] == true ? tr('مع مندوب المتجر') : pickName(toS(s['carrier_name']), toS(s['carrier_name_en'])),
        ),
        if (o.tracking.isNotEmpty) AcKv(tr('رقم التتبع'), o.tracking, copy: true),
      ],
    ];
  }

  Widget? _trackButton(AcOrder o) {
    final url = toS(o.shipment?['tracking_url']);
    return url.isEmpty
        ? null
        : acPad(AcButton(tr('تتبع الشحنة'), icon: 'truck', kind: AcKind.alt, onTap: () => openExternal(url)), top: 12);
  }

  List<AcKv> get _money {
    final o = _order;
    final off = toD(o['discount']), fee = toD(o['shipping_fee']);
    return [
      AcKv(tr('المجموع الفرعي'), kwd(toD(o['subtotal']))),
      if (off > 0)
        AcKv(toS(o['coupon']).isEmpty ? tr('الخصم') : tr('الخصم ({0})', [toS(o['coupon'])]), '- ${kwd(off)}'),
      AcKv(tr('التوصيل'), fee == 0 ? tr('مجاني') : kwd(fee)),
      AcKv(tr('الإجمالي'), kwd(toD(o['total'])), total: true),
    ];
  }

  /// [slip] داخل الفاتورة: بدون صورة
  Widget _item(Map<String, dynamic> i, {bool slip = false}) {
    final slug = toS(i['slug']);
    final serials = i['serials'] is List
        ? (i['serials'] as List).map(toS).where((s) => s.isNotEmpty).toList()
        : const [];
    final months = toI(i['warranty_months']);
    final qty = toI(i['qty']);
    final total = tx(kwd(toD(i['total'])), w: w6);
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: tx(toS(i['name']), w: w6)),
            const SizedBox(width: 10),
            total,
          ],
        ),
        if (toS(i['variant']).isNotEmpty) txm(toS(i['variant'])),
        txm('${kwd(toD(i['price']))} × $qty'),
        if (i['preorder'] == true) txm(tr('حجز مسبق، يُشحن عند توفره')),
        if (serials.isNotEmpty) txm('${tr('IMEI / سيريال')}: ${serials.map((s) => ltr(s)).join(tr('، '))}'),
        if (months > 0) txm(warrantyLine(months, toS(i['warranty_until']))),
        if (reviews[slug] case final r?)
          AcLink(
            switch (r) {
              'pending' => tr('تقييمك قيد المراجعة'),
              'approved' => tr('تم نشر تقييمك'),
              'rejected' => tr('لم يُنشر تقييمك · عدّله'),
              _ => tr('قيّم المنتج'),
            },
            under: true,
            size: 14.5,
            onTap: () => _rate(slug),
          ),
      ],
    );
    if (slip) return body;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AcPic(toS(i['image'])),
        const SizedBox(width: 12),
        Expanded(child: body),
      ],
    );
  }

  Widget _address() {
    final a = _addr;
    final line = [
      a['country_name'],
      a['governorate'],
      a['city'],
      a['area'],
      if (toS(a['block']).isNotEmpty) tr('قطعة {0}', [a['block']]),
      if (toS(a['street']).isNotEmpty) tr('شارع {0}', [a['street']]),
      if (toS(a['avenue']).isNotEmpty) tr('جادة {0}', [a['avenue']]),
      if (toS(a['building']).isNotEmpty) tr('منزل {0}', [a['building']]),
    ].where((x) => toS(x).isNotEmpty).join(tr('، '));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (toS(a['recipient']).isNotEmpty) tx(toS(a['recipient']), w: w6),
        if (_pickup) ...[
          if (toS(_way['address']).isNotEmpty) tx(toS(_way['address'])),
          if (toS(a['phone']).isNotEmpty) txm(ltr(toS(a['phone']))),
          if (toS(_way['map_url']).isNotEmpty)
            AcLink(tr('الموقع على الخريطة'), under: true, onTap: () => openExternal(toS(_way['map_url']))),
        ] else ...[
          tx(line),
          if (toS(a['phone']).isNotEmpty) txm(ltr(toS(a['phone']))),
        ],
      ],
    );
  }

  // ===== 5: خط الزمن =====

  List<Widget> _story(AcOrder o) {
    Widget step(Color? fill, String at, String title, List<Widget> body, {bool last = false, bool off = false}) =>
        acPad(
          AcStep(
            big: true,
            last: last,
            fill: fill,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (at.isNotEmpty) txm(acFull(at), size: 13.5),
                tx(title, size: 16, w: w6, c: off ? Ac.muted : null),
                if (body.isNotEmpty) const SizedBox(height: 4),
                ...body,
              ],
            ),
          ),
        );
    final goods = [for (final i in _items) Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: _item(i))];
    final first = <Widget>[
      AcKvs(_payRows(o), tight: true),
      if (_note.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: AcNote(title: tr('ملاحظتك على الطلب'), text: _note),
        ),
    ];
    final ship = <Widget>[
      if (_shipRows(o).isNotEmpty) AcKvs(_shipRows(o), tight: true),
      if (toS(o.shipment?['tracking_url']).isNotEmpty)
        AcLink(tr('تتبع الشحنة'), under: true, onTap: () => openExternal(toS(o.shipment!['tracking_url']))),
    ];
    final money = [
      acSec(tr('الحساب')),
      AcBox(padding: const EdgeInsets.only(top: 5), children: [AcKvs(_money)]),
    ];
    if (o.off) {
      final past = o.history.where((h) => toS(h['status']) != 'new').toList();
      return [
        const SizedBox(height: 4),
        step(Ac.yellow, o.created, tr('تم الطلب'), [...first, ...goods]),
        for (final (i, h) in past.indexed)
          step(
            i == past.length - 1 ? null : Ac.yellow,
            toS(h['at']),
            o.name(toS(h['status']), toS(h['status_ar'])),
            const [],
            last: i == past.length - 1,
          ),
        if (past.isEmpty) step(null, '', o.label, const [], last: true),
        if (ship.isNotEmpty) acPad(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: ship), top: 8),
        ...money,
        acSec(_addressTitle),
        AcBox(padding: _in, children: [_address()]),
      ];
    }
    final color = o.done ? Ac.ok : Ac.yellow;
    Color? fill(int i) => i <= o.step ? color : null;
    String at(int i, String st) => i <= o.step ? o.at(st) : '';
    return [
      const SizedBox(height: 4),
      step(color, o.created, tr('تم الطلب'), first),
      step(fill(1), at(1, 'processing'), o.step >= 1 ? tr('جاري التجهيز') : tr('التجهيز'), goods, off: o.step < 1),
      step(
        fill(2),
        at(2, 'shipped'),
        _pickup ? tr('جاهز للاستلام') : (o.step >= 2 ? tr('تم الشحن') : acShipping),
        ship,
        off: o.step < 2,
      ),
      step(
        fill(3),
        at(3, 'completed'),
        _pickup
            ? (o.done ? tr('تم الاستلام') : tr('الاستلام من المحل'))
            : (o.done ? tr('تم التوصيل') : tr('التوصيل إلى')),
        [_address()],
        off: !o.done,
        last: true,
      ),
      ...money,
    ];
  }

  // ===== 6: فاتورة =====

  List<Widget> _paper(AcOrder o) => [
    acPad(
      AcPaper(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 54,
                height: 54,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                child: Image.asset('assets/logo.png', fit: BoxFit.contain, cacheWidth: 160),
              ),
            ),
            const SizedBox(height: 4),
            tx(L.en ? 'King Future' : AppConfig.appName, size: 18, w: w7, a: TextAlign.center),
            txm(acFull(o.created), a: TextAlign.center),
            const SizedBox(height: 9),
            Center(child: o.stamp()),
            const AcDash(gap: 12),
            for (final i in _items)
              Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: _item(i, slip: true)),
            const AcDash(gap: 12),
            AcKvs(_money, tight: true),
            const AcDash(gap: 12),
            AcKvs([..._payRows(o), ..._shipRows(o)], tight: true),
            const AcDash(gap: 12),
            AcTimeline(o, pickup: _pickup),
            const AcDash(gap: 12),
            txm(_addressTitle),
            _address(),
            if (_note.isNotEmpty) ...[const AcDash(gap: 12), txm(tr('ملاحظتك على الطلب')), tx(_note)],
          ],
        ),
      ),
    ),
    ?_trackButton(o),
  ];

  Widget _actions() {
    final o = _order;
    final keys = _keys;
    final canPdf = (viewK ?? '').isNotEmpty || orderKeys(invoicePath) != null;
    final canReturn = keys != null && o['can_return'] == true;
    final until = acTime(toS(o['return_until']));
    final items = _items.where((i) => toS(i['slug']).isNotEmpty || toS(i['product_slug']).isNotEmpty).toList();
    final all = <Widget>[
      if (items.isNotEmpty) _Again(_items),
      if (canPdf)
        Builder(
          builder: (context) => AcButton(
            tr('الفاتورة PDF'),
            icon: 'doc',
            kind: AcKind.alt,
            run: () => shareInvoice(context, number: viewN ?? toS(o['number']), k: viewK ?? '', path: invoicePath),
          ),
        ),
      if (keys != null && o['can_cancel'] == true)
        AcButton(
          tr('إلغاء الطلب'),
          kind: AcKind.alt,
          danger: true,
          onTap: () async {
            final r = await openCancelOrder(context, n: keys.n, k: keys.k);
            if (r != null && mounted) _update(r);
          },
        ),
      if (canReturn)
        AcButton(
          tr('طلب إرجاع أو استبدال'),
          kind: AcKind.alt,
          onTap: () async {
            final r = await openReturnOrder(context, n: keys.n, k: keys.k, items: _items);
            if (r != null && mounted) _update(r);
          },
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, w) in all.indexed) ...[if (i > 0) const SizedBox(height: 9), w],
        if (canReturn && until != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: txm(tr('متاح حتى {0}', [acDayYear(until)]), a: TextAlign.center),
          ),
      ],
    );
  }
}

/// «اطلب مرة ثانية»: الدائرة تختفي بعد الإضافة، لا بعد الرجوع من السلة
class _Again extends StatefulWidget {
  const _Again(this.items);
  final List<Map<String, dynamic>> items;

  @override
  State<_Again> createState() => _AgainState();
}

class _AgainState extends State<_Again> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) => AcButton(
    tr('اطلب مرة ثانية'),
    busy: _busy,
    onTap: () {
      setState(() => _busy = true);
      reorderItems(
        context,
        widget.items,
        onAdded: () {
          if (mounted) setState(() => _busy = false);
        },
      );
    },
  );
}
