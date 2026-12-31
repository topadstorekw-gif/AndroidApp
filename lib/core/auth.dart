import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'biometric.dart';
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
  }

  @override
  void dispose() {
    _retry?.cancel();
    if (_watching) WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _retry?.cancel();
    if (state != AppLifecycleState.resumed) return;
    if (_fails > 0 || DateTime.now().difference(_last) > const Duration(seconds: 30)) refresh();
  }

  void _set(dynamic json) {
    _seq++; // رد قديم من refresh لا يرجّع حالة قبل الدخول أو الخروج
    _retry?.cancel();
    _fails = 0;
    _customer = json is Map ? Customer.fromJson(Map<String, dynamic>.from(json)) : null;
    _ready = true;
    notifyListeners();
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
      if (e is ApiException && (e.status == 401 || e.status == 403)) return _set(null);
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

  Future<void> logout() async {
    try {
      await Api.instance.post('account/logout', {});
    } catch (_) {
      // بدون إنترنت: نمسح الجلسة من الجوال، حتى لا تظهر إشعارات الحساب لمن يستعمله بعده
      await Api.instance.forgetSession();
    }
    _set(null);
  }

  Future<String> updateProfile({required String name, required String phoneCountry, required String phone}) async {
    final r = await Api.instance.send('PUT', 'account/profile', {
      'full_name': name,
      'phone_country': phoneCountry,
      'phone': phone,
    });
    _set(r['customer']);
    return toS(r['message']);
  }

  Future<String> changePassword(String current, String next) async => toS(
    (await Api.instance.send('PUT', 'account/password', {
      'current_password': current,
      'password': next,
      'password_confirmation': next,
    }))['message'],
  );

  Future<String> deleteAccount(String password) async {
    final r = await Api.instance.send('DELETE', 'account', {'password': password, 'confirm': 'حذف'});
    await Biometric.clear(); // لا يبقى دخول بالبصمة لحساب محذوف
    _set(null);
    return toS(r['message']);
  }

  /// الخادم يقول إن الجلسة انتهت
  void expired() {
    if (_customer != null) _set(null);
  }
}
