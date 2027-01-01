import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:local_auth_platform_interface/local_auth_platform_interface.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:topad/core/api.dart';
import 'package:topad/core/auth.dart';
import 'package:topad/core/i18n.dart';
import 'package:topad/core/store_settings.dart';
import 'package:topad/core/theme.dart';
import 'package:topad/screens/auth_screen.dart';
import 'package:topad/screens/info_page_screen.dart';
import 'package:topad/widgets/app_gate.dart';
import 'package:topad/widgets/auth_designs.dart';

/// أشكال صفحة تسجيل الدخول (1.0.28): كل شكل على كل المقاسات، فاتح وليلي، عربي وإنجليزي، ونفس الوظائف في الكل.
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

final _sent = <(String, String)>[]; // (المسار، المحتوى)
(int, Object) Function(String path) _answer = (_) => (200, {'login_whatsapp': true});

class _Request implements HttpClientRequest {
  _Request(this.path);
  final String path;
  final _body = <int>[];
  @override
  final HttpHeaders headers = _Headers();
  @override
  Future<void> addStream(Stream<List<int>> stream) => stream.forEach(_body.addAll);
  @override
  void add(List<int> data) => _body.addAll(data);
  @override
  Future<HttpClientResponse> close() async {
    _sent.add((path, utf8.decode(_body)));
    final (code, body) = _answer(path);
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

/// جوال صغير، آيفون، جوال كبير، جوال بالعرض، مطوي، آيباد ميني، آيباد 13 بالطول والعرض
const _sizes = [
  Size(320, 568),
  Size(393, 852),
  Size(440, 956),
  Size(852, 393),
  Size(673, 841),
  Size(744, 1133),
  Size(1032, 1376),
  Size(1376, 1032),
];
final _designs = AuthDesigns.styles.where((s) => s != 0).toList();
final _root = GlobalKey();
Future<void>? _ready;
bool? _result;

Future<void> _wait(WidgetTester t, [int n = 4]) async {
  for (var i = 0; i < n; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
    await t.pump(const Duration(milliseconds: 120));
  }
}

Future<void> _open(
  WidgetTester t,
  int design, {
  Size size = const Size(393, 852),
  bool dark = false,
  bool register = false,
  bool bio = false,
  Map<String, String?>? account,
  double text = 1,
  double keyboard = 0,
  double dpr = 1,
  bool still = false,
}) async {
  AppColors.dark = dark;
  AuthDesigns.style.value = design;
  FlutterSecureStorage.setMockInitialValues({
    if (bio) 'bio_login_v1': jsonEncode(account ?? {'email': 'name@example.com', 'phone': null, 'password': 'x'}),
  });
  final notch = size.width < 700 && size.height > 600 ? 59.0 : 24.0;
  t.view
    ..physicalSize = size * dpr
    ..devicePixelRatio = dpr
    ..padding = FakeViewPadding(top: notch * dpr, bottom: keyboard > 0 ? 0 : 34 * dpr)
    ..viewPadding = FakeViewPadding(top: notch * dpr, bottom: 34 * dpr)
    ..viewInsets = FakeViewPadding(bottom: keyboard * dpr);
  _result = null;
  await t.pumpWidget(
    ChangeNotifierProvider(
      create: (_) => Auth(),
      child: RepaintBoundary(
        key: _root,
        child: MaterialApp(
          key: UniqueKey(),
          debugShowCheckedModeBanner: false,
          theme: _theme(),
          builder: (c, app) => MediaQuery(
            data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(text), disableAnimations: still),
            child: Directionality(textDirection: L.en ? TextDirection.ltr : TextDirection.rtl, child: app!),
          ),
          home: Builder(
            builder: (c) => TextButton(
              onPressed: () async => _result = await openAuth(c, register: register),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await t.tap(find.text('open'));
  await t.pump();
  await _wait(t, 5);
}

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pump(const Duration(milliseconds: 50));
  await t.tap(f);
  await _wait(t);
}

/// للصور فقط: خط الاختبار الافتراضي مربعات، فنحدد خط التطبيق لزر وعنوان الشكل الحالي
ThemeData _theme() {
  final t = buildTheme();
  if (Platform.environment['ICONS'] == null) return t;
  const font = TextStyle(fontFamily: 'Cairo', fontSize: 16, fontWeight: FontWeight.w700);
  return t.copyWith(
    appBarTheme: t.appBarTheme.copyWith(titleTextStyle: t.appBarTheme.titleTextStyle?.copyWith(fontFamily: 'Cairo')),
    filledButtonTheme: FilledButtonThemeData(
      style: t.filledButtonTheme.style?.copyWith(textStyle: const WidgetStatePropertyAll(font)),
    ),
  );
}

Finder _button(String label) => find.widgetWithText(AuthButton, label);

void main() {
  setUpAll(() async {
    final font = FontLoader('Cairo');
    for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      font.addFont(File('assets/fonts/Cairo-$w.ttf').readAsBytes().then(ByteData.sublistView));
    }
    await font.load();
    if (Platform.environment['ICONS'] case final String icons) {
      await (FontLoader('MaterialIcons')..addFont(File(icons).readAsBytes().then(ByteData.sublistView))).load();
    }
    LocalAuthPlatform.instance = _Face();
  });
  late HttpOverrides? old;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    old = HttpOverrides.current;
    HttpOverrides.global = _Http();
    _answer = (_) => (200, {'login_whatsapp': true});
    _sent.clear();
  });
  tearDown(() {
    HttpOverrides.global = old;
    AppColors.dark = false;
    AuthDesigns.style.value = 0;
    L.en = false;
  });
  Future<void> ready(WidgetTester t) async {
    addTearDown(t.view.reset);
    await t.runAsync(() => _ready ??= Api.instance.init());
    await t.runAsync(() => StoreSettings.get(fresh: true));
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 3));
  }

  test('الشكل من لوحة التحكم (settings/public.app.auth_style)، ورقم غير معروف = الحالي', () {
    expect(AuthDesigns.styles, [0, 1, 2, 4, 6, 7, 12, 15, 16]); // نفس Settings::AUTH_STYLES في المتجر
    applyStoreLook({
      'app': {'auth_style': 12},
    });
    expect(AuthDesigns.style.value, 12);
    applyStoreLook({'app': <String, dynamic>{}}); // خادم قديم: يبقى كما هو
    expect(AuthDesigns.style.value, 12);
    applyStoreLook({
      'app': {'auth_style': 5},
    });
    expect(AuthDesigns.style.value, 0);
  });

  test('الكلام واضح فوق كل زر وخلفية (4.5 فأكثر)', () {
    double ratio(Color a, Color b) {
      final x = a.computeLuminance() + 0.05, y = b.computeLuminance() + 0.05;
      return x > y ? x / y : y / x;
    }

    for (final dark in [false, true]) {
      AppColors.dark = dark;
      for (final d in _designs) {
        final p = AuthPal(d);
        for (final (n, fg, bg) in [
          ('text', p.text, p.bg),
          ('muted', p.muted, p.bg),
          ('field', p.fieldText, p.field),
          ('hint', p.hint, p.field),
          ('go', p.onGo, p.go),
          ('alt', p.onAlt, p.alt),
          ('chip', p.text, p.chip),
          ('plain', p.text, p.plain),
          ('link', p.link, p.bg),
          ('error', p.error, p.bg),
        ]) {
          expect(ratio(fg, bg), greaterThan(4.4), reason: '$d $n dark=$dark');
        }
        expect(p.alt, isNot(p.go)); // حساب جديد بلون ثاني
        expect(p.alt, isNot(p.bg));
      }
    }
  });

  for (final d in _designs) {
    testWidgets('الشكل $d: كل المقاسات بدون خروج عن الحدود', (t) async {
      await ready(t);
      for (final size in _sizes) {
        for (final dark in [false, true]) {
          for (final register in [false, true]) {
            await _open(t, d, size: size, dark: dark, register: register, bio: dark, still: true);
            expect(t.takeException(), isNull, reason: '$size dark=$dark register=$register');
            expect(find.byType(AuthShell), findsOneWidget);
          }
        }
        // لوحة المفاتيح مفتوحة، وخط مكبّر، وإنجليزي
        await _open(t, d, size: size, keyboard: size.height * 0.42, bio: true, still: true);
        expect(t.takeException(), isNull, reason: '$size keyboard');
        L.en = true;
        for (final register in [false, true]) {
          await _open(t, d, size: size, text: 1.5, register: register, bio: true, still: true);
          expect(t.takeException(), isNull, reason: '$size en 1.5 register=$register');
        }
        L.en = false;
      }
      await close(t);
    });

    testWidgets('الشكل $d: الدخول بالبريد والجوال، والخطأ، والبصمة وواتساب ونسيت كلمة المرور', (t) async {
      await ready(t);
      _answer = (p) => p.contains('login') ? (401, {'message': 'البيانات غير صحيحة'}) : (200, {'login_whatsapp': true});
      await _open(t, d, bio: true);
      final go = find.widgetWithText(AuthButton, 'تسجيل الدخول').last;
      if (d == 7) {
        for (final b in ['الدخول بالبريد', 'رقم الجوال', 'واتساب', 'بصمة الوجه']) {
          expect(_button(b), findsOneWidget);
        }
        await _tap(t, _button('الدخول بالبريد'));
      } else {
        expect(_button(const [12, 15, 16].contains(d) ? 'واتساب' : 'الدخول بواتساب'), findsOneWidget);
        expect(
          const [12, 15, 16].contains(d) ? _button('بصمة الوجه') : find.byIcon(Icons.face_rounded),
          findsOneWidget,
        );
      }
      // زر حساب جديد: زر وليس نصاً
      expect(
        _button(switch (d) {
          6 => 'حساب جديد',
          15 => 'افتح حساب',
          _ => 'افتح حساب جديد',
        }),
        findsOneWidget,
      );
      // خانة فاضية أو بريد غلط: لا يُرسل شيء
      final next = d == 4 ? _button('التالي') : go;
      await _tap(t, next);
      expect(find.text('اكتب بريداً إلكترونياً صحيحاً'), findsOneWidget);
      await t.enterText(find.byType(TextFormField).first, 'name@example.com');
      if (d == 4) {
        await _tap(t, next);
        expect(find.text('name@example.com'), findsOneWidget); // يشوف اللي كتبه
      }
      expect(_button('نسيت كلمة المرور؟'), findsOneWidget);
      await t.enterText(find.byType(TextFormField).last, 'wrong1234');
      expect(_sent.where((x) => x.$1.contains('login')), isEmpty);
      await _tap(t, go);
      await _wait(t);
      var login = _sent.where((x) => x.$1.startsWith('POST') && x.$1.contains('login')).toList();
      expect(login, hasLength(1));
      expect(login.first.$2, allOf(contains('name@example.com'), contains('wrong1234')));
      expect(find.text('البيانات غير صحيحة'), findsOneWidget);
      expect(find.text('name@example.com'), findsWidgets); // ما ضاع اللي كتبه

      // برقم الجوال
      if (d == 4) await _tap(t, find.byIcon(Icons.arrow_back_rounded));
      await _tap(t, _button('الدخول برقم الجوال'));
      await t.enterText(find.byType(TextFormField).first, '٥٠٠٠٠٠٠٠');
      if (d == 4) {
        await _tap(t, _button('التالي'));
        await t.enterText(find.byType(TextFormField).last, 'wrong1234');
      }
      await _tap(t, go);
      await _wait(t);
      login = _sent.where((x) => x.$1.startsWith('POST') && x.$1.contains('login')).toList();
      expect(login, hasLength(2));
      expect(login.last.$2, allOf(contains('50000000'), contains('KW')));

      // نجح الدخول: تُغلق الصفحة وترجع true (بدون سؤال البصمة لنفس الحساب يُختبر في النافذة)
      _answer = (p) => p.contains('login')
          ? (
              200,
              {
                'message': 'أهلاً',
                'customer': {'id': 1, 'full_name': 'م', 'email': 'a@b.co'},
              },
            )
          : (200, {'login_whatsapp': true});
      await _tap(t, go);
      await _wait(t, 6);
      if (find.text('ليس الآن').evaluate().isNotEmpty) await _tap(t, find.text('ليس الآن'));
      await _wait(t, 6);
      expect(_result, isTrue);
      await close(t);
    });

    testWidgets('الشكل $d: حساب جديد كامل، ورجوع لتسجيل الدخول', (t) async {
      await ready(t);
      _answer = (p) => p.contains('register')
          ? (
              422,
              {
                'error': {
                  'message': 'راجع الخانات',
                  'fields': {
                    'email': ['هذا البريد مسجّل من قبل'],
                  },
                },
              },
            )
          : (200, {'login_whatsapp': true});
      await _open(t, d);
      await _tap(
        t,
        _button(switch (d) {
          6 => 'حساب جديد',
          15 => 'افتح حساب',
          _ => 'افتح حساب جديد',
        }),
      );
      const values = ['محمد العلي', 'name@example.com', '50000000', 'abcd1234', 'abcd1234'];
      for (var i = 0; i < 5; i++) {
        final f = d == 4 ? find.byType(TextFormField) : find.byType(TextFormField).at(i);
        await t.ensureVisible(f);
        await t.enterText(f, values[i]);
        await t.pump(const Duration(milliseconds: 50));
        if (d == 4 && i < 4) await _tap(t, _button('التالي'));
      }
      if (d == 12) expect(find.byIcon(Icons.check_rounded), findsNWidgets(5));
      await _tap(t, _button('إنشاء الحساب'));
      expect(find.text('يجب الموافقة على الشروط والأحكام.'), findsOneWidget);
      expect(_sent.where((x) => x.$1.contains('register')), isEmpty);
      await _tap(t, find.byType(Checkbox));
      // الشروط تنفتح داخل التطبيق، والإغلاق يرجع للنموذج كما هو
      await _tap(t, find.text('الشروط والأحكام'));
      final page = find.byType(InfoPageScreen);
      expect(page, findsOneWidget);
      await _tap(t, find.descendant(of: page, matching: find.byIcon(Icons.close_rounded)));
      await _wait(t, 5);
      expect(page, findsNothing);
      expect(t.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);
      await _tap(t, _button('إنشاء الحساب'));
      await _wait(t);
      final r = _sent.where((x) => x.$1.contains('register')).toList();
      expect(r, hasLength(1));
      expect(r.first.$2, allOf(contains('محمد العلي'), contains('name@example.com'), contains('50000000')));
      expect(find.text('هذا البريد مسجّل من قبل'), findsOneWidget); // و«خطوة بخطوة» يرجع لخانة البريد

      if (d == 4) await _tap(t, find.byIcon(Icons.arrow_back_rounded));
      await _tap(
        t,
        _button(switch (d) {
          6 => 'تسجيل الدخول',
          15 => 'سجّل دخولك',
          _ => 'عندي حساب، سجّل دخولي',
        }),
      );
      expect(find.byType(Checkbox), findsNothing);
      await _tap(t, find.byIcon(Icons.close_rounded));
      await _wait(t, 5);
      expect(_result, isFalse);
      await close(t);
    });
  }

  testWidgets('بدون واتساب وبدون بصمة: لا يبقى «أو» ولا مكان فاضي', (t) async {
    await ready(t);
    _answer = (_) => (200, {'login_whatsapp': false});
    await t.runAsync(() => StoreSettings.get(fresh: true));
    for (final d in _designs) {
      await _open(t, d, still: true);
      expect(find.byType(AuthOr), findsNothing, reason: '$d');
      expect(find.byType(AuthWhatsApp), findsNothing, reason: '$d');
      expect(find.byIcon(Icons.face_rounded), findsNothing, reason: '$d');
    }
    await close(t);
  });

  // ملاحظات مراجعة 31 ديسمبر
  bool covered(WidgetTester t) =>
      find
          .descendant(of: find.byType(AuthShell), matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>))
          .evaluate()
          .length >
      1;

  for (final d in [1, 7]) {
    testWidgets('الشكل $d: غطاء الساعة يظهر مع النزول، ويثبت وقت الكتابة، ويروح مع تبديل النموذج', (t) async {
      await ready(t);
      await _open(t, d, register: true, still: true, keyboard: 340);
      expect(covered(t), false);
      await t.drag(find.byType(SingleChildScrollView).first, const Offset(0, -300));
      await _wait(t);
      expect(covered(t), true);
      await t.enterText(
        find.byType(TextFormField).at(1),
        'very.very.very.very.long.address.for.someone@example-company.com',
      );
      await _wait(t);
      expect(covered(t), true);
      await _tap(t, _button('عندي حساب، سجّل دخولي'));
      expect(covered(t), false);
      await close(t);
    });
  }

  // بلاغ المالك 31 ديسمبر: السحب كان يسكّر لوحة المفاتيح ويهز الصفحة، فما يوصل للخانة اللي بعدها
  for (final d in _designs.where((d) => d != 4)) {
    testWidgets('الشكل $d: النزول ولوحة المفاتيح مفتوحة يوصل لكل الخانات والزر بدون ما تتسكر أو تهتز', (t) async {
      await ready(t);
      for (final size in const [Size(320, 568), Size(393, 852), Size(844, 390), Size(834, 1194)]) {
        await _open(t, d, size: size, register: true, still: true);
        final list = find.byWidgetPredicate((w) => w is SingleChildScrollView || w is CustomScrollView).last;
        final field = find.byType(TextFormField);
        await t.showKeyboard(field.first);
        final up = size.height * (size.height < 500 ? 0.5 : 0.42);
        t.view
          ..viewInsets = FakeViewPadding(bottom: up)
          ..padding = FakeViewPadding(top: t.view.padding.top);
        await _wait(t);
        final pos = t
            .state<ScrollableState>(find.descendant(of: list, matching: find.byType(Scrollable)).first)
            .position;
        // السحب خطوة خطوة: الصفحة تمشي مع الإصبع لتحت بس، والكتابة باقية في نفس الخانة
        final g = await t.startGesture(Offset(size.width / 2, size.height - up - 30));
        var last = pos.pixels;
        for (var i = 0; i < 12; i++) {
          await g.moveBy(const Offset(0, -12));
          await t.pump(const Duration(milliseconds: 16));
          expect(pos.pixels, greaterThanOrEqualTo(last), reason: '$size');
          last = pos.pixels;
          expect(t.state<EditableTextState>(find.byType(EditableText).first).widget.focusNode.hasFocus, true);
        }
        await g.up();
        await _wait(t);
        pos.jumpTo(pos.maxScrollExtent);
        await t.pump();
        // آخر خانة وزر الإنشاء فوق لوحة المفاتيح، والخانة تنضغط
        expect(t.getRect(_button('إنشاء الحساب')).bottom, lessThan(size.height - up), reason: '$size');
        await Scrollable.ensureVisible(t.element(field.last), alignment: 0.8);
        await t.pump();
        await t.tap(field.last);
        await _wait(t);
        expect(t.state<EditableTextState>(find.byType(EditableText).last).widget.focusNode.hasFocus, true);
        expect(t.takeException(), isNull);
        // الضغط على مكان فاضي يسكّرها
        FocusManager.instance.primaryFocus?.unfocus();
        await t.pump();
        await t.showKeyboard(field.first);
        await _wait(t);
        await Scrollable.ensureVisible(t.element(find.text('الاسم الكامل').first), alignment: 0.5);
        await t.pump();
        await t.tap(find.text('الاسم الكامل').first);
        await _wait(t);
        expect(t.state<EditableTextState>(find.byType(EditableText).first).widget.focusNode.hasFocus, false);
      }
      await close(t);
    });
  }

  for (final en in [false, true]) {
    testWidgets('العلم والرمز على يسار الرقم في كل الأشكال (${en ? 'إنجليزي' : 'عربي'})', (t) async {
      await ready(t);
      L.en = en;
      for (final d in _designs.where((d) => d != 4)) {
        for (final size in const [Size(320, 568), Size(393, 852)]) {
          await _open(t, d, size: size, register: true, still: true);
          final tel = find.byType(TextFormField).at(2);
          await t.enterText(tel, '50000000');
          await _wait(t, 1);
          final box = t.getRect(tel);
          final code = t.getRect(find.descendant(of: tel, matching: find.text('+965')));
          final e = t.renderObject<RenderBox>(find.descendant(of: tel, matching: find.byType(EditableText)));
          final x = e.localToGlobal(Offset.zero).dx;
          expect(code.left, lessThan(box.center.dx), reason: '$d $size');
          expect(code.right, lessThanOrEqualTo(x), reason: '$d $size');
          final edit = t.widget<EditableText>(find.descendant(of: tel, matching: find.byType(EditableText)));
          expect((edit.textAlign, edit.textDirection), (TextAlign.left, TextDirection.ltr));
          expect(t.takeException(), isNull);
        }
      }
      await close(t);
    });
  }

  for (final d in _designs.where((d) => d != 4)) {
    testWidgets('الشكل $d: «التالي» في لوحة المفاتيح ينقل للخانة اللي بعدها', (t) async {
      await ready(t);
      await _open(t, d, register: true, still: true);
      for (var i = 0; i < 4; i++) {
        await t.showKeyboard(find.byType(TextFormField).at(i));
        await t.testTextInput.receiveAction(TextInputAction.next);
        await t.pump();
        final next = t.state<EditableTextState>(find.byType(EditableText).at(i + 1));
        expect(next.widget.focusNode.hasFocus, true, reason: 'بعد الخانة $i');
      }
      await close(t);
    });
  }

  testWidgets('«تم» مرتين: طلب واحد فقط', (t) async {
    await ready(t);
    await _open(t, 1, still: true);
    await t.enterText(find.byType(TextFormField).at(0), 'name@example.com');
    await t.enterText(find.byType(TextFormField).at(1), 'x');
    _sent.clear();
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pump();
    await t.showKeyboard(find.byType(TextFormField).at(1));
    await t.testTextInput.receiveAction(TextInputAction.done);
    await _wait(t);
    expect(_sent.where((e) => e.$1.contains('login')).length, 1);
    await close(t);
  });

  testWidgets('الشكل 4: بصمة بكلمة مرور قديمة ترجع بدولة الرقم، والرجوع يمسح الرسالة', (t) async {
    await ready(t);
    _answer = (p) => p.contains('login') ? (401, {'message': 'no'}) : (200, {'login_whatsapp': true});
    await _open(
      t,
      4,
      still: true,
      bio: true,
      account: {'email': null, 'phone': '512345678', 'country': 'SA', 'password': 'x'},
    );
    await _tap(t, find.byIcon(Icons.face_rounded));
    expect(find.text('+966 512345678'), findsOneWidget);
    expect(find.byIcon(Icons.error_rounded), findsOneWidget);
    await t.enterText(find.byType(TextFormField), 'new1');
    _sent.clear();
    await _tap(t, _button('تسجيل الدخول'));
    expect(_sent.singleWhere((e) => e.$1.contains('login')).$2, contains('"phone_country":"SA"'));
    expect(find.byIcon(Icons.error_rounded), findsOneWidget);
    await _tap(t, find.byIcon(Icons.arrow_back_rounded));
    expect(find.byIcon(Icons.error_rounded), findsNothing);
    await close(t);
  });

  for (final d in [12, 15, 16]) {
    testWidgets('الشكل $d: رسالة بسطرين على الشاشات العريضة ومع الخط المكبّر بدون قص', (t) async {
      await ready(t);
      _answer = (p) => p.contains('login') ? (401, {'message': 'no'}) : (200, {'login_whatsapp': true});
      for (final (s, kb, text) in const [
        (Size(852, 393), 0.0, 1.0),
        (Size(932, 430), 0.0, 1.0),
        (Size(1376, 1032), 420.0, 1.0),
        (Size(852, 393), 0.0, 2.0),
        (Size(852, 393), 0.0, 3.0),
      ]) {
        await _open(t, d, size: s, keyboard: kb, text: text, still: true, bio: true);
        await _tap(t, find.byIcon(Icons.face_rounded));
        expect(t.takeException(), null, reason: '$s $kb $text');
        await _tap(t, _button('تسجيل الدخول').last);
        expect(t.takeException(), null, reason: '$s $kb $text بعد الضغط');
      }
      await close(t);
    });
  }

  testWidgets('الشكل 12: تعديل كلمة المرور يشيل علامة الصح من التأكيد', (t) async {
    await ready(t);
    await _open(t, 12, register: true, still: true);
    bool done() => t.widgetList<AuthNumber>(find.byType(AuthNumber)).firstWhere((n) => n.number == 5).done;
    await t.enterText(find.byType(TextFormField).at(3), 'Pass-1234');
    await t.enterText(find.byType(TextFormField).at(4), 'Pass-1234');
    await t.pump();
    expect(done(), true);
    await t.enterText(find.byType(TextFormField).at(3), 'Pass-12345');
    await t.pump();
    expect(done(), false);
    await close(t);
  });

  testWidgets('الشكل 6: اسم المتجر في الخلفية مع أكبر خط', (t) async {
    await ready(t);
    for (final s in const [Size(320, 568), Size(393, 852)]) {
      await _open(t, 6, size: s, text: 3, still: true);
      expect(t.takeException(), null);
    }
    await close(t);
  });

  testWidgets('السلاسة: الحركة تنقل الصور فقط، وتقف وقت الكتابة وفي الأشكال الثانية', (t) async {
    await ready(t);
    Future<Map<String, int>> frames() async {
      final n = <String, int>{};
      debugOnRebuildDirtyWidget = (e, _) => n.update('${e.widget.runtimeType}', (v) => v + 1, ifAbsent: () => 1);
      for (var i = 0; i < 10; i++) {
        await t.pump(const Duration(milliseconds: 16));
      }
      debugOnRebuildDirtyWidget = null;
      return n;
    }

    for (final d in _designs) {
      await _open(t, d);
      await t.pump(const Duration(seconds: 1));
      final n = await frames();
      expect(n.keys.toSet().difference({'AnimatedBuilder'}), isEmpty, reason: '$d $n');
      if (d == 1) {
        expect(n, isNotEmpty);
      } else {
        expect(n, isEmpty, reason: '$d');
        expect(t.binding.hasScheduledFrame, isFalse, reason: '$d'); // ثابتة: لا ترسم بدون سبب
      }
    }
    await _open(t, 1, keyboard: 340);
    await t.pump(const Duration(seconds: 1));
    expect(await frames(), isEmpty);
    await _open(t, 1, still: true);
    await t.pump(const Duration(seconds: 1));
    expect(await frames(), isEmpty);
    await close(t);
  });

  // صور لوحة التحكم والمراجعة: SHOTS=/مجلد flutter test --plain-name صور test/auth_designs_test.dart
  final out = Platform.environment['SHOTS'];
  testWidgets('لقطات', skip: out == null, (t) async {
    await ready(t);
    Future<void> shot(String name, double dpr) async {
      // الصور تُفك خارج وقت الاختبار
      for (var i = 0; i < 6; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
        await t.pump(const Duration(milliseconds: 60));
      }
      await t.runAsync(() async {
        final b = _root.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final im = await b.toImage(pixelRatio: dpr);
        final data = await im.toByteData(format: ui.ImageByteFormat.png);
        File('$out/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
      });
    }

    final only = Platform.environment['ONLY']?.split(',').map(int.parse).toSet();
    for (final d in AuthDesigns.styles.where((x) => only == null || only.contains(x))) {
      for (final (n, size) in [
        ('m', const Size(390, 800)),
        ('s', const Size(320, 568)),
        ('l', const Size(852, 393)),
        ('p', const Size(1024, 1366)),
        ('w', const Size(1366, 1024)),
      ]) {
        for (final dark in [false, true]) {
          for (final register in [false, true]) {
            final small = n == 'm' || n == 's';
            if (!small && register != dark) continue;
            await _open(t, d, size: size, dark: dark, register: register, bio: true, dpr: small ? 1.5 : 0.6);
            await shot('$d-$n-${dark ? 'd' : 'l'}-${register ? 'reg' : 'in'}', small ? 1.5 : 0.6);
            if (register && small && d != 0) {
              final f = find.byType(TextFormField);
              await _open(t, d, size: size, dark: dark, register: true, keyboard: size.height * 0.42, dpr: 1.5);
              await t.showKeyboard(f.at(d == 4 ? 0 : 1));
              await shot('$d-$n-${dark ? 'd' : 'l'}-kb', 1.5);
              if (d != 4) {
                await t.showKeyboard(f.at(3));
                await shot('$d-$n-${dark ? 'd' : 'l'}-kb4', 1.5);
              }
            }
            if (register && n == 's' && d != 0) {
              await t.drag(find.byType(TextFormField).first, const Offset(0, -330));
              await shot('$d-s-${dark ? 'd' : 'l'}-down', 1.5);
            }
          }
        }
      }
      if (d == 7 || d == 4) {
        for (final dark in [false, true]) {
          await _open(t, d, size: const Size(390, 800), dark: dark, bio: true, dpr: 1.5);
          if (d == 4) await t.enterText(find.byType(TextFormField), 'name@example.com');
          await _tap(t, _button(d == 7 ? 'الدخول بالبريد' : 'التالي'));
          await shot('$d-m-${dark ? 'd' : 'l'}-two', 1.5);
        }
      }
    }
    await close(t);
  });
}
