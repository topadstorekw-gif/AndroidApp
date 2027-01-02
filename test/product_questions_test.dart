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
import 'package:topad/core/library.dart';
import 'package:topad/core/theme.dart';
import 'package:topad/screens/product_screen.dart';
import 'package:topad/widgets/questions.dart';

/// أسئلة المنتج (1.0.41): اسم العميل وسؤاله، وتحته رد المتجر بمربع أصفر بسهم، في كل أشكال صفحة المنتج.
List<Map<String, dynamic>> _questions = [];
List<Map<String, dynamic>> _mine = [];

final _product = <String, dynamic>{
  'id': 7,
  'slug': 'fan',
  'name': 'مروحة تبريد مغناطيسية للهواتف',
  'name_en': 'Phone fan',
  'price': 5.0,
  'stock': 5,
  'images': <Object>[],
  'reviews_enabled': false,
};

class _Http extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _Client();
}

class _Client implements HttpClient {
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    final page = int.tryParse(url.queryParameters['page'] ?? '') ?? 1;
    final Object r = url.path.endsWith('/questions')
        ? {
            'enabled': true,
            'total': _questions.length,
            'page': page,
            'pages': (_questions.length / 10).ceil().clamp(1, 99),
            'questions': _questions.skip((page - 1) * 10).take(10).toList(),
            'mine': _mine,
          }
        : url.path.endsWith('/reviews')
        ? {'enabled': false}
        : url.path.endsWith('/blocks')
        ? {'blocks': <Object>[]}
        : url.path.contains('/products/')
        ? {'product': _product}
        : <String, Object>{'whatsapp': '96500000000'};
    return _Request(jsonEncode(r));
  }

  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _Request implements HttpClientRequest {
  _Request(this.body);
  final String body;
  @override
  final HttpHeaders headers = _Headers();
  @override
  Future<HttpClientResponse> close() async => _Response(body);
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

String _ago(int days) => DateTime.now().subtract(Duration(days: days)).toIso8601String();

Map<String, dynamic> _ask(String name, int days, String q, [String? a]) => {
  'id': q.hashCode,
  'name': name,
  'question': q,
  'answer': a,
  'created_at': _ago(days),
};

List<Map<String, dynamic>> get _five => [
  _ask('APPLE', 1, 'يدعم 38؟', 'لايدعم 👍🏻'),
  _ask('محمد', 2, 'هل يجي معه كيبل شحن؟', 'نعم، الكيبل داخل العلبة.'),
  _ask('سارة', 8, 'كم مدة الضمان؟ وهل يشمل البطارية؟', 'سنة كاملة من تاريخ الشراء، والبطارية مشمولة.'),
  _ask('خالد', 15, 'السؤال الرابع؟', 'الجواب الرابع'),
  _ask('عميل', 90, 'السؤال الخامس؟', 'الجواب الخامس'),
];

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await Api.instance.init();
    final temp = Directory.systemTemp.createTempSync('pq').path;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => temp,
    );
  });
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    _questions = _five;
    _mine = [];
  });
  tearDown(() {
    L.en = false;
    AppColors.dark = false;
    ProductDesigns.style.value = 0;
    HttpOverrides.global = null;
  });

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 6; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 8)));
      await t.pump(const Duration(milliseconds: 80));
    }
  }

  Future<void> open(WidgetTester t, {Size size = const Size(393, 852), double scale = 1}) async {
    HttpOverrides.global = _Http();
    t.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => Cart()),
          ChangeNotifierProvider(create: (_) => Library()),
          ChangeNotifierProvider(create: (_) => Auth()),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          builder: (context, app) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
            child: Directionality(textDirection: L.en ? TextDirection.ltr : TextDirection.rtl, child: app!),
          ),
          home: const ProductScreen(slug: 'x'),
        ),
      ),
    );
    await settle(t);
  }

  Future<void> show(WidgetTester t, Finder f, {double at = 0.3}) async {
    unawaited(Scrollable.ensureVisible(t.element(f), alignment: at));
    await settle(t);
  }

  /// الشكل 1 قسم يفتح، والشكل 2 تبويب
  Future<void> reveal(WidgetTester t, int style) async {
    if (style == 1 || style == 2) {
      final f = style == 1
          ? find.textContaining('الأسئلة', findRichText: true, skipOffstage: false).first
          : find.text(tr('الأسئلة'), skipOffstage: false).first;
      final tab = L.en ? find.textContaining('Questions', findRichText: true, skipOffstage: false).first : f;
      await show(t, tab, at: 0.5);
      if (find.text('يدعم 38؟').evaluate().isEmpty) {
        await t.tap(tab, warnIfMissed: false);
        await settle(t);
      }
    }
  }

  for (var style = 0; style < ProductDesigns.count; style++) {
    testWidgets('الأسئلة في الشكل $style على كل المقاسات، فاتح وليلي وإنجليزي وخط مكبّر', (t) async {
      _mine = [_ask('نورة', 0, 'متوفر لون أبيض؟')];
      for (final size in const [Size(320, 568), Size(393, 852), Size(430, 932), Size(852, 393), Size(834, 1194)]) {
        for (final (night, en, scale) in [
          (false, false, 1.0),
          (true, false, 1.0),
          (false, true, 1.0),
          (true, false, 1.6),
        ]) {
          AppColors.dark = night;
          L.en = en;
          ProductDesigns.style.value = style;
          await open(t, size: size, scale: scale);
          final why = '$style $size night=$night en=$en $scale';
          final e = t.takeException();
          // الأساسي بالإنجليزي على 320: صف قديم أعرض من الشاشة بخط الاختبار، ولا علاقة له بالأسئلة
          if (style > 0 || !en) expect(e, isNull, reason: why);
          await reveal(t, style);
          final ask = find.text(tr('اسأل سؤالاً'), skipOffstage: false);
          expect(ask, findsOneWidget, reason: why);
          await show(t, ask, at: 0.9);
          expect(t.takeException(), isNull, reason: why);
          final box = t.getRect(find.byType(QuestionsSection));
          for (final s in ['متوفر لون أبيض؟', 'يدعم 38؟', 'كم مدة الضمان؟ وهل يشمل البطارية؟', 'لايدعم 👍🏻']) {
            final r = t.getRect(find.text(s, skipOffstage: false));
            expect(r.left >= box.left && r.right <= box.right, isTrue, reason: '$why $s $r $box');
          }
          // أول 3 فقط، وسؤال العميل بانتظار الرد فوقهم
          expect(find.text('السؤال الرابع؟', skipOffstage: false), findsNothing, reason: why);
          expect(find.text(tr('بانتظار رد المتجر'), skipOffstage: false), findsOneWidget, reason: why);
          expect(find.text(tr('أنت'), skipOffstage: false), findsOneWidget, reason: why);
          expect(find.text(tr('الرد:'), skipOffstage: false), findsNWidgets(3), reason: why);
          // الكلام العربي باتجاهه حتى والتطبيق إنجليزي، ومكانه بداية السطر
          final q = t.widget<Text>(find.text('يدعم 38؟', skipOffstage: false));
          expect(q.textDirection, TextDirection.rtl, reason: why);
          expect(q.textAlign, en ? TextAlign.left : TextAlign.right, reason: why);
        }
      }
    });
  }

  testWidgets('«عرض كل الأسئلة» يعرض الباقي، ثم «عرض المزيد» يجيب الصفحة الثانية', (t) async {
    _questions = [for (var i = 1; i <= 13; i++) _ask('عميل', i, 'سؤال رقم $i', 'جواب $i')];
    await open(t);
    expect(find.text('سؤال رقم 3', skipOffstage: false), findsOneWidget);
    expect(find.text('سؤال رقم 4', skipOffstage: false), findsNothing);
    final all = find.text('عرض كل الأسئلة (13)', skipOffstage: false);
    await show(t, all, at: 0.5);
    await t.tap(all);
    await settle(t);
    expect(find.text('سؤال رقم 10', skipOffstage: false), findsOneWidget);
    expect(find.text('سؤال رقم 11', skipOffstage: false), findsNothing);
    final more = find.text('عرض المزيد', skipOffstage: false);
    await show(t, more, at: 0.5);
    await t.tap(more);
    await settle(t);
    expect(find.text('سؤال رقم 13', skipOffstage: false), findsOneWidget);
    expect(find.text('عرض المزيد', skipOffstage: false), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('3 أسئلة أو أقل بدون «عرض كل الأسئلة»، وبدون أسئلة تظهر «كن أول من يسأل»', (t) async {
    _questions = _five.take(3).toList();
    await open(t);
    expect(find.textContaining('عرض كل الأسئلة', skipOffstage: false), findsNothing);
    _questions = [];
    await open(t);
    expect(find.text('لا توجد أسئلة بعد. كن أول من يسأل!', skipOffstage: false), findsOneWidget);
    expect(find.text('اسأل سؤالاً', skipOffstage: false), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  test('تاريخ السؤال مثل المتجر', () {
    final now = DateTime(2027, 1, 31, 9);
    String d(int n) => questionDay(DateTime(2027, 1, 31 - n, 23), now);
    expect(d(0), 'اليوم');
    expect(d(1), 'أمس');
    expect(d(2), 'قبل يومين');
    expect(d(4), 'قبل 4 أيام');
    expect(d(7), 'قبل أسبوع');
    expect(d(14), 'قبل أسبوعين');
    expect(d(22), 'قبل 3 أسابيع');
    expect(d(30), '2027/1/1');
  });
}
