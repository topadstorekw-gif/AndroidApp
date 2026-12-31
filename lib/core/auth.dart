import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'biometric.dart';
import 'local_store.dart';
import 'models.dart';

/// العميل المسجّل دخوله
class Customer {
  Customer({
    required this.id,
    required this.name,
    required this.email,
    required this.phoneCountry,
    required this.phone,
    required this.createdAt,
  });

  final int id;
  final String name;
  final String email;
  final String phoneCountry;
  final String phone;
  final String createdAt;

  String get firstName => name.trim().split(RegExp(r'\s+')).first;

  bool same(Customer? o) =>
      o != null &&
      o.id == id &&
      o.name == name &&
      o.email == email &&
      o.phoneCountry == phoneCountry &&
      o.phone == phone;

  factory Customer.fromJson(Map<String, dynamic> j) => Customer(
    id: toI(j['id']),
    name: toS(j['name']),
    email: toS(j['email']),
    phoneCountry: toS(j['phone_country']).isEmpty ? 'KW' : toS(j['phone_country']),
    phone: toS(j['phone']),
    createdAt: toS(j['created_at']),
  );
}

/// متى نعيد المحاولة بعد فشل الاتصال (والتطبيق مفتوح): 5 ثوانٍ، 15، 45، دقيقتين، ثم كل 5 دقائق
Duration retryAfter(int fails) => retryDelays[fails < retryDelays.length ? fails : retryDelays.length - 1];

@visibleForTesting
List<Duration> retryDelays = const [
  Duration(seconds: 5),
  Duration(seconds: 15),
  Duration(seconds: 45),
  Duration(minutes: 2),
  Duration(minutes: 5),
];

/// نتيجة إنشاء الحساب: إما دخل مباشرة، أو يحتاج تفعيل البريد
enum RegisterResult { loggedIn, verifyEmail }

/// حساب العميل: نفس جلسة الموقع (الكوكيز محفوظة في الجهاز)
class Auth extends ChangeNotifier with WidgetsBindingObserver {
  Customer? _customer;
  bool _ready = false;

  Customer? get customer => _customer;
  bool get loggedIn => _customer != null;

  /// تم التحقق من حالة الدخول عند فتح التطبيق
  bool get ready => _ready;

  /// الحساب داخل من جوالات أكثر من الحد، فسجّل المتجر خروج هذا الجوال (يعرض السبب)
  VoidCallback? onSignedOut;

  bool _loggingOut = false;

  /// تسجيل الخروج جارٍ (الصفحة تعرض انتظاراً)
  bool get loggingOut => _loggingOut;
  Future<void>? _leaving;

  int _seq = 0;
  Future<void>? _refreshing;
  DateTime _last = DateTime(2000);
  bool _watching = false;
  int _fails = 0;
  Timer? _retry;

  /// يُستدعى مرة وحدة عند فتح التطبيق: حالة الدخول تتأكد مع كل رجوع للتطبيق، وتعيد المحاولة إذا لم يصل الرد
  void watch() {
    if (_watching) return;
    _watching = true;
    WidgetsBinding.instance.addObserver(this);
    Api.instance.onUnauthorized = _unauthorized;
  }

  /// طلب من الحساب ردّ بـ 401 والتطبيق يعرضه داخلاً: نتأكد من الحالة (ويظهر سبب الخروج إن وُجد)
  void _unauthorized() {
    if (loggedIn && !_loggingOut) refresh();
  }

  @override
  void dispose() {
    _retry?.cancel();
    if (_watching) WidgetsBinding.instance.removeObserver(this);
    if (Api.instance.onUnauthorized == _unauthorized) Api.instance.onUnauthorized = null;
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _retry?.cancel();
    if (state != AppLifecycleState.resumed) return;
    if (_fails > 0 || DateTime.now().difference(_last) > const Duration(seconds: 30)) refresh();
  }

  /// الحالة المؤكدة من المتجر (وليس انقطاع الاتصال). يرجع بعد مسح بيانات العميل السابق من الجوال إن وُجد
  /// [wipe]: false = الحالة تتغير وبيانات الجوال تبقى (منع مؤقت للشبكة وليس خروجاً)
  Future<void> _set(dynamic json, {bool wipe = true}) {
    _seq++; // رد قديم من refresh لا يرجّع حالة قبل الدخول أو الخروج
    _retry?.cancel();
    _fails = 0;
    _customer = json is Map ? Customer.fromJson(Map<String, dynamic>.from(json)) : null;
    _ready = true;
    final cleared = wipe ? LocalStore.setCustomer(_customer?.id) : Future<void>.value();
    notifyListeners();
    return cleared;
  }

  Future<void> refresh() => _refreshing ??= _refresh().whenComplete(() => _refreshing = null);

  Future<void> _refresh() async {
    final my = _seq;
    _last = DateTime.now();
    _retry?.cancel();
    try {
      final r = await Api.instance.get('account/me');
      if (my != _seq) return;
      final c = r['customer'];
      if (_ready && c is Map && Customer.fromJson(Map<String, dynamic>.from(c)).same(_customer)) {
        _fails = 0;
        return;
      }
      _set(c);
      if (r['signed_out'] == true) onSignedOut?.call();
    } catch (e) {
      if (my != _seq) return;
      // 401/403: غير مسجّل أو الحساب موقوف. غيرها (الخادم مشغول أو لا يوجد إنترنت) لا يعني الخروج: تبقى الحالة ونعيد المحاولة
      if (e is ApiException && (e.status == 401 || e.status == 403)) {
        _set(null, wipe: e.code != 'ip_blocked');
        return;
      }
      if (_watching) {
        _retry = Timer(retryAfter(_fails), refresh);
        _fails++;
      }
      if (_ready) return;
      _ready = true;
      notifyListeners();
    }
  }

  Future<String> login({String? email, String? phone, String? phoneCountry, required String password}) async {
    final r = await Api.instance.post('account/login', {
      'email': ?email,
      'phone': ?phone,
      'phone_country': ?phoneCountry,
      'password': password,
      'remember': true,
    });
    _set(r['customer']);
    return toS(r['message']);
  }

  /// الدخول برمز واتساب (account/login-whatsapp/verify): يدخل مباشرة، أو يرجع {register: true, phone, phone_country}
  /// للرقم غير المسجّل حتى تنفتح صفحة فتح الحساب
  Future<Map<String, dynamic>> loginWhatsApp({
    required String phone,
    required String phoneCountry,
    required String code,
  }) async {
    final r = await Api.instance.post('account/login-whatsapp/verify', {
      'phone': phone,
      'phone_country': phoneCountry,
      'code': code,
      'remember': true,
    });
    if (r['customer'] != null) _set(r['customer']);
    return r;
  }

  Future<RegisterResult> register({
    required String name,
    required String email,
    required String phoneCountry,
    required String phone,
    required String password,
  }) async {
    final r = await Api.instance.post('account/register', {
      'full_name': name,
      'email': email,
      'phone_country': phoneCountry,
      'phone': phone,
      'password': password,
      'password_confirmation': password,
      'terms': true,
    });
    if (r['status'] == 'verify') return RegisterResult.verifyEmail;
    _set(r['customer']);
    return RegisterResult.loggedIn;
  }

  Future<String> resendVerification(String email) async =>
      toS((await Api.instance.post('account/resend', {'email': email}))['message']);

  Future<String> forgot(String email) async =>
      toS((await Api.instance.post('account/forgot', {'email': email}))['message']);

  /// تكرار الضغط ينتظر نفس الخروج
  Future<void> logout() => _leaving ??= _logout().whenComplete(() => _leaving = null);

  Future<void> _logout() async {
    _loggingOut = true;
    notifyListeners();
    try {
      await Api.instance.post('account/logout', {}, limit: const Duration(seconds: 5));
    } catch (_) {
      // بدون إنترنت أو الشبكة بطيئة: نمسح الجلسة من الجوال، حتى لا تظهر إشعارات الحساب لمن يستعمله بعده
      await Api.instance.forgetSession();
    }
    _loggingOut = false;
    await _set(null);
  }

  Future<String> updateProfile({required String name, required String phoneCountry, required String phone}) async {
    final old = _customer;
    final r = await Api.instance.send('PUT', 'account/profile', {
      'full_name': name,
      'phone_country': phoneCountry,
      'phone': phone,
    });
    // الدخول بالبصمة المحفوظ برقم الجوال: يتحدث معه. قبل _set: لا انتظار بعده، حتى تلحق رسالة الحفظ قبل إعادة بناء الصفحة
    if (old != null) {
      await Biometric.update(email: old.email, phone: old.phone, newPhone: phone, newCountry: phoneCountry);
    }
    _set(r['customer']);
    return toS(r['message']);
  }

  Future<String> changePassword(String current, String next) async {
    final c = _customer;
    final r = await Api.instance.send('PUT', 'account/password', {
      'current_password': current,
      'password': next,
      'password_confirmation': next,
    });
    if (c != null) await Biometric.update(email: c.email, phone: c.phone, password: next);
    return toS(r['message']);
  }

  Future<String> deleteAccount(String password) async {
    final r = await Api.instance.send('DELETE', 'account', {'password': password, 'confirm': 'حذف'});
    await Biometric.clear(); // لا يبقى دخول بالبصمة لحساب محذوف
    unawaited(_set(null)); // بدون انتظار: رسالة الحذف تظهر قبل إعادة بناء الصفحة
    return toS(r['message']);
  }
}
