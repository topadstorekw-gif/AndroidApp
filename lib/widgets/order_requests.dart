import 'package:dio/dio.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/theme.dart';
import 'account_designs.dart';
import 'common.dart';
import 'order_extras.dart';
import 'keyboard.dart';

/// إلغاء الطلب (قبل تجهيزه) وطلب الإرجاع أو الاستبدال (بعد اكتماله) — مثل صفحة الطلب في الموقع
/// يعمل بمفتاح رابط الطلب (n + k). إذا لم تصل حالة الطلب (من «طلباتي» في الحساب) يجلبها من orders/view.
class OrderRequestsBox extends StatefulWidget {
  const OrderRequestsBox({super.key, required this.order, required this.n, required this.k, required this.onChanged});

  final Map<String, dynamic> order;
  final String n;
  final String k;
  final ValueChanged<Map<String, dynamic>> onChanged;

  @override
  State<OrderRequestsBox> createState() => _OrderRequestsBoxState();
}

class _OrderRequestsBoxState extends State<OrderRequestsBox> {
  Map<String, dynamic>? _o;

  @override
  void initState() {
    super.initState();
    _o = widget.order.containsKey('can_cancel') ? widget.order : null;
    if (_o == null) _fetch();
  }

  @override
  void didUpdateWidget(OrderRequestsBox old) {
    super.didUpdateWidget(old);
    if (widget.order.containsKey('can_cancel')) _o = widget.order;
  }

  Future<void> _fetch() async {
    try {
      final r = await Api.instance.get('orders/view', query: {'n': widget.n, 'k': widget.k});
      if (mounted && r['order'] is Map) setState(() => _o = Map<String, dynamic>.from(r['order'] as Map));
    } catch (_) {}
  }

  void _updated(Map<String, dynamic> order) {
    setState(() => _o = order);
    widget.onChanged(order);
  }

  @override
  Widget build(BuildContext context) {
    final o = _o;
    if (o == null) return const SizedBox.shrink();
    final returns = toList(o['returns']);
    final canCancel = o['can_cancel'] == true, canReturn = o['can_return'] == true;
    final reason = toS(o['cancel_reason']);
    if (!canCancel && !canReturn && returns.isEmpty && reason.isEmpty) return const SizedBox.shrink();
    final until = DateTime.tryParse(toS(o['return_until']))?.toLocal();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(tr('تحتاج مساعدة في طلبك؟'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            if (reason.isNotEmpty) _Note(color: AppColors.sale, text: tr('ألغيت الطلب: {0}', [reason])),
            for (final r in returns) _ReturnStatus(r: r),
            if (canCancel)
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.sale,
                  side: BorderSide(color: AppColors.sale.withValues(alpha: 0.5)),
                  minimumSize: const Size.fromHeight(46),
                ),
                onPressed: () async {
                  final r = await _sheet<Map<String, dynamic>>(_CancelSheet(n: widget.n, k: widget.k));
                  if (r != null) _updated(r);
                },
                icon: const Icon(Icons.cancel_outlined),
                label: Text(tr('إلغاء الطلب')),
              ),
            if (canReturn) ...[
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.text,
                  minimumSize: const Size.fromHeight(46),
                ),
                onPressed: () async {
                  final r = await _sheet<Map<String, dynamic>>(
                    _ReturnSheet(n: widget.n, k: widget.k, items: toList(o['items'])),
                  );
                  if (r != null) _updated(r);
                },
                icon: const Icon(Icons.assignment_return_outlined),
                label: Text(tr('طلب إرجاع أو استبدال')),
              ),
              if (until != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    tr('متاح حتى {0}', ['${until.year}/${until.month}/${until.day}']),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.muted, fontSize: 12.5),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Future<T?> _sheet<T>(Widget child) {
    hideKeyboard();
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: AppColors.card,
      builder: (_) => TapToHideKeyboard(child: child),
    );
  }
}

/// نافذة الإلغاء بشكل «حسابي» المختار. ترجع الطلب بعد الإلغاء، أو null
Future<Map<String, dynamic>?> openCancelOrder(BuildContext context, {required String n, required String k}) =>
    acSheet<Map<String, dynamic>>(context, (_) => _CancelSheet(n: n, k: k));

/// نافذة الإرجاع أو الاستبدال بشكل «حسابي» المختار
Future<Map<String, dynamic>?> openReturnOrder(
  BuildContext context, {
  required String n,
  required String k,
  required List<Map<String, dynamic>> items,
}) => acSheet<Map<String, dynamic>>(context, (_) => _ReturnSheet(n: n, k: k, items: items));

class _Note extends StatelessWidget {
  const _Note({required this.color, required this.text});
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(color: color.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(10)),
    child: Text(text, style: TextStyle(color: AppColors.text, height: 1.5)),
  );
}

class _ReturnStatus extends StatelessWidget {
  const _ReturnStatus({required this.r});
  final Map<String, dynamic> r;

  @override
  Widget build(BuildContext context) {
    final st = toS(r['status']);
    final color = switch (st) {
      'rejected' => AppColors.sale,
      'approved' || 'received' || 'completed' => AppColors.green,
      _ => AppColors.warn,
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(tr('طلب {0}', [tr(toS(r['type_ar']))]), style: const TextStyle(fontWeight: FontWeight.w800)),
              const Spacer(),
              Text(
                tr(toS(r['status_ar'])),
                style: TextStyle(color: color, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(tr(toS(r['reason_ar'])), style: TextStyle(color: AppColors.muted, fontSize: 13)),
          if (toS(r['admin_note']).isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(tr('رد المتجر: {0}', [toS(r['admin_note'])]), style: const TextStyle(height: 1.5)),
            ),
        ],
      ),
    );
  }
}

/// أسباب الإلغاء والإرجاع من الخادم (مرة واحدة إذا وصلت)
Map<String, dynamic>? _reasons;

@visibleForTesting
void resetOrderReasons() => _reasons = null;

/// قائمة الأسباب داخل النافذة: دائرة، ثم الأسباب، أو الخطأ مع إعادة المحاولة
class _Reasons extends StatefulWidget {
  const _Reasons({required this.kind, required this.value, required this.onChanged, this.ac = false});

  /// cancel أو return
  final String kind;
  final String? value;
  final ValueChanged<String?> onChanged;
  final bool ac;

  @override
  State<_Reasons> createState() => _ReasonsState();
}

class _ReasonsState extends State<_Reasons> {
  String? _error;

  @override
  void initState() {
    super.initState();
    if (toList(_reasons?[widget.kind]).isEmpty) _load();
  }

  Future<void> _load() async {
    String? error;
    try {
      final r = await Api.instance.get('orders/reasons');
      if (toList(r[widget.kind]).isNotEmpty) {
        _reasons = r;
      } else {
        error = tr('حدث خطأ. حاول مرة أخرى.');
      }
    } catch (e) {
      error = e.toString();
    }
    if (mounted) setState(() => _error = error);
  }

  void _retry() {
    setState(() => _error = null);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final list = toList(_reasons?[widget.kind]);
    if (list.isEmpty && _error != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          children: [
            if (widget.ac) tx(_error!, w: w6, a: TextAlign.center) else Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 10),
            if (widget.ac)
              SizedBox(
                width: 220,
                child: AcButton(tr('إعادة المحاولة'), kind: AcKind.alt, onTap: _retry),
              )
            else
              OutlinedButton.icon(
                onPressed: _retry,
                icon: const Icon(Icons.refresh),
                label: Text(tr('إعادة المحاولة')),
              ),
          ],
        ),
      );
    }
    if (list.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: Center(child: CircularProgressIndicator(strokeWidth: widget.ac ? 2.6 : null)),
      );
    }
    if (widget.ac) {
      return Column(
        children: [
          for (final r in list)
            AcRadio(
              label: tr(toS(r['label'])),
              on: toS(r['code']) == widget.value,
              onTap: () => widget.onChanged(toS(r['code'])),
            ),
        ],
      );
    }
    return RadioGroup<String>(
      groupValue: widget.value,
      onChanged: widget.onChanged,
      child: Column(
        children: [
          for (final r in list)
            RadioListTile<String>(
              dense: true,
              contentPadding: EdgeInsets.zero,
              activeColor: AppColors.orange,
              value: toS(r['code']),
              title: Text(tr(toS(r['label']))),
            ),
        ],
      ),
    );
  }
}

class _CancelSheet extends StatefulWidget {
  const _CancelSheet({required this.n, required this.k});
  final String n, k;

  @override
  State<_CancelSheet> createState() => _CancelSheetState();
}

class _CancelSheetState extends State<_CancelSheet> {
  String? _reason;
  final _note = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_reason == null) {
      setState(() => _error = tr('اختر سبب الإلغاء.'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await Api.instance.post('orders/cancel', {
        'n': widget.n,
        'k': widget.k,
        'reason': _reason,
        'note': _note.text.trim(),
      });
      if (!mounted) return;
      toast(context, tr('تم إلغاء طلبك.'));
      Navigator.pop(context, Map<String, dynamic>.from(r['order'] as Map));
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AcScope.on(context) ? _designed(context) : _classic(context);

  Widget _designed(BuildContext context) => AcSheetBody(
    children: [
      tx(tr('إلغاء الطلب'), size: 18, w: w7),
      txm(tr('يمكنك إلغاء الطلب قبل تجهيزه. اختر السبب:')),
      const SizedBox(height: 4),
      _Reasons(kind: 'cancel', value: _reason, onChanged: (v) => setState(() => _reason = v), ac: true),
      const SizedBox(height: 6),
      TextField(
        controller: _note,
        selectionControls: pageDragControls(_note),
        maxLength: 300,
        minLines: 2,
        maxLines: 4,
        style: TextStyle(fontSize: 16, color: Ac.text),
        decoration: InputDecoration(hintText: tr('ملاحظة (اختياري)'), counterText: ''),
      ),
      if (_error != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: tx(_error!, c: Ac.bad),
        ),
      const SizedBox(height: 12),
      AcTwo(
        AcButton(tr('رجوع'), kind: AcKind.alt, onTap: () => Navigator.pop(context)),
        AcButton(tr('تأكيد الإلغاء'), kind: AcKind.alt, danger: true, busy: _busy, onTap: _send),
      ),
    ],
  );

  Widget _classic(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
    child: SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(tr('إلغاء الطلب'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(tr('يمكنك إلغاء الطلب قبل تجهيزه. اختر السبب:'), style: TextStyle(color: AppColors.muted)),
          _Reasons(kind: 'cancel', value: _reason, onChanged: (v) => setState(() => _reason = v)),
          TextField(
            controller: _note,
            selectionControls: pageDragControls(_note),
            maxLength: 300,
            maxLines: 2,
            decoration: InputDecoration(hintText: tr('ملاحظة (اختياري)')),
          ),
          if (_error != null) Text(_error!, style: TextStyle(color: AppColors.sale)),
          const SizedBox(height: 8),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.sale, foregroundColor: Colors.white),
            onPressed: _busy ? null : _send,
            child: Text(_busy ? tr('جارٍ الإلغاء…') : tr('تأكيد إلغاء الطلب')),
          ),
        ],
      ),
    ),
  );
}

class _ReturnSheet extends StatefulWidget {
  const _ReturnSheet({required this.n, required this.k, required this.items});
  final String n, k;
  final List<Map<String, dynamic>> items;

  @override
  State<_ReturnSheet> createState() => _ReturnSheetState();
}

class _ReturnSheetState extends State<_ReturnSheet> {
  String _type = 'return';
  String? _reason;
  final _note = TextEditingController();
  late final Map<int, int> _qty = {for (final i in widget.items) toI(i['id']): toI(i['qty'])};
  final Set<int> _picked = {};
  final List<XFile> _images = [];
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.items.length == 1) _picked.add(toI(widget.items.first['id']));
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _addImage() async {
    try {
      final picked = await ImagePicker().pickMultiImage(imageQuality: 80, maxWidth: 1600, limit: 3 - _images.length);
      if (picked.isEmpty || !mounted) return;
      setState(() => _images.addAll(picked.take(3 - _images.length)));
    } catch (_) {
      if (mounted) toast(context, tr('تعذّر فتح الصور.'));
    }
  }

  Future<void> _send() async {
    if (_picked.isEmpty) return setState(() => _error = tr('اختر المنتج.'));
    if (_reason == null) return setState(() => _error = tr('اختر السبب.'));
    if (_reason == 'other' && _note.text.trim().isEmpty) {
      return setState(() => _error = tr('اكتب سبب الإرجاع في الملاحظات.'));
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final fd = FormData();
      fd.fields
        ..add(MapEntry('n', widget.n))
        ..add(MapEntry('k', widget.k))
        ..add(MapEntry('type', _type))
        ..add(MapEntry('reason', _reason!))
        ..add(MapEntry('note', _note.text.trim()));
      var i = 0;
      for (final id in _picked) {
        fd.fields
          ..add(MapEntry('items[$i][id]', '$id'))
          ..add(MapEntry('items[$i][qty]', '${_qty[id] ?? 1}'));
        i++;
      }
      for (final x in _images) {
        fd.files.add(MapEntry('images[]', MultipartFile.fromBytes(await x.readAsBytes(), filename: x.name)));
      }
      final r = await Api.instance.post('orders/return', fd);
      if (!mounted) return;
      toast(context, toS(r['message']));
      Navigator.pop(context, Map<String, dynamic>.from(r['order'] as Map));
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e is ApiException && e.fields.isNotEmpty ? e.fields.values.first : e.toString();
        });
      }
    }
  }

  Widget _photos({bool ac = false}) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (var i = 0; i < _images.length; i++)
        Stack(
          clipBehavior: Clip.none,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: FutureBuilder(
                future: _images[i].readAsBytes(),
                builder: (_, b) => b.hasData
                    ? Image.memory(b.data!, width: 72, height: 72, fit: BoxFit.cover)
                    : const SizedBox(width: 72, height: 72),
              ),
            ),
            PositionedDirectional(
              top: -8,
              end: -8,
              child: IconButton.filled(
                iconSize: 14,
                constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                style: IconButton.styleFrom(backgroundColor: Colors.black87, padding: EdgeInsets.zero),
                onPressed: () => setState(() => _images.removeAt(i)),
                icon: const Icon(Icons.close, color: Colors.white),
              ),
            ),
          ],
        ),
      if (_images.length < 3)
        OutlinedButton.icon(
          style: ac
              ? OutlinedButton.styleFrom(
                  foregroundColor: Ac.text,
                  side: BorderSide(color: Ac.line),
                  minimumSize: const Size(0, 44),
                )
              : null,
          onPressed: _addImage,
          icon: ac ? const AcIcon('cam', size: 20) : const Icon(Icons.add_a_photo_outlined),
          label: Text(tr('أضف صوراً (حتى 3)')),
        ),
    ],
  );

  Widget _designed(BuildContext context) => AcSheetBody(
    children: [
      tx(tr('طلب إرجاع أو استبدال'), size: 18, w: w7),
      const SizedBox(height: 10),
      AcTabs(
        labels: [tr('إرجاع واسترداد'), tr('استبدال')],
        index: _type == 'return' ? 0 : 1,
        onTap: (i) => setState(() => _type = i == 0 ? 'return' : 'exchange'),
      ),
      const SizedBox(height: 14),
      tx(tr('اختر المنتجات:'), w: w6),
      for (final it in widget.items) _pick(it),
      const SizedBox(height: 8),
      tx(tr('السبب:'), w: w6),
      _Reasons(kind: 'return', value: _reason, onChanged: (v) => setState(() => _reason = v), ac: true),
      const SizedBox(height: 6),
      TextField(
        controller: _note,
        selectionControls: pageDragControls(_note),
        maxLength: 1000,
        minLines: 2,
        maxLines: 5,
        style: TextStyle(fontSize: 16, color: Ac.text),
        decoration: InputDecoration(hintText: tr('اشرح المشكلة (يساعدنا على خدمتك أسرع)'), counterText: ''),
      ),
      const SizedBox(height: 10),
      _photos(ac: true),
      if (_error != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: tx(_error!, c: Ac.bad),
        ),
      const SizedBox(height: 14),
      AcTwo(
        AcButton(tr('رجوع'), kind: AcKind.alt, onTap: () => Navigator.pop(context)),
        AcButton(tr('إرسال الطلب'), busy: _busy, onTap: _send),
      ),
    ],
  );

  /// منتج في الإرجاع: مربع اختيار، والكمية إذا أكثر من وحدة
  Widget _pick(Map<String, dynamic> it) {
    final id = toI(it['id']);
    final on = _picked.contains(id);
    void flip() => setState(() => on ? _picked.remove(id) : _picked.add(id));
    return InkWell(
      onTap: flip,
      borderRadius: BorderRadius.circular(12),
      child: Row(
        children: [
          Checkbox(value: on, onChanged: (_) => flip()),
          const SizedBox(width: 4),
          Expanded(child: tx(orderItemName(it), lines: 3)),
          if (toI(it['qty']) > 1)
            DropdownButton<int>(
              value: _qty[id],
              underline: const SizedBox(),
              dropdownColor: Ac.card,
              items: [for (var q = 1; q <= toI(it['qty']); q++) DropdownMenuItem(value: q, child: tx('$q'))],
              onChanged: (v) => setState(() => _qty[id] = v ?? 1),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (AcScope.on(context)) return _designed(context);
    final title = const TextStyle(fontWeight: FontWeight.w800, fontSize: 15);
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(tr('طلب إرجاع أو استبدال'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            SegmentedButton<String>(
              segments: [
                ButtonSegment(value: 'return', label: Text(tr('إرجاع واسترداد')), icon: const Icon(Icons.undo)),
                ButtonSegment(value: 'exchange', label: Text(tr('استبدال')), icon: const Icon(Icons.swap_horiz)),
              ],
              selected: {_type},
              onSelectionChanged: (v) => setState(() => _type = v.first),
            ),
            const SizedBox(height: 14),
            Text(tr('اختر المنتجات:'), style: title),
            for (final it in widget.items)
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                activeColor: AppColors.orange,
                value: _picked.contains(toI(it['id'])),
                onChanged: (v) =>
                    setState(() => v == true ? _picked.add(toI(it['id'])) : _picked.remove(toI(it['id']))),
                title: Text(orderItemName(it), maxLines: 3, overflow: TextOverflow.ellipsis),
                secondary: toI(it['qty']) > 1
                    ? DropdownButton<int>(
                        value: _qty[toI(it['id'])],
                        underline: const SizedBox(),
                        items: [
                          for (var q = 1; q <= toI(it['qty']); q++) DropdownMenuItem(value: q, child: Text('$q')),
                        ],
                        onChanged: (v) => setState(() => _qty[toI(it['id'])] = v ?? 1),
                      )
                    : null,
              ),
            const SizedBox(height: 6),
            Text(tr('السبب:'), style: title),
            _Reasons(kind: 'return', value: _reason, onChanged: (v) => setState(() => _reason = v)),
            TextField(
              controller: _note,
              selectionControls: pageDragControls(_note),
              maxLength: 1000,
              maxLines: 3,
              decoration: InputDecoration(hintText: tr('اشرح المشكلة (يساعدنا على خدمتك أسرع)')),
            ),
            _photos(),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_error!, style: TextStyle(color: AppColors.sale)),
              ),
            const SizedBox(height: 12),
            FilledButton(onPressed: _busy ? null : _send, child: Text(_busy ? tr('جارٍ الإرسال…') : tr('إرسال الطلب'))),
          ],
        ),
      ),
    );
  }
}
