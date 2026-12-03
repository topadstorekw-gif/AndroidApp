import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/countries.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import '../widgets/forms.dart';

/// سطر العنوان المختصر
String addressLine(Map<String, dynamic> a) => [
  countryOf(toS(a['country_code'])).name,
  a['city'],
  a['area'],
  if (toS(a['block']).isNotEmpty) 'قطعة ${a['block']}',
  if (toS(a['street']).isNotEmpty) 'شارع ${a['street']}',
  if (toS(a['building']).isNotEmpty) 'منزل ${a['building']}',
  if (toS(a['floor']).isNotEmpty) 'الدور ${a['floor']}',
  if (toS(a['apartment']).isNotEmpty) 'شقة ${a['apartment']}',
].where((x) => x != null && '$x'.isNotEmpty).join('، ');

/// عناويني
class AddressesScreen extends StatefulWidget {
  const AddressesScreen({super.key, this.pick = false});

  /// اختيار عنوان للطلب (يرجع العنوان المختار)
  final bool pick;

  @override
  State<AddressesScreen> createState() => _AddressesScreenState();
}

class _AddressesScreenState extends State<AddressesScreen> {
  List<Map<String, dynamic>>? _list;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await Api.instance.get('account/addresses');
      if (mounted) {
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
    if (r != null && mounted) setState(() => _list = r);
  }

  Future<void> _action(Future<Map<String, dynamic>> Function() call) async {
    try {
      final r = await call();
      if (!mounted) return;
      setState(() => _list = toList(r['addresses']));
      toast(context, toS(r['message']));
    } catch (e) {
      if (mounted) toast(context, e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = _list;
    return Scaffold(
      appBar: AppBar(title: Text(widget.pick ? 'اختر عنوان التوصيل' : 'عناويني')),
      floatingActionButton: list == null || list.length >= 10
          ? null
          : FloatingActionButton.extended(
              backgroundColor: AppColors.accent,
              foregroundColor: AppColors.text,
              onPressed: () => _edit(),
              icon: const Icon(Icons.add_location_alt_outlined),
              label: const Text('عنوان جديد'),
            ),
      body: list == null
          ? (_error == null ? const LoadingView() : ErrorView(message: _error!, onRetry: _load))
          : list.isEmpty
          ? const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.location_off_outlined, size: 60, color: Color(0xFFB0B5B5)),
                  SizedBox(height: 10),
                  Text('لا توجد عناوين محفوظة.', style: TextStyle(color: AppColors.muted)),
                ],
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, i) {
                final a = list[i];
                final id = toI(a['id']);
                final isDefault = a['is_default'] == true;
                return Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: BorderSide(
                      color: isDefault ? AppColors.orange : const Color(0xFFE3E6E6),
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
                                        child: const Text(
                                          'الافتراضي',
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
                                  style: const TextStyle(color: AppColors.muted),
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
                                if (v == 'delete') _action(() => Api.instance.send('DELETE', 'account/addresses/$id'));
                              },
                              itemBuilder: (_) => [
                                const PopupMenuItem(value: 'edit', child: Text('تعديل')),
                                if (!isDefault) const PopupMenuItem(value: 'default', child: Text('اجعله الافتراضي')),
                                const PopupMenuItem(
                                  value: 'delete',
                                  child: Text('حذف', style: TextStyle(color: AppColors.sale)),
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

  Future<void> _save() async {
    setState(() => _fields = {});
    if (!(_form.currentState?.validate() ?? false)) return;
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
    return Scaffold(
      appBar: AppBar(title: Text(widget.address == null ? 'عنوان جديد' : 'تعديل العنوان')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppField(controller: _label, label: 'اسم العنوان (اختياري)', hint: 'مثال: البيت، العمل'),
                    AppField(
                      controller: _recipient,
                      label: 'اسم المستلم',
                      serverError: _fields['recipient'],
                      validator: (v) => (v ?? '').trim().length < 2 ? 'اكتب اسم المستلم' : null,
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: DropdownButtonFormField<String>(
                        initialValue: _country,
                        decoration: const InputDecoration(labelText: 'الدولة'),
                        items: [for (final x in countries) DropdownMenuItem(value: x.code, child: Text(x.name))],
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
                      label: 'جوال المستلم',
                      serverError: _fields['phone'],
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: DropdownButtonFormField<String>(
                        key: ValueKey('city-$_country'),
                        initialValue: _city,
                        decoration: InputDecoration(labelText: 'المحافظة', errorText: _fields['city']),
                        items: [for (final g in regions) DropdownMenuItem(value: g, child: Text(g))],
                        validator: (v) => v == null ? 'اختر المحافظة' : null,
                        onChanged: (v) => setState(() => _city = v),
                      ),
                    ),
                    AppField(
                      controller: _area,
                      label: 'المنطقة',
                      hint: c.areaHint,
                      serverError: _fields['area'],
                      validator: (v) => (v ?? '').trim().isEmpty ? 'اكتب المنطقة' : null,
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (kw) ...[
                          Expanded(
                            child: AppField(
                              controller: _block,
                              label: 'القطعة',
                              keyboard: TextInputType.number,
                              serverError: _fields['block'],
                              validator: (v) => (v ?? '').trim().isEmpty ? 'اكتب القطعة' : null,
                            ),
                          ),
                          const SizedBox(width: 10),
                        ],
                        Expanded(
                          flex: 2,
                          child: AppField(
                            controller: _street,
                            label: 'الشارع',
                            serverError: _fields['street'],
                            validator: (v) => (v ?? '').trim().isEmpty ? 'اكتب الشارع' : null,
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
                            label: 'المنزل / المبنى',
                            serverError: _fields['building'],
                            validator: (v) => (v ?? '').trim().isEmpty ? 'اكتب رقم المنزل' : null,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: AppField(controller: _floor, label: 'الدور'),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: AppField(controller: _apartment, label: 'الشقة'),
                        ),
                      ],
                    ),
                    AppField(controller: _notes, label: 'إرشادات للمندوب (اختياري)', maxLines: 2),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _default,
                      onChanged: widget.first ? null : (v) => setState(() => _default = v),
                      title: const Text('العنوان الافتراضي'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            FormMessage(_error),
            BusyButton(label: 'حفظ العنوان', busy: _busy, onPressed: _save),
          ],
        ),
      ),
    );
  }
}
