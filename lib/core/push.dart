import 'dart:async';
import 'dart:io' show File, Platform;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../widgets/push_banner.dart';
import 'api.dart';
import 'cart.dart';
import 'inbox.dart';
import 'library.dart';
import 'links.dart';
import 'models.dart';

/// إشعارات التطبيق (العروض وتحديثات الطلبات) عبر Firebase:
/// إعدادات Firebase تأتي من المتجر (لوحة التحكم ← إشعارات التطبيق)، فلا يلزم إعادة بناء التطبيق لتغييرها.
/// - يطلب إذن الإشعارات، ويسجّل الجهاز في المتجر (ويربطه بحساب العميل عند الدخول)
/// - الضغط على الإشعار يفتح الرابط داخل التطبيق (منتج، قسم، علامة، العروض، طلباتي)
/// - إذا وصل الإشعار والتطبيق مفتوح: يظهر شريط أعلى الشاشة
class Push {
  Push._();

  static final navigatorKey = GlobalKey<NavigatorState>();
  static const version = '1.0.28';
  static const _prefsKey = 'push_config';

  static bool _started = false;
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
    try {
      final options = await _options();
      if (options == null) return; // الإشعارات غير مفعّلة في المتجر
      if (Firebase.apps.isEmpty) await Firebase.initializeApp(options: options);
      final fm = FirebaseMessaging.instance;

      final perm = await fm.requestPermission(alert: true, badge: true, sound: true);
      if (perm.authorizationStatus == AuthorizationStatus.denied) return;

      // الآيفون: النظام يعرض الإشعار حتى لو التطبيق مفتوح. أندرويد: نعرض شريطاً داخل التطبيق
      await fm.setForegroundNotificationPresentationOptions(alert: true, badge: true, sound: true);
      FirebaseMessaging.onMessage.listen(_foreground);
      FirebaseMessaging.onMessageOpenedApp.listen(_opened);
      final initial = await fm.getInitialMessage();
      if (initial != null) {
        // فُتح التطبيق بالضغط على إشعار وهو مغلق: ننتظر حتى تجهز الشاشة الأولى
        WidgetsBinding.instance.addPostFrameCallback((_) => _opened(initial));
      }

      // رمز FCM الكلاسيكي: هو ما تقبله واجهة الإرسال HTTP v1 في المتجر (حقل token)
      // ignore: deprecated_member_use
      fm.onTokenRefresh.listen((t) {
        _token = t;
        _register();
      });
      if (Platform.isIOS) {
        // رمز APNs يحتاج لحظات بعد الإذن (ولا يتوفر بدون حساب Apple Developer)
        for (var i = 0; i < 5 && await fm.getAPNSToken() == null; i++) {
          await Future<void>.delayed(const Duration(seconds: 2));
        }
      }
      // ignore: deprecated_member_use
      _token = await fm.getToken();
      await _register();
      await _syncCart();
      await _syncFavorites();
    } catch (e) {
      debugPrint('push: $e');
    }
  }

  /// بعد تسجيل الدخول أو الخروج: يربط الجهاز بالحساب الجديد
  static void customerChanged(int? id) {
    if (id == _customerId) return;
    _customerId = id;
    if (_token != null) _register();
    Inbox.instance.customerChanged();
  }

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
      if (saved == null) return null;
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

  static Future<void> _register() async {
    final t = _token;
    if (t == null || t.isEmpty) return;
    try {
      // الرمز يتغيّر أحياناً: المتجر ينقل سجل الجهاز من الرمز السابق
      final file = await _tokenFile();
      final old = file != null && file.existsSync() ? file.readAsStringSync().trim() : '';
      await Api.instance.post('app/devices', {
        'token': t,
        'platform': _platform,
        'app_version': version,
        if (old.length >= 20 && old != t) 'old': old,
      });
      if (old != t) file?.writeAsStringSync(t);
    } catch (e) {
      debugPrint('push register: $e');
    }
    await Inbox.instance.load();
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
