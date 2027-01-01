import 'dart:async';
import 'dart:io' show Cookie, Platform;

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:flutter/foundation.dart' show VoidCallback, kIsWeb, visibleForTesting;
import 'package:path_provider/path_provider.dart';

import 'config.dart';
import 'i18n.dart';

/// خطأ من الخادم برسالة عربية جاهزة للعرض
class ApiException implements Exception {
  ApiException(
    this.message, {
    this.status,
    this.code,
    this.issues = const [],
    this.fields = const {},
    this.email,
    this.notSent = false,
  });

  final String message;

  /// الطلب ما طلع من الجوال (بدون إنترنت): أكيد لم يصل للمتجر
  final bool notSent;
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

  /// طلب ردّ بـ 401: الجلسة انتهت والتطبيق مفتوح (يضبطه Auth.watch ليتأكد من حالة الدخول)
  VoidCallback? onUnauthorized;

  /// 401 في طلبات الدخول نفسها لا يعني أن جلسة انتهت
  static final _signIn = RegExp(r'^account/(me|login|logout|register|resend|forgot|reset)\b');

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

  /// [limit]: أقصى انتظار للطلب كله، وبعده يُلغى ويُعامل كانقطاع الاتصال
  /// [onStatus]: رمز الرد الناجح (200 أو 201)
  Future<Map<String, dynamic>> post(String path, Object? body, {Duration? limit, void Function(int status)? onStatus}) {
    if (limit == null) return _send('POST', path, body: body, onStatus: onStatus);
    final cancel = CancelToken();
    final timer = Timer(limit, cancel.cancel);
    return _send('POST', path, body: body, cancel: cancel).whenComplete(timer.cancel);
  }

  /// PUT و DELETE وغيرها
  Future<Map<String, dynamic>> send(String method, String path, [Object? body]) => _send(method, path, body: body);

  /// فشل قبل فتح الاتصال أصلاً (بدون إنترنت). الانقطاع بعده لا يدخل هنا: الطلب قد يكون وصل
  static final _offline = RegExp('host lookup|refused|unreachable|No route to host', caseSensitive: false);

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    bool retried = false,
    CancelToken? cancel,
    void Function(int status)? onStatus,
  }) async {
    final headers = <String, dynamic>{};
    Response<dynamic> res;
    var expired = false, sending = false;
    try {
      if (method != 'GET') {
        var token = await _xsrf();
        if (token == null) {
          await _dio.get<dynamic>('csrf', cancelToken: cancel);
          token = await _xsrf();
        }
        headers['X-XSRF-TOKEN'] = token ?? '';
      }
      sending = true;
      res = await _dio.request<dynamic>(
        path,
        data: body,
        queryParameters: query,
        options: Options(method: method, headers: headers),
        cancelToken: cancel,
      );
      // انتهت صلاحية رمز الحماية: رمز جديد ثم إعادة المحاولة مرة واحدة
      expired = res.statusCode == 419 && !retried;
      if (expired) sending = false;
      if (expired) await _dio.get<dynamic>('csrf', cancelToken: cancel);
    } on DioException catch (e) {
      throw ApiException(
        tr('تعذّر الاتصال بالخادم. تحقق من الإنترنت وحاول مرة أخرى.'),
        notSent: !sending || e.type == DioExceptionType.connectionTimeout || _offline.hasMatch('${e.error}'),
      );
    }
    if (expired) {
      final again = body is FormData ? body.clone() : body; // الملفات تُرسل مرة واحدة فقط
      return _send(method, path, body: again, query: query, retried: true, cancel: cancel, onStatus: onStatus);
    }
    final status = res.statusCode ?? 500;
    final data = res.data is Map ? Map<String, dynamic>.from(res.data as Map) : <String, dynamic>{};
    if (status >= 400) {
      if (status == 401 && !_signIn.hasMatch(path)) onUnauthorized?.call();
      final err = data['error'] is Map ? data['error'] as Map : const {};
      throw ApiException(
        _message(status, err, data),
        status: status,
        code: err['code']?.toString(),
        issues: err['issues'] is List ? err['issues'] as List : const [],
        fields: err['fields'] is Map
            ? (err['fields'] as Map).map((k, v) => MapEntry('$k', v is List && v.isNotEmpty ? '${v.first}' : '$v'))
            : const {},
        email: err['email']?.toString(),
      );
    }
    onStatus?.call(status);
    return data;
  }

  /// رسالة الخطأ للعرض: كلام المتجر كما هو (error.message، أو message بالعربي من abort، أو رد تحقق فيه errors).
  /// ردود Laravel الجاهزة بالإنجليزي (Too Many Attempts وServer Error) نكتب بدالها كلاماً مفهوماً
  static String _message(int status, Map<dynamic, dynamic> err, Map<String, dynamic> data) {
    final own = '${err['message'] ?? ''}'.trim();
    if (own.isNotEmpty) return own;
    final plain = '${data['message'] ?? ''}'.trim();
    if (plain.isNotEmpty && (data['errors'] is Map || RegExp(r'[\u0600-\u06FF]').hasMatch(plain))) return plain;
    return status == 429 ? tr('محاولات كثيرة، حاول بعد دقيقة') : tr('حدث خطأ. حاول مرة أخرى.');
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

  /// صفحة من صفحات المتجر (/page/about) كما يرسلها الموقع، ليعرضها التطبيق بنفسه (InfoPageScreen)
  Future<String> pageHtml(String path) async {
    final Response<String> res;
    try {
      res = await _dio.get<String>(
        page(path),
        options: Options(responseType: ResponseType.plain, headers: {'Accept': 'text/html'}),
      );
    } on DioException {
      throw ApiException(tr('تعذّر الاتصال بالخادم. تحقق من الإنترنت وحاول مرة أخرى.'));
    }
    final status = res.statusCode ?? 500;
    if (status >= 400) {
      throw ApiException(
        status == 404 ? tr('هذه الصفحة غير متوفرة الآن.') : tr('حدث خطأ. حاول مرة أخرى.'),
        status: status,
      );
    }
    return res.data ?? '';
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
