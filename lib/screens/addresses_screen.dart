import 'package:material_ui/material_ui.dart';

import '../core/account_data.dart';
import '../core/api.dart';
import '../core/countries.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/account_designs.dart';
import '../widgets/common.dart';
import '../widgets/forms.dart';
import '../widgets/keyboard.dart';

/// يزيد مع كل تعديل على العناوين (حفظ/حذف/افتراضي) حتى تتحدث صفحة الدفع المفتوحة فوراً
final addressesChanged = ValueNotifier<int>(0);

/// سحب للتحديث في «حسابي» (الشكل 4) وتبويب «عناويني» مفتوح: يعيد تحميل القائمة فقط، بدون تنبيه صفحة الدفع
final accountPulled = ValueNotifier<int>(0);

/// سطر العنوان المختصر
String addressLine(Map<String, dynamic> a) => [
  countryOf(toS(a['country_code'])).label,
  a['city'],
  a['area'],
  if (toS(a['block']).isNotEmpty) tr('قطعة {0}', [a['block']]),
  if (toS(a['street']).isNotEmpty) tr('شارع {0}', [a['street']]),
  if (toS(a['building']).isNotEmpty) tr('منزل {0}', [a['building']]),
  if (toS(a['floor']).isNotEmpty) tr('الدور {0}', [a['floor']]),
  if (toS(a['apartment']).isNotEmpty) tr('شقة {0}', [a['apartment']]),
].where((x) => x != null && '$x'.isNotEmpty).join(tr('، '));

/// عناويني
class AddressesScreen extends StatefulWidget {
  const AddressesScreen({super.key, this.pick = false, this.embedded = false});

  /// داخل تبويبات صفحة حسابي (الشكل 4)
  final bool embedded;

  /// اختيار عنوان للطلب (يرجع العنوان المختار)
  final bool pick;

  @override
  State<AddressesScreen> createState() => _AddressesScreenState();
}

class _AddressesScreenState extends State<AddressesScreen> {
  /// اللي وصل لصفحة حسابي يظهر مباشرة ويتحدث بهدوء. عند اختيار عنوان للطلب ننتظر آخر نسخة
  late List<Map<String, dynamic>>? _list = _seed;
  List<Map<String, dynamic>>? get _seed {
    final l = AccountDesigns.on && !widget.pick ? AccountData.instance.addresses : null;
    return l == null || l.isEmpty ? null : l;
  }

  String? _error;

  /// رد بدأ قبل إضافة أو تعديل أقدم من اللي على الشاشة
  int _version = 0;

  @override
  void initState() {
    super.initState();
    if (widget.embedded) {
      addressesChanged.addListener(_load);
      accountPulled.addListener(_load);
    }
    _load();
  }

  @override
  void dispose() {
    addressesChanged.removeListener(_load);
    accountPulled.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final v = ++_version;
    try {
      final r = await Api.instance.get('account/addresses');
      if (mounted && v == _version) {
        setState(() {
          _list = toList(r['addresses']);
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  Future<void> _edit([Map<String, dynamic>? a]) async {
    final r = await Navigator.of(context).push<List<Map<String, dynamic>>>(
      MaterialPageRoute(
        builder: (_) => AddressFormScreen(address: a, first: (_list ?? []).isEmpty),
      ),
    );
    if (r != null) addressesChanged.value++;
    if (r != null && mounted) {
      _version++;
      setState(() => _list = r);
    }
  }

  Future<void> _action(Future<Map<String, dynamic>> Function() call) async {
    try {
      final r = await call();
      addressesChanged.value++;
      if (!mounted) return;
      _version++;
      setState(() => _list = toList(r['addresses']));
      toast(context, toS(r['message']));
    } catch (e) {
      if (mounted) toast(context, e.toString());
    }
  }

  /// حذف العنوان في الشكل الأساسي بعد سؤال، مثل الأشكال 1–6
  Future<void> _delete(int id) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        content: Text(tr('تحذف هذا العنوان؟')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: Text(tr('إلغاء'))),
          TextButton(
            onPressed: () => Navigator.pop(d, true),
            child: Text(tr('حذف'), style: TextStyle(color: AppColors.sale)),
          ),
        ],
      ),
    );
    if (ok == true && mounted) await _action(() => Api.instance.send('DELETE', 'account/addresses/$id'));
  }

  @override
  Widget build(BuildContext context) {
    final list = _list;
    if (AccountDesigns.on) {
      return widget.embedded
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _designed(list))
          : AcPage(
              title: Text(widget.pick ? tr('اختر عنوان التوصيل') : tr('عناويني')),
              onRefresh: _load,
              children: _designed(list),
            );
    }
    return Scaffold(
      appBar: AppBar(title: Text(widget.pick ? tr('اختر عنوان التوصيل') : tr('عناويني'))),
      floatingActionButton: list == null || list.length >= 10
          ? null
          : FloatingActionButton.extended(
              backgroundColor: AppColors.accent,
              foregroundColor: AppColors.onAccent,
              onPressed: () => _edit(),
              icon: const Icon(Icons.add_location_alt_outlined),
              label: Text(tr('عنوان جديد')),
            ),
      body: list == null
          ? (_error == null ? const LoadingView() : ErrorView(message: _error!, onRetry: _load))
          : list.isEmpty
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.location_off_outlined, size: 60, color: Color(0xFFB0B5B5)),
                  SizedBox(height: 10),
                  Text(tr('لا توجد عناوين محفوظة.'), style: TextStyle(color: AppColors.muted)),
                ],
              ),
            )
          : WideCards(
              bottom: 96,
              count: list.length,
              item: (i) {
                final a = list[i];
                final id = toI(a['id']);
                final isDefault = a['is_default'] == true;
                return Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: BorderSide(
                      color: isDefault ? AppColors.orange : AppColors.border,
                      width: isDefault ? 1.5 : 1,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: widget.pick ? () => Navigator.pop(context, a) : () => _edit(a),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      toS(a['label']).isEmpty ? toS(a['recipient']) : toS(a['label']),
                                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                                    ),
                                    if (isDefault) ...[
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                                        decoration: BoxDecoration(
                                          color: AppColors.accent.withValues(alpha: 0.35),
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        child: Text(
                                          tr('الافتراضي'),
                                          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 4),
                                if (toS(a['label']).isNotEmpty) Text(toS(a['recipient'])),
                                Text(
                                  '+${countryOf(toS(a['country_code'])).dial} ${toS(a['phone'])}',
                                  textDirection: TextDirection.ltr,
                                  style: TextStyle(color: AppColors.muted),
                                ),
                                const SizedBox(height: 4),
                                Text(addressLine(a), style: const TextStyle(height: 1.5)),
                              ],
                            ),
                          ),
                          if (!widget.pick)
                            PopupMenuButton<String>(
                              onSelected: (v) {
                                if (v == 'edit') _edit(a);
                                if (v == 'default') {
                                  _action(() => Api.instance.post('account/addresses/$id/default', {}));
                                }
                                if (v == 'delete') _delete(id);
                              },
                              itemBuilder: (_) => [
                                PopupMenuItem(value: 'edit', child: Text(tr('تعديل'))),
                                if (!isDefault) PopupMenuItem(value: 'default', child: Text(tr('اجعله الافتراضي'))),
                                PopupMenuItem(
                                  value: 'delete',
                                  child: Text(tr('حذف'), style: TextStyle(color: AppColors.sale)),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }

  List<Widget> _designed(List<Map<String, dynamic>>? list) => [
    if (list == null)
      AcLoad(error: _error, onRetry: _load)
    else ...[
      if (list.isEmpty) AcEmpty(icon: 'pin', title: tr('لا توجد عناوين محفوظة.')),
      for (final (i, a) in list.indexed) _card(a, top: i == 0 ? 0 : 12),
      if (list.length < 10) acPad(AcButton(tr('عنوان جديد'), icon: 'plus', onTap: _edit), top: 14),
    ],
  ];

  Widget _card(Map<String, dynamic> a, {required double top}) {
    final id = toI(a['id']);
    final isDefault = a['is_default'] == true;
    final label = toS(a['label']);
    final notes = toS(a['notes']);
    return AcBox(
      key: ValueKey(id),
      top: top,
      children: [
        InkWell(
          onTap: widget.pick ? () => Navigator.pop(context, a) : null,
          child: Padding(
            padding: EdgeInsets.fromLTRB(Ac.side, 14, Ac.side, widget.pick ? 14 : 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(child: tx(label.isEmpty ? toS(a['recipient']) : label, size: 16, w: w7)),
                    if (isDefault) AcTag(tr('الافتراضي')),
                  ],
                ),
                const SizedBox(height: 4),
                tx(addressLine(a)),
                txm(
                  [
                    if (label.isNotEmpty) toS(a['recipient']),
                    ltr('+${countryOf(toS(a['country_code'])).dial} ${toS(a['phone'])}'),
                  ].join(' · '),
                ),
                if (notes.isNotEmpty) txm(tr('للمندوب: {0}', [notes])),
                if (!widget.pick)
                  Transform.translate(
                    offset: Offset(L.en ? -8 : 8, 0),
                    child: Wrap(
                      spacing: 8,
                      children: [
                        AcLink(tr('تعديل'), onTap: () => _edit(a)),
                        if (!isDefault)
                          AcLink(
                            tr('اجعله الافتراضي'),
                            onTap: () => _action(() => Api.instance.post('account/addresses/$id/default', {})),
                          ),
                        AcLink(
                          tr('حذف'),
                          danger: true,
                          onTap: () async {
                            if (!await acConfirm(context, tr('تحذف هذا العنوان؟'), tr('حذف'))) return;
                            await _action(() => Api.instance.send('DELETE', 'account/addresses/$id'));
                          },
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// إضافة أو تعديل عنوان (يرجع قائمة العناوين بعد الحفظ)
class AddressFormScreen extends StatefulWidget {
  const AddressFormScreen({super.key, this.address, this.first = false});

  final Map<String, dynamic>? address;
  final bool first;

  @override
  State<AddressFormScreen> createState() => _AddressFormScreenState();
}

class _AddressFormScreenState extends State<AddressFormScreen> {
  final _form = GlobalKey<FormState>();
  late final Map<String, dynamic> _a = widget.address ?? {};
  late final _label = TextEditingController(text: toS(_a['label']));
  late final _recipient = TextEditingController(text: toS(_a['recipient']));
  late final _phone = TextEditingController(text: toS(_a['phone']));
  late final _area = TextEditingController(text: toS(_a['area']));
  late final _block = TextEditingController(text: toS(_a['block']));
  late final _street = TextEditingController(text: toS(_a['street']));
  late final _building = TextEditingController(text: toS(_a['building']));
  late final _floor = TextEditingController(text: toS(_a['floor']));
  late final _apartment = TextEditingController(text: toS(_a['apartment']));
  late final _notes = TextEditingController(text: toS(_a['notes']));
  late String _country = toS(_a['country_code']).isEmpty ? 'KW' : toS(_a['country_code']);
  late String? _city = toS(_a['city']).isEmpty ? null : toS(_a['city']);
  late bool _default = _a['is_default'] == true || widget.first;
  bool _busy = false;
  String? _error;
  Map<String, String> _fields = {};

  @override
  void dispose() {
    for (final c in [_label, _recipient, _phone, _area, _block, _street, _building, _floor, _apartment, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  /// نفس حدود المتجر عند تأكيد الطلب: عنوان محفوظ هنا يُقبل في الدفع
  String? _long(TextEditingController c, int max) =>
      c.text.trim().runes.length > max ? tr('أقصى حد {0} حرف', [max]) : null;

  /// المطلوب أولاً ثم الطول
  String? Function(String?) _need(TextEditingController c, int max, String empty, {int min = 1}) =>
      (_) => c.text.trim().runes.length < min ? empty : _long(c, max);

  Future<void> _save() async {
    setState(() => _fields = {});
    if (!checkForm(_form)) {
      // خانتا الدور والشقة ضيقتان على رسالة، فتظهر فوق زر الحفظ أيضاً
      final small = _long(_floor, 20) ?? _long(_apartment, 20);
      setState(() => _error = small == null ? null : '${tr('الدور')} / ${tr('الشقة')}: $small');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final body = {
      'label': _label.text.trim(),
      'recipient': _recipient.text.trim(),
      'phone': localPhone(_phone.text),
      'country_code': _country,
      'city': _city,
      'area': _area.text.trim(),
      'block': _country == 'KW' ? _block.text.trim() : null,
      'street': _street.text.trim(),
      'building': _building.text.trim(),
      'floor': _floor.text.trim(),
      'apartment': _apartment.text.trim(),
      'notes': _notes.text.trim(),
      'is_default': _default,
    };
    try {
      final id = _a['id'];
      final r = id == null
          ? await Api.instance.post('account/addresses', body)
          : await Api.instance.send('PUT', 'account/addresses/$id', body);
      if (!mounted) return;
      toast(context, toS(r['message']));
      Navigator.pop(context, toList(r['addresses']));
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
          _fields = e.fields;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = countryOf(_country);
    final kw = _country == 'KW';
    final regions = [...c.regions, if (_city != null && !c.regions.contains(_city)) _city!];
    if (AccountDesigns.on) {
      return AcPage(
        title: Text(widget.address == null ? tr('عنوان جديد') : tr('تعديل العنوان')),
        children: [acPad(Form(key: _form, child: _designed(c, kw, regions)), top: 4)],
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(widget.address == null ? tr('عنوان جديد') : tr('تعديل العنوان'))),
      body: TapToHideKeyboard(
        child: Form(
          key: _form,
          child: ListView(
            padding: EdgeInsets.symmetric(horizontal: wideSide(context, 720, 16), vertical: 16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AppField(
                        controller: _label,
                        label: tr('اسم العنوان (اختياري)'),
                        hint: tr('مثال: البيت، العمل'),
                        validator: (_) => _long(_label, 40),
                      ),
                      AppField(
                        controller: _recipient,
                        label: tr('اسم المستلم'),
                        serverError: _fields['recipient'],
                        validator: _need(_recipient, 80, tr('اكتب اسم المستلم'), min: 3),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: DropdownButtonFormField<String>(
                          initialValue: _country,
                          decoration: InputDecoration(labelText: tr('الدولة')),
                          items: [for (final x in countries) DropdownMenuItem(value: x.code, child: Text(x.label))],
                          onChanged: (v) => setState(() {
                            _country = v ?? 'KW';
                            _city = null;
                          }),
                        ),
                      ),
                      PhoneInput(
                        controller: _phone,
                        country: _country,
                        allowed: [_country],
                        onCountry: (_) {},
                        label: tr('جوال المستلم'),
                        serverError: _fields['phone'],
                      ),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: DropdownButtonFormField<String>(
                          key: ValueKey('city-$_country'),
                          initialValue: _city,
                          decoration: InputDecoration(labelText: tr('المحافظة'), errorText: _fields['city']),
                          items: [for (final g in regions) DropdownMenuItem(value: g, child: Text(g))],
                          validator: (v) => v == null ? tr('اختر المحافظة') : null,
                          onChanged: (v) => setState(() => _city = v),
                        ),
                      ),
                      AppField(
                        controller: _area,
                        label: tr('المنطقة'),
                        hint: c.areaHint,
                        serverError: _fields['area'],
                        validator: _need(_area, 80, tr('اكتب المنطقة'), min: 2),
                      ),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (kw) ...[
                            Expanded(
                              child: AppField(
                                controller: _block,
                                label: tr('القطعة'),
                                keyboard: TextInputType.number,
                                serverError: _fields['block'],
                                validator: _need(_block, 20, tr('اكتب القطعة')),
                              ),
                            ),
                            const SizedBox(width: 10),
                          ],
                          Expanded(
                            flex: 2,
                            child: AppField(
                              controller: _street,
                              label: tr('الشارع'),
                              serverError: _fields['street'],
                              validator: _need(_street, 80, tr('اكتب الشارع')),
                            ),
                          ),
                        ],
                      ),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 2,
                            child: AppField(
                              controller: _building,
                              label: tr('المنزل / المبنى'),
                              serverError: _fields['building'],
                              validator: _need(_building, 40, tr('اكتب رقم المنزل')),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: AppField(
                              controller: _floor,
                              label: tr('الدور'),
                              validator: (_) => _long(_floor, 20),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: AppField(
                              controller: _apartment,
                              label: tr('الشقة'),
                              validator: (_) => _long(_apartment, 20),
                            ),
                          ),
                        ],
                      ),
                      AppField(
                        controller: _notes,
                        label: tr('إرشادات للمندوب (اختياري)'),
                        maxLines: 2,
                        validator: (_) => _long(_notes, 300),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: _default,
                        onChanged: widget.first ? null : (v) => setState(() => _default = v),
                        title: Text(tr('العنوان الافتراضي')),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              FormMessage(_error),
              BusyButton(label: tr('حفظ العنوان'), busy: _busy, onPressed: _save),
            ],
          ),
        ),
      ),
    );
  }

  TextStyle get _dropText =>
      TextStyle(fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily, fontSize: 16, color: Ac.text);

  Widget _designed(Country c, bool kw, List<String> regions) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AppField(
        controller: _label,
        label: tr('اسم العنوان (اختياري)'),
        hint: tr('مثال: البيت، العمل'),
        validator: (_) => _long(_label, 40),
      ),
      AppField(
        controller: _recipient,
        label: tr('اسم المستلم'),
        serverError: _fields['recipient'],
        validator: _need(_recipient, 80, tr('اكتب اسم المستلم'), min: 3),
      ),
      FieldLabel(tr('الدولة')),
      Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: DropdownButtonFormField<String>(
          initialValue: _country,
          isExpanded: true,
          dropdownColor: Ac.card,
          style: _dropText,
          decoration: acDecoration(),
          items: [for (final x in countries) DropdownMenuItem(value: x.code, child: Text(x.label))],
          onChanged: (v) => setState(() {
            _country = v ?? 'KW';
            _city = null;
          }),
        ),
      ),
      PhoneInput(
        controller: _phone,
        country: _country,
        allowed: [_country],
        onCountry: (_) {},
        label: tr('جوال المستلم'),
        serverError: _fields['phone'],
      ),
      FieldLabel(tr('المحافظة')),
      Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: DropdownButtonFormField<String>(
          key: ValueKey('city-$_country'),
          initialValue: _city,
          isExpanded: true,
          dropdownColor: Ac.card,
          style: _dropText,
          decoration: acDecoration(error: _fields['city']),
          items: [for (final g in regions) DropdownMenuItem(value: g, child: Text(g))],
          validator: (v) => v == null ? tr('اختر المحافظة') : null,
          onChanged: (v) => setState(() => _city = v),
        ),
      ),
      AppField(
        controller: _area,
        label: tr('المنطقة'),
        hint: c.areaHint,
        serverError: _fields['area'],
        validator: _need(_area, 80, tr('اكتب المنطقة'), min: 2),
      ),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (kw) ...[
            Expanded(
              child: AppField(
                controller: _block,
                label: tr('القطعة'),
                keyboard: TextInputType.number,
                serverError: _fields['block'],
                validator: _need(_block, 20, tr('اكتب القطعة')),
              ),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            flex: 2,
            child: AppField(
              controller: _street,
              label: tr('الشارع'),
              serverError: _fields['street'],
              validator: _need(_street, 80, tr('اكتب الشارع')),
            ),
          ),
        ],
      ),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: AppField(
              controller: _building,
              label: tr('المنزل / المبنى'),
              serverError: _fields['building'],
              validator: _need(_building, 40, tr('اكتب رقم المنزل')),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: AppField(controller: _floor, label: tr('الدور'), validator: (_) => _long(_floor, 20)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: AppField(controller: _apartment, label: tr('الشقة'), validator: (_) => _long(_apartment, 20)),
          ),
        ],
      ),
      AppField(
        controller: _notes,
        label: tr('إرشادات للمندوب (اختياري)'),
        maxLines: 2,
        validator: (_) => _long(_notes, 300),
      ),

      Semantics(
        toggled: _default,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: widget.first ? null : () => setState(() => _default = !_default),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 10),
            child: Row(
              children: [
                Expanded(child: tx(tr('العنوان الافتراضي'), w: w5)),
                Opacity(opacity: widget.first ? .6 : 1, child: AcToggle(_default)),
              ],
            ),
          ),
        ),
      ),
      const SizedBox(height: 10),
      FormMessage(_error),
      BusyButton(label: tr('حفظ العنوان'), busy: _busy, onPressed: _save),
    ],
  );
}
