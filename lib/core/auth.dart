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

  factory Customer.fromJson(Map<String, dynamic> j) => Customer(
    id: toI(j['id']),
    name: toS(j['name']),
    email: toS(j['email']),
    phoneCountry: toS(j['phone_country']).isEmpty ? 'KW' : toS(j['phone_country']),
    phone: toS(j['phone']),
    createdAt: toS(j['created_at']),
  );
}

/// نتيجة إنشاء الحساب: إما دخل مباشرة، أو يحتاج تفعيل البريد
enum RegisterResult { loggedIn, verifyEmail }

/// حساب العميل: نفس جلسة الموقع (الكوكيز محفوظة في الجهاز)
class Auth extends ChangeNotifier {
  Customer? _customer;
  bool _ready = false;

  Customer? get customer => _customer;
  bool get loggedIn => _customer != null;

  /// تم التحقق من حالة الدخول عند فتح التطبيق
  bool get ready => _ready;

  void _set(dynamic json) {
    _customer = json is Map ? Customer.fromJson(Map<String, dynamic>.from(json)) : null;
    _ready = true;
    notifyListeners();
  }

  Future<void> refresh() async {
    try {
      final r = await Api.instance.get('account/me');
      _set(r['customer']);
    } on ApiException catch (e) {
      // 401/403: غير مسجّل أو الحساب موقوف
      if (e.status != null) _set(null);
      _ready = true;
      notifyListeners();
    } catch (_) {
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
