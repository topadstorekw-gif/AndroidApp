import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import 'package:local_auth_android/local_auth_android.dart';
import 'package:local_auth_darwin/local_auth_darwin.dart';

import 'i18n.dart';
import 'models.dart' show toS;

/// الدخول بالبصمة أو بصمة الوجه:
/// بعد دخول ناجح بكلمة المرور نسأل العميل إن أراد التفعيل، فنحفظ بيانات الدخول مشفّرة في خزنة الجوال
/// (Keychain على الآيفون، Keystore على أندرويد)، ولا تُقرأ إلا بعد نجاح البصمة.
class Biometric {
  Biometric._();

  static const _key = 'bio_login_v1';
  static const _storage = FlutterSecureStorage();
  static final _auth = LocalAuthentication();

  /// هل في الجوال بصمة/وجه مسجّل؟
  static Future<bool> available() async {
    if (kIsWeb) return false;
    try {
      return await _auth.isDeviceSupported() && await _auth.canCheckBiometrics;
    } catch (_) {
      return false;
    }
  }

  /// «بصمة الوجه» أو «البصمة» حسب الجهاز
  static Future<String> label() async {
    try {
      final types = await _auth.getAvailableBiometrics();
      if (types.contains(BiometricType.face)) return tr('بصمة الوجه');
    } catch (_) {}
    return tr('البصمة');
  }

  /// بيانات الدخول المحفوظة (بدون كلمة المرور) لعرض «ادخل كـ …»
  static Future<Map<String, dynamic>?> saved() async {
    if (kIsWeb) return null;
    try {
      final raw = await _storage.read(key: _key);
      if (raw == null) return null;
      final m = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      return m..remove('password');
    } catch (_) {
      return null;
    }
  }

  /// هل المحفوظ لهذا الحساب؟ (الجوال قد يكون محفوظاً فيه دخول حساب ثاني)
  static Future<bool> savedFor({required String email, required String phone}) async {
    final m = await saved();
    if (m == null) return false;
    final mail = toS(m['email']).trim().toLowerCase();
    if (mail.isNotEmpty) return mail == email.trim().toLowerCase();
    String digits(String s) => s.replaceAll(RegExp(r'\D'), '').replaceFirst(RegExp(r'^0+'), '');
    final p = digits(toS(m['phone']));
    return p.isNotEmpty && digits(phone).endsWith(p);
  }

  /// يرجع false إذا رفضت خزنة الجوال الحفظ (الدخول نفسه يكمل عادي)
  static Future<bool> save({String? email, String? phone, String? country, required String password}) =>
      _write({'email': email, 'phone': phone, 'country': country, 'password': password});

  static Future<bool> _write(Map<String, dynamic> m) async {
    try {
      await _storage.write(key: _key, value: jsonEncode(m));
      return true;
    } catch (_) {
      return false;
    }
  }

  /// تغيّرت كلمة المرور أو الجوال من التطبيق: نحدّث المحفوظ إذا كان لنفس الحساب ([email] و[phone] قبل التغيير)
  static Future<void> update({
    required String email,
    required String phone,
    String? password,
    String? newPhone,
    String? newCountry,
  }) async {
    if (!await savedFor(email: email, phone: phone)) return;
    try {
      final raw = await _storage.read(key: _key);
      if (raw == null) return;
      final m = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      if (password != null) m['password'] = password;
      // المحفوظ بالبريد لا يتأثر بتغيير الرقم
      if (toS(m['email']).trim().isEmpty && newPhone != null) {
        m['phone'] = newPhone;
        m['country'] = newCountry ?? m['country'];
      }
      await _write(m);
    } catch (_) {}
  }

  static Future<void> clear() async {
    try {
      await _storage.delete(key: _key);
    } catch (_) {}
  }

  /// يطلب البصمة ثم يرجع بيانات الدخول كاملة، أو null إذا ألغى العميل/فشلت
  static Future<Map<String, dynamic>?> unlock() async {
    try {
      final ok = await _auth.authenticate(
        localizedReason: tr('سجّل دخولك إلى ملك المستقبل'),
        biometricOnly: true,
        authMessages: [
          AndroidAuthMessages(
            signInTitle: 'الدخول إلى ملك المستقبل',
            signInHint: tr('ضع إصبعك على مستشعر البصمة'),
            cancelButton: tr('إلغاء'),
          ),
          IOSAuthMessages(localizedFallbackTitle: tr('استخدم كلمة المرور')),
        ],
      );
      if (!ok) return null;
      final raw = await _storage.read(key: _key);
      return raw == null ? null : Map<String, dynamic>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return null;
    }
  }
}
