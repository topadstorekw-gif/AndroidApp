import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:topad/core/api.dart';
import 'package:topad/core/auth.dart';
import 'package:topad/core/i18n.dart';
import 'package:topad/core/push.dart';
import 'package:topad/widgets/common.dart';

/// متجر وهمي: يعرف العميل من «الجلسة»، ويسجّل طلبات ربط الجهاز
class _Store {
  int? session;
  int status = 200;
  bool down = false, signedOut = false;
  Completer<void>? hold;
  final links = <int?>[];
  int me = 0;

  Map<String, dynamic>? get _customer =>
      session == null ? null : {'id': session, 'name': 'محمد العلي', 'email': 'name@example.com', 'phone': '50000000'};

  Future<String> answer(String path, Map<String, dynamic> body) async {
    if (path.endsWith('/account/me')) {
      me++;
      final r = {'customer': _customer, if (signedOut) 'signed_out': true};
      await hold?.future;
      return jsonEncode(r);
    }
    if (path.endsWith('/account/login')) return jsonEncode({'customer': _customer, 'message': ''});
    if (path.endsWith('/account/logout')) session = null;
    if (path.endsWith('/app/devices')) {
      if (status == 200) links.add(session);
      return jsonEncode({'ok': true, 'customer': session});
    }
    return '{"items":[]}';
  }
}

var _store = _Store();
final _token = 't' * 30;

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
    return _Response(await _store.answer(path, b), _store.status);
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
  _Response(this.body, this.statusCode);
  final String body;
  @override
  final int statusCode;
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

Future<void> _wait([int ms = 60]) => Future<void>.delayed(Duration(milliseconds: ms));

void main() {
  late Auth auth;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    HttpOverrides.global = _Http();
    await Api.instance.init();
    await Api.instance.saveCookieForTest('XSRF-TOKEN', 'x');
  });

  setUp(() async {
    HttpOverrides.global = _Http();
    _store = _Store();
    retryDelays = const [Duration(milliseconds: 40)];
    auth = Auth()..watch();
    auth.addListener(() => Push.customerChanged(auth.customer?.id));
    Push.onMismatch = auth.refresh;
    await Api.instance.saveCookieForTest('XSRF-TOKEN', 'x');
  });

  tearDown(() {
    auth.dispose();
    Push.stopForTest();
    Push.onMismatch = null;
  });

  void resume() {
    auth.didChangeAppLifecycleState(AppLifecycleState.resumed);
    Push.lifecycleForTest(AppLifecycleState.resumed);
  }

  test('الدخول والخروج يربطان الجوال ويفكّانه', () async {
    Push.startForTest(_token);
    _store.session = 7;
    await auth.login(email: 'name@example.com', password: 'x');
    await _wait();
    expect(_store.links, [7]);
    await auth.logout();
    await _wait();
    expect(_store.links, [7, null]);
  });

  test('الربط الفاشل يُعاد وحده بدون خروج ودخول', () async {
    Push.startForTest(_token);
    _store.session = 7;
    await auth.login(email: 'name@example.com', password: 'x');
    _store.down = true;
    await _wait(10);
    Push.stopForTest();
    Push.startForTest(_token, customer: 7);
    await Push.sync();
    final before = _store.links.length;
    _store.down = false;
    await _wait(150);
    expect(_store.links.length, before + 1);
    expect(_store.links.last, 7);
    await _wait(120);
    expect(_store.links.length, before + 1, reason: 'بعد النجاح تقف الإعادة');
  });

  test('الرجوع للتطبيق يعيد المحاولة فوراً، ولا يكرر الطلب إذا كان مربوطاً الآن', () async {
    retryDelays = const [Duration(minutes: 5)];
    Push.startForTest(_token, customer: 7);
    _store
      ..session = 7
      ..status = 500;
    await Push.sync();
    expect(_store.links, isEmpty);
    _store.status = 200;
    resume();
    await _wait();
    expect(_store.links, [7]);
    Push.lifecycleForTest(AppLifecycleState.resumed);
    await _wait();
    expect(_store.links, [7]);
  });

  test('المتجر يرى الجوال ضيفاً والتطبيق يعرضه داخلاً: تتأكد حالة الدخول', () async {
    Push.startForTest(_token);
    _store.session = 7;
    await auth.login(email: 'name@example.com', password: 'x');
    await _wait();
    _store.session = null;
    await Push.sync();
    await _wait();
    expect(auth.loggedIn, isFalse);
  });

  test('خطأ في الخادم أو انقطاع النت لا يظهر كأنه خروج', () async {
    _store.session = 7;
    await auth.refresh();
    expect(auth.customer?.id, 7);
    for (final s in [500, 503, 429]) {
      _store.status = s;
      await auth.refresh();
      expect(auth.customer?.id, 7, reason: '$s');
    }
    _store
      ..status = 200
      ..down = true;
    await auth.refresh();
    expect(auth.customer?.id, 7);
    _store
      ..down = false
      ..status = 401;
    await auth.refresh();
    expect(auth.loggedIn, isFalse);
  });

  test('أول فتح بدون إنترنت: الدخول يرجع وحده', () async {
    _store
      ..session = 7
      ..down = true;
    await auth.refresh();
    expect(auth.ready, isTrue);
    expect(auth.loggedIn, isFalse);
    _store.down = false;
    await _wait(150);
    expect(auth.customer?.id, 7);
  });

  test('خروج أثناء فحص الدخول: الرد القديم لا يرجّعه داخلاً', () async {
    _store.session = 7;
    await auth.refresh();
    _store.hold = Completer();
    final r = auth.refresh();
    await _wait(20);
    await auth.logout();
    _store.hold!.complete();
    await r;
    await _wait(20);
    expect(auth.loggedIn, isFalse);
  });

  test('الخروج بدون إنترنت يمسح الجلسة ويبقى تعريف الجوال', () async {
    await Api.instance.saveCookieForTest('laravel_session', 's');
    await Api.instance.saveCookieForTest('mj_app', 'phone');
    _store.down = true;
    await auth.logout();
    expect(await Api.instance.cookieForTest('laravel_session'), isNull);
    expect(await Api.instance.cookieForTest('mj_app'), 'phone');
  });

  test('نفس الحالة لا تعيد بناء الصفحات، والرجوع السريع لا يكرر الفحص', () async {
    _store.session = 7;
    await auth.refresh();
    var n = 0;
    auth.addListener(() => n++);
    await auth.refresh();
    expect(n, 0);
    final me = _store.me;
    resume();
    await _wait();
    expect(_store.me, me);
  });

  test('الخروج التلقائي يعرض السبب مرة واحدة', () async {
    var told = 0;
    auth.onSignedOut = () => told++;
    _store.session = 7;
    await auth.refresh();
    _store
      ..session = null
      ..signedOut = true;
    await auth.refresh();
    expect(auth.loggedIn, isFalse);
    expect(told, 1);
    _store.signedOut = false;
    await auth.refresh();
    expect(told, 1);
  });

  for (final (w, h, en, scale) in [
    (320.0, 568.0, false, 1.6),
    (390.0, 844.0, true, 1.0),
    (844.0, 390.0, false, 1.0),
    (1024.0, 1366.0, false, 1.0),
  ]) {
    testWidgets('رسالة الخروج ${w.toInt()}×${h.toInt()}', (t) async {
      L.en = en;
      addTearDown(() => L.en = false);
      t.view
        ..physicalSize = Size(w, h)
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(size: Size(w, h), textScaler: TextScaler.linear(scale)),
            child: Builder(
              builder: (c) => Scaffold(
                body: TextButton(onPressed: () => showSignedOut(c), child: const Text('x')),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('x'));
      await t.pumpAndSettle();
      expect(find.text(tr('تم تسجيل خروجك من هذا الجوال')), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.tap(find.text(tr('حسناً')));
      await t.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
    });
  }
}
