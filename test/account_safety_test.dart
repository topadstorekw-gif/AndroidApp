import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_secure_storage/test/test_flutter_secure_storage_platform.dart';
// ignore: depend_on_referenced_packages
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:local_auth_platform_interface/local_auth_platform_interface.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:topad/core/api.dart';
import 'package:topad/core/auth.dart';
import 'package:topad/core/biometric.dart';
import 'package:topad/core/local_store.dart';
import 'package:topad/core/store_settings.dart';
import 'package:topad/core/theme.dart';
import 'package:topad/screens/auth_screen.dart';
import 'package:topad/screens/profile_screen.dart';
import 'package:topad/widgets/account_designs.dart';
import 'package:topad/widgets/auth_designs.dart';
import 'package:topad/widgets/forms.dart';
import 'package:topad/widgets/whatsapp_login.dart';

/// أمان الحساب: بيانات العميل على الجوال، انتهاء الجلسة، الشبكة البطيئة، والأزرار وقت الانتظار

final _sent = <(String, String)>[];
final _holds = <String, Completer<void>>{}; // مسار ينتظر حتى نكمله
final _down = <String>{}; // مسار ينقطع عنده النت
(int, Object?) Function(String path)? _answer;
Map<String, dynamic>? _me;

Map<String, dynamic> _customer(int id, {String phone = '50000000'}) => {
  'id': id,
  'name': 'محمد العلي',
  'email': 'c$id@example.com',
  'phone_country': 'KW',
  'phone': phone,
};

(int, Object?) _reply(String p) {
  final own = _answer?.call(p);
  if (own != null && own.$1 != 0) return own;
  if (p.contains('settings/public')) return (200, {'login_whatsapp': true, 'reset_whatsapp': true});
  if (p.contains('account/')) return (200, {'customer': _me, 'message': 'تم'});
  return (200, {});
}

class _Http extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _Client();
}

class _Client implements HttpClient {
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async => _Request('$method ${url.path}');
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
  Future<void> addStream(Stream<List<int>> stream) => stream.forEach(_body.addAll);
  @override
  Future<HttpClientResponse> close() async {
    _sent.add((path, utf8.decode(_body)));
    if (_down.any(path.endsWith)) throw const SocketException('down');
    await _holds.entries.where((h) => path.endsWith(h.key)).firstOrNull?.value.future;
    final (code, body) = _reply(path);
    return _Response(code, jsonEncode(body));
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
  _Response(this.statusCode, this.body);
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

class _Face extends LocalAuthPlatform {
  @override
  Future<bool> authenticate({
    required String localizedReason,
    required Iterable<AuthMessages> authMessages,
    AuthenticationOptions options = const AuthenticationOptions(),
  }) async => true;
  @override
  Future<bool> deviceSupportsBiometrics() async => true;
  @override
  Future<bool> isDeviceSupported() async => true;
  @override
  Future<List<BiometricType>> getEnrolledBiometrics() async => [BiometricType.face];
}

/// خزنة ترفض الحفظ
class _NoVault extends TestFlutterSecureStoragePlatform {
  _NoVault() : super({});
  @override
  Future<void> write({required String key, required String value, required Map<String, String> options}) =>
      throw PlatformException(code: 'x');
}

class _Broken extends Auth {
  @override
  Customer? get customer => Customer.fromJson(_customer(5));
  @override
  Future<String> updateProfile({required String name, required String phoneCountry, required String phone}) =>
      Future.error(StateError('x'));
}

int _count(String path) => _sent.where((s) => s.$1.endsWith(path)).length;

Future<void> _wait(WidgetTester t, [int n = 4]) async {
  for (var i = 0; i < n; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
    await t.pump(const Duration(milliseconds: 120));
  }
}

bool? _result;
late Auth _auth;

Future<void> _page(WidgetTester t, Widget Function(BuildContext) open, {Size size = const Size(393, 852)}) async {
  t.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(t.view.reset);
  _result = null;
  await t.pumpWidget(
    ChangeNotifierProvider<Auth>.value(
      value: _auth,
      child: MaterialApp(
        key: UniqueKey(),
        theme: buildTheme(),
        builder: (_, app) => Directionality(textDirection: TextDirection.rtl, child: app!),
        home: Builder(builder: (c) => Scaffold(body: open(c))),
      ),
    ),
  );
  await t.tap(find.text('open'));
  await _wait(t, 5);
}

Future<void> _openAuth(WidgetTester t, int design, {bool register = false, bool bio = false}) async {
  AuthDesigns.style.value = design;
  if (bio) {
    FlutterSecureStorage.setMockInitialValues({
      'bio_login_v1': jsonEncode({'email': 'c5@example.com', 'phone': null, 'password': 'x'}),
    });
  }
  await _page(
    t,
    (c) => TextButton(
      onPressed: () async => _result = await openAuth(c, register: register),
      child: const Text('open'),
    ),
  );
}

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pump(const Duration(milliseconds: 50));
  await t.tap(f, warnIfMissed: false);
  await _wait(t);
}

Finder _field(String label) => find.descendant(
  of: find.ancestor(of: find.text(label), matching: find.byWidgetPredicate((w) => w is AppField || w is PhoneInput)),
  matching: find.byType(EditableText),
);

void main() {
  late HttpOverrides? old;
  Future<void>? ready;

  Future<void> begin() async {
    await (ready ??= Api.instance.init());
    await Api.instance.forgetSession();
    await Api.instance.saveCookieForTest('XSRF-TOKEN', 'x');
  }

  setUpAll(() async {
    final font = FontLoader('Cairo');
    for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      font.addFont(File('assets/fonts/Cairo-$w.ttf').readAsBytes().then(ByteData.sublistView));
    }
    await font.load();
  });
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    LocalAuthPlatform.instance = _Face();
    old = HttpOverrides.current;
    HttpOverrides.global = _Http();
    _sent.clear();
    _holds.clear();
    _down.clear();
    _answer = null;
    _me = _customer(5);
    _auth = Auth();
  });
  tearDown(() {
    _auth.dispose();
    HttpOverrides.global = old;
    AuthDesigns.style.value = 0;
    AccountDesigns.style.value = 0;
  });

  group('رسائل الخطأ', () {
    Future<String> message(int status, Object? body) async {
      _answer = (_) => (status, body);
      try {
        await Api.instance.post('account/forgot', {});
      } on ApiException catch (e) {
        return e.message;
      }
      return '';
    }

    test('الردود الإنجليزية الجاهزة تصير عربية، وكلام المتجر كما هو', () async {
      await begin();
      expect(await message(429, {'message': 'Too Many Attempts.'}), 'محاولات كثيرة، حاول بعد دقيقة');
      expect(await message(500, {'message': 'Server Error'}), 'حدث خطأ. حاول مرة أخرى.');
      expect(await message(502, '<html>'), 'حدث خطأ. حاول مرة أخرى.');
      expect(await message(404, {'message': 'العنوان غير موجود.'}), 'العنوان غير موجود.');
      const store = 'محاولات كثيرة. حاول مرة أخرى بعد 3 دقيقة.';
      expect(
        await message(429, {
          'error': {'message': store},
        }),
        store,
      );
      expect(
        await message(422, {
          'message': 'The email field is required.',
          'errors': {
            'email': ['x'],
          },
        }),
        'The email field is required.',
      );
    });

    test('419 ثم انقطاع النت: رسالة الاتصال وليس خطأ غريباً', () async {
      await begin();
      _answer = (_) => (419, {'message': 'CSRF token mismatch.'});
      _down.add('/csrf');
      await expectLater(
        Api.instance.post('account/login', {}),
        throwsA(isA<ApiException>().having((e) => e.status, 'status', null)),
      );
      _down.clear();
      _sent.clear();
      await expectLater(
        Api.instance.post('account/login', {}),
        throwsA(isA<ApiException>().having((e) => e.status, 'status', 419)),
      );
      expect(_count('/account/login'), 2, reason: 'إعادة واحدة فقط');
    });
  });

  group('بيانات العميل على الجوال', () {
    Future<List<String>> orders() async => (await LocalStore.orders()).map((o) => '${o['n']}').toList();
    Future<void> save() async {
      await LocalStore.addOrder({'number': '1'}, '/order?n=1&k=a');
      await LocalStore.addOrder({'number': '2'}, '/order?n=2&k=b', customer: 5);
      await LocalStore.saveAddress({'name': 'محمد', 'country': 'KW'});
    }

    test('الخروج يمسح بيانات الشحن وطلبات العميل، وطلبات الزائر تبقى', () async {
      await begin();
      await _auth.login(email: 'c5@example.com', password: 'x');
      await save();
      expect(await orders(), ['2', '1']);
      await _auth.logout();
      expect(await orders(), ['1']);
      expect(await LocalStore.address(), isEmpty);
    });

    test('حذف الحساب يمسحها', () async {
      await begin();
      await _auth.login(email: 'c5@example.com', password: 'x');
      await save();
      await _auth.deleteAccount('x');
      expect(await orders(), ['1']);
      expect(await LocalStore.address(), isEmpty);
    });

    test('انتهاء الجلسة ولو والتطبيق مقفل يمسحها، وانقطاع النت لا يمسح', () async {
      await begin();
      await _auth.login(email: 'c5@example.com', password: 'x');
      await save();
      for (final s in [500, 503, 429]) {
        _answer = (_) => (s, {});
        await _auth.refresh();
        await pumpEventQueue();
        expect(await orders(), ['2', '1'], reason: '$s');
      }
      _answer = null;
      _me = null;
      final next = Auth(); // فتح جديد للتطبيق
      await next.refresh();
      await pumpEventQueue();
      expect(await orders(), ['1']);
      expect(await LocalStore.address(), isEmpty);
      next.dispose();
    });

    test('عميل ثاني يدخل: بيانات الأول تروح. والزائر اللي يدخل بحسابه تبقى بياناته', () async {
      await begin();
      await LocalStore.addOrder({'number': '1'}, '/order?n=1&k=a');
      await LocalStore.saveAddress({'name': 'محمد'});
      await _auth.login(email: 'c5@example.com', password: 'x');
      await pumpEventQueue();
      expect(await LocalStore.address(), isNotEmpty);
      await save();
      _me = _customer(6);
      await _auth.login(email: 'c6@example.com', password: 'x');
      await pumpEventQueue();
      expect(await orders(), ['1']);
      expect(await LocalStore.address(), isEmpty);
    });
  });

  test('401 أثناء الاستعمال يؤكد الحالة مرة واحدة، و401 من الدخول لا', () async {
    await begin();
    _auth.watch();
    await _auth.login(email: 'c5@example.com', password: 'x');
    var told = 0;
    _auth.onSignedOut = () => told++;
    _answer = (p) => p.endsWith('/account/me')
        ? (200, {'customer': null, 'signed_out': true})
        : (
            401,
            {
              'error': {'message': 'يجب تسجيل الدخول.'},
            },
          );
    await expectLater(_auth.login(email: 'x@x.com', password: 'x'), throwsA(isA<ApiException>()));
    await pumpEventQueue();
    expect(_count('/account/me'), 0);
    expect(_auth.loggedIn, isTrue);
    await expectLater(Api.instance.get('account/orders'), throwsA(isA<ApiException>()));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(_auth.loggedIn, isFalse);
    expect(told, 1);
    await expectLater(Api.instance.get('account/orders'), throwsA(isA<ApiException>()));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(_count('/account/me'), 1);
  });

  test('الخروج والشبكة بطيئة: 5 ثوانٍ كحد أقصى، وانتظار ظاهر، والتكرار طلب واحد', () async {
    await begin();
    await _auth.login(email: 'c5@example.com', password: 'x');
    _holds['/account/logout'] = Completer<void>();
    final clock = Stopwatch()..start();
    final a = _auth.logout(), b = _auth.logout();
    expect(_auth.loggingOut, isTrue);
    expect(_auth.loggedIn, isTrue);
    await Future.wait([a, b]);
    expect(clock.elapsed, lessThan(const Duration(seconds: 7)));
    expect(clock.elapsed, greaterThan(const Duration(seconds: 4)));
    expect(_auth.loggingOut, isFalse);
    expect(_auth.loggedIn, isFalse);
    expect(await Api.instance.cookieForTest('XSRF-TOKEN'), isNull, reason: 'الجلسة انمسحت من الجوال');
    expect(_count('/account/logout'), 1);
  });

  group('البصمة المحفوظة', () {
    Future<Map<String, dynamic>> saved() async =>
        jsonDecode((await const FlutterSecureStorage().read(key: 'bio_login_v1'))!) as Map<String, dynamic>;

    test('تتحدث مع تغيير كلمة المرور والجوال لنفس الحساب فقط', () async {
      await begin();
      await _auth.login(email: 'c5@example.com', password: 'x');
      await Biometric.save(phone: '50000000', country: 'KW', password: 'old');
      await _auth.changePassword('old', 'new12345');
      expect((await saved())['password'], 'new12345');
      _me = _customer(5, phone: '512345678');
      await _auth.updateProfile(name: 'محمد', phoneCountry: 'SA', phone: '512345678');
      expect(await saved(), containsPair('phone', '512345678'));
      expect(await saved(), containsPair('country', 'SA'));
      expect(await saved(), containsPair('password', 'new12345'));

      await Biometric.save(email: 'other@example.com', password: 'keep');
      await _auth.changePassword('new12345', 'next12345');
      expect((await saved())['password'], 'keep');
    });
  });

  group('الأزرار وقت انتظار الرد', () {
    Future<void> prepare(WidgetTester t) => t.runAsync(() async {
      await begin();
      await StoreSettings.get(fresh: true);
    });
    Future<void> close(WidgetTester t) async {
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 5));
    }

    for (final d in AuthDesigns.styles) {
      testWidgets('الشكل $d: الدخول', (t) async {
        await prepare(t);
        await _openAuth(t, d, bio: true);
        if (d == 7) await _tap(t, find.text('الدخول بالبريد'));
        await t.enterText(find.byType(EditableText).first, 'c5@example.com');
        if (d == 4) await _tap(t, find.text('التالي'));
        await t.enterText(find.byType(EditableText).last, 'pass1234');
        final hold = _holds['/account/login'] = Completer<void>();
        final go = d == 0
            ? find.widgetWithText(BusyButton, 'تسجيل الدخول')
            : find.byWidgetPredicate((w) => w is AuthButton && w.label == 'تسجيل الدخول' && w.bg == AuthPal(d).go);
        await _tap(t, d == 6 ? go.last : go);
        expect(_count('/account/login'), 1);
        for (final label in [
          'حساب جديد',
          'افتح حساب جديد',
          'افتح حساب',
          'نسيت كلمة المرور؟',
          'بصمة الوجه',
          'الدخول ببصمة الوجه',
          'الدخول برقم الجوال',
        ]) {
          for (final f in [find.text(label), find.byTooltip(label)]) {
            if (f.evaluate().isEmpty) continue;
            await _tap(t, f.first);
          }
        }
        expect(find.text('إنشاء الحساب'), findsNothing, reason: 'النموذج ما تبدّل');
        expect(find.byType(BottomSheet), findsNothing, reason: 'نسيت كلمة المرور مقفل');
        expect(_count('/account/login'), 1);
        _holds.clear();
        hold.complete();
        await _wait(t, 6);
        if (find.text('ليس الآن').evaluate().isNotEmpty) await _tap(t, find.text('ليس الآن'));
        await _wait(t, 6);
        expect(_result, isTrue);
        expect(find.byType(AuthScreen), findsNothing);
        await close(t);
      });
    }

    testWidgets('حساب جديد: التبويب مقفل، ثم صفحة التفعيل، ثم الدخول بالبريد معبّأ', (t) async {
      await prepare(t);
      await _openAuth(t, 0, register: true);
      final f = find.byType(EditableText);
      for (final (i, v) in ['محمد العلي', 'New@Example.com', '50001234', 'pass1234', 'pass1234'].indexed) {
        await t.enterText(f.at(i), v);
      }
      await _tap(t, find.byType(Checkbox));
      final hold = _holds['/account/register'] = Completer<void>();
      _answer = (p) => p.endsWith('/account/register') ? (200, {'status': 'verify'}) : (0, null);
      await _tap(t, find.widgetWithText(BusyButton, 'إنشاء الحساب'));
      await _tap(t, find.text('تسجيل الدخول'));
      expect(find.byType(PhoneInput), findsOneWidget, reason: 'ما تبدّل النموذج');
      hold.complete();
      await _wait(t, 6);
      expect(find.text('خطوة أخيرة!'), findsOneWidget);
      await _tap(t, find.text('فعّلت حسابي، سجّل الدخول'));
      expect(find.text('new@example.com'), findsOneWidget);
      await close(t);
    });

    testWidgets('خزنة الجوال رفضت حفظ البصمة: الدخول يكمل', (t) async {
      await prepare(t);
      FlutterSecureStoragePlatform.instance = _NoVault();
      await _openAuth(t, 0);
      await t.enterText(find.byType(EditableText).first, 'c5@example.com');
      await t.enterText(find.byType(EditableText).last, 'pass1234');
      await _tap(t, find.widgetWithText(BusyButton, 'تسجيل الدخول'));
      await _wait(t, 6);
      await _tap(t, find.text('تفعيل'));
      await _wait(t, 6);
      expect(_result, isTrue);
      await close(t);
    });
  });

  group('النوافذ', () {
    Future<void> prepare(WidgetTester t) => t.runAsync(() async {
      await begin();
      await StoreSettings.get(fresh: true);
    });

    Future<void> dismiss(WidgetTester t) async {
      await t.tapAt(const Offset(200, 30));
      await _wait(t);
      final sheet = t.getRect(find.byType(BottomSheet));
      await t.flingFrom(Offset(200, sheet.top + 12), const Offset(0, 500), 2500);
      await _wait(t, 6);
      await t.binding.handlePopRoute();
      await _wait(t, 6);
    }

    testWidgets('واتساب: أرقام عربية، ولا تتسكر وقت الطلب ولا في خطوة الرمز إلا بزر الإغلاق', (t) async {
      await prepare(t);
      WhatsAppLoginResult? r;
      await _page(
        t,
        (c) => TextButton(onPressed: () async => r = await showWhatsAppLogin(c), child: const Text('open')),
      );
      expect(find.byTooltip('إغلاق'), findsNothing, reason: 'الخطوة الأولى كما هي');
      await t.enterText(find.byType(EditableText), '٥٠٠٠١٢٣٤');
      final hold = _holds['/account/login-whatsapp'] = Completer<void>();
      await _tap(t, find.text('إرسال الرمز'));
      await dismiss(t);
      expect(find.byType(BottomSheet), findsOneWidget);
      _holds.clear();
      hold.complete();
      await _wait(t, 6);
      expect(find.text('رمز التحقق (6 أرقام)'), findsOneWidget);
      await dismiss(t);
      expect(find.byType(BottomSheet), findsOneWidget);
      await t.enterText(find.byType(EditableText), '٠٢٣٤٥٦');
      await _tap(t, find.text('دخول'));
      await _wait(t, 6);
      final body = jsonDecode(_sent.lastWhere((s) => s.$1.endsWith('/login-whatsapp/verify')).$2) as Map;
      expect(body['code'], '023456');
      expect(r?.kind, 'login');
      expect(find.byType(BottomSheet), findsNothing);

      // زر الإغلاق
      await t.pump(const Duration(seconds: 61));
      await _tap(t, find.text('open'));
      await t.enterText(find.byType(EditableText), '50001234');
      await _tap(t, find.text('إرسال الرمز'));
      await _tap(t, find.byTooltip('إغلاق'));
      await _wait(t, 6);
      expect(find.byType(BottomSheet), findsNothing);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('واتساب: الخطوة الأولى تنسحب وتتسكر كما كانت', (t) async {
      await prepare(t);
      await _page(t, (c) => TextButton(onPressed: () => showWhatsAppLogin(c), child: const Text('open')));
      final sheet = t.getRect(find.byType(BottomSheet));
      await t.flingFrom(Offset(200, sheet.top + 12), const Offset(0, 500), 2500);
      await _wait(t, 6);
      expect(find.byType(BottomSheet), findsNothing);
    });

    testWidgets('نسيت كلمة المرور: الرقم والدولة معبّأين، والرمز بأرقام عربية، ولا تتسكر بالغلط', (t) async {
      await prepare(t);
      await _openAuth(t, 0);
      await _tap(t, find.text('الدخول برقم الجوال'));
      await t.enterText(find.byType(EditableText).first, '50001234');
      await _tap(t, find.text('نسيت كلمة المرور؟'));
      await _wait(t, 6);
      final sheet = find.byType(BottomSheet);
      expect(find.descendant(of: sheet, matching: find.text('50001234')), findsOneWidget);
      await _tap(t, find.text('إرسال الرمز'));
      await dismiss(t);
      expect(sheet, findsOneWidget);
      await t.enterText(find.descendant(of: sheet, matching: find.byType(EditableText)), '١٢٣٤٥٦');
      await _tap(t, find.text('تأكيد الرمز'));
      final body = jsonDecode(_sent.lastWhere((s) => s.$1.endsWith('/forgot-phone/verify')).$2) as Map;
      expect(body['code'], '123456');
      expect(find.text('كلمة مرور جديدة'), findsOneWidget);
      await dismiss(t);
      expect(sheet, findsOneWidget);
      await _tap(t, find.descendant(of: sheet, matching: find.byTooltip('إغلاق')));
      await _wait(t, 6);
      expect(sheet, findsNothing);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 5));
    });
  });

  group('معلوماتي والأمان (الشكل الحالي)', () {
    Future<void> prepare(WidgetTester t) => t.runAsync(() async {
      await begin();
      await _auth.login(email: 'c5@example.com', password: 'x');
    });
    Widget open(BuildContext c, Widget page) => TextButton(
      onPressed: () => Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => page)),
      child: const Text('open'),
    );

    testWidgets('عرض مريح في الوسط على الآيباد، والجوال كما هو', (t) async {
      await prepare(t);
      for (final (size, left, width) in [
        (const Size(393, 852), 16.0, 361.0),
        (const Size(430, 932), 16.0, 398.0),
        (const Size(744, 1133), 92.0, 560.0),
        (const Size(1376, 1032), 408.0, 560.0),
      ]) {
        for (final page in [const ProfileScreen(), const SecurityScreen()]) {
          await _page(t, (c) => open(c, page), size: size);
          final button = t.getRect(find.byType(Card).first);
          // هامش البطاقة نفسها داخل القائمة
          final m = t.widget<Card>(find.byType(Card).first).margin ?? buildTheme().cardTheme.margin ?? EdgeInsets.zero;
          expect(button.left - 0, left, reason: '$size $m');
          expect(button.width, width, reason: '$size');
          expect(t.takeException(), isNull);
        }
      }
    });

    testWidgets('حذف الحساب: انتظار ظاهر، والخطأ داخل النافذة', (t) async {
      await prepare(t);
      await _page(t, (c) => open(c, const SecurityScreen()));
      await _tap(t, find.text('حذف الحساب'));
      final field = find.descendant(of: find.byType(AlertDialog), matching: find.byType(EditableText));
      await t.enterText(field, 'bad');
      final hold = _holds['/api/account'] = Completer<void>();
      _answer = (p) => p == 'DELETE /api/account'
          ? (
              422,
              {
                'error': {'message': 'كلمة المرور غير صحيحة.'},
              },
            )
          : (0, null);
      await _tap(t, find.text('حذف حسابي'));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await t.tapAt(const Offset(5, 5));
      await _wait(t);
      expect(find.byType(AlertDialog), findsOneWidget);
      _holds.clear();
      hold.complete();
      await _wait(t, 6);
      expect(find.text('كلمة المرور غير صحيحة.'), findsOneWidget);
      _answer = null;
      await _tap(t, find.text('حذف حسابي'));
      await _wait(t, 6);
      expect(find.byType(SecurityScreen), findsNothing);
      expect(_auth.loggedIn, isFalse);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 5));
    });

    testWidgets('خطأ غير متوقع لا يترك زر الحفظ يدور', (t) async {
      _auth.dispose();
      _auth = _Broken();
      await _page(t, (c) => open(c, const ProfileScreen()));
      await t.enterText(_field('الاسم الكامل').first, 'سالم');
      await _tap(t, find.text('حفظ'));
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('حدث خطأ. حاول مرة أخرى.'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 5));
    });
  });
}
