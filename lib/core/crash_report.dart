import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';

import 'api.dart';
import 'push.dart';

/// تقارير أعطال التطبيق ← لوحة التحكم ← التطبيق ← «أعطال التطبيق» (POST /api/app/errors).
/// بدون Firebase Crashlytics: الخطأ يُرسل للمتجر مباشرة، والمتجر يجمع المتكرر في سطر واحد بعدد المرات.
/// لا يُرسل في وضع التطوير، ولا أخطاء الشبكة/تحميل الصور، وكل خطأ مرة واحدة في الجلسة، وحتى 10 في الجلسة.
class CrashReport {
  CrashReport._();

  static final _sent = <String>{};
  static bool _busy = false;

  static void init() {
    if (kDebugMode || kIsWeb) return;
    final prev = FlutterError.onError;
    FlutterError.onError = (details) {
      prev?.call(details);
      report(details.exception, details.stack, fatal: false, context: details.context?.toString());
    };
    PlatformDispatcher.instance.onError = (error, stack) {
      report(error, stack, fatal: true);
      return true;
    };
  }

  static bool _ignored(String m) {
    final s = m.toLowerCase();
    const skip = [
      'socketexception',
      'handshakeexception',
      'httpexception',
      'clientexception',
      'connection closed',
      'connection reset',
      'failed host lookup',
      'timeoutexception',
      'networkimageloadexception',
      'invalid image data',
      'image codec',
      'apiexception',
    ];
    return skip.any(s.contains);
  }

  static Future<void> report(Object error, StackTrace? stack, {bool fatal = false, String? context}) async {
    if (kDebugMode || kIsWeb || _busy || _sent.length >= 10) return;
    _busy = true;
    try {
      final msg = '${error.runtimeType}: $error';
      if (_ignored(msg)) return;
      final st = (stack ?? StackTrace.empty)
          .toString()
          .split('\n')
          .where((l) => l.trim().isNotEmpty)
          .take(40)
          .join('\n');
      final key = '$msg|${st.split('\n').take(3).join('|')}';
      if (!_sent.add(key)) return;
      final os = Platform.operatingSystemVersion;
      var text = context != null && context.isNotEmpty ? '$msg\n($context)' : msg;
      if (text.length > 1900) text = text.substring(0, 1900);
      await Api.instance.post('app/errors', {
        'platform': Platform.isIOS ? 'ios' : 'android',
        'version': Push.version,
        'os': os.length > 30 ? os.substring(0, 30) : os,
        'message': text,
        'stack': st.length > 19000 ? st.substring(0, 19000) : st,
        'fatal': fatal,
      });
    } catch (_) {
      // التقرير نفسه لا يسبب عطلاً
    } finally {
      _busy = false;
    }
  }
}
