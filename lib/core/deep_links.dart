import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';

import 'links.dart';
import 'push.dart';

/// روابط الموقع التي تُفتح في التطبيق (مثل رابط منتج شاركه صديق على واتساب): /p /c /b
class DeepLinks {
  DeepLinks._();
  static bool _started = false;

  static void init() {
    if (_started || kIsWeb) return;
    _started = true;
    try {
      // يشمل الرابط الذي فُتح به التطبيق وهو مغلق، والروابط اللاحقة وهو مفتوح
      AppLinks().uriLinkStream.listen((uri) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final ctx = Push.navigatorKey.currentState?.overlay?.context;
          if (ctx != null) openLink(ctx, uri.toString());
        });
      }, onError: (_) {});
    } catch (_) {}
  }
}
