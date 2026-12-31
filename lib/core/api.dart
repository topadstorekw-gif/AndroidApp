import 'dart:io' show Cookie, Platform;

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;
import 'package:path_provider/path_provider.dart';

import 'config.dart';
import 'i18n.dart';

/// خطأ من الخادم برسالة عربية جاهزة للعرض
class ApiException implements Exception {
  ApiException(this.message, {this.status, this.code, this.issues = const [], this.fields = const {}, this.email});

  final String message;
  final int? status;
  final String? code;
  final List<dynamic> issues;

  /// رسالة الخطأ لكل حقل (من التحقق في الخادم)
  final Map<String, String> fields;
  final String? email;

  String? field(String name) => fields[name];

  @override
  String toString() => message;
}

/// الاتصال بخادم المتجر (نفس الـ API الذي يستخدمه الموقع)
/// الكوكيز تُحفظ في الجهاز، ورمز الحماية CSRF يُضاف تلقائياً لكل طلب يغيّر بيانات
class Api {
  Api._();
  static final Api instance = Api._();

  late final Dio _dio;
  late final CookieJar _jar;
  final Uri _site = Uri.parse('${AppConfig.baseUrl}/');

  Future<void> init() async {
    try {
      final dir = await getApplicationSupportDirectory();
      _jar = PersistCookieJar(storage: FileStorage('${dir.path}/cookies/'));
    } catch (_) {
      _jar = CookieJar();
    }
    _dio = Dio(
      BaseOptions(
        baseUrl: '${AppConfig.baseUrl}/api/',
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 25),
        headers: {
          'Accept': 'application/json',
          'X-Requested-With': 'XMLHttpRequest',
          // يعرف المتجر أن الطلب من التطبيق (إحصاءات «طلبات التطبيق» في لوحة التحكم)
          if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) 'X-App-Platform': Platform.isIOS ? 'ios' : 'android',
        },
        responseType: ResponseType.json,
        validateStatus: (_) => true,
      ),
    );
    _dio.interceptors.add(CookieManager(_jar));
    // لغة التطبيق (المتجر يرد بالعربي حالياً، وهذا يجهّزه للرد بالإنجليزية)
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (o, h) {
          o.headers['Accept-Language'] = L.en ? 'en' : 'ar';
          h.next(o);
        },
      ),
    );
  }

  /// يمسح جلسة الدخول من الجوال (خروج لم يصل للمتجر)
  Future<void> forgetSession() async {
    try {
      // mj_app يعرّف الجوال فقط (لا يدخله الحساب): بدونه يُحسب نفس الجوال جهازين عند الدخول القادم
      final phone = (await _jar.loadForRequest(_site)).where((c) => c.name == 'mj_app').toList();
      await _jar.deleteAll();
      if (phone.isNotEmpty) await _jar.saveFromResponse(_site, phone);
    } catch (_) {}
  }

  @visibleForTesting
  Future<void> saveCookieForTest(String name, String value) => _jar.saveFromResponse(_site, [Cookie(name, value)]);

  @visibleForTesting
  Future<String?> cookieForTest(String name) async =>
      (await _jar.loadForRequest(_site)).where((c) => c.name == name).firstOrNull?.value;

  Future<String?> _xsrf() async {
    final cookies = await _jar.loadForRequest(_site);
    for (final c in cookies) {
      if (c.name == 'XSRF-TOKEN') return Uri.decodeComponent(c.value);
    }
    return null;
  }

  Future<Map<String, dynamic>> get(String path, {Map<String, dynamic>? query}) => _send('GET', path, query: query);

  Future<Map<String, dynamic>> post(String path, Object? body) => _send('POST', path, body: body);

  /// PUT و DELETE وغيرها
  Future<Map<String, dynamic>> send(String method, String path, [Object? body]) => _send(method, path, body: body);

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    bool retried = false,
  }) async {
    final headers = <String, dynamic>{};
    Response<dynamic> res;
    try {
      if (method != 'GET') {
        var token = await _xsrf();
        if (token == null) {
          await _dio.get<dynamic>('csrf');
          token = await _xsrf();
        }
        headers['X-XSRF-TOKEN'] = token ?? '';
      }
      res = await _dio.request<dynamic>(
        path,
        data: body,
        queryParameters: query,
        options: Options(method: method, headers: headers),
      );
    } on DioException {
      throw ApiException(tr('تعذّر الاتصال بالخادم. تحقق من الإنترنت وحاول مرة أخرى.'));
    }
    final status = res.statusCode ?? 500;
    final data = res.data is Map ? Map<String, dynamic>.from(res.data as Map) : <String, dynamic>{};
    // انتهت صلاحية رمز الحماية: رمز جديد ثم إعادة المحاولة مرة واحدة
    if (status == 419 && !retried) {
      await _dio.get<dynamic>('csrf');
      return _send(method, path, body: body, query: query, retried: true);
    }
    if (status >= 400) {
      final err = data['error'] is Map ? data['error'] as Map : const {};
      throw ApiException(
        (err['message'] ?? data['message'] ?? tr('حدث خطأ. حاول مرة أخرى.')).toString(),
        status: status,
        code: err['code']?.toString(),
        issues: err['issues'] is List ? err['issues'] as List : const [],
        fields: err['fields'] is Map
            ? (err['fields'] as Map).map((k, v) => MapEntry('$k', v is List && v.isNotEmpty ? '${v.first}' : '$v'))
            : const {},
        email: err['email']?.toString(),
      );
    }
    return data;
  }

  /// تنزيل ملف (مثل فاتورة PDF) بنفس الكوكيز — يرجع null إذا لم يكن الرد من النوع المطلوب
  Future<List<int>?> download(String path, {Map<String, dynamic>? query, String type = 'application/pdf'}) async {
    try {
      final res = await _dio.get<List<int>>(
        path.replaceFirst(RegExp(r'^/?api/'), ''),
        queryParameters: query,
        options: Options(responseType: ResponseType.bytes, headers: {'Accept': type}),
      );
      final ct = res.headers.value('content-type') ?? '';
      if ((res.statusCode ?? 500) >= 400 || !ct.contains(type) || res.data == null) return null;
      return res.data;
    } on DioException {
      throw ApiException(tr('تعذّر الاتصال بالخادم. تحقق من الإنترنت وحاول مرة أخرى.'));
    }
  }

  /// رابط كامل لصورة من المتجر
  static String img(String? path) {
    if (path == null || path.isEmpty) return '';
    if (path.startsWith('http')) return path;
    return '${AppConfig.baseUrl}/${path.replaceFirst(RegExp(r'^/+'), '')}';
  }

  /// رابط كامل لصفحة في الموقع
  static String page(String path) {
    if (path.startsWith('http')) return path;
    return '${AppConfig.baseUrl}/${path.replaceFirst(RegExp(r'^/+'), '')}';
  }
}
