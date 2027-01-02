import 'dart:async';
import 'dart:io' show File, Platform;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../widgets/push_banner.dart';
import 'api.dart';
import 'auth.dart' show retryAfter;
import 'cart.dart';
import 'inbox.dart';
import 'library.dart';
import 'links.dart';
import 'models.dart';

/// إشعارات التطبيق (العروض وتحديثات الطلبات) عبر Firebase:
/// إعدادات Firebase تأتي من المتجر (لوحة التحكم ← إشعارات التطبيق)، فلا يلزم إعادة بناء التطبيق لتغييرها.
/// - يطلب إذن الإشعارات، ويسجّل الجهاز في المتجر (ويربطه بحساب العميل عند الدخول)
/// - مع كل فتح ورجوع للتطبيق يتأكد أن الجوال مربوط بالحساب، ويعيد المحاولة إذا فشلت أي خطوة
/// - الضغط على الإشعار يفتح الرابط داخل التطبيق (منتج، قسم، علامة، العروض، طلباتي)
/// - إذا وصل الإشعار والتطبيق مفتوح: يظهر شريط أعلى الشاشة
class Push {
  Push._();

  static final navigatorKey = GlobalKey<NavigatorState>();
  static const version = '1.0.41';
  static const _prefsKey = 'push_config';

  static bool _started = false, _asked = false, _listening = false, _busy = false, _again = false;
  static int _fails = 0;
  static Timer? _retry;

  /// آخر ربط وصل للمتجر: رمز الجهاز والعميل، ومتى
  static String? _linked;
  static DateTime _linkedAt = DateTime(2000);

  /// المتجر ربط الجهاز بحساب غير الظاهر في التطبيق: نتأكد من حالة الدخول
  static VoidCallback? onMismatch;

  static String? _token;
  static int? _customerId;

  static String get _platform => Platform.isIOS ? 'ios' : 'android';

  /// android | ios (يُرسل مع الطلب ليعرف المتجر أنه من التطبيق)، أو null على الويب
  static String? get platform => kIsWeb ? null : (Platform.isIOS ? 'ios' : (Platform.isAndroid ? 'android' : null));

  /// رمز الجهاز (لـ «أعلمني عند التوفر» بالإشعار)، أو null إذا الإشعارات غير مفعّلة/مرفوضة
  static String? get token => _token;

  // ===== تذكير السلة المتروكة: نرسل ملخص السلة للمتجر عند تغيّرها (بعد ثوانٍ من آخر تعديل) =====
  static Cart? _cart;
  static Timer? _cartTimer;
  static String? _cartSent;

  static void watchCart(Cart cart) {
    _cart = cart;
    cart.addListener(() {
      _cartTimer?.cancel();
      _cartTimer = Timer(const Duration(seconds: 4), _syncCart);
    });
  }

  static Future<void> _syncCart() async {
    final c = _cart, t = _token;
    if (c == null || t == null) return;
    final body = {
      'token': t,
      'count': c.count,
      'total': double.parse(c.subtotal.toStringAsFixed(3)),
      'names': c.items.take(5).map((i) => i.name).toList(),
    };
    final key = '${c.count}|${c.items.map((i) => '${i.key}x${i.qty}').join(',')}';
    if (key == _cartSent) return;
    try {
      await Api.instance.post('app/cart', body);
      _cartSent = key;
    } catch (_) {}
  }

  // ===== تنبيه نزول السعر: نرسل أرقام منتجات المفضلة للمتجر (يحفظ السعر الحالي ويرسل إشعاراً إذا نزل) =====
  static Library? _library;
  static Timer? _favTimer;
  static String? _favSent;

  static void watchFavorites(Library library) {
    _library = library;
    library.addListener(() {
      _favTimer?.cancel();
      _favTimer = Timer(const Duration(seconds: 3), _syncFavorites);
    });
  }

  static Future<void> _syncFavorites() async {
    final l = _library, t = _token;
    if (l == null || t == null) return;
    final ids = l.favorites.map((p) => p.id).toList()..sort();
    final key = ids.join(',');
    if (key == _favSent) return;
    try {
      await Api.instance.post('app/favorites', {'token': t, 'ids': ids});
      _favSent = key;
    } catch (_) {}
  }

  /// يُستدعى بعد فتح التطبيق (بدون انتظار)
  static Future<void> init() async {
    if (_started || kIsWeb || !(Platform.isAndroid || Platform.isIOS)) return;
    _started = true;
    WidgetsBinding.instance.addObserver(_Life());
    await sync();
  }

  static void _lifecycle(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _retry?.cancel();
    if (state != AppLifecycleState.resumed) return;
    _fails = 0;
    if (_busy) return; // التجهيز شغّال الآن (مثل نافذة الإذن)
    // رجع قبل نصف دقيقة وهو مربوط (نافذة الإذن أو مركز الإشعارات): لا داعي لطلب ثاني
    if (_linked == _link && DateTime.now().difference(_linkedAt) < const Duration(seconds: 30)) return;
    sync();
  }

  /// يجهّز الإشعارات ويربط الجوال بالحساب. كل خطوة تفشل تُعاد: بعد ثوانٍ والتطبيق مفتوح، ومع كل رجوع له
  static Future<void> sync() async {
    if (!_started) return;
    if (_busy) {
      _again = true;
      return;
    }
    _busy = true;
    _retry?.cancel();
    var ok = false;
    do {
      _again = false;
      try {
        ok = await _setup() && await _register();
      } catch (e) {
        ok = false;
        debugPrint('push: $e');
      }
    } while (_again);
    _busy = false;
    if (ok) {
      _fails = 0;
      await _syncCart();
      await _syncFavorites();
    } else if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.paused) {
      _retry = Timer(retryAfter(_fails++), sync);
    }
  }

  /// يرجع true إذا جهز رمز الجهاز أو لا داعي له (الإشعارات غير مفعّلة أو رفضها العميل: نفحصها مع الرجوع القادم)
  static Future<bool> _setup() async {
    if (_token != null) return true;
    if (Firebase.apps.isEmpty) {
      final options = await _options();
      if (options == null) return true; // الإشعارات غير مفعّلة في المتجر
      await Firebase.initializeApp(options: options);
    }
    final fm = FirebaseMessaging.instance;

    // السؤال مرة وحدة مع كل فتح، وبعدها نقرأ الحالة فقط (قد يشغّلها العميل من إعدادات الجوال)
    final perm = _asked
        ? await fm.getNotificationSettings()
        : await fm.requestPermission(alert: true, badge: true, sound: true);
    _asked = true;
    if (perm.authorizationStatus == AuthorizationStatus.denied) return true;

    if (!_listening) {
      // الآيفون: النظام يعرض الإشعار حتى لو التطبيق مفتوح. أندرويد: نعرض شريطاً داخل التطبيق
      await fm.setForegroundNotificationPresentationOptions(alert: true, badge: true, sound: true);
      final initial = await fm.getInitialMessage();
      _listening = true;
      FirebaseMessaging.onMessage.listen(_foreground);
      FirebaseMessaging.onMessageOpenedApp.listen(_opened);
      if (initial != null) {
        // فُتح التطبيق بالضغط على إشعار وهو مغلق: ننتظر حتى تجهز الشاشة الأولى
        WidgetsBinding.instance.addPostFrameCallback((_) => _opened(initial));
      }
      // رمز FCM الكلاسيكي: هو ما تقبله واجهة الإرسال HTTP v1 في المتجر (حقل token)
      // ignore: deprecated_member_use
      fm.onTokenRefresh.listen((t) {
        _token = t;
        sync();
      });
    }
    if (Platform.isIOS) {
      // رمز APNs يحتاج لحظات بعد الإذن (ولا يتوفر بدون حساب Apple Developer)
      for (var i = 0; i < 5 && await fm.getAPNSToken() == null; i++) {
        await Future<void>.delayed(const Duration(seconds: 2));
      }
    }
    // ignore: deprecated_member_use
    final t = await fm.getToken().timeout(const Duration(seconds: 30));
    _token ??= t;
    return _token != null;
  }

  /// بعد تسجيل الدخول أو الخروج: يربط الجهاز بالحساب الجديد
  static void customerChanged(int? id) {
    if (id == _customerId) return;
    _customerId = id;
    sync();
    Inbox.instance.customerChanged();
  }

  static String get _link => '$_token|$_customerId';

  @visibleForTesting
  static void startForTest(String token, {int? customer}) {
    stopForTest();
    _started = true;
    _token = token;
    _customerId = customer;
  }

  @visibleForTesting
  static void stopForTest() {
    _retry?.cancel();
    _started = false;
    _token = _linked = _customerId = null;
    _fails = 0;
  }

  @visibleForTesting
  static void lifecycleForTest(AppLifecycleState state) => _lifecycle(state);

  /// إعدادات Firebase من المتجر (ونحتفظ بآخر نسخة لو تعذّر الاتصال)
  static Future<FirebaseOptions?> _options() async {
    final prefs = await SharedPreferences.getInstance();
    Map<String, dynamic>? cfg;
    try {
      final r = await Api.instance.get('app/config');
      final push = r['push'] is Map ? Map<String, dynamic>.from(r['push'] as Map) : null;
      if (push == null || push['enabled'] != true || push[_platform] is! Map) {
        await prefs.remove(_prefsKey);
        return null;
      }
      cfg = Map<String, dynamic>.from(push[_platform] as Map);
      await prefs.setString(_prefsKey, Uri(queryParameters: cfg.map((k, v) => MapEntry(k, '$v'))).query);
    } on ApiException {
      final saved = prefs.getString(_prefsKey);
      if (saved == null) rethrow; // أول فتح بدون إنترنت: نعيد المحاولة
      cfg = Uri.splitQueryString(saved);
    }
    final o = cfg;
    if (toS(o['appId']).isEmpty || toS(o['apiKey']).isEmpty) return null;
    return FirebaseOptions(
      apiKey: toS(o['apiKey']),
      appId: toS(o['appId']),
      messagingSenderId: toS(o['messagingSenderId']),
      projectId: toS(o['projectId']),
      storageBucket: toS(o['storageBucket']).isEmpty ? null : toS(o['storageBucket']),
      iosBundleId: toS(o['iosBundleId']).isEmpty ? null : toS(o['iosBundleId']),
    );
  }

  /// آخر رمز سُجّل، في الملفات المؤقتة لأنها لا تدخل النسخ الاحتياطي: استعادة النسخة على جوال ثانٍ
  /// لا تسحب إشعارات الجوال الأول
  static Future<File?> _tokenFile() async {
    try {
      return File('${(await getTemporaryDirectory()).path}/push_token');
    } catch (_) {
      return null;
    }
  }

  /// يرجع true إذا وصل الربط للمتجر
  static Future<bool> _register() async {
    final t = _token;
    if (t == null || t.isEmpty) return true;
    final link = _link, customer = _customerId;
    var ok = false;
    try {
      // الرمز يتغيّر أحياناً: المتجر ينقل سجل الجهاز من الرمز السابق
      final file = await _tokenFile();
      final old = file != null && file.existsSync() ? file.readAsStringSync().trim() : '';
      final r = await Api.instance.post('app/devices', {
        'token': t,
        'platform': _platform,
        'app_version': version,
        if (old.length >= 20 && old != t) 'old': old,
      });
      ok = true;
      _linkedAt = DateTime.now();
      if (r.containsKey('customer') && link == _link && r['customer'] != customer) onMismatch?.call();
      if (old != t) file?.writeAsStringSync(t);
    } catch (e) {
      debugPrint('push register: $e');
    }
    if (!ok || link != _linked) await Inbox.instance.load();
    if (ok) _linked = link;
    return ok;
  }

  static void _foreground(RemoteMessage m) {
    Inbox.instance.load(); // عدد الجرس
    if (Platform.isIOS) return; // يعرضه النظام
    final n = m.notification;
    if (n == null) return;
    final overlay = navigatorKey.currentState?.overlay;
    if (overlay == null) return;
    PushBanner.show(
      overlay,
      title: n.title ?? '',
      body: n.body ?? '',
      image: n.android?.imageUrl,
      onTap: () => _opened(m),
    );
  }

  /// ضغط على إشعار الجوال: يصير مقروءاً في صفحة الإشعارات ويفتح رابطه
  static void _opened(RemoteMessage m) {
    Inbox.instance.read(toS(m.data['inbox']));
    _open(m.data['link']);
  }

  static void _open(dynamic link) {
    final l = toS(link).trim();
    if (l.isEmpty) return;
    final ctx = navigatorKey.currentState?.overlay?.context;
    if (ctx != null) openLink(ctx, l);
  }
}

class _Life with WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => Push._lifecycle(state);
}
