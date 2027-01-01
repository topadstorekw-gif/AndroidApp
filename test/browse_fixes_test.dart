import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:speech_to_text_platform_interface/speech_to_text_platform_interface.dart';
import 'package:topad/core/api.dart';
import 'package:topad/core/auth.dart';
import 'package:topad/core/cart.dart';
import 'package:topad/core/library.dart';
import 'package:topad/core/links.dart';
import 'package:topad/core/models.dart';
import 'package:topad/core/theme.dart';
import 'package:topad/screens/categories_designs.dart';
import 'package:topad/screens/categories_screen.dart';
import 'package:topad/screens/favorites_screen.dart';
import 'package:topad/screens/listing_screen.dart';
import 'package:topad/screens/search_screen.dart';
import 'package:topad/widgets/account_designs.dart';
import 'package:topad/widgets/bottom_bar.dart';
import 'package:topad/widgets/card_designs.dart';
import 'package:topad/widgets/common.dart';
import 'package:topad/widgets/filter_sheet.dart';
import 'package:topad/widgets/listing_toolbar.dart';
import 'package:topad/widgets/nav_designs.dart';
import 'package:topad/widgets/product_card.dart';
import 'package:topad/widgets/search_suggest.dart';
import 'package:topad/widgets/tiles.dart';
import 'package:topad/widgets/voice_search.dart';

/// إصلاحات البحث والقوائم والأقسام والمفضلة

/// رد المتجر حسب الرابط: Map، أو رقم حالة خطأ، ورمي استثناء = انقطاع
Object Function(Uri u) _answer = (_) => <String, Object>{};

class _Http extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _Client();
}

class _Client implements HttpClient {
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async => _Request(_answer(url));
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _Request implements HttpClientRequest {
  _Request(this.body);
  final Object body;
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
  final Object body;
  @override
  int get statusCode => body is int ? body as int : 200;
  @override
  String get reasonPhrase => 'x';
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
  }) =>
      Stream.value(utf8.encode(jsonEncode(body is int ? <String, Object>{} : body)))
          .listen(onData, onError: onError, onDone: onDone, cancelOnError: cancelOnError);
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

Never _offline() => throw const SocketException('x');
const _noNet = 'تعذّر الاتصال بالخادم. تحقق من الإنترنت وحاول مرة أخرى.';

Map<String, dynamic> _p(int i, {String brand = 'Apple', String? name, double? price, int stock = 5, String? created}) =>
    {
      'id': i,
      'slug': 'p$i',
      'name': name ?? 'منتج رقم $i',
      'brand': brand,
      'price': price ?? 10.0 + i,
      'stock': stock,
      'image': '/$i.webp',
      'created': ?created,
    };

Product _prod(int i, {double? price, int stock = 5, String? created}) =>
    Product.fromJson(_p(i, price: price, stock: stock, created: created));

/// المتعرف على الكلام في الجوال: الاختبار يرسل الحالات بنفسه
class _Speech extends SpeechToTextPlatform {
  int stops = 0;
  @override
  Future<bool> hasPermission() async => true;
  @override
  Future<bool> initialize({debugLogging = false, List<SpeechConfigOption>? options}) async => true;
  @override
  Future<void> stop() async => stops++;
  @override
  Future<void> cancel() async {}
  @override
  Future<bool> listen({
    String? localeId,
    partialResults = true,
    onDevice = false,
    int listenMode = 0,
    sampleRate = 0,
    SpeechListenOptions? options,
  }) async {
    onStatus?.call('listening');
    return true;
  }

  @override
  Future<List<dynamic>> locales() async => ['ar-KW:Arabic'];

  void say(String words, {bool last = false}) => onTextRecognition!(
    jsonEncode({
      'alternates': [
        {'recognizedWords': words, 'confidence': 0.9},
      ],
      'resultType': last ? 2 : 0,
    }),
  );
}

Future<void>? _ready;

void main() {
  final nav = GlobalKey<NavigatorState>();
  late Library library;

  setUpAll(() async {
    for (final family in ['Cairo', 'IBMPlexSansArabic']) {
      final font = FontLoader(family);
      for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
        font.addFont(File('assets/fonts/$family-$w.ttf').readAsBytes().then(ByteData.sublistView));
      }
      await font.load();
    }
    // مجلد مؤقت لذاكرة الصور
    final temp = Directory.systemTemp.createTempSync('bf').path;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => temp,
    );
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    library = Library();
    CardDesigns.gallery.value = false;
  });

  Future<void> settle(WidgetTester t, [int n = 6]) async {
    for (var i = 0; i < n; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
      await t.pump(const Duration(milliseconds: 120));
    }
  }

  void screen(WidgetTester t, Size size) => t.view
    ..physicalSize = size
    ..devicePixelRatio = 1
    ..padding = const FakeViewPadding(bottom: 34)
    ..viewPadding = const FakeViewPadding(bottom: 34);

  Future<void> open(
    WidgetTester t,
    Widget home, {
    Object Function(Uri u)? answer,
    Size size = const Size(393, 852),
    double text = 1,
  }) async {
    final old = HttpOverrides.current;
    HttpOverrides.global = _Http();
    _answer = answer ?? (_) => <String, Object>{};
    screen(t, size);
    addTearDown(() {
      t.view.reset();
      HttpOverrides.global = old;
      NavAutoHide.show();
      imageCache.clear();
    });
    await t.runAsync(() => _ready ??= Api.instance.init());
    await t.pumpWidget(
      MultiProvider(
        key: UniqueKey(),
        providers: [
          ChangeNotifierProvider(create: (_) => Cart()),
          ChangeNotifierProvider(create: (_) => Auth()),
          ChangeNotifierProvider<Library>.value(value: library),
        ],
        child: MaterialApp(
          navigatorKey: nav,
          theme: buildTheme(),
          builder: (c, app) => MediaQuery(
            data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(text)),
            child: Directionality(textDirection: TextDirection.rtl, child: app!),
          ),
          home: home,
        ),
      ),
    );
    await settle(t);
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 11)); // ومؤقت ذاكرة الصور (10 ثوانٍ)
  }

  Future<void> pull(WidgetTester t, Finder at) async {
    await t.drag(at, const Offset(0, 320));
    await t.pump();
    await settle(t, 10);
  }

  group('الترتيب', () {
    test('المتساوية تبقى بترتيبها، و«الأحدث» بدون تواريخ لا يغيّر شيئاً', () {
      final all = [for (var i = 0; i < 100; i++) _prod(i, price: (i % 3).toDouble())];
      for (final s in [SortBy.priceLow, SortBy.priceHigh]) {
        final r = (ProductFilter()..sort = s).apply(all);
        for (var i = 1; i < r.length; i++) {
          if (r[i].price == r[i - 1].price) expect(r[i].id, greaterThan(r[i - 1].id));
        }
      }
      expect((ProductFilter()..sort = SortBy.newest).apply(all).map((p) => p.id), [for (var i = 0; i < 100; i++) i]);
      expect(sortOptions(all), isNot(contains(SortBy.newest)));
      expect((ProductFilter()..sort = SortBy.newest).sortIn(all), SortBy.featured);
      expect(sortOptions([...all, _prod(200, created: '2026-12-01')]), SortBy.values);
    });

    testWidgets('«الأحدث» يختفي من كل أشكال الشريط إذا ما فيه تواريخ', (t) async {
      for (final dated in [false, true]) {
        for (final style in [0, 1, 2, 3]) {
          final all = [_prod(1, created: dated ? '2026-12-01' : null)];
          await open(
            t,
            Scaffold(
              body: ListingToolbar(
                style: style,
                count: 1,
                filter: ProductFilter(),
                all: all,
                onChanged: () {},
                listMode: false,
                onView: () {},
              ),
            ),
          );
          if (style != 3) {
            await t.tap(find.text('ترتيب').first);
            await settle(t);
          }
          expect(find.text('الأحدث'), dated ? findsOneWidget : findsNothing, reason: 'شكل $style');
          expect(t.takeException(), isNull);
          await close(t);
        }
      }
    });
  });

  group('البحث', () {
    testWidgets('بحث جديد يلغي التصفية ويبقي الترتيب، والتصفية بدون نتائج لها رسالة وزر', (t) async {
      await open(
        t,
        const SearchScreen(query: 'ايفون'),
        answer: (u) => {
          'products': u.queryParameters['q'] == 'ايفون'
              ? [_p(1), _p(2)]
              : [_p(3, brand: 'Samsung'), _p(4, brand: 'Samsung')],
          'categories': <Object>[],
          'total': 2,
        },
      );
      final f = t.widget<ListingToolbar>(find.byType(ListingToolbar)).filter;
      f.brands.add('Samsung');
      f.sort = SortBy.priceHigh;
      ListingView.list.value = true;
      await settle(t);
      expect(find.byType(ProductRow), findsNothing);
      expect(find.text('لا توجد منتجات بهذه التصفية.'), findsOneWidget);
      await t.tap(find.text('مسح التصفية'));
      await settle(t);
      expect(find.byType(ProductRow), findsNWidgets(2));

      f.brands.add('Apple');
      await t.enterText(find.byType(TextField), 'سامسونج');
      await t.testTextInput.receiveAction(TextInputAction.search);
      await settle(t);
      expect(f.activeCount, 0);
      expect(f.sort, SortBy.priceHigh);
      expect(t.widgetList<ProductRow>(find.byType(ProductRow)).map((w) => w.product.id), [4, 3]);
      ListingView.list.value = false;
      await close(t);
    });

    testWidgets('الاقتراحات انقطعت: المؤشر يوقف وزر إعادة، والبحث السابق يبقى (كل الأشكال)', (t) async {
      addTearDown(() => SuggestDesigns.style.value = 0);
      for (final style in [0, 1, 2, 3]) {
        SharedPreferences.setMockInitialValues({
          'search_history_v1': ['سماعة بلوتوث'],
        });
        SuggestDesigns.style.value = style;
        var down = true;
        await open(
          t,
          const SearchScreen(),
          answer: (u) => down
              ? _offline()
              : {
                  'products': [_p(1, name: 'سماعة جديدة')],
                  'categories': <Object>[],
                  'total': 1,
                },
        );
        await t.enterText(find.byType(TextField).first, 'سماعة');
        await settle(t);
        final why = 'شكل $style';
        expect(find.text('ما قدرنا نحمّل الاقتراحات.'), findsOneWidget, reason: why);
        expect(find.byType(CircularProgressIndicator), findsNothing, reason: why);
        expect(find.textContaining('سماعة'), findsWidgets, reason: why);
        down = false;
        await t.tap(find.text('إعادة المحاولة'));
        await settle(t);
        expect(find.text('ما قدرنا نحمّل الاقتراحات.'), findsNothing, reason: why);
        expect(find.textContaining('جديدة', findRichText: true), findsWidgets, reason: why);
        expect(t.takeException(), isNull, reason: why);
        await close(t);
      }
    });

    testWidgets('الاقتراحات 3: الزر العائم لا يغطي أي زر «أضف» في أي مكان من التمرير', (t) async {
      for (final list in [false, true]) {
        await open(
          t,
          Scaffold(
            body: SearchSuggestions(
              style: 3,
              listMode: list,
              onView: () {},
              d: SuggestData(
                text: 'x',
                past: const [],
                categories: const [],
                products: [for (var i = 1; i <= 6; i++) _prod(i)],
                total: 6,
                onSubmit: (_) {},
                onFill: (_) {},
                onCategory: (_) {},
                onProduct: (_) {},
              ),
            ),
          ),
          size: const Size(320, 568),
        );
        final all = t.getRect(find.ancestor(of: find.text('عرض كل النتائج'), matching: find.byType(Container)).first);
        final view = t.getRect(find.byType(ListView).first);
        expect(view.bottom, lessThanOrEqualTo(all.top));
        await t.drag(find.byType(ListView).first, const Offset(0, -3000));
        await settle(t);
        final last = t.getRect(find.text('أضف').last);
        expect(last.bottom, lessThan(view.bottom));
        await close(t);
      }
    });
  });

  group('البحث الصوتي', () {
    final speech = _Speech();
    String? got;

    Future<void> openVoice(WidgetTester t) async {
      SpeechToTextPlatform.instance = speech;
      got = null;
      await open(t, const Scaffold(body: Text('الأساس')));
      nav.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            body: Builder(builder: (c) => VoiceSearchButton(onText: (v) => got = v)),
          ),
        ),
      );
      await t.pumpAndSettle();
    }

    Future<void> mic(WidgetTester t) async {
      await t.tap(find.byType(VoiceSearchButton));
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    testWidgets('ينتظر النتيجة النهائية ويسكّر مرة واحدة', (t) async {
      await openVoice(t);
      await mic(t);
      expect(find.text('تكلّم الآن…'), findsOneWidget);
      speech.say('سماعة');
      speech.onStatus!('notListening');
      await t.pump(const Duration(milliseconds: 50));
      expect(find.text('«سماعة»'), findsOneWidget, reason: 'ما يبحث بكلام ناقص');
      speech.say('سماعة بلوتوث', last: true);
      speech.onStatus!('done');
      await t.pump(const Duration(milliseconds: 20));
      speech.onStatus!('notListening');
      await t.pump(const Duration(seconds: 3));
      await t.pumpAndSettle();
      expect(got, 'سماعة بلوتوث');
      expect(find.byType(VoiceSearchButton), findsOneWidget, reason: 'الصفحة تحت النافذة باقية');
      await close(t);
    });

    testWidgets('النهائية ما وصلت: يبحث بالكلام الذي وصل', (t) async {
      await openVoice(t);
      await mic(t);
      speech.say('شاحن');
      speech.onStatus!('notListening');
      await t.pump(const Duration(seconds: 3));
      await t.pumpAndSettle();
      expect(got, 'شاحن');
      expect(find.byType(VoiceSearchButton), findsOneWidget);
      await close(t);
    });

    testWidgets('النافذة الثانية وما بعدها: الخطأ والسكوت يظهران', (t) async {
      await openVoice(t);
      await mic(t);
      speech.say('شاحن', last: true);
      await t.pumpAndSettle();
      await mic(t);
      speech.onError!(jsonEncode({'errorMsg': 'error_network', 'permanent': true}));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('تعذّر التعرف على الصوت. حاول مرة أخرى.'), findsOneWidget);
      nav.currentState!.pop();
      await t.pumpAndSettle();
      await mic(t);
      speech.onStatus!('notListening');
      await t.pump(const Duration(seconds: 3));
      expect(find.textContaining('لم أسمع شيئاً'), findsOneWidget);
      expect(find.text('تكلّم الآن…'), findsNothing);
      await close(t);
    });

    testWidgets('العميل سكّر النافذة: نتيجة متأخرة ما تسكّر الصفحة', (t) async {
      await openVoice(t);
      await mic(t);
      nav.currentState!.pop();
      await t.pump(const Duration(milliseconds: 30));
      speech.say('شاحن', last: true);
      await t.pump(const Duration(seconds: 1));
      expect(find.byType(VoiceSearchButton), findsOneWidget);
      await close(t);
    });
  });

  group('المفضلة', () {
    test('فتح المنتج يحدّث توفره في المفضلة حتى لو كان آخر منتج انفتح', () async {
      library
        ..toggleFavorite(_prod(1, stock: 0))
        ..viewed(_prod(1, stock: 0))
        ..viewed(_prod(1, stock: 4));
      expect(library.favorites.single.stock, 4);
      expect(library.recent.single.stock, 0, reason: '«شاهدتها» كما كانت');
      library.viewed(
        Product(id: 1, slug: 'p1', name: 'منتج رقم 1', price: 11, stock: 0, image: '/1.webp', preorder: true),
      );
      expect(library.favorites.single.isPreorder, isTrue);
      expect(library.favorites.single.brand, 'Apple');
    });

    testWidgets('الصفحة تحدّث السعر والتوفر عند الفتح والسحب، والترتيب والأرقام كما هي (الشكلين)', (t) async {
      addTearDown(() => AccountDesigns.style.value = 0);
      for (final design in [0, 1]) {
        library = Library();
        AccountDesigns.style.value = design;
        for (final i in [3, 2, 1]) {
          library.toggleFavorite(_prod(i, stock: i == 2 ? 0 : 5));
        }
        final asked = <String>[];
        var price = 7.0;
        var mode = 0; // 1 خادم قديم، 2 انقطاع
        await open(
          t,
          const FavoritesScreen(),
          answer: (u) {
            if (!u.path.endsWith('/products')) return <String, Object>{};
            asked.add(u.queryParameters['ids']!);
            if (mode == 1) return 404;
            if (mode == 2) _offline();
            return {
              'products': [_p(2, price: price), _p(1)],
            };
          },
        );
        expect(asked, ['1,2,3']);
        expect(library.favorites.map((p) => p.id), [1, 2, 3]);
        expect(library.favorites[1].price, 7);
        expect(library.favorites[1].stock, 5);
        expect(library.favorites[2].canBuy, isFalse, reason: 'ما عاد يُباع');
        expect(library.favorites[0].stock, 5);
        price = 6;
        await pull(t, find.byType(Scrollable).first);
        expect(asked, hasLength(2));
        expect(library.favorites[1].price, 6);

        // نفس الرد أو خطأ: لا تغيير ولا إعادة بناء ولا رسالة
        var told = 0;
        void tell() => told++;
        library.addListener(tell);
        await t.runAsync(library.refreshFavorites);
        mode = 1;
        await t.runAsync(library.refreshFavorites);
        mode = 2;
        await t.runAsync(library.refreshFavorites);
        library.removeListener(tell);
        await t.pump();
        expect(told, 0);
        expect(library.favorites.map((p) => p.price), [11, 6, 13]);
        expect(find.byType(SnackBar), findsNothing);
        expect(t.takeException(), isNull);
        await close(t);
      }
    });

    testWidgets('أكثر من 100: كل طلب 100 كحد أقصى', (t) async {
      for (var i = 1; i <= 230; i++) {
        library.toggleFavorite(_prod(i));
      }
      final sizes = <int>[];
      await open(
        t,
        const SizedBox(),
        answer: (u) {
          final ids = u.queryParameters['ids']!.split(',');
          sizes.add(ids.length);
          return {
            'products': [for (final i in ids) _p(int.parse(i), price: 1)],
          };
        },
      );
      await t.runAsync(library.refreshFavorites);
      expect(sizes, [100, 100, 30]);
      expect(library.favorites.every((p) => p.price == 1), isTrue);
      expect(library.favorites.first.id, 230);
      await close(t);
    });
  });

  group('التحديث', () {
    testWidgets('القائمة: السحب فشل والمنتجات ظاهرة = رسالة والمنتجات باقية', (t) async {
      var down = false;
      await open(
        t,
        const ListingScreen(kind: ListingKind.deals, slug: ''),
        answer: (_) => down
            ? _offline()
            : {
                'products': [_p(1), _p(2)],
              },
      );
      expect(find.byType(ProductCard), findsNWidgets(2));
      down = true;
      await pull(t, find.byType(CustomScrollView));
      expect(find.text(_noNet), findsOneWidget);
      expect(find.byType(ProductCard), findsNWidgets(2));
      await close(t);
    });

    testWidgets('AsyncLoader: رسالة مع المحتوى، ورجوع الاتصال يعيد تحميل صفحة الخطأ فقط', (t) async {
      var down = true;
      var calls = 0;
      await open(
        t,
        Scaffold(
          body: AsyncLoader<int>(
            load: () async {
              calls++;
              if (down) throw ApiException(_noNet);
              return calls;
            },
            builder: (_, v, reload) => TextButton(onPressed: reload, child: Text('رقم $v')),
          ),
        ),
      );
      expect(find.byType(ErrorView), findsOneWidget);
      down = false;
      connectionBack.value++;
      await settle(t);
      expect(find.text('رقم 2'), findsOneWidget);
      connectionBack.value++;
      await settle(t);
      expect(calls, 2);
      down = true;
      await t.tap(find.text('رقم 2'));
      await settle(t);
      expect(find.text(_noNet), findsOneWidget);
      expect(find.byType(ErrorView), findsNothing);
      expect(find.text('رقم 2'), findsOneWidget);
      await close(t);
      connectionBack.value++; // بعد إغلاق الصفحة: لا شيء
      expect(calls, 3);
    });

    testWidgets('أشكال الأقسام 1–6 تتحدّث بالسحب', (t) async {
      addTearDown(() => CategoryDesigns.style.value = 0);
      for (final v in [1, 2, 3, 4, 5, 6]) {
        for (final n in [0, 3]) {
          CategoryDesigns.style.value = v;
          var calls = 0;
          await open(
            t,
            const CategoriesScreen(),
            answer: (u) {
              if (u.path.endsWith('/categories')) calls++;
              return {
                'categories': [
                  for (var i = 0; i < n; i++) {'id': i, 'name': 'قسم $i', 'slug': 'c$i', 'image': ''},
                ],
                'brands': [
                  {'id': 1, 'name': 'Apple', 'slug': 'apple', 'logo': ''},
                ],
              };
            },
          );
          expect(calls, 1);
          await pull(t, find.descendant(of: find.byType(RefreshIndicator), matching: find.byType(ListView)).first);
          expect(calls, 2, reason: 'شكل $v، $n أقسام');
          expect(t.takeException(), isNull);
          await close(t);
        }
      }
    });
  });

  testWidgets('القائمة تحوّل المنتجات مرة واحدة، والبحث داخلها يعمل كما كان', (t) async {
    await open(
      t,
      const ListingScreen(kind: ListingKind.category, slug: 'x'),
      answer: (_) => {
        'products': [_p(1, name: 'سمّاعة أبل'), _p(2, name: 'شاحن')],
      },
    );
    Product first() => t.widget<ListingToolbar>(find.byType(ListingToolbar)).all.first;
    final was = first();
    await t.enterText(find.byType(TextField), 'ابل  سماعه');
    await settle(t);
    expect(identical(first(), was), isTrue);
    expect(t.widgetList<ProductCard>(find.byType(ProductCard)).map((c) => c.product.id), [1]);
    await close(t);
  });

  testWidgets('كل المنتجات (/products): القسم الرئيسي ثم الفرعي، والبحث بالعلامة بالإنجليزي، ورابط المتجر يفتحها', (
    t,
  ) async {
    Map<String, dynamic> cat(int id, String name, int depth, int? parent) => {
      'id': id,
      'parent_id': parent,
      'depth': depth,
      'name': name,
      'slug': 's$id',
      'count': 1,
    };
    Map<String, dynamic> p(int i, List<int> subs) => {
      ..._p(i, brand: 'ريد ماجيك'),
      'subs': subs,
      'brand_en': 'RedMagic',
    };
    Uri? asked;
    await open(
      t,
      Builder(
        builder: (c) => TextButton(onPressed: () => openLink(c, '/products'), child: const Text('افتح')),
      ),
      answer: (u) {
        asked = u;
        return {
          'kind': 'all',
          'category': {'id': 0, 'name': 'كل المنتجات', 'slug': 'products'},
          'children': [cat(1, 'صوتيات', 0, null), cat(2, 'سماعات أذن', 1, 1), cat(3, 'هواتف', 0, null)],
          'products': [
            p(1, [1, 2]),
            p(2, [1]),
            {
              ...p(3, [3]),
              'brand_en': 'Sony',
            },
          ],
        };
      },
    );
    await t.tap(find.text('افتح'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await settle(t);
    expect(asked?.path, endsWith('/api/catalog'));
    expect(find.widgetWithText(AppBar, 'كل المنتجات'), findsOneWidget);
    List<int> ids() => t.widgetList<ProductCard>(find.byType(ProductCard)).map((c) => c.product.id).toList();
    Finder chip(String n) => find.widgetWithText(PillChip, n);
    expect(ids(), [1, 2, 3]);
    expect(chip('سماعات أذن'), findsNothing);
    await t.tap(chip('صوتيات'));
    await t.pump();
    expect(ids(), [1, 2]);
    await t.tap(chip('سماعات أذن'));
    await t.pump();
    expect(ids(), [1]);
    expect(t.widget<PillChip>(chip('صوتيات')).selected, isTrue);
    await t.tap(chip('سماعات أذن')); // يرجع للقسم الرئيسي كله
    await t.pump();
    expect(ids(), [1, 2]);
    await t.tap(chip('الكل'));
    await t.pump();
    expect(chip('سماعات أذن'), findsNothing);
    await t.enterText(find.byType(TextField), 'sony');
    await settle(t);
    expect(ids(), [3]);
    await close(t);
  });

  testWidgets('شريط البحث والتصفية بعرض المنتجات وأطرافها في التابلت (كل الأشكال)، والجوال كما كان', (t) async {
    addTearDown(() {
      ToolbarDesigns.style.value = 0;
      ListingView.list.value = false;
    });
    for (final w in [393.0, 600.0, 820.0, 1024.0, 1366.0]) {
      for (final style in [0, 1, 2, 3]) {
        for (final list in [false, true]) {
          ToolbarDesigns.style.value = style;
          ListingView.list.value = list;
          await open(
            t,
            const ListingScreen(kind: ListingKind.category, slug: 'x'),
            size: Size(w, 1000),
            answer: (_) => {
              'products': [for (var i = 1; i < 13; i++) _p(i)],
            },
          );
          final cards = [
            for (final e in find.byType(list ? ProductRow : ProductCard).evaluate())
              t.getRect(find.byElementPredicate((x) => x == e)),
          ];
          final left = cards.map((r) => r.left).reduce((a, b) => a < b ? a : b);
          final right = cards.map((r) => r.right).reduce((a, b) => a > b ? a : b);
          // إطار الشريط: صف البحث في الشكل 3 (المربع وزر التصفية)، وصندوق البحث في الباقي
          final box = t.getRect(
            find
                .ancestor(of: find.byType(TextField), matching: find.byType(style == 3 ? Row : Container))
                .at(style == 3 ? 1 : (style == 2 ? 1 : 0)),
          );
          final why = 'عرض $w شكل $style قائمة $list';
          if (w < 560) {
            expect([box.left, box.right], [12, w - 12], reason: why);
          } else {
            expect(box.left, moreOrLessEquals(left, epsilon: 0.1), reason: why);
            expect(box.right, moreOrLessEquals(right, epsilon: 0.1), reason: why);
          }
          expect(t.takeException(), isNull, reason: why);
          await close(t);
        }
      }
    }
  });

  group('الجوال الصغير والخط الكبير', () {
    testWidgets('الأقسام والعلامات: الاسم داخل خانته، والصور الصغيرة لا تُفك بحجمها الكامل', (t) async {
      for (final w in [320.0, 360.0, 393.0, 430.0, 820.0, 1180.0]) {
        for (final text in [1.0, 1.35, 2.0]) {
          await open(
            t,
            const CategoriesScreen(),
            size: Size(w, 900),
            text: text,
            answer: (_) => {
              'categories': [
                for (var i = 0; i < 9; i++)
                  {'id': i, 'name': 'ملحقات وإكسسوارات الجوال $i', 'slug': 'c$i', 'image': '/c$i.webp'},
              ],
              'brands': [
                for (var i = 0; i < 5; i++)
                  {'id': i, 'name': 'Brand $i', 'name_ar': 'علامة $i', 'slug': 'b$i', 'logo': '/b$i.webp'},
              ],
            },
          );
          expect(t.takeException(), isNull, reason: 'عرض $w خط $text');
          final tiles = [for (final e in find.byType(CategoryTile).evaluate()) e.renderObject! as RenderBox];
          final names = find.descendant(of: find.byType(CategoryTile), matching: find.byType(Text));
          final below = tiles[4].size.width < 200 ? t.getRect(find.byType(CategoryTile).last) : Rect.zero;
          expect(t.getRect(names.first).bottom, lessThanOrEqualTo(t.getRect(find.byType(CategoryTile).first).bottom));
          expect(below.top, greaterThan(t.getRect(names.first).bottom));
          for (final i in t.widgetList<CachedNetworkImage>(find.byType(CachedNetworkImage))) {
            expect(i.memCacheWidth, NetImage.logo);
          }
          await close(t);
        }
      }
    });

    testWidgets('علامات الرئيسية (الشكل القديم): بدون فائض', (t) async {
      for (final w in [320.0, 360.0, 393.0]) {
        for (final text in [1.0, 1.5]) {
          await open(
            t,
            Scaffold(
              body: SingleChildScrollView(
                child: FourGrid(
                  aspect: 0.8,
                  children: [
                    for (var i = 0; i < 8; i++)
                      BrandGridTile(
                        brand: Brand.fromJson({'id': i, 'name': 'Brand $i', 'slug': 'b$i', 'logo': '/b.webp'}),
                        onTap: () {},
                      ),
                  ],
                ),
              ),
            ),
            size: Size(w, 700),
            text: text,
          );
          expect(t.takeException(), isNull, reason: 'عرض $w خط $text');
          if (w >= 390 && text == 1) {
            final box = t.getSize(find.byType(BrandGridTile).first);
            expect(box.height, moreOrLessEquals(box.width / 0.8, epsilon: 0.01), reason: 'كما كان على الجوال');
          }
          await close(t);
        }
      }
    });

    testWidgets('شكل الأقسام 1: «تسوق الكل» كامل، والصورة 104 على الجوال المعتاد', (t) async {
      for (final w in [320.0, 360.0, 393.0]) {
        for (final text in [1.0, 1.2]) {
          await open(
            t,
            Scaffold(
              body: Builder(
                builder: (c) => CategoryDesigns.build(c, 1, [
                  Category.fromJson({'id': 1, 'name': 'هواتف ذكية', 'slug': 'c', 'image': '/c.webp'}),
                ], const []),
              ),
            ),
            size: Size(w, 700),
            text: text,
          );
          final label = t.renderObject<RenderBox>(find.text('تسوق الكل'));
          expect(label.size.width, greaterThanOrEqualTo(label.getMaxIntrinsicWidth(double.infinity) - 0.01));
          expect(t.takeException(), isNull);
          if (w >= 390 && text == 1) {
            expect(find.byWidgetPredicate((x) => x is SizedBox && x.width == 104 && x.height == 120), findsOneWidget);
          }
          await close(t);
        }
      }
    });

    testWidgets('الشريط 1: كبسولة المختار داخل الشريط في كل تبويب وأثناء الحركة', (t) async {
      for (final w in [320.0, 360.0, 393.0, 430.0]) {
        for (final text in [1.0, 1.5]) {
          final index = ValueNotifier(0);
          await open(
            t,
            Scaffold(
              body: const SizedBox(),
              bottomNavigationBar: ValueListenableBuilder<int>(
                valueListenable: index,
                builder: (_, i, _) => NavDesigns.build(1, shellItems(3), i, (_) {}),
              ),
            ),
            size: Size(w, 600),
            text: text,
          );
          for (final i in [0, 1, 2, 3, 4, 0]) {
            index.value = i;
            for (var f = 0; f < 25; f++) {
              await t.pump(const Duration(milliseconds: 16));
              expect(t.takeException(), isNull, reason: 'عرض $w خط $text تبويب $i إطار $f');
            }
            final name = t.getRect(find.text(shellItems(3)[i].label));
            expect(name.left, greaterThan(14));
            expect(name.right, lessThan(w - 14));
            if (w >= 393 && text == 1) {
              final pill = t.widget<AnimatedContainer>(
                find.ancestor(of: find.text(shellItems(3)[i].label), matching: find.byType(AnimatedContainer)),
              );
              expect(pill.padding, const EdgeInsets.symmetric(horizontal: 15));
            }
          }
          await close(t);
        }
      }
    });

    testWidgets('البطاقة 11: بدون فائض', (t) async {
      addTearDown(() => CardDesigns.style.value = 0);
      CardDesigns.style.value = 11;
      for (final sale in [false, true]) {
        for (final stock in [0, 5]) {
          await open(
            t,
            Scaffold(
              body: Center(
                child: SizedBox(
                  width: 145,
                  height: 220,
                  child: ProductCard(product: Product.fromJson({..._p(1, stock: stock), if (sale) 'old': 40})),
                ),
              ),
            ),
          );
          expect(t.takeException(), isNull, reason: 'خصم $sale مخزون $stock');
          await close(t);
        }
      }
    });
  });
}
