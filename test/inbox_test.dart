import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:topad/core/api.dart';
import 'package:topad/core/auth.dart';
import 'package:topad/core/cart.dart';
import 'package:topad/core/i18n.dart';
import 'package:topad/core/inbox.dart';
import 'package:topad/core/library.dart';
import 'package:topad/core/theme.dart';
import 'package:topad/screens/home_screen.dart';
import 'package:topad/screens/notifications_screen.dart';

/// متجر وهمي: يحفظ الإشعارات ويجعلها مقروءة مثل المتجر
class _Store {
  List<Map<String, dynamic>> items = [];
  final calls = <String>[];
  bool down = false;
  Completer<void>? hold;

  Future<String> answer(String path, Map<String, dynamic> body) async {
    if (path.contains('/app/inbox')) {
      final before = jsonEncode({'items': items});
      calls.add('${path.split('/api/').last} ${jsonEncode(body)}');
      if (path.endsWith('/read')) {
        for (final i in items) {
          if (body['all'] == true || (body['ids'] as List? ?? []).contains(i['id'])) i['read'] = true;
        }
        return jsonEncode({'items': items});
      }
      await hold?.future;
      return before;
    }
    if (path.endsWith('/home')) {
      return jsonEncode({
        'hero': {'enabled': false},
        'sections': <Object>[],
      });
    }
    if (path.endsWith('/brands')) return jsonEncode({'brands': <Object>[]});
    return '{}';
  }
}

final _store = _Store();

class _Http extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _Client();
}

class _Client implements HttpClient {
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    if (_store.down) throw const SocketException('down');
    return _Request(url.path);
  }

  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _Request implements HttpClientRequest {
  _Request(this.path);
  final String path;
  final _body = <int>[];
  @override
  final HttpHeaders headers = _Headers();
  @override
  Future<void> addStream(Stream<List<int>> stream) async {
    await for (final b in stream) {
      _body.addAll(b);
    }
  }

  @override
  Future<HttpClientResponse> close() async {
    final b = _body.isEmpty ? <String, dynamic>{} : jsonDecode(utf8.decode(_body)) as Map<String, dynamic>;
    return _Response(await _store.answer(path, b));
  }

  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _Headers implements HttpHeaders {
  @override
  void forEach(void Function(String name, List<String> values) action) => action('content-type', ['application/json']);
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _Response extends Stream<List<int>> implements HttpClientResponse {
  _Response(this.body);
  final String body;
  @override
  int get statusCode => 200;
  @override
  String get reasonPhrase => 'OK';
  @override
  bool get isRedirect => false;
  @override
  List<RedirectInfo> get redirects => const [];
  @override
  HttpHeaders get headers => _Headers();
  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int>)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => Stream.value(utf8.encode(body)).listen(onData, onError: onError, onDone: onDone, cancelOnError: cancelOnError);
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

Map<String, dynamic> _n(String id, String kind, String title, Duration ago, {bool read = false, String? link}) => {
  'id': id,
  'kind': kind,
  'title': title,
  'body': 'نص الإشعار الطويل الذي يوضح للعميل كل التفاصيل المهمة عن طلبه وعن المنتج في المتجر. ' * 3,
  'link': link,
  'at': DateTime.now().subtract(ago).toUtc().toIso8601String(),
  'read': read,
};

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 5; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
    await t.pump(const Duration(milliseconds: 120));
  }
}

Future<void> _open(WidgetTester t, Widget home, {Size size = const Size(393, 852), double text = 1}) async {
  t.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => Cart()),
        ChangeNotifierProvider(create: (_) => Auth()),
        ChangeNotifierProvider(create: (_) => Library()),
      ],
      child: MaterialApp(
        theme: buildTheme(),
        builder: (context, app) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(text)),
          child: Directionality(textDirection: L.en ? TextDirection.ltr : TextDirection.rtl, child: app!),
        ),
        home: home,
      ),
    ),
  );
  await _settle(t);
}

Finder get _bell => find.byType(InboxBell);
Finder _badge(String n) => find.descendant(of: _bell, matching: find.text(n));

void main() {
  final old = HttpOverrides.current;
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final font = FontLoader('Cairo');
    for (final f in Directory(
      'assets/fonts',
    ).listSync().whereType<File>().where((f) => f.path.contains('Cairo-') && f.path.endsWith('.ttf'))) {
      font.addFont(f.readAsBytes().then((b) => ByteData.sublistView(b)));
    }
    await font.load();
    HttpOverrides.global = _Http();
    await Api.instance.init();
  });
  tearDownAll(() => HttpOverrides.global = old);
  setUp(() {
    HttpOverrides.global = _Http();
    SharedPreferences.setMockInitialValues({});
    Inbox.instance.reset();
    _store
      ..down = false
      ..hold = null
      ..calls.clear()
      ..items = [
        _n('i3', 'order', 'تم الشحن', Duration.zero),
        _n('i2', 'price', 'نزل السعر', const Duration(days: 1)),
        _n('n1', 'offer', 'عرض السنة', const Duration(days: 9)),
        _n('i1', 'review', 'قيّم طلبك', const Duration(days: 10), read: true),
      ];
  });
  tearDown(() {
    L.en = false;
    AppColors.dark = false;
  });

  testWidgets('الجرس يسار الترحيب بعدد غير المقروء، ويفتح الصفحة', (t) async {
    await t.runAsync(Inbox.instance.load);
    await _open(t, const HomeScreen());
    expect(t.getSize(_bell), const Size(44, 44));
    expect(t.getTopLeft(_bell).dx, 14);
    expect(t.getRect(_bell).overlaps(t.getRect(find.text('أهلاً بك في ملك المستقبل 👋'))), isFalse);
    expect(_badge('3'), findsOneWidget);
    await t.tap(_bell);
    await t.pumpAndSettle();
    await _settle(t);
    expect(find.byType(NotificationsScreen), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
  });

  testWidgets('التبويبات تصفّي، والضغط يجعله مقروءاً ويعرض النص كاملاً إذا بدون رابط', (t) async {
    await _open(t, const NotificationsScreen());
    for (final s in ['اليوم', 'أمس', 'أقدم', 'تم الشحن', 'نزل السعر', 'عرض السنة', 'قيّم طلبك', 'الآن']) {
      expect(find.text(s), findsOneWidget, reason: s);
    }
    await t.tap(find.text('طلباتي'));
    await t.pump();
    expect(find.text('تم الشحن'), findsOneWidget);
    expect(find.text('قيّم طلبك'), findsOneWidget);
    expect(find.text('نزل السعر'), findsNothing);

    final h = t.getSize(find.byKey(const ValueKey('i3'))).height;
    await t.tap(find.text('تم الشحن'));
    await _settle(t);
    expect(Inbox.instance.unread, 2);
    expect(_store.calls.last, 'app/inbox/read {"ids":["i3"]}');
    expect(t.getSize(find.byKey(const ValueKey('i3'))).height, greaterThan(h));

    await t.tap(find.text('الكل'));
    await t.pump();
    await t.tap(find.text('قراءة الكل'));
    await t.pump();
    expect(find.text('قراءة الكل'), findsNothing);
    await _settle(t);
    expect(_store.items.every((i) => i['read'] == true), isTrue);
    expect(t.takeException(), isNull);
  });

  testWidgets('رد قديم لا يرجّع إشعاراً انقرأ بعده، والخروج يفرّغ القائمة فوراً', (t) async {
    await t.runAsync(Inbox.instance.load);
    _store.hold = Completer();
    late Future<void> slow;
    await t.runAsync(() async {
      slow = Inbox.instance.load();
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });
    await t.runAsync(() => Inbox.instance.read('i3'));
    expect(Inbox.instance.unread, 2);
    _store.hold!.complete();
    await t.runAsync(() => slow);
    expect(Inbox.instance.unread, 2);
    _store.hold = null;
    _store.items = [];
    await t.runAsync(() async {
      Inbox.instance.customerChanged();
      expect(Inbox.instance.items, isEmpty);
      await Future<void>.delayed(const Duration(milliseconds: 30));
    });
    expect(Inbox.instance.loaded, isTrue);
  });

  testWidgets('قراءة بدون إنترنت تصل للمتجر مع أول تحديث، والخروج بدون إنترنت يمسح الجلسة', (t) async {
    await t.runAsync(() async {
      await Inbox.instance.load();
      _store.down = true;
      await Inbox.instance.read('i3');
      expect(Inbox.instance.unread, 2);
      _store.down = false;
      await Inbox.instance.load();
      expect(_store.items.first['read'], isTrue);
      expect(Inbox.instance.unread, 2);

      await Api.instance.saveCookieForTest('session', 'abc');
      _store.down = true;
      await Auth().logout();
      expect(await Api.instance.cookieForTest('session'), isNull);
    });
  });

  testWidgets('فارغة، وبدون إنترنت مع إعادة المحاولة', (t) async {
    _store.down = true;
    await _open(t, const NotificationsScreen());
    expect(find.text('تعذّر تحميل الإشعارات'), findsOneWidget);
    _store
      ..down = false
      ..items = [];
    await t.tap(find.text('إعادة المحاولة'));
    await _settle(t);
    expect(find.text('ما عندك إشعارات'), findsOneWidget);
    expect(find.text('طلباتي'), findsNothing);
  });

  testWidgets('كل المقاسات: صغير وبالعرض وآيباد وخط مكبّر وليلي وإنجليزي', (t) async {
    for (final (size, text, dark, en) in [
      (const Size(320, 568), 1.0, false, false),
      (const Size(320, 568), 2.0, true, false),
      (const Size(852, 393), 1.0, true, false),
      (const Size(820, 1180), 1.5, false, false),
      (const Size(393, 852), 3.0, false, true),
    ]) {
      AppColors.dark = dark;
      L.en = en;
      await _open(t, const NotificationsScreen(), size: size, text: text);
      expect(t.takeException(), isNull, reason: '$size $text');
      await t.pumpWidget(const SizedBox());
      await _open(t, const HomeScreen(), size: size, text: text);
      expect(t.takeException(), isNull, reason: 'home $size $text');
      final b = t.getRect(_bell);
      expect(en ? size.width - b.right : b.left, 14);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 2));
    }
  });

  test('الوقت: قبل دقيقة ودقيقتين و3 دقائق و11 دقيقة، وأمس بالساعة، والأقدم بالتاريخ', () {
    final now = DateTime(2026, 12, 29, 15, 30);
    String at(Duration d) => inboxTime(now.subtract(d), now);
    expect(at(const Duration(seconds: 20)), 'الآن');
    expect(at(const Duration(minutes: 1)), 'قبل دقيقة');
    expect(at(const Duration(minutes: 2)), 'قبل دقيقتين');
    expect(at(const Duration(minutes: 3)), 'قبل 3 دقائق');
    expect(at(const Duration(minutes: 11)), 'قبل 11 دقيقة');
    expect(at(const Duration(minutes: 90)), 'قبل ساعة');
    expect(at(const Duration(hours: 12)), 'قبل 12 ساعة');
    expect(inboxTime(DateTime(2026, 12, 28, 18, 5), now), '6:05 م');
    expect(inboxTime(DateTime(2026, 12, 28, 0, 5), now), '12:05 ص');
    expect(inboxTime(DateTime(2026, 12, 25, 9), now), '25 ديسمبر');
    expect(inboxTime(now.add(const Duration(minutes: 3)), now), 'الآن');
  });
}
