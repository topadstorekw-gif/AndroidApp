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
import '../widgets/keyboard.dart';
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

  late final Auth _auth = context.read<Auth>();

  /// آخر نص عبّأه التطبيق في كل خانة: نص غيره = كتبه العميل، فلا يستبدله عنوان محفوظ يصل متأخراً
  final _filled = <TextEditingController, String>{};
  String? _filledGovernorate;
  bool _countryPicked = false;
  String _extra = ''; // الدور والشقة إذا انتقلت للملاحظات

  void _fill(TextEditingController c, String v) {
    _filled[c] = v;
    c.text = v;
  }

  bool _typed(TextEditingController c) => c.text.trim().isNotEmpty && c.text != (_filled[c] ?? '');

  List<TextEditingController> get _addressParts => [_city, _area, _block, _street, _avenue, _house];

  bool get _addressTyped => _countryPicked || _governorate != _filledGovernorate || _addressParts.any(_typed);

  /// ننتظر عنوان الحساب: لا نؤكد الطلب على العنوان القديم
  bool _prefilling = false;

  /// لف الآيباد ينقل البطاقات بين عمود وعمودين: الخانات تبقى كما هي (المؤشر والخطأ والكود المكتوب)
  final _addressKey = GlobalKey(), _summaryKey = GlobalKey();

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
    final local = localPhone(_phone.text);
    return c.validPhone(local) ? '+${c.dial}$local' : null;
  }

  String? get _validEmail {
    final e = _email.text.trim();
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(e) ? e : null;
  }

  /// الجوال والبريد يُرسلان فقط عند اكتمالهما (لشرط «الطلب الأول» والحد لكل عميل)
  void _refreshDiscount({bool now = false, bool force = false}) {
    if (_loading || _fatal != null) return;
    _discount.refresh(
      context.read<Cart>(),
      country: _country,
      phone: _validPhone,
      email: _validEmail,
      now: now,
      force: force,
    );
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
      if (!mounted) return;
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
      _fill(_name, toS(saved['name']));
      _fill(_phone, toS(saved['phone_local']));
      final pc = toS(saved['phone_country']);
      _phoneCountry = countries.any((x) => x.code == pc) ? pc : _country;
      _fill(_email, toS(saved['email']));
      _fill(_city, toS(saved['city']));
      _fill(_area, toS(saved['area']));
      _fill(_block, toS(saved['block']));
      _fill(_street, toS(saved['street']));
      _fill(_avenue, toS(saved['avenue']));
      _fill(_house, toS(saved['house']));
      final gov = toS(saved['governorate']);
      _filledGovernorate = _governorate = countryOf(_country).regions.contains(gov) ? gov : null;
      _pickPayment();
      setState(() => _loading = false);
      // التوصيل والخصم يبدآن الآن وليس بعد وصول العناوين (كان يظهر «التوصيل غير متاح» بالأحمر طول الانتظار)
      _quote();
      _refreshDiscount(now: true);
      // العميل المسجّل: بيانات حسابه وعنوانه الافتراضي أولاً (وليس بيانات آخر طلب المحفوظة في الجوال)
      await _prefillAccount();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _fatal = e.toString();
      });
    }
  }

  /// العميل المسجّل: الاسم والبريد والجوال، والعنوان الافتراضي، ما عدا ما كتبه بيده في هذه الزيارة.
  /// [login]: سجّل دخوله من هنا، والمعبّأ قبله من آخر طلب على هذا الجوال (وقد يكون لشخص ثاني) يُمسح
  Future<void> _prefillAccount({bool login = false}) async {
    final c = _auth.customer;
    if (c == null) return;
    setState(() {
      if (!_typed(_name) && c.name.isNotEmpty) _fill(_name, c.name);
      if (!_typed(_email) && c.email.isNotEmpty) _fill(_email, c.email);
      if (!_typed(_phone) && (login || c.phone.isNotEmpty)) {
        _fill(_phone, c.phone);
        if (c.phone.isNotEmpty) _phoneCountry = c.phoneCountry;
      }
      if (login) {
        for (final t in _addressParts) {
          if (!_typed(t)) _fill(t, '');
        }
        if (_governorate == _filledGovernorate) _filledGovernorate = _governorate = null;
      }
      _prefilling = true;
    });
    _refreshDiscount(now: true);
    try {
      final list = toList((await Api.instance.get('account/addresses'))['addresses']);
      if (list.isEmpty || !mounted || _placing || _addressTyped) return;
      _applyAddress(list.firstWhere((a) => a['is_default'] == true, orElse: () => list.first), auto: true);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _prefilling = false);
    }
  }

  /// عُدّلت العناوين (ولو والصفحة مفتوحة): نعيد تعبئة العنوان نفسه بآخر بياناته، أو الافتراضي
  Future<void> _addressesChanged() async {
    if (_auth.customer == null) return;
    try {
      final list = toList((await Api.instance.get('account/addresses'))['addresses']);
      if (list.isEmpty || !mounted || _placing || _addressTyped) return;
      final a = list.firstWhere(
        (x) => _addressId != null && toI(x['id']) == _addressId,
        orElse: () => list.firstWhere((x) => x['is_default'] == true, orElse: () => list.first),
      );
      _applyAddress(a, auto: true);
    } catch (_) {}
  }

  /// [auto]: وصل من الحساب بدون ما يختاره العميل (لا يستبدل الاسم والجوال والملاحظات اللي كتبها)
  void _applyAddress(Map<String, dynamic> a, {bool auto = false}) {
    final code = toS(a['country_code']);
    if (!_allowed.contains(code)) {
      toast(context, tr('الشحن إلى {0} غير متاح حالياً', [countryOf(code).label]));
      return;
    }
    final changedCountry = code != _country;
    final building = toS(a['building']);
    final more = [
      if (toS(a['floor']).isNotEmpty) tr('الدور {0}', [a['floor']]),
      if (toS(a['apartment']).isNotEmpty) tr('شقة {0}', [a['apartment']]),
    ];
    var house = [building, ...more].join(tr('، '));
    var extra = '';
    // المتجر يقبل 40 حرفاً في هذه الخانة: الدور والشقة تنتقل للملاحظات بدل ما تنقص
    if (house.runes.length > _houseMax) {
      house = building;
      extra = more.join(tr('، '));
    }
    setState(() {
      _country = code;
      _countryPicked = false;
      _filledGovernorate = _governorate = toS(a['city']).isEmpty ? null : toS(a['city']);
      if (toS(a['recipient']).isNotEmpty && !(auto && _typed(_name))) _fill(_name, toS(a['recipient']));
      if (!(auto && _typed(_phone))) {
        _fill(_phone, toS(a['phone']));
        _phoneCountry = code;
      }
      _addressId = toI(a['id']);
      _fill(_area, toS(a['area']));
      _fill(_block, toS(a['block']));
      _fill(_city, '');
      _fill(_street, toS(a['street']));
      _fill(_avenue, '');
      _fill(_house, house);
      _applyNotes(toS(a['notes']), extra);
      _pickPayment();
    });
    if (changedCountry) {
      _quote();
      _refreshDiscount(now: true);
    }
  }

  /// إرشادات المندوب تتبع العنوان المختار، إلا إذا عدّلها العميل بيده (وما انتقل من خانة المنزل يُضاف لها دائماً)
  void _applyNotes(String notes, String extra) {
    if (_typed(_notes)) {
      final own = _extra.isEmpty ? _notes.text : _notes.text.replaceFirst(_extra, '');
      _notes.text = [extra, own.trim()].where((s) => s.isNotEmpty).join('\n');
    } else {
      _fill(_notes, [extra, notes].where((s) => s.isNotEmpty).join('\n'));
    }
    _extra = extra;
  }

  Future<void> _chooseAddress() async {
    hideKeyboard();
    final a = await Navigator.of(context)
        .push<Map<String, dynamic>>(MaterialPageRoute(builder: (_) => const AddressesScreen(pick: true)));
    // بدون اختيار: أي تعديل على العناوين وصل مباشرة عبر addressesChanged
    if (a != null && mounted) _applyAddress(a);
  }

  Future<void> _login() async {
    hideKeyboard();
    if (await openAuth(context) && mounted) await _prefillAccount(login: true);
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

  Future<void> _place() async {
    if (_placing) return;
    final cart = context.read<Cart>();
    if (!checkForm(_form)) {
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
    // كود محفوظ لم نتأكد منه: الطلب بدونه يُسجَّل بالسعر الكامل
    if (_discount.unverified(cart)) {
      toast(context, tr('تعذّر التحقق من كود الخصم {0}. أعد المحاولة أو أزل الكود.', [cart.coupon]));
      return;
    }
    hideKeyboard();
    // قبل أي انتظار: ضغطتان سريعتان لا ترسلان طلبين
    setState(() => _placing = true);
    final customerId = _auth.customer?.id;
    final pickup = _isPickup;
    final kw = _country == 'KW';
    final local = localPhone(_phone.text);
    final body = {
      'items': cart.items.map((i) => {'id': i.key, 'qty': i.qty, 'price': i.price}).toList(),
      'country': _country,
      'delivery': _delivery,
      'payment': _payment,
      // الكود فقط إذا قبله الخادم؛ العرض التلقائي يطبّقه الخادم بدون كود
      'coupon': _discount.coupon != null && cart.coupon.isNotEmpty ? cart.coupon : null,
      'expected_total': _totalOf(cart),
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
    final address = {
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
    };
    try {
      // نفس الرمز مع نفس السلة حتى ينجح الطلب: لو ضاع الرد وأُعيد الإرسال يرجع المتجر الطلب الأول
      // (201 = طلب جديد، و200 = طلب مسجّل من قبل بهذا الرمز)
      var old = false;
      Future<Map<String, dynamic>> send() async =>
          Api.instance.post('orders', {'token': await cart.orderToken(), ...body}, onStatus: (s) => old = s == 200);
      await LocalStore.saveAddress(address);
      var r = await send();
      // العميل ألغى الطلب الأول ورجع يطلب من جديد: هذا طلب ثانٍ مقصود
      if (old && const ['cancelled', 'refunded'].contains(toS((r['order'] as Map)['status']))) {
        cart.resetOrderToken();
        r = await send();
      }
      final order = Map<String, dynamic>.from(r['order'] as Map);
      final changed = old && !_sameOrder(order, body);
      try {
        await LocalStore.addOrder(order, toS(r['view_url']), customer: customerId);
      } catch (_) {} // الطلب وصل: لا نعرضه كأنه فشل
      cart.clear();
      if (!mounted) return;
      if (changed) {
        await _alert(
          tr('طلبك مسجّل من قبل'),
          tr(
            'وصلنا طلبك من المرة الأولى بالتفاصيل اللي كتبتها وقتها، وما سجّلنا طلباً ثانياً. راجع العنوان والإجمالي، وإذا تبي تغيّر شيئاً تواصل مع المتجر.',
          ),
        );
        if (!mounted) return;
      }
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) {
            final keys = orderKeys(toS(r['view_url']));
            return OrderScreen(order: order, justPlaced: !changed, viewN: keys?.n, viewK: keys?.k);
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
          _refreshDiscount(now: true, force: true);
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
        if (!mounted) return;
        _quote();
        _refreshDiscount(now: true, force: true);
      } else if (!e.notSent && e.code == null && (e.status ?? 500) >= 500) {
        await _replyLost();
      } else {
        await _alert(tr('تعذّر إتمام الطلب'), e.message);
      }
    } catch (_) {
      // رد غير مفهوم (انقطع في النص أو صفحة شبكة)
      if (!mounted) return;
      setState(() => _placing = false);
      await _replyLost();
    }
  }

  /// الطلب المسجّل بنفس التفاصيل المكتوبة الآن؟
  static bool _sameOrder(Map<String, dynamic> order, Map<String, Object?> body) {
    final a = order['address'] is Map ? order['address'] as Map : const {};
    final c = order['customer'] is Map ? order['customer'] as Map : const {};
    bool same(String sent, Object? saved) => body[sent] == null || toS(saved).trim() == toS(body[sent]);
    return (toD(order['total']) - toD(body['expected_total'])).abs() < .0006 &&
        same('phone', c['phone']) &&
        same('area', a['area']) &&
        same('block', a['block']) &&
        same('street', a['street']) &&
        same('house', a['building']);
  }

  /// أرسلنا الطلب ولم يصلنا جواب المتجر (نت أو مهلة أو عطل في الطريق): لا نعرف هل سُجّل
  Future<void> _replyLost() => _alert(
    tr('لم يصلنا رد المتجر'),
    tr(
      'قد يكون طلبك وصل إلى المتجر. راجع طلباتك أو بريدك الإلكتروني. وإذا ضغطت «تأكيد الطلب» مرة أخرى الآن لن يتكرر الطلب.',
    ),
  );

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
    final ready = !_loading && _fatal == null && !cart.isEmpty;
    final two = twoColumns(context);
    // الطلب في الطريق: لا رجوع حتى يصل الرد
    return PopScope(
      canPop: !_placing,
      child: Scaffold(
        appBar: AppBar(title: Text(tr('إتمام الطلب'))),
        body: _loading
            ? const LoadingView()
            : _fatal != null
            ? ErrorView(message: _fatal!, onRetry: _init)
            : cart.isEmpty
            ? Center(child: Text(tr('سلتك فارغة')))
            : TapToHideKeyboard(
                child: Form(key: _form, child: two ? _twoColumns(cart) : _oneColumn(cart)),
              ),
        bottomNavigationBar: !ready || two
            ? null
            : _CheckoutBar(total: kwd(_totalOf(cart)), placing: _placing, onPlace: _onPlace(cart)),
      ),
    );
  }

  VoidCallback? _onPlace(Cart cart) =>
      _placing ||
          _quoting ||
          (_prefilling && !_addressTyped) ||
          _discount.checkingCode ||
          (_discount.unverified(cart) && !_discount.failed)
      ? null
      : _place;

  /// كل الخانات تبقى في الصفحة ولو نزل العميل للملخص (القائمة كانت تزيلها فلا تُفحص)
  Widget _oneColumn(Cart cart) => SingleChildScrollView(
    // الآيباد: المحتوى بعرض 720 في الوسط
    padding: EdgeInsets.symmetric(horizontal: wideSide(context, 720, 12), vertical: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ..._formBoxes(),
        const SizedBox(height: 12),
        _summaryBox(cart),
        // مسافة بعد آخر بطاقة حتى لا تلتصق بالشريط السفلي
        const SizedBox(height: 20),
      ],
    ),
  );

  /// الآيباد بالعرض: الخانات جهة البداية، والملخص وزر التأكيد بجانبها
  Widget _twoColumns(Cart cart) {
    final bottom = max(14.0, MediaQuery.paddingOf(context).bottom + 4);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: wideSide(context, 1120, 20)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.only(top: 14, bottom: bottom),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _formBoxes()),
            ),
          ),
          const SizedBox(width: 20),
          SizedBox(
            width: 400,
            child: Padding(
              padding: EdgeInsets.only(top: 14, bottom: bottom),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Flexible(child: SingleChildScrollView(primary: false, child: _summaryBox(cart))),
                  const SizedBox(height: 14),
                  AmazonButton(
                    height: 52,
                    icon: Icons.lock_outline_rounded,
                    label: tr('تأكيد الطلب'),
                    loading: _placing,
                    onTap: _onPlace(cart),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _formBoxes() => [
    DeliveryNotice(data: _notice, country: _country, cart: false, onExpired: _reloadNotice),
    _accountBox(),
    const SizedBox(height: 12),
    KeyedSubtree(
      key: _addressKey,
      child: _box(_isPickup ? tr('بيانات المستلم') : tr('عنوان التوصيل'), _addressFields()),
    ),
    const SizedBox(height: 12),
    _box(tr('طريقة التوصيل'), _deliveryOptions()),
    const SizedBox(height: 12),
    _box(tr('طريقة الدفع'), _paymentOptions()),
  ];

  Widget _summaryBox(Cart cart) => KeyedSubtree(key: _summaryKey, child: _box(tr('ملخص الطلب'), _summary(cart)));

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

  /// حدود المتجر لكل خانة في الطلب (OrderController)
  static const _houseMax = 40;

  String? _req(String? v, String msg, {int min = 1}) => (v ?? '').trim().length < min ? msg : null;

  String? _tooLong(String? v, int max) =>
      (v ?? '').trim().runes.length > max ? tr('النص طويل، الحد الأقصى {0} حرف.', [max]) : null;

  Widget _field(
    TextEditingController c,
    String label, {
    required int max,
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
            selectionControls: pageDragControls(c),
            validator: (v) => validator?.call(v) ?? _tooLong(v, max),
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
                  _countryPicked = true;
                  if (_phone.text.trim().isEmpty) _phoneCountry = v;
                  _governorate = null;
                  _pickPayment();
                });
                _quote();
                _refreshDiscount(now: true);
              },
            ),
          ),
        _field(_name, tr('الاسم الكامل'), max: 80, validator: (v) => _req(v, tr('اكتب الاسم الكامل'), min: 3)),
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
          max: 150,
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

  /// محافظة العنوان المحفوظ قد لا تكون في القائمة: تظهر معها (مثل «عناويني»)
  List<Widget> _govField(Country c) => [
    FieldLabel(tr('المحافظة')),
    Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: DropdownButtonFormField<String>(
        key: ValueKey('gov-$_country'),
        initialValue: _governorate,
        isExpanded: _governorate != null && !c.regions.contains(_governorate), // قد تكون طويلة
        decoration: siteDecoration(hint: tr('اختر المحافظة')),
        items: [
          for (final g in [...c.regions, if (_governorate != null && !c.regions.contains(_governorate)) _governorate!])
            DropdownMenuItem(value: g, child: Text(g)),
        ],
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
          _field(_notes, tr('ملاحظات (اختياري)'), max: 500, maxLines: 2),
        ],
      ),
    );
  }

  List<Widget> _addressOnly(Country c, bool kw) {
    return [
      ..._govField(c),
      if (!kw) _field(_city, tr('المدينة'), max: 60, hint: c.cityHint, validator: (v) => _req(v, tr('اكتب المدينة'))),
      _field(_area, tr('المنطقة'), max: 80, hint: c.areaHint, validator: (v) => _req(v, tr('اكتب المنطقة'), min: 2)),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (kw) ...[
            Expanded(
              child: _field(
                _block,
                tr('القطعة'),
                max: 20,
                keyboard: TextInputType.number,
                validator: (v) => _req(v, tr('اكتب القطعة')),
              ),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(child: _field(_street, tr('الشارع'), max: 80, validator: (v) => _req(v, tr('اكتب الشارع')))),
        ],
      ),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: _field(_avenue, tr('الجادة (اختياري)'), max: 40)),
          const SizedBox(width: 12),
          Expanded(
            child: _field(
              _house,
              tr('المنزل / المبنى'),
              max: _houseMax,
              validator: (v) => _req(v, tr('اكتب رقم المنزل')),
            ),
          ),
        ],
      ),
      _field(_notes, tr('ملاحظات للتوصيل (اختياري)'), max: 500, maxLines: 2),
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
                SizedBox(width: 48, height: 48, child: NetImage(i.image, decode: NetImage.card)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${i.name} × ${i.qty}',
                    maxLines: i.variantId == null ? 2 : 4,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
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
/// زر أمازون الأصفر `AmazonButton` (0.11.46)، ومسافة سفلية كافية فوق حافة الجوال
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
      padding: EdgeInsetsDirectional.fromSTEB(
        wideSide(context, 720, 16),
        14,
        wideSide(context, 720, 16),
        max(14.0, inset + 4),
      ),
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
            child: AmazonButton(
              height: 52,
              icon: Icons.lock_outline_rounded,
              label: tr('تأكيد الطلب'),
              loading: placing,
              onTap: onPlace,
            ),
          ),
        ],
      ),
    );
  }
}
