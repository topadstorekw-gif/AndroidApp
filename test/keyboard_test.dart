import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:topad/core/account_data.dart';
import 'package:topad/core/api.dart';
import 'package:topad/core/auth.dart';
import 'package:topad/core/cart.dart';
import 'package:topad/core/inbox.dart';
import 'package:topad/core/library.dart';
import 'package:topad/core/theme.dart';
import 'package:topad/screens/account_screen.dart';
import 'package:topad/screens/addresses_screen.dart';
import 'package:topad/screens/auth_screen.dart';
import 'package:topad/screens/my_activity_screen.dart';
import 'package:topad/screens/order_screen.dart';
import 'package:topad/screens/profile_screen.dart';
import 'package:topad/screens/track_screen.dart';
import 'package:topad/widgets/account_designs.dart';
import 'package:topad/widgets/app_gate.dart';
import 'package:topad/widgets/auth_designs.dart';
import 'package:topad/core/touch_feel.dart';
import 'package:topad/widgets/bottom_bar.dart';
import 'package:topad/widgets/splash.dart';

/// فحص 1.0.30 على الآيفون: لوحة المفاتيح (تتسكر، ما ترجع بروحها، الخطأ يبان، السحب من المؤشر)،
/// وفتح الطلب مباشرة، والتواصل بعد انقطاع النت، ووصول الشكل الجديد من لوحة التحكم.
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

final _sent = <String>[];
final _hold = <String, Completer<void>>{};
final _fail = <String>{};
bool _guest = false;
List<Object> _reviews = const [];
List<Object> _asked = const [];
const _review = {
  'product': {'slug': 'x', 'name': 'كيبورد'},
  'rating': 5,
  'status': 'approved',
  'body': 'ممتاز جداً',
  'created_at': '',
};
Map<String, Object> _more = {}; // فوق الطلب العادي
Map<String, Object> _app = {};
int _count(String p) => _sent.where((x) => x.contains(p)).length;

class _Request implements HttpClientRequest {
  _Request(this.path);
  final String path;
  @override
  final HttpHeaders headers = _Headers();
  @override
  Future<void> addStream(Stream<List<int>> stream) => stream.drain();
  @override
  Future<HttpClientResponse> close() async {
    _sent.add(path);
    for (final e in _hold.entries.toList()) {
      if (path.contains(e.key)) await e.value.future;
    }
    if (_guest && path.contains('account/orders')) {
      return _Response(401, jsonEncode({'message': 'انتهت الجلسة'}));
    }
    if (_fail.any(path.contains)) {
      return _Response(500, jsonEncode({'message': 'تعذّر الاتصال'}));
    }
    return _Response(200, jsonEncode(_server(path)));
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

const _me = {
  'id': 7,
  'name': 'محمد العلي',
  'email': 'name@example.com',
  'phone': '50000000',
  'phone_country': 'KW',
  'created_at': '',
};
const _address = {
  'id': 1,
  'label': 'البيت',
  'recipient': 'محمد العلي',
  'phone': '50000000',
  'country_code': 'KW',
  'city': 'حولي',
  'area': 'السالمية',
  'block': '5',
  'street': '10',
  'building': '22',
  'is_default': true,
};

Map<String, Object> _order(String n) => {
  'number': n,
  'status': 'shipped',
  'status_ar': 'تم الشحن',
  'total': 12.5,
  'count': 1,
  'created_at': '2026-12-30T10:00:00Z',
  'images': <Object>[],
  'items': <Object>[],
  'history': <Object>[],
  'address': _address,
};

Object _server(String p) {
  if (p.contains('settings/public')) return {'app': _app, 'login_whatsapp': true};
  if (p.contains('orders/view')) {
    return {
      'order': {..._order('10482'), ..._more},
    };
  }
  if (p.contains('account/orders/')) {
    return {
      'order': {'invoice_url': '/order?n=10482&k=abc', 'items': <Object>[]},
    };
  }
  if (p.endsWith('account/orders')) {
    return {
      'orders': [_order('10482'), _order('10481')],
    };
  }
  if (p.contains('account/addresses')) {
    return {
      'addresses': [_address],
      'message': 'تم',
    };
  }
  if (p.endsWith('account/reviews')) return {'reviews': _reviews};
  if (p.endsWith('account/questions')) return {'questions': _asked};
  if (p.contains('app/inbox')) return {'items': <Object>[]};
  if (p.endsWith('/site')) {
    return {
      'store': {'phone': '+96522000000', 'email': ''},
      'footer': <String, Object>{},
    };
  }
  return {'customer': _me, 'message': 'تم'};
}

class _Me extends Auth {
  _Me(this.who);
  final Customer? who;
  @override
  Customer? get customer => who;
  @override
  bool get ready => true;
  @override
  Future<void> refresh() async {}
}

const _small = Size(320, 568), _phone = Size(393, 852);
double _keyboardOf(Size s) => s.height < 500 ? 209 : (s.height < 600 ? 260 : 336);

/// لوحة المفاتيح تتبع الخانة مثل الجوال: تطلع إذا انفتحت وتنزل إذا تسكرت
Future<void> _wait(WidgetTester t, [int n = 5]) async {
  for (var i = 0; i < n; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
    final size = t.view.physicalSize;
    t.view.viewInsets = FakeViewPadding(bottom: t.testTextInput.isVisible ? _keyboardOf(size) : 0);
    await t.pump(const Duration(milliseconds: 130));
  }
}

bool _open(WidgetTester t) => t.testTextInput.isVisible;

Future<void> _show(WidgetTester t, Widget page, {Size size = _phone, bool guest = false, bool tab = false}) async {
  t.view
    ..physicalSize = size
    ..devicePixelRatio = 1
    ..viewInsets = FakeViewPadding.zero
    ..padding = FakeViewPadding(top: size.height < 600 ? 20 : 59, bottom: size.height < 600 ? 0 : 34)
    ..viewPadding = FakeViewPadding(top: size.height < 600 ? 20 : 59, bottom: size.height < 600 ? 0 : 34);
  await t.pumpWidget(
    MultiProvider(
      key: UniqueKey(),
      providers: [
        ChangeNotifierProvider<Auth>(create: (_) => _Me(guest ? null : Customer.fromJson(_me))),
        ChangeNotifierProvider(create: (_) => Library()),
        ChangeNotifierProvider(create: (_) => Cart()),
      ],
      child: MaterialApp(
        key: UniqueKey(),
        theme: buildTheme(),
        scrollBehavior: const CalmScrollBehavior(),
        builder: (c, app) => Directionality(textDirection: TextDirection.rtl, child: app!),
        home: tab
            ? Scaffold(body: page)
            : Builder(
                builder: (c) => TextButton(
                  onPressed: () => Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => page)),
                  child: const Text('open'),
                ),
              ),
      ),
    ),
  );
  if (!tab) await t.tap(find.text('open'));
  await _wait(t, 7);
}

/// يكتب في الخانة مثل العميل: يضغطها وهي باينة
Future<void> _type(WidgetTester t, Finder f, String s) async {
  await _reach(t, f);
  await t.tap(f);
  await _wait(t, 3);
  await t.enterText(f, s);
  await _wait(t, 3);
}

/// ينزل لها لين تصير وسط الصفحة (مو تحت شريط الساعة)
Future<void> _reach(WidgetTester t, Finder f) async {
  await Scrollable.ensureVisible(t.element(f), alignment: .5);
  await t.pump();
}

/// باين كله فوق لوحة المفاتيح وتحت العنوان، ويوصل له الإصبع
void _seen(WidgetTester t, Finder f, String why, {double top = 0}) {
  final r = t.getRect(f);
  final end = t.view.physicalSize.height - t.view.viewInsets.bottom;
  expect(r.top, greaterThanOrEqualTo(top), reason: '$why $r');
  expect(r.bottom, lessThanOrEqualTo(end), reason: '$why $r end=$end');
}

Finder get _fields => find.byType(EditableText);

ScrollPosition _pos(WidgetTester t) => t
    .stateList<ScrollableState>(find.byType(Scrollable))
    .where((s) => s.position.axis == Axis.vertical && s.position.viewportDimension > 100)
    .last
    .position;

/// كل صفحات الدخول. الشكل 4 سؤال سؤال، و7 يبدأ باختيار الطريقة
const _auths = [0, 1, 2, 4, 6, 7, 12, 15, 16];
const _long = [0, 1, 2, 6, 7, 12, 15, 16];

void main() {
  setUpAll(() async {
    final font = FontLoader('Cairo');
    for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      font.addFont(File('assets/fonts/Cairo-$w.ttf').readAsBytes().then(ByteData.sublistView));
    }
    await font.load();
  });
  late HttpOverrides? old;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    old = HttpOverrides.current;
    HttpOverrides.global = _Http();
    AppFont.style.value = 1; // Cairo: خط الاختبار الافتراضي أعرض من الحقيقي
    _sent.clear();
    _hold.clear();
    _fail.clear();
    _guest = false;
    _reviews = const [];
    _asked = const [];
    _more = {};
    _app = {};
    AccountData.instance.clear();
    Inbox.instance.reset();
    SiteInfo.reset();
  });
  tearDown(() {
    HttpOverrides.global = old;
    AppFont.style.value = 0;
    AuthDesigns.style.value = 0;
    AccountDesigns.style.value = 0;
  });
  Future<void> ready(WidgetTester t) async {
    addTearDown(t.view.reset);
    await t.runAsync(() => _once ??= Api.instance.init());
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 6));
  }

  /// كل الفحص بحركة الآيفون ومؤشره
  void ios(String name, Future<void> Function(WidgetTester t) body) => testWidgets(name, (t) async {
    await ready(t);
    await body(t);
    expect(t.takeException(), isNull);
    await close(t);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  for (final size in [_small, _phone]) {
    ios('الدخول ${size.width.toInt()}: الضغط على مكان فاضي يسكّر لوحة المفاتيح في كل الأشكال', (t) async {
      for (final d in _auths) {
        for (final register in [false, true]) {
          if (d == 7 && !register) continue; // يبدأ بأزرار
          AuthDesigns.style.value = d;
          await _show(t, AuthScreen(startWithRegister: register), size: size, guest: true);
          await _reach(t, _fields.first);
          await t.tap(_fields.first);
          await _wait(t);
          expect(_open(t), isTrue, reason: 'فتح $d $register ${t.getRect(_fields.first)}');
          final r = t.getRect(_fields.first);
          await t.tapAt(Offset(3, r.center.dy)); // هامش الصفحة
          await _wait(t);
          expect(_open(t), isFalse, reason: '$d $register');
        }
      }
    });

    ios('فتح حساب ${size.width.toInt()}: خطأ في خانة فوق تنزل له الصفحة، ولا يبدو الزر كأنه ما يشتغل', (t) async {
      for (final d in _long) {
        AuthDesigns.style.value = d;
        await _show(t, const AuthScreen(startWithRegister: true), size: size, guest: true);
        for (final (i, v) in ['محمد العلي', 'name@example', '50000000', 'abcd1234', 'abcd1234'].indexed) {
          await _type(t, _fields.at(i), v);
        }
        final button = d == 0 ? find.text('إنشاء الحساب') : find.widgetWithText(AuthButton, 'إنشاء الحساب');
        await _reach(t, button.last);
        await t.tap(button.last);
        await _wait(t, 6);
        final error = find.text('اكتب بريداً إلكترونياً صحيحاً');
        _seen(t, error, 'شكل $d', top: d == 1 || d == 7 ? t.view.padding.top + 58 : 0);
        expect(error.hitTestable(), findsOneWidget, reason: '$d');
      }
    });

    ios('نسيت كلمة المرور ${size.width.toInt()}: بعد الإرسال لوحة المفاتيح ما ترجع والرسالة باينة', (t) async {
      for (final d in _long) {
        AuthDesigns.style.value = d;
        await _show(t, const AuthScreen(), size: size, guest: true);
        if (d == 7) {
          await t.tap(find.text('الدخول بالبريد'));
          await _wait(t);
        }
        await _type(t, _fields.first, 'name@example.com');
        expect(_open(t), isTrue);
        final forgot = find.text('نسيت كلمة المرور؟');
        await _reach(t, forgot);
        await t.tap(forgot);
        await _wait(t);
        await t.tap(find.text('إرسال الرابط'));
        await _wait(t, 9);
        expect(_open(t), isFalse, reason: '$d');
        _seen(t, find.textContaining('افتح الرابط من بريدك'), 'شكل $d');
      }
    });

    ios('نافذة واتساب ${size.width.toInt()}: الضغط داخلها يسكّر لوحة المفاتيح وتبقى النافذة', (t) async {
      for (final d in [0, 2]) {
        AuthDesigns.style.value = d;
        await _show(t, const AuthScreen(), size: size, guest: true);
        final wa = find.textContaining('واتساب');
        await _reach(t, wa.first);
        await t.tap(wa.first);
        await _wait(t);
        await t.tap(_fields.last);
        await _wait(t);
        expect(_open(t), isTrue);
        await t.tap(find.textContaining('بدون كلمة مرور'));
        await _wait(t);
        expect(_open(t), isFalse, reason: '$d');
        expect(find.text('إرسال الرمز'), findsOneWidget);
      }
    });

    ios('عنوان جديد ${size.width.toInt()}: الخطأ يبان بعد «حفظ العنوان» في كل الأشكال', (t) async {
      for (final d in AccountDesigns.styles) {
        AccountDesigns.style.value = d;
        await _show(t, const AddressFormScreen(address: _address), size: size);
        await _type(t, _fields.at(2), '5000000');
        final save = find.text('حفظ العنوان');
        for (var i = 0; i < 8 && save.evaluate().isEmpty; i++) {
          _pos(t).jumpTo((_pos(t).pixels + 300).clamp(0, _pos(t).maxScrollExtent));
          await t.pump();
        }
        await _reach(t, save);
        await t.tap(save);
        await _wait(t, 6);
        _seen(t, find.textContaining('أرقام ويبدأ'), 'شكل $d', top: t.view.padding.top + 40);
        expect(_count('PUT'), 0);
      }
    });
  }

  ios('السحب من فوق المؤشر يحرك الصفحة، والضغط المطول يفتح اللصق', (t) async {
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (c) async => switch (c.method) {
        'Clipboard.getData' => {'text': 'نص'},
        'Clipboard.hasStrings' => {'value': true},
        _ => null,
      },
    );
    for (final d in _long) {
      AuthDesigns.style.value = d;
      await _show(t, const AuthScreen(startWithRegister: true), guest: true);
      await _type(t, _fields.at(1), 'name');
      final state = t.state<EditableTextState>(_fields.at(1));
      final caret = state.renderEditable.getLocalRectForCaret(const TextPosition(offset: 4)).center;
      final at = state.renderEditable.localToGlobal(caret);
      final before = _pos(t).pixels;
      final room = _pos(t).maxScrollExtent - before;
      final g = await t.startGesture(at);
      for (var i = 0; i < 8; i++) {
        await g.moveBy(const Offset(0, -15));
        await t.pump(const Duration(milliseconds: 16));
      }
      await g.up();
      await _wait(t, 3);
      expect(room, greaterThan(40), reason: '$d');
      expect(_pos(t).pixels - before, greaterThan(30), reason: 'شكل $d');
      expect(_open(t), isTrue);
      if (d == 2) {
        await _reach(t, _fields.at(1));
        await _wait(t, 2);
        await t.longPress(_fields.at(1));
        await _wait(t, 4);
        expect(find.textContaining(RegExp('Paste|لصق')), findsWidgets);
      }
    }
  });

  ios('الشكل الحالي للدخول: «التالي» ينقل لكلمة المرور، و«تم» يسجل الدخول', (t) async {
    AuthDesigns.style.value = 0;
    await _show(t, const AuthScreen(), guest: true);
    await _type(t, _fields.first, 'name@example.com');
    await t.testTextInput.receiveAction(TextInputAction.next);
    await _wait(t);
    expect(_open(t), isTrue);
    expect(t.state<EditableTextState>(_fields.at(1)).widget.focusNode.hasFocus, isTrue);
    await t.enterText(_fields.at(1), 'abcd1234');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await _wait(t);
    expect(_count('account/login'), 1);
  });

  ios('الشكلان 1 و7: الكتابة في خانة طلعت فوق ترجعها تحت شريط الساعة', (t) async {
    for (final d in [1, 7]) {
      AuthDesigns.style.value = d;
      await _show(t, const AuthScreen(startWithRegister: true), guest: true);
      await _type(t, _fields.at(1), 'name');
      _pos(t).jumpTo(_pos(t).maxScrollExtent);
      await t.pump();
      t.testTextInput.enterText('name@');
      await _wait(t);
      expect(t.getRect(_fields.at(1)).top, greaterThanOrEqualTo(59 + 58), reason: '$d');
    }
  });

  ios('حسابي: الضغط على مكان فاضي يسكّر لوحة المفاتيح في كل الصفحات والأشكال', (t) async {
    for (final d in AccountDesigns.styles) {
      AccountDesigns.style.value = d;
      for (final page in const <Widget>[
        ProfileScreen(),
        SecurityScreen(),
        AddressFormScreen(address: _address),
        TrackOrderScreen(),
      ]) {
        await _show(t, page);
        await t.tap(_fields.first);
        await _wait(t, 3);
        expect(_open(t), isTrue, reason: '$d $page');
        await t.tapAt(Offset(3, t.getRect(_fields.first).center.dy));
        await _wait(t, 3);
        expect(_open(t), isFalse, reason: '$d $page');
      }
    }
  });

  ios('حسابي: لوحة المفاتيح ما ترجع بروحها بعد قائمة الدول أو نافذة حذف الحساب أو الجرس', (t) async {
    for (final d in AccountDesigns.styles) {
      AccountDesigns.style.value = d;
      await _show(t, const ProfileScreen());
      await t.tap(_fields.last);
      await _wait(t, 3);
      expect(_open(t), isTrue);
      await t.tap(find.text('+965'));
      await _wait(t);
      expect(find.text('اختر الدولة'), findsOneWidget);
      await t.tapAt(const Offset(200, 80));
      await _wait(t);
      expect(find.text('اختر الدولة'), findsNothing);
      expect(_open(t), isFalse, reason: 'الدول $d');
      await _show(t, const SecurityScreen());
      await t.tap(_fields.first);
      await _wait(t, 3);
      final bin = find.text(d == 0 ? 'حذف الحساب' : 'حذف الحساب نهائياً');
      for (var k = 0; k < 8 && bin.evaluate().isEmpty; k++) {
        _pos(t).jumpTo((_pos(t).pixels + 200).clamp(0, _pos(t).maxScrollExtent));
        await t.pump();
      }
      await _reach(t, bin);
      await t.tap(bin);
      await _wait(t);
      if (d == 0) {
        await t.tap(find.text('إلغاء'));
      } else {
        await t.tapAt(const Offset(200, 70));
      }
      await _wait(t);
      expect(_open(t), isFalse, reason: 'حذف $d');
    }
    AccountDesigns.style.value = 4;
    await _show(t, const AccountScreen(), tab: true);
    await t.tap(find.text('معلوماتي'));
    await _wait(t);
    await t.tap(_fields.first);
    await _wait(t, 3);
    expect(_open(t), isTrue);
    await t.tap(find.byType(AcBell));
    await _wait(t);
    t.state<NavigatorState>(find.byType(Navigator).first).pop();
    await _wait(t);
    expect(_open(t), isFalse);
  });

  ios('خطأ باين: الصفحة ما تتحرك، والزر يبقى مكانه', (t) async {
    for (final d in _long) {
      AuthDesigns.style.value = d;
      await _show(t, const AuthScreen(startWithRegister: true), guest: true);
      for (final (i, v) in ['م', 'name@example.com', '50000000', 'abcd1234', 'abcd1234'].indexed) {
        await _type(t, _fields.at(i), v);
      }
      await t.tapAt(Offset(3, t.getRect(_fields.at(4)).center.dy));
      await _wait(t);
      _pos(t).jumpTo(_pos(t).maxScrollExtent);
      await t.pump();
      final name = t.getRect(_fields.first);
      final seen = name.top >= 59 + 58 + 12;
      final before = _pos(t).pixels;
      final button = d == 0 ? find.text('إنشاء الحساب') : find.widgetWithText(AuthButton, 'إنشاء الحساب');
      await t.tap(button.last);
      await _wait(t, 6);
      if (seen) expect(_pos(t).pixels, before, reason: '$d');
      _seen(t, find.text('اكتب اسمك'), '$d', top: 59 + 58);
    }
  });

  ios('بالعرض: خانة الخطأ كلها تحت شريط الشكلين 1 و7', (t) async {
    for (final d in [1, 7]) {
      AuthDesigns.style.value = d;
      await _show(t, const AuthScreen(startWithRegister: true), size: const Size(852, 393), guest: true);
      for (final (i, v) in ['محمد العلي', 'name@example', '50000000', 'abcd1234', 'abcd1234'].indexed) {
        await _type(t, _fields.at(i), v);
      }
      final button = find.widgetWithText(AuthButton, 'إنشاء الحساب');
      await _reach(t, button);
      await t.tap(button);
      await _wait(t, 6);
      _seen(t, _fields.at(1), '$d', top: 20 + 58);
      _seen(t, find.text('اكتب بريداً إلكترونياً صحيحاً'), '$d');
    }
  });

  ios('الضغط والصفحة تمشي يوقفها فقط ولا يسكّر لوحة المفاتيح', (t) async {
    for (final d in [0, 1, 4]) {
      AccountDesigns.style.value = d;
      await _show(t, const AddressFormScreen(address: _address));
      await t.tap(_fields.first);
      await _wait(t, 3);
      await t.flingFrom(const Offset(200, 400), const Offset(0, -60), 900);
      await t.pump(const Duration(milliseconds: 60));
      expect(_pos(t).isScrollingNotifier.value, isTrue);
      await t.tapAt(const Offset(200, 300));
      await _wait(t, 4);
      expect(_open(t), isTrue, reason: '$d');
      await t.tapAt(const Offset(3, 300));
      await _wait(t, 3);
      expect(_open(t), isFalse, reason: '$d');
    }
  });

  ios('صفحة الطلب: لوحة المفاتيح ما ترجع بعد «قيّم المنتج»', (t) async {
    for (final d in AccountDesigns.styles) {
      AccountDesigns.style.value = d;
      final order = {
        ..._order('10482'),
        'status': 'completed',
        'items': [
          {'id': 1, 'name': 'كيبورد', 'slug': 'kb', 'qty': 1, 'price': 5, 'total': 5, 'image': ''},
        ],
        'delivery_feedback': {'can': true, 'rating': null},
      };
      await _show(t, OrderScreen(order: order, reviews: const {'kb': 'can'}, viewN: '10482', viewK: 'abc'));
      final bad = find.textContaining('سيئة');
      expect(bad, findsWidgets, reason: '$d');
      await _reach(t, bad.first);
      await t.tap(bad.first);
      await _wait(t);
      await _reach(t, _fields.first);
      await t.tap(_fields.first);
      await _wait(t, 3);
      expect(_open(t), isTrue, reason: '$d');
      final rate = find.textContaining('قيّم المنتج');
      await _reach(t, rate.first);
      await t.tap(rate.first);
      await _wait(t);
      t.takeException(); // صفحة المنتج بدون بيانات
      t.state<NavigatorState>(find.byType(Navigator).first).pop();
      await _wait(t);
      expect(_open(t), isFalse, reason: '$d');
    }
  });

  // ===== فتح الطلب =====

  ios('إشعار طلب بعد انتهاء الدخول: زر تسجيل الدخول بدل إعادة لا تنفع', (t) async {
    _guest = true;
    for (final d in AccountDesigns.styles) {
      AccountDesigns.style.value = d;
      await _show(t, const AccountOrdersScreen(open: '10482'), guest: true);
      await _wait(t, 6);
      expect(find.byType(AccountOrderScreen), findsOneWidget);
      expect(find.text('إعادة المحاولة').hitTestable(), findsNothing, reason: '$d');
      await t.tap(find.text('تسجيل الدخول').hitTestable());
      await _wait(t, 6);
      expect(find.byType(AuthScreen), findsOneWidget, reason: '$d');
    }
  });

  ios('أول تقييم: «تقييماتي» تحمّل من جديد ولا تقول «لا توجد تقييمات»', (t) async {
    for (final d in [3, 5, 6]) {
      AccountDesigns.style.value = d;
      _reviews = const [];
      await t.runAsync(() => AccountData.instance.load(7, d, force: true));
      _fail.add('account/reviews');
      await _show(t, const MyReviewsScreen());
      expect(find.text('لا توجد تقييمات بعد'), findsNothing, reason: '$d');
      expect(find.text('إعادة المحاولة'), findsOneWidget);
      _fail.clear();
      _reviews = [_review];
      await t.runAsync(() => AccountData.instance.load(7, d, force: true));
      expect(AccountData.instance.reviews, hasLength(1));
      _reviews = [_review, _review];
      await t.runAsync(() async {
        AccountData.instance.forget('reviews');
        expect(AccountData.instance.reviews, isNull);
        await Future<void>.delayed(const Duration(milliseconds: 100)); // تُطلب بروحها
      });
      expect(AccountData.instance.reviews, hasLength(2));
    }
  });

  ios('الطلب ينفتح مباشرة والتفاصيل تجي داخله، وضغطتان تفتحان صفحة وحدة، والخطأ معه إعادة', (t) async {
    for (final d in AccountDesigns.styles) {
      AccountDesigns.style.value = d;
      AccountData.instance.clear();
      await _show(t, const AccountOrdersScreen());
      final gate = _hold['orders/10482'] = Completer<void>();
      final a = t.getCenter(find.textContaining('10482').first), b = t.getCenter(find.textContaining('10481').first);
      if (d != 4) {
        // إصبعين بنفس اللحظة
        final g1 = await t.startGesture(a, pointer: 7), g2 = await t.startGesture(b, pointer: 8);
        await t.pump(const Duration(milliseconds: 150));
        await g1.up();
        await g2.up();
      } else {
        await t.tap(find.text('التفاصيل').first);
      }
      await t.pump();
      await t.pump(const Duration(milliseconds: 20));
      expect(find.byType(AccountOrderScreen), findsOneWidget, reason: '$d'); // قبل رد المتجر
      expect(find.byType(OrderScreen), findsNothing);
      await _wait(t, 6);
      expect(find.byType(CircularProgressIndicator), findsWidgets);
      gate.complete();
      _hold.clear();
      await _wait(t);
      expect(find.byType(OrderScreen), findsOneWidget, reason: '$d');
      final n = _count('account/orders');
      t.state<NavigatorState>(find.byType(Navigator).first).pop();
      await _wait(t, 6);
      expect(find.byType(OrderScreen), findsNothing);
      expect(_count('account/orders') - n, d == 0 ? 0 : 1, reason: 'آخر حالة بعد الرجوع $d');
      // رجع قبل ما يوصل الرد: ما تطلع له صفحة بعدين
      final late = _hold['orders/10482'] = Completer<void>();
      await t.tap(d == 4 ? find.text('التفاصيل').first : find.textContaining('10482').first);
      await _wait(t);
      t.state<NavigatorState>(find.byType(Navigator).first).pop();
      await _wait(t, 6);
      late.complete();
      _hold.clear();
      await _wait(t);
      expect(find.byType(OrderScreen), findsNothing, reason: '$d');
      _fail.add('orders/10482');
      await t.tap(d == 4 ? find.text('التفاصيل').first : find.textContaining('10482').first);
      await _wait(t, 6);
      expect(find.byType(OrderScreen), findsNothing);
      _fail.clear();
      await t.tap(find.text('إعادة المحاولة'));
      await _wait(t);
      expect(find.byType(OrderScreen), findsOneWidget, reason: 'إعادة $d');
    }
  });

  ios('إشعار الطلب: «طلباتي» ثم الطلب نفسه مرة وحدة', (t) async {
    for (final d in [0, 1]) {
      AccountDesigns.style.value = d;
      await _show(t, const AccountOrdersScreen(open: '10482'));
      await _wait(t, 6);
      expect(find.byType(OrderScreen), findsOneWidget, reason: '$d');
    }
  });

  // ===== البيانات =====

  ios('«تواصل معنا» يرجع بعد انقطاع النت: بسحب الصفحة أو الرجوع للتبويب', (t) async {
    for (final d in AccountDesigns.styles) {
      AccountDesigns.style.value = d;
      SiteInfo.reset();
      _fail.add('/site');
      await _show(t, const AccountScreen(), tab: true);
      Future<bool> there() async {
        final p = _pos(t);
        for (var i = 0; i < 10 && find.text('تواصل معنا', skipOffstage: false).evaluate().isEmpty; i++) {
          p.jumpTo((p.pixels + 400).clamp(0, p.maxScrollExtent));
          await t.pump();
        }
        final yes = find.text('تواصل معنا', skipOffstage: false).evaluate().isNotEmpty;
        p.jumpTo(0);
        await t.pump();
        return yes;
      }

      expect(await there(), isFalse, reason: '$d');
      _fail.clear();
      if (d.isEven) {
        await t.fling(
          find.byType(CustomScrollView).evaluate().isEmpty
              ? find.byType(ListView).first
              : find.byType(CustomScrollView),
          const Offset(0, 400),
          900,
        );
      } else {
        shellTab.value = 4;
        shellTab.value = 0;
      }
      await _wait(t, 12);
      expect(await there(), isTrue, reason: '$d');
    }
  });

  ios('الشكلان 3 و6: عناويني وتقييماتي وأسئلتي تظهر مباشرة بدون دائرة، وتتحدث بهدوء', (t) async {
    _reviews = [_review];
    _asked = [
      {..._review, 'question': 'كم سرعة؟', 'answer': ''},
    ];
    for (final d in [3, 6]) {
      AccountDesigns.style.value = d;
      await t.runAsync(() => AccountData.instance.load(7, d, force: true));
      for (final (page, path) in const <(Widget, String)>[
        (AddressesScreen(), 'account/addresses'),
        (MyReviewsScreen(), 'account/reviews'),
        (MyQuestionsScreen(), 'account/questions'),
      ]) {
        final n = _count(path);
        final gate = _hold[path] = Completer<void>();
        await _show(t, page);
        expect(find.byType(CircularProgressIndicator), findsNothing, reason: '$d $path');
        expect(_count(path), n + 1, reason: '$d $path');
        gate.complete();
        _hold.clear();
        await _wait(t, 3);
      }
      // اختيار عنوان للطلب ينتظر آخر نسخة
      _hold['account/addresses'] = Completer<void>();
      await _show(t, const AddressesScreen(pick: true));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      _hold.remove('account/addresses')!.complete();
      await _wait(t, 3);
    }
  });

  // ===== الشكل من لوحة التحكم =====

  ios('سحب «حسابي» يجيب الشكل الجديد في كل الأشكال', (t) async {
    for (final d in AccountDesigns.styles) {
      final next = d == 6 ? 1 : d + 1;
      AccountDesigns.style.value = d;
      _app = {'account_style': next, 'auth_style': 12};
      await _show(t, const AccountScreen(), tab: true);
      await t.fling(d == 0 ? find.byType(ListView).first : find.byType(CustomScrollView), const Offset(0, 400), 900);
      await _wait(t, 10);
      expect(AccountDesigns.style.value, next, reason: '$d');
      expect(AuthDesigns.style.value, 12);
    }
  });

  ios('الرجوع للتطبيق يجيب الشكل الجديد مباشرة، ومركز التحكم لا يطلب شيئاً، وبدون نت ما يحجب التطبيق', (t) async {
    void go(List<AppLifecycleState> states) => states.forEach(t.binding.handleAppLifecycleStateChanged);
    const out = [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused];
    const back = [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed];
    _app = {'account_style': 1};
    await _show(t, const AppGate(child: Text('المتجر')), tab: true);
    expect(AccountDesigns.style.value, 1);
    final n = _count('settings/public');
    _app = {'account_style': 6, 'auth_style': 2};
    go([AppLifecycleState.inactive, AppLifecycleState.resumed]);
    await _wait(t);
    expect(_count('settings/public'), n);
    go([...out, ...back]);
    await _wait(t);
    expect(_count('settings/public'), n + 1);
    expect(AccountDesigns.style.value, 6);
    expect(AuthDesigns.style.value, 2);
    _fail.add('settings/public');
    go([...out, ...back]);
    await _wait(t);
    expect(find.text('المتجر').hitTestable(), findsOneWidget);
    expect(AccountDesigns.style.value, 6);
  });

  ios('صفحة الدخول تحفظ الشكل الجديد للمرة الجاية ولا تتغير وهي مفتوحة', (t) async {
    AuthDesigns.style.value = 2;
    _app = {'auth_style': 16};
    await t.runAsync(() => _freshSettings());
    await _show(t, const AuthScreen(), guest: true);
    expect(t.widget<AuthShell>(find.byType(AuthShell)).design, 2);
    expect(AuthDesigns.style.value, 16);
    await _show(t, const AuthScreen(), guest: true);
    expect(t.widget<AuthShell>(find.byType(AuthShell)).design, 16);
  });

  ios('أول فتح: البداية تنتظر أشكال المتجر بحد أقصى، وبعدها ما تنتظر', (t) async {
    Finder logo() => find.descendant(of: find.byType(SplashOverlay), matching: find.byType(Image));
    Future<int> last() async {
      await t.pumpWidget(
        MaterialApp(
          home: SplashOverlay(key: UniqueKey(), child: const SizedBox()),
        ),
      );
      var ms = 0;
      while (logo().evaluate().isNotEmpty && ms < 6000) {
        await t.pump(const Duration(milliseconds: 50));
        ms += 50;
      }
      return ms;
    }

    expect(await last(), inInclusiveRange(1300, 1450)); // بدون انتظار
    await FirstLook.load();
    expect(await last(), inInclusiveRange(2750, 3000)); // ما وصل رد: الحد الأقصى
    Timer(const Duration(milliseconds: 1500), () => FirstLook.done(saved: true));
    expect(await last(), inInclusiveRange(1800, 2000)); // أول ما وصلت الأشكال
    await FirstLook.load();
    expect(FirstLook.wait, isNull);
    expect(await last(), inInclusiveRange(1300, 1450));
  });
}

Future<void>? _once;
Future<void> _freshSettings() async {
  refreshStoreLook();
  await Future<void>.delayed(const Duration(milliseconds: 40));
  AuthDesigns.style.value = 2;
}
