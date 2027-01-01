import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
// ignore: depend_on_referenced_packages
import 'package:file/local.dart';
// ignore: depend_on_referenced_packages
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:topad/core/api.dart';
import 'package:topad/core/auth.dart';
import 'package:topad/core/i18n.dart';
import 'package:topad/core/theme.dart';
import 'package:topad/screens/auth_screen.dart';
import 'package:topad/screens/info_page_screen.dart';
import 'package:topad/widgets/common.dart';

/// صفحات «معلومات» داخل التطبيق: المحتوى بدون رأس الموقع، زر الإغلاق، الروابط بينها، والخطأ وإعادة المحاولة
const _pages = {
  '/page/contact': (
    'تواصل معنا',
    '<p>يسعدنا تواصلك معنا.</p><div class="pg-contact">'
        '<a class="pg-btn pg-wa" href="https://wa.me/96550000000"><svg></svg><span><b>واتساب</b><small>الأسرع للرد</small></span></a>'
        '<a class="pg-btn" href="tel:+96550000000"><span><b>اتصال</b><small dir="ltr">+965 50000000</small></span></a>'
        '<a class="pg-btn" href="mailto:name@example.com"><span><b>البريد الإلكتروني</b><small>name@example.com</small></span></a></div>'
        '<h3>أوقات العمل</h3><p>يومياً من 10 صباحاً حتى 10 مساءً.</p>',
  ),
  '/page/shipping': (
    'الشحن والتوصيل',
    '<p>نوصّل طلبك.</p><div class="pg-table"><table><thead><tr><th>الدولة / الطريقة</th><th>السعر</th><th>المدة</th><th>التوصيل المجاني</th></tr></thead>'
        '<tbody><tr><td>الكويت — توصيل سريع</td><td>2.000 د.ك</td><td>2-3 ساعات</td><td>مجاني فوق 20.000 د.ك</td></tr>'
        '<tr><td>السعودية</td><td>5.000 د.ك لأول كيلو + 1.500 د.ك لكل كيلو إضافي</td><td>3 أيام</td><td>—</td></tr></tbody></table></div>'
        '<ul><li>تبدأ المدة من تأكيد الطلب.</li></ul>',
  ),
  '/page/faq': ('الأسئلة الشائعة', '<h3>كم مدة التوصيل؟</h3><p><a href="/page/shipping">الشحن والتوصيل</a></p>'),
  '/page/rich': (
    'محتوى',
    '<p><span style="color: rgb(15, 17, 17); background-color: #fff">نص ملوّن</span></p>'
        '<p style="text-align: center; color: #000">وسط</p><p><img src="/uploads/a.png" style="width: 33%"></p>'
        '<iframe src="https://www.youtube.com/embed/x"></iframe><p><a href="#top">لفوق</a></p><p><a href="/account#orders">طلباتي</a></p>',
  ),
};

int _fail = 0;

String _html(String title, String body) =>
    '<html><body><header>رأس الموقع</header><h1 class="pg-title">$title</h1><div class="pg-body">$body</div>'
    '<p class="pg-updated">آخر تحديث: 1 يناير 2027</p><footer>فوتر الموقع</footer></body></html>';

class _Http extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _Client();
}

class _Client implements HttpClient {
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async => _Request(url.path);
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _Request implements HttpClientRequest {
  _Request(this.path);
  final String path;
  @override
  final HttpHeaders headers = _Headers();
  @override
  Future<HttpClientResponse> close() async {
    if (_fail > 0) {
      final code = _fail;
      _fail = 0;
      return _Response(code, 'x');
    }
    final p = _pages[path];
    return p == null ? _Response(404, 'x') : _Response(200, _html(p.$1, p.$2));
  }

  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _Headers implements HttpHeaders {
  @override
  void forEach(void Function(String name, List<String> values) action) => action('content-type', ['text/html']);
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

/// للصور فقط: شعار التطبيق بدل الشبكة
class _Photos implements BaseCacheManager {
  @override
  Stream<FileResponse> getFileStream(
    String url, {
    String? key,
    Map<String, String>? headers,
    bool withProgress = false,
  }) => Stream.value(FileInfo(const LocalFileSystem().file('assets/logo.png'), FileSource.Cache, DateTime(2030), url));
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 12; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
    await t.pump(const Duration(milliseconds: 60));
  }
}

Future<void> _start(WidgetTester t, String path, {Size size = const Size(390, 844), double text = 1}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    ChangeNotifierProvider(
      create: (_) => Auth(),
      child: MaterialApp(
        theme: AppColors.dark ? ThemeData.dark() : ThemeData.light(),
        builder: (_, child) => Directionality(
          textDirection: L.en ? TextDirection.ltr : TextDirection.rtl,
          child: MediaQuery(
            data: MediaQueryData(size: size, textScaler: TextScaler.linear(text)),
            child: child!,
          ),
        ),
        home: Builder(
          builder: (c) => Scaffold(
            body: TextButton(
              onPressed: () => openInfoPage(c, path, title: 'اسم الصفحة'),
              child: const Text('افتح'),
            ),
          ),
        ),
      ),
    ),
  );
  await t.tap(find.text('افتح'));
  await _settle(t);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    HttpOverrides.global = _Http();
    CachedNetworkImageProvider.defaultCacheManager = _Photos();
    await Api.instance.init();
  });
  setUp(() {
    HttpOverrides.global = _Http();
    _fail = 0;
  });
  tearDown(() => AppColors.dark = false);

  testWidgets('المحتوى يظهر بدون رأس الموقع، والإغلاق يرجع لمكانه', (t) async {
    await _start(t, '/page/contact');
    expect(find.text('تواصل معنا'), findsOneWidget);
    expect(find.text('واتساب'), findsOneWidget);
    expect(find.text('\u200E+965 50000000'), findsOneWidget);
    expect(find.text('آخر تحديث: 1 يناير 2027'), findsOneWidget);
    expect(find.textContaining('رأس الموقع'), findsNothing);
    expect(find.textContaining('فوتر الموقع'), findsNothing);
    await t.tap(find.byIcon(Icons.close_rounded));
    await _settle(t);
    expect(find.byType(InfoPageScreen), findsNothing);
    expect(find.text('افتح'), findsOneWidget);
  });

  testWidgets('رابط لصفحة ثانية ينفتح فوقها بسهم رجوع', (t) async {
    await _start(t, '/page/faq');
    await t.tapAt(t.getCenter(find.textContaining('الشحن والتوصيل', findRichText: true).first));
    await _settle(t);
    expect(find.text('الكويت — توصيل سريع'), findsOneWidget);
    expect(find.text('مجاني فوق 20.000 د.ك'), findsOneWidget);
    expect(find.text('التوصيل المجاني'), findsOneWidget, reason: '— لا يظهر له سطر');
    expect(find.byIcon(Icons.close_rounded), findsNothing);
    await t.tap(find.byType(BackButton));
    await _settle(t);
    expect(find.text('الأسئلة الشائعة'), findsOneWidget);
  });

  testWidgets('خطأ ثم إعادة المحاولة، والصفحة المخفية لها رسالتها', (t) async {
    _fail = 500;
    await _start(t, '/page/contact');
    expect(find.text('اسم الصفحة'), findsOneWidget);
    await t.tap(find.text('إعادة المحاولة'));
    await _settle(t);
    expect(find.text('واتساب'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await _start(t, '/page/hidden');
    expect(find.text('هذه الصفحة غير متوفرة الآن.'), findsOneWidget);
  });

  test('ألوان المحرر تنشال، والمحاذاة وعرض الصورة يبقون', () {
    final body = InfoPage.parse(_html('', _pages['/page/rich']!.$2))!.body;
    expect(body, isNot(contains('color')));
    expect(body, contains('text-align: center'));
    expect(body, contains('width: 33%'));
  });

  testWidgets('الصورة بالعرض المختار، والفيديو له زر، ورابط # ما يقفل الصفحة', (t) async {
    await _start(t, '/page/rich');
    expect(t.getSize(find.byType(NetImage)).width, closeTo((390 - 36) * .33, 2));
    expect(find.text('مشاهدة الفيديو'), findsOneWidget);
    await t.tapAt(t.getTopRight(find.text('لفوق', findRichText: true)) + const Offset(-8, 12));
    await _settle(t);
    expect(find.byType(InfoPageScreen), findsOneWidget);
  });

  testWidgets('«طلباتي» للزائر: تسجيل الدخول أولاً', (t) async {
    await _start(t, '/page/rich');
    await t.tapAt(t.getTopRight(find.text('طلباتي', findRichText: true)) + const Offset(-8, 12));
    await _settle(t);
    expect(find.byType(AuthScreen), findsOneWidget);
  });

  testWidgets('كل المقاسات فاتح وليلي وخط مكبّر بدون تجاوز', (t) async {
    for (final dark in [false, true]) {
      AppColors.dark = dark;
      for (final size in const [Size(320, 568), Size(390, 844), Size(844, 390), Size(820, 1180), Size(1180, 820)]) {
        for (final text in [1.0, 1.6]) {
          for (final p in _pages.keys) {
            await _start(t, p, size: size, text: text);
            expect(t.takeException(), isNull, reason: '$p $size $text');
            await t.pumpWidget(const SizedBox());
          }
        }
      }
    }
  });
}
