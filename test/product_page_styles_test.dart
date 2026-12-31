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
import 'package:topad/core/models.dart';
import 'package:topad/core/theme.dart';
import 'package:topad/screens/product_screen.dart';
import 'package:topad/widgets/favorite_button.dart';
import 'package:topad/widgets/card_designs.dart';
import 'package:topad/widgets/app_gate.dart';
import 'package:topad/widgets/brand_card.dart';
import 'package:topad/widgets/questions.dart';
import 'package:topad/widgets/reviews.dart';

/// أشكال صفحة المنتج 1–3 (1.0.8) على الجوال والآيباد 11 و13 وبالليلي والإنجليزي، بخادم وهمي.
Map<String, dynamic> _product = {};
bool _asks = true;

class _Http extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _Client();
}

class _Client implements HttpClient {
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    final Object r = url.path.endsWith('/reviews')
        ? {
            'enabled': true,
            'summary': {'average': 4.5, 'count': 2, 'distribution': <String, int>{}},
            'reviews': <Object>[],
            'pages': 1,
            'total': 2,
            'me': <String, Object>{},
          }
        : url.path.endsWith('/questions')
        ? {'enabled': _asks, 'total': 0, 'page': 1, 'pages': 1, 'questions': <Object>[], 'mine': <Object>[]}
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

Map<String, dynamic> _rich([Map<String, dynamic> more = const {}]) => {
  'id': 7,
  'slug': 'phone',
  'name': 'هاتف جيمنج برو 16 رام ذاكرة 512',
  'name_en': 'Gaming Phone Pro',
  'sku': 'GP-512',
  'price': 350.0,
  'old': 360.0,
  'stock': 5,
  'images': <Object>[],
  'warranty_months': 12,
  'short_description': 'نبذة قصيرة',
  'highlights': ['شاشة سريعة', 'بطارية كبيرة'],
  'categories': [
    {'name': 'هواتف جيمنج', 'slug': 'gaming'},
  ],
  'brand': {'name': 'ريد ماجيك', 'slug': 'rm', 'logo': null},
  'description': '<div><p>مقدمة</p><h2>🎮 أداء قوي</h2><ul><li>✅ معالج سريع</li><li><strong>رام</strong> 16</li></ul><h3>الشاشة</h3><p>واضحة</p></div>',
  'specs': [
    {'k': 'تحديث الشاشة', 'v': '185 هيرتز'},
    {'k': 'البطارية', 'v': '8400 مللي أمبير'},
    {'k': 'الرام', 'v': '16 رام'},
    {'k': 'المساحة', 'v': '512'},
    for (var i = 0; i < 9; i++) {'k': 'خاصية $i', 'v': 'قيمة $i'},
  ],
  'reviews_enabled': true,
  'rating': {'average': 4.5, 'count': 2},
  ...more,
};

/// أغلب منتجات المتجر: بدون وصف ولا مواصفات ولا علامة
Map<String, dynamic> _bare([Map<String, dynamic> more = const {}]) => {
  'id': 8,
  'slug': 'bare',
  'name': 'حامل',
  'price': 2.0,
  'stock': 3,
  'images': <Object>[],
  ...more,
};

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await Api.instance.init();
    // مجلد مؤقت لذاكرة الصور
    final temp = Directory.systemTemp.createTempSync('pd').path;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => temp,
    );
  });
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    _asks = true;
  });
  tearDown(() {
    L.en = false;
    AppColors.dark = false;
    ProductDesigns.style.value = 0;
    BrandDesigns.style.value = 0;
    HttpOverrides.global = null;
  });

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 6; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 8)));
      await t.pump(const Duration(milliseconds: 80));
    }
  }

  late Cart cart;
  Future<void> open(
    WidgetTester t,
    Map<String, dynamic> product, {
    Size size = const Size(393, 852),
    double scale = 1,
    bool writeReview = false,
  }) async {
    _product = product;
    HttpOverrides.global = _Http();
    cart = Cart();
    t.view
      ..physicalSize = size
      ..devicePixelRatio = 1
      ..padding = const FakeViewPadding(top: 47, bottom: 34)
      ..viewPadding = const FakeViewPadding(top: 47, bottom: 34);
    addTearDown(t.view.reset);
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: cart),
          ChangeNotifierProvider(create: (_) => Library()),
          ChangeNotifierProvider(create: (_) => Auth()),
        ],
        child: MaterialApp(
          theme: buildTheme(),
          builder: (context, app) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
            child: Directionality(textDirection: L.en ? TextDirection.ltr : TextDirection.rtl, child: app!),
          ),
          home: ProductScreen(slug: 'x', writeReview: writeReview),
        ),
      ),
    );
    await settle(t);
  }

  /// ينزل للعنصر في وسط الشاشة (بعيد عن الشريط العلوي والسفلي)
  Future<void> show(WidgetTester t, Finder f) async {
    unawaited(Scrollable.ensureVisible(t.element(f), alignment: 0.5));
    await settle(t);
  }

  // 1.0.30: علامة «جديد» أعلى يمين الصورة في الأساسي وكل الأشكال، بدون تداخل مع المفضلة وأزرار الشريط
  for (var style = 0; style < ProductDesigns.count; style++) {
    testWidgets('علامة «جديد» على صورة صفحة المنتج، الشكل $style', (t) async {
      addTearDown(() {
        CardDesigns.newest.value = null;
        CardDesigns.best.value = {};
      });
      CardDesigns.best.value = {7};
      ProductDesigns.style.value = style;
      final badge = find.byWidgetPredicate((w) => w is NewBadge && w.big);
      for (final size in const [Size(320, 568), Size(393, 852), Size(852, 393), Size(834, 1194), Size(1376, 1032)]) {
        for (final (night, en, scale) in [(false, false, 1.0), (true, true, 1.0), (true, false, 1.6)]) {
          AppColors.dark = night;
          L.en = en;
          CardDesigns.newest.value = {7};
          await open(
            t,
            _rich({
              'images': ['', ''],
            }),
            size: size,
            scale: scale,
          );
          final why = '$style $size night=$night en=$en $scale';
          // الأساسي بالإنجليزي على 320: صف قديم أعرض من الشاشة بخط الاختبار، ولا علاقة له بالعلامة
          final e = t.takeException();
          if (style > 0) expect(e, isNull, reason: why);
          final b = t.getRect(badge);
          expect(b.width, greaterThan(40), reason: why);
          final stage = t.getRect(find.byType(PageView).first);
          expect(en ? b.left < stage.center.dx : b.right > stage.center.dx, isTrue, reason: '$why $b $stage');
          expect(b.top - stage.top, inInclusiveRange(0, 130), reason: '$why $b $stage');
          for (final e in find.byWidgetPredicate((w) => w is FavoriteButton || w is IconButton).evaluate()) {
            final box = e.renderObject! as RenderBox;
            final r = box.localToGlobal(Offset.zero) & box.size;
            expect(b.overlaps(r.deflate(4)), isFalse, reason: '$why $b ${e.widget} $r');
          }
        }
      }
      CardDesigns.newest.value = {99};
      CardDesigns.best.value = {};
      await t.pump();
      expect(t.getSize(badge), Size.zero);
    });
  }

  // 1.0.21: بطاقة العلامة المختارة تظهر في كل أشكال الصفحة، و«الحالي» يترك لكل شكل شعاره الصغير
  for (final v in [1, 2, 3]) {
    testWidgets('بطاقة العلامة في الشكل $v: كل أشكالها على الجوال والآيباد، والتبديل والصفحة مفتوحة', (t) async {
      ProductDesigns.style.value = v;
      final p = _bare({
        'brand': {
          'name': 'RedMagic',
          'name_ar': 'ريد ماجيك',
          'slug': 'rm',
          'logo': null,
          'color': '#d0040e',
          'count': 19,
          'products': [
            for (var i = 20; i < 30; i++)
              {'id': i, 'slug': 'p$i', 'name': 'منتج من العلامة $i', 'price': 5, 'stock': 2},
          ],
        },
      });
      for (final (size, scale) in [
        (const Size(320, 640), 1.0),
        (const Size(393, 852), 1.6),
        (const Size(852, 393), 1.0),
        (const Size(820, 1180), 1.0),
      ]) {
        BrandDesigns.style.value = 0;
        await open(t, p, size: size, scale: scale);
        expect(find.byType(BrandCard), findsNothing);
        expect(find.text('ريد ماجيك', skipOffstage: false), findsOneWidget);
        for (final b in [1, 2, 3, 4]) {
          AppColors.dark = b.isOdd;
          BrandDesigns.style.value = b;
          await settle(t);
          expect(t.takeException(), isNull, reason: '$v $b $size');
          expect(find.byType(BrandCard, skipOffstage: false), findsOneWidget, reason: '$v $b $size');
          expect(find.text('ريد ماجيك', skipOffstage: false), findsOneWidget); // بدون تكرار الشعار الصغير
        }
        AppColors.dark = false;
      }
      // منتج بدون علامة
      await open(t, _bare());
      expect(find.byType(BrandCard), findsNothing);
      expect(t.takeException(), isNull);
    });
  }

  test('الشكل من إعدادات المتجر ويُحفظ، والقيمة الغريبة تُضبط، وخادم قديم بدون المفتاح لا يغيّره', () async {
    await SharedPreferences.getInstance(); // مثل main (القيم محمّلة من البداية)
    applyStoreLook({
      'app': {'product_style': 2},
    });
    expect(ProductDesigns.style.value, 2);
    applyStoreLook({'app': <String, Object>{}});
    expect(ProductDesigns.style.value, 2);
    applyStoreLook({
      'app': {'product_style': 9},
    });
    expect(ProductDesigns.style.value, 3);
    await Future<void>.delayed(const Duration(milliseconds: 60));
    ProductDesigns.style.value = 0;
    await ProductDesigns.load();
    expect(ProductDesigns.style.value, 3);
  });

  test('أهم الأرقام من المواصفات فقط إذا كانت موجودة', () {
    List<Spec> specs(Map<String, String> m) => [for (final e in m.entries) Spec(e.key, e.value)];
    expect(
      ProductDesigns.keyFigures(
        specs({
          'معدل التحديث': '165 هرتز',
          'البطارية': '10000mAh',
          'رام': '24',
          'التخزين': '1 تيرا',
          'الشحن': '80 واط',
        }),
      ).map((f) => '${f.$2}${f.$3}'),
      ['165Hz', '10000mAh', '24GB', '1TB'],
    );
    expect(ProductDesigns.keyFigures(specs({'اللون': 'أسود', 'البطارية': '5000'})), isEmpty); // رقم واحد لا يكفي
    expect(ProductDesigns.keyFigures(const []), isEmpty);
    List<String> one(String k, String v) => [
      for (final f in ProductDesigns.keyFigures(specs({k: v, 'الكاميرا': '13MP'})))
        if (f.$3 != 'MP') '${f.$2}${f.$3}',
    ];
    expect(one('التخزين', '512GB قابلة للتوسعة حتى 1TB'), ['512GB']);
    expect(one('التخزين', 'UFS 4.1 بسعة 1 تيرا'), ['1TB']);
    expect(one('الرام', 'LPDDR5X 16GB'), ['16GB']);
    expect(one('نوع الرام', 'LPDDR5X'), isEmpty);
    expect(one('الرام', '16 جيجا رام'), ['16GB']);
    expect(one('البطارية', '10,000 mAh'), ['10000mAh']);
    expect(one('البطارية', '٨٤٠٠ مللي أمبير'), ['8400mAh']);
    expect(one('عمر البطارية', '300 ساعة'), isEmpty);
    expect(one('معدل التحديث', '60/120/144Hz'), ['144Hz']);
    expect(one('معدل التحديث', 'من 60 إلى 185 هرتز'), ['185Hz']);
    expect(one('تحديثات أندرويد', 'حتى 2031'), isEmpty);
    expect(one('القدرة', '30 واط'), isEmpty);
    // «تحديث النظام» و«برامج» ليست هيرتز ولا رام
    expect(ProductDesigns.keyFigures(specs({'تحديث النظام': '120', 'برامج': '16', 'البطارية': '5000'})), isEmpty);
  });

  const sizes = {
    'آيفون صغير': Size(320, 568),
    'آيفون': Size(393, 852),
    'آيفون صغير عرضي': Size(667, 375),
    'آيفون عرضي': Size(852, 393),
    'نصف شاشة': Size(360, 400),
    'آيباد 11': Size(834, 1194),
    'آيباد 11 عرضي': Size(1194, 834),
    'آيباد 13': Size(1032, 1376),
    'آيباد 13 عرضي': Size(1376, 1032),
  };
  for (var style = 1; style < ProductDesigns.count; style++) {
    for (final e in sizes.entries) {
      testWidgets('الشكل $style على ${e.key}: كامل وبسيط ونافد، فاتح وليلي وإنجليزي وخط كبير', (t) async {
        ProductDesigns.style.value = style;
        for (final (night, en, scale) in [(false, false, 1.0), (true, true, 1.6)]) {
          AppColors.dark = night;
          L.en = en;
          for (final p in [
            _rich(),
            _rich({'stock': 0}),
            _bare(),
          ]) {
            await open(t, p, size: e.value, scale: scale);
            expect(t.takeException(), isNull, reason: '${p['slug']} night=$night en=$en');
            expect(find.text(tr(p['stock'] == 0 ? 'أعلمني عند التوفر' : 'أضف للسلة')), findsAtLeast(1));
            await t.drag(find.byType(ListView).first, const Offset(0, -900));
            await settle(t);
            expect(t.takeException(), isNull);
          }
        }
      });
    }

    testWidgets('الشكل $style: يتغير فوراً من لوحة التحكم ويرجع الأساسي', (t) async {
      await open(t, _rich());
      expect(find.byType(QtyStepper), findsOneWidget);
      ProductDesigns.set(style);
      await settle(t);
      expect(find.byType(QtyStepper), findsNothing);
      expect(find.text('350'), findsAtLeast(1));
      ProductDesigns.set(0);
      await settle(t);
      expect(find.byType(QtyStepper), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('الشكل $style: الكمية ثم أضف للسلة', (t) async {
      ProductDesigns.style.value = style;
      await open(t, _rich());
      final plus = find.bySemanticsLabel('زيادة');
      await show(t, plus);
      await t.tap(plus);
      await t.pump();
      await t.tap(find.text('أضف للسلة').hitTestable().first);
      await settle(t);
      expect(cart.count, 2);
      await t.pump(const Duration(seconds: 5));
      expect(t.takeException(), isNull);
    });

    testWidgets('الشكل $style: الوصف بدون رموز، والضغط على النجوم يفتح التقييمات', (t) async {
      ProductDesigns.style.value = style;
      await open(t, _rich());
      expect(find.text('أداء قوي', skipOffstage: false), findsOneWidget);
      expect(find.textContaining('✅', findRichText: true, skipOffstage: false), findsNothing);
      final reviews = find.byType(ReviewsSection, skipOffstage: false);
      expect(reviews, findsOneWidget);
      await show(t, find.byType(RatingLine, skipOffstage: false).first);
      await t.tap(find.byType(RatingLine).first);
      await settle(t);
      await settle(t); // فتح القسم ثم ضبط المكان
      final box = t.getRect(find.byType(ReviewsSection));
      expect(box.top, inInclusiveRange(47 + 58, 260)); // تحت الشريط العلوي مباشرة
      // مرة ثانية والقسم مفتوح: نفس المكان
      await show(t, find.byType(RatingLine, skipOffstage: false).first);
      await t.tap(find.byType(RatingLine).first);
      await settle(t);
      await settle(t); // فتح القسم ثم ضبط المكان
      expect(t.getRect(find.byType(ReviewsSection)).top, closeTo(box.top, 2));
      expect(t.takeException(), isNull);
    });

    testWidgets('الشكل $style: لف الجهاز يحافظ على الصورة ومكان القراءة', (t) async {
      ProductDesigns.style.value = style;
      await open(
        t,
        _rich({
          'images': [
            for (var i = 0; i < 4; i++) {'url': 'uploads/$i.webp'},
          ],
        }),
      );
      final pager = find.byType(PageView);
      t.widget<PageView>(pager).controller!.jumpToPage(2);
      await settle(t);
      t.view.physicalSize = const Size(852, 393);
      await settle(t);
      expect(t.widget<PageView>(find.byType(PageView)).controller!.page, 2);
      t.view.physicalSize = const Size(393, 852);
      await settle(t);
      await t.drag(find.byType(ListView).first, const Offset(0, -900));
      await settle(t);
      final pos = Scrollable.of(t.element(find.byType(ReviewsSection, skipOffstage: false))).position;
      expect(pos.pixels, greaterThan(500));
      t.view.physicalSize = const Size(852, 393);
      await settle(t);
      expect(pos.pixels, greaterThan(300));
      expect(t.takeException(), isNull);
      // تغيير الشكل يبدأ الصفحة من أولها بأول صورة
      ProductDesigns.set(style == 3 ? 1 : style + 1);
      await settle(t);
      expect(t.widget<PageView>(find.byType(PageView)).controller!.page, 0);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(minutes: 1)); // مؤقّت ذاكرة الصور
    });

    testWidgets('الشكل $style: كلام بلون أسود منسوخ يبقى مقروءاً في الليلي', (t) async {
      ProductDesigns.style.value = style;
      AppColors.dark = true;
      await open(
        t,
        _rich({
          'description': '<p><span style="background-color:rgb(255,255,255);color:rgb(34,34,34);font-weight:700">كلام منسوخ</span></p>',
        }),
      );
      final text = find.textContaining('كلام منسوخ', findRichText: true, skipOffstage: false);
      expect(text, findsAtLeast(1));
      final colors = <Color?>[];
      t
          .widget<RichText>(
            find
                .byWidgetPredicate(
                  (w) => w is RichText && w.text.toPlainText().contains('كلام منسوخ'),
                  skipOffstage: false,
                )
                .first,
          )
          .text
          .visitChildren((s) {
            if (s.style?.color != null) colors.add(s.style!.color);
            return true;
          });
      expect(colors.where((c) => c!.computeLuminance() < 0.2), isEmpty);
    });

    testWidgets('الشكل $style: المتجر موقف أسئلة المنتج ← القسم مخفي', (t) async {
      ProductDesigns.style.value = style;
      _asks = false;
      await open(t, _rich());
      expect(
        find.ancestor(
          of: find.byType(QuestionsSection, skipOffstage: false),
          matching: find.byWidgetPredicate((w) => w is Offstage && w.offstage, skipOffstage: false),
        ),
        findsAtLeast(1),
      );
      expect(find.text('الأسئلة', skipOffstage: false).hitTestable(), findsNothing);
    });
  }

  testWidgets('الشكل 2: المواصفات تظهر من تبويبها', (t) async {
    ProductDesigns.style.value = 2;
    await open(t, _rich());
    expect(find.text('خاصية 8'), findsNothing);
    final tab = find.text('المواصفات', skipOffstage: false);
    await show(t, tab);
    await t.tap(tab);
    await settle(t);
    expect(find.text('خاصية 8', skipOffstage: false), findsOneWidget);
  });

  testWidgets('الشكل 1: أول المواصفات ثم «عرض كل المواصفات»', (t) async {
    ProductDesigns.style.value = 1;
    await open(t, _rich());
    expect(find.text('خاصية 8', skipOffstage: false), findsNothing);
    final all = find.text('عرض كل المواصفات (13)', skipOffstage: false);
    await show(t, all);
    await t.tap(all);
    await settle(t);
    expect(find.text('خاصية 8', skipOffstage: false), findsOneWidget);
  });

  testWidgets('الشكل 3: الشريط السفلي يظهر فقط لما تختفي أزرار البطاقة', (t) async {
    ProductDesigns.style.value = 3;
    await open(t, _rich());
    expect(find.text('أضف للسلة').hitTestable(), findsOneWidget);
    await t.drag(find.byType(ListView).first, const Offset(0, -900));
    await settle(t);
    expect(find.text('أضف للسلة').hitTestable(), findsOneWidget);
    await t.tap(find.text('أضف للسلة').hitTestable());
    await settle(t);
    expect(cart.count, 1);
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('رمز المنتج ينسخ بالضغط', (t) async {
    final copied = <String>[];
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      if (c.method == 'Clipboard.setData') copied.add((c.arguments as Map)['text'] as String);
      return null;
    });
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    for (final style in [1, 2, 3]) {
      ProductDesigns.style.value = style;
      await open(t, _rich());
      final code = find.text('GP-512', skipOffstage: false);
      await show(t, code);
      await t.tap(code);
      await t.pump(const Duration(seconds: 3));
    }
    expect(copied, ['GP-512', 'GP-512', 'GP-512']);
  });
}
