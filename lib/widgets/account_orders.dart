import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import '../core/links.dart';
import '../core/models.dart';
import 'account_designs.dart';
import 'order_extras.dart';

/// طلب للعرض في أشكال «حسابي». يقرأ رد account/orders وorders/view وtrack-order والطلبات المحفوظة في الجهاز،
/// والحقل الناقص (متجر أقدم) لا يظهر.
class AcOrder {
  AcOrder(this.m);
  final Map<String, dynamic> m;

  String get number => toS(m['number']).isEmpty ? toS(m['n']) : toS(m['number']);
  String get status => toS(m['status']);

  /// استلام من المحل: «جاهز للاستلام» بدل «تم الشحن»
  bool get pickup => m['pickup'] == true || toMap(m['address'])['pickup'] == true;
  String name(String st, String ar) => switch (st) {
    'shipped' when pickup => tr('جاهز للاستلام'),
    'completed' when pickup => tr('تم الاستلام'),
    _ => tr(ar),
  };
  String get label => name(status, toS(m['status_ar']));
  double get total => toD(m['total']);
  String get created => toS(m['created_at']);
  String get payment => tr(toS(m['payment_label']));
  String get paid => tr(toS(m['payment_status_ar']));
  bool get payFailed => toS(m['payment_status']) == 'failed';
  bool get cash => toS(m['payment_method']) == 'cod';
  Map<String, dynamic>? get shipment =>
      status == 'cancelled' || status == 'refunded' ? null : ShipmentBox.of(m['shipment']);
  String get tracking => toS(shipment?['tracking_number']);

  late final List<Map<String, dynamic>> lines = toList(m['lines'] is List ? m['lines'] : m['items']);
  late final List<Map<String, dynamic>> history = toList(m['history']);

  int get count {
    if (m['count'] != null) return toI(m['count']);
    if (m['items'] is num) return toI(m['items']);
    return lines.fold(0, (a, i) => a + toI(i['qty']));
  }

  List<String> get images => m['images'] is List
      ? (m['images'] as List).map(toS).where((s) => s.isNotEmpty).toList()
      : [for (final i in lines) toS(i['image'])].where((s) => s.isNotEmpty).take(4).toList();

  /// آخر مرحلة وصلها (0 تم الطلب … 3 تم التوصيل)، أو ‎-1 خارج المسار (معلّق، ملغي، مسترجع)
  int get step => switch (status) {
    'new' => 0,
    'processing' => 1,
    'shipped' => 2,
    'completed' => 3,
    _ => -1,
  };
  bool get done => step == 3;
  bool get off => step < 0;

  /// وقت آخر وصول لحالة، أو فاضي
  String at(String st) {
    final h = history.where((h) => toS(h['status']) == st);
    return h.isEmpty ? (st == 'new' ? created : '') : toS(h.last['at']);
  }

  Widget dot() => AcDot(label, ok: done, no: off);
  Widget stamp() => AcStamp(label, ok: done, no: off);
}

/// طريقة الدفع وحالته بسطر واحد
class AcPay extends StatelessWidget {
  const AcPay(this.o, {super.key});
  final AcOrder o;

  @override
  Widget build(BuildContext context) => o.payment.isEmpty
      ? const SizedBox.shrink()
      : Wrap(
          spacing: 7,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            AcIcon(o.cash ? 'cash' : 'card', size: 17, color: Ac.muted, plain: true),
            txm(o.payment),
            if (o.paid.isNotEmpty)
              tx('· ${o.paid}', size: 14, c: o.payFailed ? Ac.bad : Ac.muted, w: o.payFailed ? w6 : FontWeight.w400),
          ],
        );
}

/// طرفا سطر: الثاني يأخذ عرضه كاملاً (حتى 55%) والأول الباقي، فلا ينكسر التاريخ والمكان يكفيه
class AcEnds extends StatelessWidget {
  const AcEnds(this.a, this.b, {super.key});
  final Widget a, b;

  @override
  Widget build(BuildContext context) => Table(
    defaultVerticalAlignment: TableCellVerticalAlignment.middle,
    columnWidths: const {1: MinColumnWidth(IntrinsicColumnWidth(), FractionColumnWidth(.55))},
    children: [
      TableRow(
        children: [
          Align(alignment: AlignmentDirectional.centerStart, child: a),
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 10),
            child: Align(alignment: AlignmentDirectional.centerEnd, child: b),
          ),
        ],
      ),
    ],
  );
}

/// الشحنة تحت الطلب في «تتبع طلبك»: الشركة ورقم التتبع ورابطه
class AcShip extends StatelessWidget {
  const AcShip(this.o, {super.key, this.link = true});
  final AcOrder o;
  final bool link;

  @override
  Widget build(BuildContext context) {
    final s = o.shipment!;
    final url = toS(s['tracking_url']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AcKvs([
          AcKv(
            tr('شركة الشحن'),
            s['is_courier'] == true
                ? tr('مع مندوب المتجر')
                : pickName(toS(s['carrier_name']), toS(s['carrier_name_en'])),
          ),
          if (o.tracking.isNotEmpty) AcKv(tr('رقم التتبع'), o.tracking, copy: true),
        ]),
        if (link && url.isNotEmpty)
          Padding(
            padding: EdgeInsets.symmetric(horizontal: Ac.side),
            child: AcLink(tr('تتبع الشحنة'), under: true, onTap: () => openExternal(url)),
          ),
      ],
    );
  }
}

/// أربع مراحل على خط واحد
class AcSteps extends StatelessWidget {
  const AcSteps(this.step, {super.key, this.pickup = false});
  final int step;
  final bool pickup;

  @override
  Widget build(BuildContext context) {
    final names = [
      tr('تم الطلب'),
      tr('التجهيز'),
      pickup ? tr('جاهز') : acShipping,
      pickup ? tr('الاستلام') : tr('التوصيل'),
    ];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < 4; i++) ...[
          if (i > 0) const SizedBox(width: 5),
          Expanded(
            child: Column(
              children: [
                Container(
                  height: 5,
                  decoration: BoxDecoration(
                    color: i <= step ? Ac.yellow : Ac.soft,
                    borderRadius: BorderRadius.circular(3),
                    border: Border.all(color: i <= step ? Ac.yellow : Ac.line),
                  ),
                ),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: tx(
                    names[i],
                    size: 12.5,
                    w: i == step ? w6 : FontWeight.w400,
                    c: i == step ? null : Ac.muted,
                    h: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// بطاقة طلب في القائمة بشكل «حسابي» المختار.
/// [open] يجيب التفاصيل ثم يفتح الصفحة (البطاقة تبهت وتظهر دائرة حتى يجهز).
class AcOrderCard extends StatefulWidget {
  const AcOrderCard({super.key, required this.order, required this.open, this.last = false, this.busy = false});
  final AcOrder order;

  /// يُفتح من خارج البطاقة (إشعار)
  final bool busy;
  final Future<void> Function() open;

  /// آخر عنصر (الشكل 5: ينتهي الخط)
  final bool last;

  @override
  State<AcOrderCard> createState() => _AcOrderCardState();
}

class _AcOrderCardState extends State<AcOrderCard> {
  bool _busy = false;

  Future<void> _open() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.open();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final card = switch (Ac.d) {
      2 => _wide(),
      3 => _line(),
      4 => _actions(),
      5 => _event(),
      6 => _paper(),
      _ => _box(),
    };
    final busy = _busy || widget.busy;
    return Stack(
      alignment: Alignment.center,
      children: [
        // قارئ الشاشة يقرأ البطاقة كلها كزر واحد (الشكل 4 فيه أزراره)
        Opacity(
          opacity: busy ? .45 : 1,
          child: Ac.d == 4 ? card : MergeSemantics(child: card),
        ),
        if (busy) const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.4)),
      ],
    );
  }

  AcOrder get o => widget.order;
  Widget get _total => FittedBox(
    fit: BoxFit.scaleDown,
    child: tx(kwd(o.total), w: w7),
  );
  Widget get _no => tx(orderNo(o.number), w: w6, lines: 1);
  Widget get _date => txm(acFull(o.created));
  String get _count => o.count > 0 ? productsCount(o.count) : '';
  Widget _dotOrNo() => o.label.isEmpty ? _no : o.dot();

  Widget _shell(Widget child) => Padding(
    padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
    child: AcSurface(onTap: _open, padding: const EdgeInsets.all(14), child: child),
  );

  /// 1: الحالة والإجمالي، الصور، الرقم والعدد، التاريخ والدفع
  Widget _box() => _shell(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AcEnds(_dotOrNo(), _total),
        if (o.images.isNotEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 11), child: AcPics(o.images))
        else
          const SizedBox(height: 4),
        AcEnds(o.label.isEmpty ? _date : _no, txm(_count, lines: 1)),
        if (o.label.isNotEmpty) _date,
        AcPay(o),
      ],
    ),
  );

  /// 2: صورة المنتج على الطرف وبجانبها كل شيء
  Widget _wide() {
    final small = MediaQuery.sizeOf(context).width < 374;
    return _shell(
      Row(
        children: [
          if (o.images.isNotEmpty) ...[AcPic(o.images.first, size: small ? 56 : 66), const SizedBox(width: 13)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AcEnds(_no, _total),
                _date,
                AcPay(o),
                if (o.label.isEmpty) txm(_count) else AcEnds(o.dot(), txm(_count, lines: 1)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 3: سطور بدون صندوق
  Widget _line() => InkWell(
    onTap: _open,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: Ac.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AcEnds(_no, o.label.isEmpty ? txm(_count, lines: 1) : o.dot()),
          const SizedBox(height: 3),
          Row(
            children: [
              Expanded(child: _date),
              const SizedBox(width: 10),
              _total,
            ],
          ),
          if (o.payment.isNotEmpty) ...[const SizedBox(height: 3), AcPay(o)],
        ],
      ),
    ),
  );

  /// 4: ومعها زر التفاصيل وزر ثاني حسب الحالة
  Widget _actions() {
    final url = toS(o.shipment?['tracking_url']);
    final items = o.lines.where((l) => toS(l['slug']).isNotEmpty).toList();
    final details = AcButton(tr('التفاصيل'), kind: AcKind.alt, height: 42, onTap: _open);
    final second = o.step == 2 && url.isNotEmpty
        ? AcButton(tr('تتبع الطلب'), height: 42, onTap: () => openExternal(url))
        : (items.isEmpty
              ? null
              : AcButton(tr('اطلب مرة ثانية'), kind: AcKind.alt, height: 42, busy: _adding, onTap: _again));
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
      child: AcSurface(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AcEnds(_no, o.label.isEmpty ? txm(_count, lines: 1) : o.dot()),
            _date,
            if (o.images.isNotEmpty)
              Padding(padding: const EdgeInsets.symmetric(vertical: 11), child: AcPics(o.images))
            else
              const SizedBox(height: 6),
            Row(
              children: [
                Expanded(child: o.payment.isEmpty ? txm(_count) : AcPay(o)),
                const SizedBox(width: 10),
                _total,
              ],
            ),
            const SizedBox(height: 10),
            if (second == null) details else AcTwo(details, second),
          ],
        ),
      ),
    );
  }

  bool _adding = false;

  /// الدائرة تختفي بعد الإضافة، لا بعد الرجوع من السلة
  void _again() {
    setState(() => _adding = true);
    reorderItems(
      context,
      o.lines,
      onAdded: () {
        if (mounted) setState(() => _adding = false);
      },
    );
  }

  /// 5: حدث على خط الزمن
  Widget _event() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 14),
    child: AcStep(
      big: true,
      last: widget.last,
      fill: o.done ? Ac.ok : (o.off ? null : Ac.yellow),
      onTap: _open,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          txm(acFull(o.created), size: 13.5),
          AcEnds(tx(o.label.isEmpty ? orderNo(o.number) : o.label, size: 16, w: w6, lines: 1), _total),
          txm([if (o.label.isNotEmpty) orderNo(o.number), if (_count.isNotEmpty) _count].join(' · ')),
          AcPay(o),
          if (o.images.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 9), child: AcPics(o.images)),
        ],
      ),
    ),
  );

  /// 6: ورقة فاتورة صغيرة
  Widget _paper() => Padding(
    padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
    child: AcPaper(
      onTap: _open,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AcEnds(_no, o.label.isEmpty ? const SizedBox() : o.stamp()),
          _date,
          const AcDash(gap: 12),
          AcKvs(tight: true, [
            AcKv(_count, kwd(o.total)),
            if (o.payment.isNotEmpty) AcKv(o.payment, o.paid, bad: o.payFailed),
          ]),
        ],
      ),
    ),
  );
}

/// مراحل الطلب بالتواريخ (الأشكال 1–4 و6)
class AcTimeline extends StatelessWidget {
  const AcTimeline(this.o, {super.key, this.pickup = false});
  final AcOrder o;
  final bool pickup;

  @override
  Widget build(BuildContext context) {
    final names = [
      tr('تم الطلب'),
      tr('جاري التجهيز'),
      pickup ? tr('جاهز للاستلام') : tr('تم الشحن'),
      pickup ? tr('تم الاستلام') : tr('تم التوصيل'),
    ];
    const keys = ['new', 'processing', 'shipped', 'completed'];
    // خارج المسار: كل ما مر عليه الطلب فعلاً
    final rows = o.off
        ? [
            if (o.history.isEmpty || toS(o.history.first['status']) != 'new') (tr('تم الطلب'), o.created),
            for (final h in o.history) (o.name(toS(h['status']), toS(h['status_ar'])), toS(h['at'])),
            if (o.history.isEmpty) (o.label, ''),
          ]
        : [for (var i = 0; i < 4; i++) (names[i], i <= o.step ? o.at(keys[i]) : '')];
    final now = o.off ? rows.length - 1 : o.step;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < rows.length; i++)
          AcStep(
            fill: i <= now ? Ac.yellow : null,
            next: i < now ? Ac.yellow : null,
            last: i == rows.length - 1,
            child: AcEnds(
              tx(rows[i].$1, w: i == now ? w7 : (i < now ? w5 : FontWeight.w400), c: i > now ? Ac.muted : null),
              txm(acShort(rows[i].$2)),
            ),
          ),
      ],
    );
  }
}
