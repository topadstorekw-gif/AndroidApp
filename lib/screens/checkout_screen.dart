import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/auth.dart';
import '../core/cart.dart';
import '../core/countries.dart';
import '../core/discount.dart';
import '../core/i18n.dart';
import '../core/links.dart';
import '../core/local_store.dart';
import '../core/models.dart';
import '../core/push.dart';
import '../core/store_settings.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import '../widgets/discount_widgets.dart';
import '../widgets/forms.dart';
import '../widgets/order_extras.dart';
import 'addresses_screen.dart';
import 'auth_screen.dart';
import 'order_screen.dart';

/// إتمام الطلب: العنوان، التوصيل، الدفع، ثم تأكيد الطلب
/// كل شيء يُتحقق منه في الخادم (المخزون، السعر، التوصيل، الدفع) مثل الموقع
class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _city = TextEditingController();
  final _area = TextEditingController();
  final _block = TextEditingController();
  final _street = TextEditingController();
  final _avenue = TextEditingController();
  final _house = TextEditingController();
  final _notes = TextEditingController();

  /// يمنع إنشاء طلبين إذا ضُغط الزر مرتين
  final String _token = _randomToken();

  bool _loading = true;
  String? _fatal;
  List<String> _allowed = ['KW'];
  List<Map<String, dynamic>> _payments = [];
  String _country = 'KW';
  String _phoneCountry = 'KW'; // دولة رقم الجوال (قد تختلف عن دولة الشحن)
  int? _addressId; // العنوان المحفوظ المعبّأ حالياً (يتحدث مباشرة عند تعديله في «عناويني»)
  String? _governorate;
  String? _payment;

  bool _quoting = false;
  bool _shipOk = true;
  String _shipMsg = '';
  List<Map<String, dynamic>> _options = [];
  String? _delivery;
  int _quoteSeq = 0;

  /// الحد الأدنى لقيمة المنتجات لهذه الدولة (0 = بدون)
  double _minOrder = 0;

  Map<String, dynamic>? get _deliveryOption {
    final o = _options.where((o) => o['id'] == _delivery);
    return o.isEmpty ? null : o.first;
  }

  /// الاستلام من المحل: لا نحتاج العنوان
  bool get _isPickup => _deliveryOption?['pickup'] == true;

  bool _placing = false;

  /// الخصم (كود أو عرض تلقائي) وتنبيه أوقات التوصيل — من الخادم
  final _discount = DiscountState(StoreSettings.couponsEnabled(StoreSettings.cached));
  DeliveryNoticeData? _notice;

  static String _randomToken() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';
    final r = Random.secure();
    return List.generate(32, (_) => chars[r.nextInt(chars.length)]).join();
  }

  @override
  void initState() {
    super.initState();
    _discount.addListener(_discountChanged);
    _phone.addListener(_refreshDiscount);
    addressesChanged.addListener(_addressesChanged);
    _email.addListener(_refreshDiscount);
    _init();
  }

  void _discountChanged() {
    if (mounted) setState(() {});
  }

  String? get _validPhone {
    final c = countryOf(_phoneCountry);
    final local = _digits(_phone.text);
    return c.validPhone(local) ? '+${c.dial}$local' : null;
  }

  String? get _validEmail {
    final e = _email.text.trim();
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(e) ? e : null;
  }

  /// الجوال والبريد يُرسلان فقط عند اكتمالهما (لشرط «الطلب الأول» والحد لكل عميل)
  void _refreshDiscount({bool now = false}) {
    if (_loading || _fatal != null) return;
    _discount.refresh(context.read<Cart>(), country: _country, phone: _validPhone, email: _validEmail, now: now);
  }

  @override
  void dispose() {
    for (final c in [_name, _phone, _email, _city, _area, _block, _street, _avenue, _house, _notes]) {
      c.dispose();
    }
    _discount.dispose();
    addressesChanged.removeListener(_addressesChanged);
    super.dispose();
  }

  Future<void> _init() async {
    setState(() {
      _loading = true;
      _fatal = null;
    });
    try {
      final saved = await LocalStore.address();
      final st = await StoreSettings.get(fresh: true);
      _notice = DeliveryNoticeData.from(st);
      _discount.codesEnabled = StoreSettings.couponsEnabled(st);
      if (st['purchase_enabled'] == false) {
        setState(() {
          _loading = false;
          _fatal = toS(st['purchase_message']).isEmpty ? tr('الطلبات متوقفة مؤقتاً.') : toS(st['purchase_message']);
        });
        return;
      }
      final allowed = (st['shipping_countries'] is List ? st['shipping_countries'] as List : const ['KW'])
          .map(toS)
          .where((c) => countries.any((x) => x.code == c))
          .toList();
      _allowed = allowed.isEmpty ? ['KW'] : allowed;
      _payments = toList(st['payment_methods']);
      final savedCountry = toS(saved['country']);
      _country = _allowed.contains(savedCountry) ? savedCountry : (_allowed.contains('KW') ? 'KW' : _allowed.first);
      _name.text = toS(saved['name']);
      _phone.text = toS(saved['phone_local']);
      final pc = toS(saved['phone_country']);
      _phoneCountry = countries.any((x) => x.code == pc) ? pc : _country;
      _email.text = toS(saved['email']);
      _city.text = toS(saved['city']);
      _area.text = toS(saved['area']);
      _block.text = toS(saved['block']);
      _street.text = toS(saved['street']);
      _avenue.text = toS(saved['avenue']);
      _house.text = toS(saved['house']);
      final gov = toS(saved['governorate']);
      _governorate = countryOf(_country).regions.contains(gov) ? gov : null;
      _pickPayment();
      if (!mounted) return;
      final loggedIn = context.read<Auth>().customer != null;
      setState(() => _loading = false);
      // العميل المسجّل: بيانات حسابه وعنوانه الافتراضي أولاً (وليس بيانات آخر طلب المحفوظة في الجوال)
      await _prefillAccount(force: loggedIn);
      _quote();
      _refreshDiscount(now: true);
    } catch (e) {
      setState(() {
        _loading = false;
        _fatal = e.toString();
      });
    }
  }

  /// العميل المسجّل: الاسم والبريد والجوال، والعنوان الافتراضي (إذا لم يبدأ بكتابة عنوان)
  Future<void> _prefillAccount({bool force = false}) async {
    final c = context.read<Auth>().customer;
    if (c == null) return;
    void set(TextEditingController t, String v) {
      if ((force || t.text.trim().isEmpty) && v.isNotEmpty) t.text = v;
    }

    set(_name, c.name);
    set(_email, c.email);
    if (c.phone.isNotEmpty && (force || _phone.text.trim().isEmpty)) {
      _phone.text = c.phone;
      _phoneCountry = c.phoneCountry;
    }
    if (!force && (_area.text.trim().isNotEmpty || _street.text.trim().isNotEmpty || _house.text.trim().isNotEmpty)) {
      setState(() {});
      return;
    }
    try {
      final list = toList((await Api.instance.get('account/addresses'))['addresses']);
      if (list.isEmpty || !mounted) return;
      _applyAddress(list.firstWhere((a) => a['is_default'] == true, orElse: () => list.first));
    } catch (_) {}
  }

  /// عُدّلت العناوين (ولو والصفحة مفتوحة): نعيد تعبئة العنوان نفسه بآخر بياناته، أو الافتراضي
  Future<void> _addressesChanged() async {
    if (context.read<Auth>().customer == null) return;
    try {
      final list = toList((await Api.instance.get('account/addresses'))['addresses']);
      if (list.isEmpty || !mounted) return;
      final a = list.firstWhere(
        (x) => _addressId != null && toI(x['id']) == _addressId,
        orElse: () => list.firstWhere((x) => x['is_default'] == true, orElse: () => list.first),
      );
      _applyAddress(a);
    } catch (_) {}
  }

  void _applyAddress(Map<String, dynamic> a) {
    final code = toS(a['country_code']);
    if (!_allowed.contains(code)) {
      toast(context, tr('الشحن إلى {0} غير متاح حالياً', [countryOf(code).label]));
      return;
    }
    final changedCountry = code != _country;
    final house = [
      toS(a['building']),
      if (toS(a['floor']).isNotEmpty) tr('الدور {0}', [a['floor']]),
      if (toS(a['apartment']).isNotEmpty) tr('شقة {0}', [a['apartment']]),
    ].join(tr('، '));
    setState(() {
      _country = code;
      _governorate = toS(a['city']).isEmpty ? null : toS(a['city']);
      _name.text = toS(a['recipient']).isEmpty ? _name.text : toS(a['recipient']);
      _phone.text = toS(a['phone']);
      _phoneCountry = code;
      _addressId = toI(a['id']);
      _area.text = toS(a['area']);
      _block.text = toS(a['block']);
      _city.text = '';
      _street.text = toS(a['street']);
      _avenue.text = '';
      _house.text = house.length > 40 ? house.substring(0, 40) : house;
      if (toS(a['notes']).isNotEmpty && _notes.text.trim().isEmpty) _notes.text = toS(a['notes']);
      _pickPayment();
    });
    if (changedCountry) {
      _quote();
      _refreshDiscount(now: true);
    }
  }

  Future<void> _chooseAddress() async {
    final a = await Navigator.of(context)
        .push<Map<String, dynamic>>(MaterialPageRoute(builder: (_) => const AddressesScreen(pick: true)));
    // بدون اختيار: أي تعديل على العناوين وصل مباشرة عبر addressesChanged
    if (a != null && mounted) _applyAddress(a);
  }

  Future<void> _login() async {
    if (await openAuth(context) && mounted) await _prefillAccount();
  }

  List<Map<String, dynamic>> get _countryPayments =>
      _payments.where((m) => (m['countries'] is List) && (m['countries'] as List).contains(_country)).toList();

  void _pickPayment() {
    final list = _countryPayments;
    if (!list.any((m) => m['code'] == _payment)) _payment = list.isEmpty ? null : toS(list.first['code']);
  }

  Future<void> _quote() async {
    final cart = context.read<Cart>();
    if (cart.isEmpty) return;
    final my = ++_quoteSeq;
    setState(() => _quoting = true);
    try {
      final r = await Api.instance.post('shipping/quote', {
        'country': _country,
        'items': cart.items.map((i) => {'id': i.key, 'qty': i.qty}).toList(),
        'subtotal': cart.subtotal,
      });
      if (my != _quoteSeq || !mounted) return;
      final opts = toList(r['options']);
      setState(() {
        _quoting = false;
        _shipOk = r['available'] == true;
        _shipMsg = toS(r['message']);
        _options = opts;
        _minOrder = toD(r['min_order']);
        if (!opts.any((o) => o['id'] == _delivery)) {
          final std = opts.where((o) => o['id'] == 'standard');
          _delivery = std.isNotEmpty ? 'standard' : (opts.isEmpty ? null : toS(opts.first['id']));
        }
      });
    } catch (e) {
      if (my != _quoteSeq || !mounted) return;
      setState(() {
        _quoting = false;
        _shipOk = false;
        _shipMsg = e.toString();
        _options = [];
      });
    }
  }

  double get _fee {
    if (_discount.freeShipping) return 0;
    final o = _options.where((o) => o['id'] == _delivery);
    return o.isEmpty ? 0 : toD(o.first['price']);
  }

  double _discountOf(Cart cart) => _discount.amount(double.parse(cart.subtotal.toStringAsFixed(3)));

  double _totalOf(Cart cart) =>
      double.parse((double.parse(cart.subtotal.toStringAsFixed(3)) - _discountOf(cart) + _fee).toStringAsFixed(3));

  Future<void> _reloadNotice() async {
    try {
      final st = await StoreSettings.get(fresh: true);
      if (mounted) setState(() => _notice = DeliveryNoticeData.from(st));
    } catch (_) {}
  }

  String _digits(String s) {
    const ar = '٠١٢٣٤٥٦٧٨٩';
    return s.split('').map((c) => ar.contains(c) ? '${ar.indexOf(c)}' : c).join().replaceAll(RegExp(r'\D'), '');
  }

  Future<void> _place() async {
    final cart = context.read<Cart>();
    if (!(_form.currentState?.validate() ?? false)) {
      toast(context, tr('راجع الحقول المطلوبة'));
      return;
    }
    if (_delivery == null || !_shipOk) {
      toast(context, _shipMsg.isEmpty ? tr('اختر طريقة التوصيل') : _shipMsg);
      return;
    }
    if (_payment == null) {
      toast(context, tr('لا توجد طريقة دفع متاحة لهذه الدولة'));
      return;
    }
    if (_minOrder > 0 && cart.subtotal + 0.0005 < _minOrder) {
      toast(context, tr('الحد الأدنى للطلب {0}', [kwd(_minOrder)]));
      return;
    }
    final pickup = _isPickup;
    final kw = _country == 'KW';
    final local = _digits(_phone.text);
    final total = _totalOf(cart);
    final body = {
      'token': _token,
      'items': cart.items.map((i) => {'id': i.key, 'qty': i.qty, 'price': i.price}).toList(),
      'country': _country,
      'delivery': _delivery,
      'payment': _payment,
      // الكود فقط إذا قبله الخادم؛ العرض التلقائي يطبّقه الخادم بدون كود
      'coupon': _discount.coupon != null && cart.coupon.isNotEmpty ? cart.coupon : null,
      'expected_total': total,
      'name': _name.text.trim(),
      'phone': '+${countryOf(_phoneCountry).dial}$local',
      'email': _email.text.trim(),
      if (!pickup) ...{
        'governorate': _governorate,
        'city': kw ? null : _city.text.trim(),
        'area': _area.text.trim(),
        'block': kw ? _block.text.trim() : null,
        'street': _street.text.trim(),
        'avenue': _avenue.text.trim(),
        'house': _house.text.trim(),
      },
      'notes': _notes.text.trim(),
      'device_token': ?Push.token,
    };
    await LocalStore.saveAddress({
      'country': _country,
      'name': _name.text.trim(),
      'phone_local': local,
      'phone_country': _phoneCountry,
      'email': _email.text.trim(),
      'governorate': _governorate,
      'city': _city.text.trim(),
      'area': _area.text.trim(),
      'block': _block.text.trim(),
      'street': _street.text.trim(),
      'avenue': _avenue.text.trim(),
      'house': _house.text.trim(),
    });
    setState(() => _placing = true);
    try {
      final r = await Api.instance.post('orders', body);
      final order = Map<String, dynamic>.from(r['order'] as Map);
      await LocalStore.addOrder(order, toS(r['view_url']));
      cart.clear();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) {
            final keys = orderKeys(toS(r['view_url']));
            return OrderScreen(order: order, justPlaced: true, viewN: keys?.n, viewK: keys?.k);
          },
        ),
        (r) => r.isFirst,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _placing = false);
      if (e.code == 'cart_issues' && e.issues.isNotEmpty) {
        cart.applyIssues(e.issues);
        final lines = e.issues.whereType<Map>().map((i) => '• ${toS(i['name'])}: ${toS(i['message'])}').join('\n');
        await _alert(e.message, tr('{0}\n\nحدّثنا سلتك. راجعها ثم أكّد الطلب مرة أخرى.', [lines]));
        if (!mounted) return;
        if (cart.isEmpty) {
          Navigator.of(context).pop();
        } else {
          _quote();
        }
      } else if (e.code == 'coupon') {
        await _alert(
          tr('كود الخصم'),
          tr('{0}\n\nأزلنا الكود من الطلب. راجع الإجمالي ثم أكّد الطلب مرة أخرى.', [e.message]),
        );
        if (!mounted) return;
        await _discount.removeCode(cart, country: _country, phone: _validPhone, email: _validEmail);
      } else if (e.code == 'total_changed' || e.code == 'delivery' || e.code == 'stock') {
        await _alert(tr('تنبيه'), e.message);
        _quote();
        _refreshDiscount(now: true);
      } else {
        await _alert(tr('تعذّر إتمام الطلب'), e.message);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _placing = false);
      await _alert(tr('تعذّر إتمام الطلب'), e.toString());
    }
  }

  Future<void> _alert(String title, String message) => showDialog<void>(
    context: context,
    builder: (d) => AlertDialog(
      title: Text(title),
      content: Text(message, style: const TextStyle(height: 1.5)),
      actions: [TextButton(onPressed: () => Navigator.pop(d), child: Text(tr('حسناً')))],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<Cart>();
    return Scaffold(
      appBar: AppBar(title: Text(tr('إتمام الطلب'))),
      body: _loading
          ? const LoadingView()
          : _fatal != null
          ? ErrorView(message: _fatal!, onRetry: _init)
          : cart.isEmpty
          ? Center(child: Text(tr('سلتك فارغة')))
          : Form(
              key: _form,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                children: [
                  DeliveryNotice(data: _notice, country: _country, cart: false, onExpired: _reloadNotice),
                  _accountBox(),
                  const SizedBox(height: 12),
                  _box(_isPickup ? tr('بيانات المستلم') : tr('عنوان التوصيل'), _addressFields()),
                  const SizedBox(height: 12),
                  _box(tr('طريقة التوصيل'), _deliveryOptions()),
                  const SizedBox(height: 12),
                  _box(tr('طريقة الدفع'), _paymentOptions()),
                  const SizedBox(height: 12),
                  _box(tr('ملخص الطلب'), _summary(cart)),
                  // مسافة بعد آخر بطاقة حتى لا تلتصق بالشريط السفلي
                  const SizedBox(height: 20),
                ],
              ),
            ),
      bottomNavigationBar: _loading || _fatal != null || cart.isEmpty
          ? null
          : _CheckoutBar(
              total: kwd(_totalOf(cart)),
              placing: _placing,
              onPlace: _placing || _quoting || _discount.loading ? null : _place,
            ),
    );
  }

  Widget _accountBox() {
    final c = context.watch<Auth>().customer;
    if (c == null) {
      return _Panel(
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        child: Row(
          children: [
            _RoundIcon(Icons.person_outline_rounded),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tr('عندك حساب؟'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 3),
                  Text(
                    tr('سجّل دخولك لتعبئة بياناتك وحفظ الطلب في حسابك. أو أكمل كزائر.'),
                    style: TextStyle(fontSize: 12.5, height: 1.45, color: AppColors.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            _PillLink(icon: Icons.login_rounded, label: tr('دخول'), onTap: _login),
          ],
        ),
      );
    }
    return _Panel(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: AppColors.accent,
            child: Text(
              c.firstName.isEmpty ? tr('؟') : c.firstName.characters.first,
              style: TextStyle(color: AppColors.onAccent, fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr('تطلب باسم {0}', [c.name]),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 3),
                Text(tr('سيُحفظ الطلب في حسابك'), style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          _PillLink(icon: Icons.location_on_outlined, label: tr('عناويني'), onTap: _chooseAddress),
        ],
      ),
    );
  }

  Widget _box(String title, Widget child) => _Panel(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 4,
              height: 18,
              decoration: BoxDecoration(color: const Color(0xFFFFC107), borderRadius: BorderRadius.circular(2)),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            ),
          ],
        ),
        const SizedBox(height: 16),
        child,
        const SizedBox(height: 12),
      ],
    ),
  );

  String? _req(String? v, String msg, {int min = 1}) => (v ?? '').trim().length < min ? msg : null;

  Widget _field(
    TextEditingController c,
    String label, {
    String? hint,
    String? Function(String?)? validator,
    TextInputType? keyboard,
    TextDirection? dir,
    int maxLines = 1,
  }) {
    // نفس شكل حقول الدخول وفتح الحساب: الاسم فوق الحقل
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FieldLabel(label),
          TextFormField(
            controller: c,
            validator: validator,
            keyboardType: keyboard,
            textDirection: dir,
            maxLines: maxLines,
            decoration: siteDecoration(hint: hint),
          ),
        ],
      ),
    );
  }

  Widget _addressFields() {
    final c = countryOf(_country);
    final kw = _country == 'KW';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_allowed.length > 1) FieldLabel(tr('الدولة')),
        if (_allowed.length > 1)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: DropdownButtonFormField<String>(
              initialValue: _country,
              decoration: siteDecoration(),
              items: [for (final code in _allowed) DropdownMenuItem(value: code, child: Text(countryOf(code).label))],
              onChanged: (v) {
                if (v == null) return;
                setState(() {
                  _country = v;
                  if (_phone.text.trim().isEmpty) _phoneCountry = v;
                  _governorate = null;
                  _pickPayment();
                });
                _quote();
                _refreshDiscount(now: true);
              },
            ),
          ),
        _field(_name, tr('الاسم الكامل'), validator: (v) => _req(v, tr('اكتب الاسم الكامل'), min: 3)),
        // نفس حقل الجوال في الدخول وفتح الحساب: زر الدولة بعلمها وقائمة الدول
        PhoneInput(
          controller: _phone,
          country: _phoneCountry,
          onCountry: (v) {
            setState(() => _phoneCountry = v);
            _refreshDiscount(now: true);
          },
        ),
        _field(
          _email,
          tr('البريد الإلكتروني'),
          hint: tr('لنرسل لك تأكيد الطلب والفاتورة'),
          keyboard: TextInputType.emailAddress,
          dir: TextDirection.ltr,
          validator: (v) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch((v ?? '').trim())
              ? null
              : tr('اكتب بريداً إلكترونياً صحيحاً'),
        ),
        if (_isPickup) _pickupInfo() else ..._addressOnly(c, kw),
      ],
    );
  }

  List<Widget> _govField(Country c) => [
    FieldLabel(tr('المحافظة')),
    Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: DropdownButtonFormField<String>(
        key: ValueKey('gov-$_country'),
        initialValue: _governorate,
        decoration: siteDecoration(hint: tr('اختر المحافظة')),
        items: [for (final g in c.regions) DropdownMenuItem(value: g, child: Text(g))],
        validator: (v) => v == null ? tr('اختر المحافظة') : null,
        onChanged: (v) => setState(() => _governorate = v),
      ),
    ),
  ];

  Widget _pickupInfo() {
    final o = _deliveryOption ?? const {};
    final lines = [
      toS(o['detail']),
      if (toS(o['eta']).isNotEmpty) tr('أوقات الاستلام: {0}', [toS(o['eta'])]),
      toS(o['note']),
    ].where((s) => s.isNotEmpty);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.soft,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.storefront_outlined, color: AppColors.orange),
              const SizedBox(width: 8),
              Expanded(
                child: Text(toS(o['label']), style: const TextStyle(fontWeight: FontWeight.w800)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (final l in lines) Text(l, style: TextStyle(color: AppColors.muted, height: 1.5)),
          if (toS(o['map_url']).isNotEmpty)
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: AppColors.link, padding: EdgeInsets.zero),
              onPressed: () => openExternal(toS(o['map_url'])),
              icon: const Icon(Icons.map_outlined, size: 18),
              label: Text(tr('الموقع على الخريطة')),
            ),
          const SizedBox(height: 8),
          _field(_notes, tr('ملاحظات (اختياري)'), maxLines: 2),
        ],
      ),
    );
  }

  List<Widget> _addressOnly(Country c, bool kw) {
    return [
      ..._govField(c),
      if (!kw) _field(_city, tr('المدينة'), hint: c.cityHint, validator: (v) => _req(v, tr('اكتب المدينة'))),
      _field(_area, tr('المنطقة'), hint: c.areaHint, validator: (v) => _req(v, tr('اكتب المنطقة'), min: 2)),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (kw) ...[
            Expanded(
              child: _field(
                _block,
                tr('القطعة'),
                keyboard: TextInputType.number,
                validator: (v) => _req(v, tr('اكتب القطعة')),
              ),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(child: _field(_street, tr('الشارع'), validator: (v) => _req(v, tr('اكتب الشارع')))),
        ],
      ),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: _field(_avenue, tr('الجادة (اختياري)'))),
          const SizedBox(width: 12),
          Expanded(child: _field(_house, tr('المنزل / المبنى'), validator: (v) => _req(v, tr('اكتب رقم المنزل')))),
        ],
      ),
      _field(_notes, tr('ملاحظات للتوصيل (اختياري)'), maxLines: 2),
    ];
  }

  Widget _deliveryOptions() {
    if (_quoting && _options.isEmpty) {
      return Padding(
        padding: EdgeInsets.all(8),
        child: LinearProgressIndicator(color: AppColors.orange),
      );
    }
    if (!_shipOk || _options.isEmpty) {
      return Column(
        children: [
          Text(_shipMsg.isEmpty ? tr('التوصيل غير متاح حالياً.') : _shipMsg, style: TextStyle(color: AppColors.sale)),
          TextButton(onPressed: _quote, child: Text(tr('إعادة المحاولة'))),
        ],
      );
    }
    return RadioGroup<String>(
      groupValue: _delivery,
      onChanged: (v) => setState(() => _delivery = v),
      child: Column(
        children: [
          for (final o in _options)
            _OptionTile(
              value: toS(o['id']),
              selected: _delivery == o['id'],
              title: toS(o['label']),
              subtitle: [toS(o['eta']), toS(o['detail'])].where((s) => s.isNotEmpty).join(' · '),
              trailing: toD(o['price']) == 0 ? tr('مجاني') : kwd(toD(o['price'])),
              onTap: () => setState(() => _delivery = toS(o['id'])),
            ),
        ],
      ),
    );
  }

  Widget _paymentOptions() {
    final list = _countryPayments;
    if (list.isEmpty) {
      return Text(tr('لا توجد طريقة دفع متاحة لهذه الدولة حالياً.'), style: TextStyle(color: AppColors.sale));
    }
    return RadioGroup<String>(
      groupValue: _payment,
      onChanged: (v) => setState(() => _payment = v),
      child: Column(
        children: [
          for (final m in list)
            _OptionTile(
              value: toS(m['code']),
              selected: _payment == m['code'],
              title: toS(m['title']),
              subtitle: toS(m['description']),
              icon: m['code'] == 'cod' ? Icons.payments_outlined : Icons.credit_card,
              onTap: () => setState(() => _payment = toS(m['code'])),
            ),
        ],
      ),
    );
  }

  Widget _summary(Cart cart) {
    Widget row(String a, String b, {bool bold = false, Color? color}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              a,
              style: TextStyle(fontWeight: bold ? FontWeight.w700 : null, fontSize: bold ? 16 : 14, color: color),
            ),
          ),
          Text(
            b,
            style: TextStyle(
              fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
              fontSize: bold ? 17 : 14,
              color: color,
            ),
          ),
        ],
      ),
    );
    return Column(
      children: [
        for (final i in cart.items)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                SizedBox(width: 48, height: 48, child: NetImage(i.image)),
                const SizedBox(width: 10),
                Expanded(child: Text('${i.name} × ${i.qty}', maxLines: 2, overflow: TextOverflow.ellipsis)),
                const SizedBox(width: 8),
                Text(kwd(i.total)),
              ],
            ),
          ),
        if (_discount.codesEnabled) ...[
          const SizedBox(height: 4),
          CouponBox(discount: _discount, country: _country, phone: () => _validPhone, email: () => _validEmail),
          const SizedBox(height: 8),
        ],
        const Divider(),
        OfferLine(discount: _discount),
        row(tr('المجموع الفرعي'), kwd(cart.subtotal)),
        if (_discountOf(cart) > 0) row(_discountLabel(), '− ${kwd(_discountOf(cart))}', color: AppColors.success),
        row(tr('التوصيل'), _delivery == null ? '—' : (_fee == 0 ? tr('مجاني') : kwd(_fee))),
        const Divider(),
        row(tr('الإجمالي'), kwd(_totalOf(cart)), bold: true),
        if (_minOrder > 0 && cart.subtotal + 0.0005 < _minOrder) MinOrderNote(min: _minOrder, subtotal: cart.subtotal),
      ],
    );
  }
}

extension on _CheckoutScreenState {
  String _discountLabel() {
    final c = _discount.coupon;
    if (c != null) return tr('الخصم ({0})', [toS(c['code'])]);
    final o = _discount.offer;
    return o == null ? tr('الخصم') : tr('الخصم ({0})', [toS(o['title'])]);
  }
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.value,
    required this.selected,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailing,
    this.icon,
  });

  final String value;
  final bool selected;
  final String title;
  final String subtitle;
  final String? trailing;
  final IconData? icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Material(
      color: selected ? (AppColors.dark ? const Color(0xFF3A2E1C) : const Color(0xFFFCF5EE)) : AppColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: selected ? const Color(0xFFE77600) : AppColors.border, width: selected ? 1.5 : 1),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
          child: Row(
            children: [
              Radio<String>(value: value),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                    if (subtitle.isNotEmpty) Text(subtitle, style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
                  ],
                ),
              ),
              if (trailing != null)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 10),
                  child: Text(trailing!, style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
              if (icon != null)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 10),
                  child: Icon(icon, color: AppColors.muted),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// بطاقة أقسام صفحة الدفع (0.11.45): زوايا 18، إطار رفيع وظل خفيف بالفاتح
class _Panel extends StatelessWidget {
  const _Panel({required this.child, required this.padding});
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: AppColors.dark ? AppColors.border : const Color(0xFFE9EBEC)),
      boxShadow: AppColors.dark ? null : AppShadow.soft,
    ),
    child: child,
  );
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon(this.icon);
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    width: 40,
    height: 40,
    decoration: BoxDecoration(color: AppColors.soft, shape: BoxShape.circle),
    child: Icon(icon, size: 21, color: AppColors.link),
  );
}

/// رابط صغير بشكل كبسولة («دخول» / «عناويني»)
class _PillLink extends StatelessWidget {
  const _PillLink({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.link.withValues(alpha: AppColors.dark ? 0.16 : 0.08),
    shape: StadiumBorder(side: BorderSide(color: AppColors.link.withValues(alpha: 0.35))),
    child: InkWell(
      customBorder: const StadiumBorder(),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 17, color: AppColors.link),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(color: AppColors.link, fontSize: 13.5, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    ),
  );
}

/// الشريط السفلي لصفحة الدفع (0.11.45): لوحة منفصلة بزوايا علوية وظل للأعلى، الإجمالي جهة البداية وزر «تأكيد الطلب»
/// كبسولة بتدرّج أصفر→برتقالي، ومسافة سفلية كافية فوق حافة الجوال
class _CheckoutBar extends StatelessWidget {
  const _CheckoutBar({required this.total, required this.placing, required this.onPlace});
  final String total;
  final bool placing;
  final VoidCallback? onPlace;

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.paddingOf(context).bottom;
    final dark = AppColors.dark;
    return Container(
      padding: EdgeInsets.fromLTRB(16, 14, 16, max(14.0, inset + 4)),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        border: Border(top: BorderSide(color: dark ? AppColors.border : const Color(0xFFE6E8EA))),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.35 : 0.08),
            blurRadius: 18,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Row(
        children: [
          Flexible(
            flex: 2,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('الإجمالي'), style: TextStyle(fontSize: 12.5, color: AppColors.muted, height: 1.2)),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    total,
                    maxLines: 1,
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.text, height: 1.25),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            flex: 3,
            child: _PlaceButton(placing: placing, onTap: onPlace),
          ),
        ],
      ),
    );
  }
}

class _PlaceButton extends StatefulWidget {
  const _PlaceButton({required this.placing, required this.onTap});
  final bool placing;
  final VoidCallback? onTap;

  @override
  State<_PlaceButton> createState() => _PlaceButtonState();
}

class _PlaceButtonState extends State<_PlaceButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final on = widget.onTap != null;
    final busy = widget.placing;
    final active = on || busy;
    const fg = Color(0xFF131921);
    return GestureDetector(
      onTapDown: on ? (_) => setState(() => _down = true) : null,
      onTapUp: on ? (_) => setState(() => _down = false) : null,
      onTapCancel: on ? () => setState(() => _down = false) : null,
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? 0.97 : 1,
        duration: const Duration(milliseconds: 120),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          height: 52,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            // أثناء حساب الخصم/التوصيل يبقى بنفس اللون لكن أخفّ (لا يتحول لرمادي ثم يرجع)
            gradient: LinearGradient(
              colors: [
                for (final c
                    in _down
                        ? const [Color(0xFFF5B800), Color(0xFFF08C00)]
                        : const [Color(0xFFFFD230), Color(0xFFFF9F0A)])
                  active ? c : c.withValues(alpha: 0.45),
              ],
            ),
          ),
          child: busy
              ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: fg))
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.lock_outline_rounded, size: 18, color: active ? fg : fg.withValues(alpha: 0.55)),
                    const SizedBox(width: 7),
                    Flexible(
                      child: Text(
                        tr('تأكيد الطلب'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: active ? fg : fg.withValues(alpha: 0.55),
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
