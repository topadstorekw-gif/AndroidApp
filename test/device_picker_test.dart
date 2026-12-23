import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:topad/core/api.dart';
import 'package:topad/core/cart.dart';
import 'package:topad/core/i18n.dart';
import 'package:topad/core/library.dart';
import 'package:topad/core/models.dart';
import 'package:topad/core/theme.dart';
import 'package:topad/screens/listing_screen.dart';
import 'package:topad/widgets/common.dart';
import 'package:topad/widgets/device_picker.dart';
import 'package:topad/widgets/listing_toolbar.dart';

/// رد الخادم الوهمي (متغير واحد: dio يحتفظ بأول HttpClient لكل الاختبارات)
Object Function() _answer = () => <String, dynamic>{};

class _Http extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _Client();
}

class _Client implements HttpClient {
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async => _Request(jsonEncode(_answer()));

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

const _duo = {'id': 1, 'name': 'آيفون دو', 'name_en': 'iPhone Duo', 'image': null, 'image_thumb': null, 'count': 2};
const _p17 = {
  'id': 2,
  'name': 'آيفون 17 برو ماكس',
  'name_en': null,
  'image': 'uploads/17.webp',
  'image_thumb': 'uploads/17-thumb.webp',
  'count': 2,
};
const _p18 = {'id': 3, 'name': 'آيفون 18 برو ماكس', 'image': 'uploads/18.webp', 'image_thumb': null, 'count': 1};

Map<String, dynamic> _p(int id, String name, double price, List<int>? devices, [List<int> subs = const []]) => {
  'id': id,
  'slug': 'p$id',
  'name': name,
  'price': price,
  'old': null,
  'stock': 9,
  'image': '',
  'subs': subs,
  'devices': ?devices,
};

/// خادم جديد، أو قديم ([old]) بدون مفاتيح الأجهزة
Map<String, dynamic> _page({bool old = false, List<Object> devices = const [_duo, _p17, _p18]}) => {
  'category': {'id': 5, 'slug': 'cases', 'name': 'كفرات هواتف', 'description': ''},
  'children': [
    {'id': 50, 'slug': 'clear', 'name': 'شفاف', 'count': 2},
    {'id': 51, 'slug': 'leather', 'name': 'جلد', 'count': 2},
  ],
  if (!old) 'devices': devices,
  'products': [
    _p(1, 'كفر أحمر', 9, old ? null : [1, 2], [50]),
    _p(2, 'كفر أزرق', 4, old ? null : [1], [51]),
    _p(3, 'كفر أحمر سيليكون', 6, old ? null : [2], [51]),
    _p(4, 'كفر أسود', 2, old ? null : [3], [50]),
    _p(5, 'حامل عام', 3, old ? null : [], [50]),
  ],
};

void main() {
  late ui.Image blank;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final font = FontLoader('Cairo');
    for (final f in Directory(
      'assets/fonts',
    ).listSync().whereType<File>().where((f) => f.path.contains('Cairo-') && f.path.endsWith('.ttf'))) {
      font.addFont(f.readAsBytes().then((b) => ByteData.sublistView(b)));
    }
    await font.load();
    await Api.instance.init();
    blank = await createTestImage(width: 10, height: 10);
  });
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    // صور الأجهزة جاهزة في الذاكرة (بدون شبكة)
    for (final u in ['17-thumb', '18']) {
      imageCache.putIfAbsent(
        CachedNetworkImageProvider('https://topadstore.com/uploads/$u.webp'),
        () => OneFrameImageStreamCompleter(SynchronousFuture(ImageInfo(image: blank.clone()))),
      );
    }
  });
  tearDown(() {
    L.en = false;
    AppColors.dark = false;
    HttpOverrides.global = null;
  });

  /// ينتظر رد الخادم الوهمي والرسم بعده
  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 5; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await t.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> open(
    WidgetTester t,
    Object Function() page, {
    ListingKind kind = ListingKind.category,
    Size size = const Size(393, 1400),
    double scale = 1,
  }) async {
    HttpOverrides.global = _Http();
    _answer = page;
    t.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => Cart()),
          ChangeNotifierProvider(create: (_) => Library()),
        ],
        child: MaterialApp(
          theme: buildTheme(),
          builder: (context, app) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
            child: Directionality(textDirection: L.en ? TextDirection.ltr : TextDirection.rtl, child: app!),
          ),
          home: ListingScreen(kind: kind, slug: 'cases'),
        ),
      ),
    );
    await settle(t);
  }

  ListingToolbar bar(WidgetTester t) => t.widget<ListingToolbar>(find.byType(ListingToolbar));
  List<int> source(WidgetTester t) => bar(t).all.map((p) => p.id).toList();
  Finder tile(String name) => find.descendant(of: find.byType(DevicePicker), matching: find.text(name));
  int? selected(WidgetTester t) => t.widget<DevicePicker>(find.byType(DevicePicker)).selected;

  Future<void> tap(WidgetTester t, String name) async {
    await t.ensureVisible(tile(name));
    await t.pump();
    await t.tap(tile(name));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
  }

  test('أجهزة المنتج والجهاز من رد المتجر، وخادم قديم بدونها', () {
    expect(
      Product.fromJson({
        'id': 1,
        'devices': [3, '5'],
      }).devices,
      [3, 5],
    );
    expect(Product.fromJson({'id': 1}).devices, isEmpty);
    expect(Product.fromJson({'id': 1, 'devices': null}).devices, isEmpty);
    expect(FitDevice.fromJson(_p17).image, 'uploads/17-thumb.webp');
    expect(FitDevice.fromJson(_p18).image, 'uploads/18.webp'); // بدون مصغّرة = الأصلية
    expect(FitDevice.fromJson(_duo).image, '');
    L.en = true;
    expect(FitDevice.fromJson(_duo).name, 'iPhone Duo');
    expect(FitDevice.fromJson(_p17).name, 'آيفون 17 برو ماكس'); // بدون اسم إنجليزي
  });

  testWidgets('الشريط فوق الأقسام الفرعية وشريط البحث، وأوله «الكل» بترتيب المتجر', (t) async {
    await open(t, _page);
    expect(find.text('شنو جهازك؟'), findsOneWidget);
    expect(selected(t), isNull);
    expect(source(t), [1, 2, 3, 4, 5]);
    final box = t.getRect(find.byType(DevicePicker));
    expect(box.bottom, lessThanOrEqualTo(t.getRect(find.byType(PillChip).first).top));
    expect(box.bottom, lessThanOrEqualTo(t.getRect(find.byType(ListingToolbar)).top));
    // من اليمين: الكل ثم الأجهزة
    final x = [
      'الكل',
      'آيفون دو',
      'آيفون 17 برو ماكس',
      'آيفون 18 برو ماكس',
    ].map((n) => t.getCenter(tile(n)).dx).toList();
    expect(x, [...x]..sort((a, b) => b.compareTo(a)));
    final urls = t
        .widgetList<CachedNetworkImage>(
          find.descendant(of: find.byType(DevicePicker), matching: find.byType(CachedNetworkImage)),
        )
        .map((i) => i.imageUrl);
    expect(urls, ['https://topadstore.com/uploads/17-thumb.webp', 'https://topadstore.com/uploads/18.webp']);
    expect(find.byIcon(Icons.smartphone_rounded), findsOneWidget); // آيفون دو بدون صورة
    expect(t.takeException(), isNull);
  });

  testWidgets('الضغط على جهاز يعرض منتجاته، وضغطه مرة ثانية أو «الكل» يرجع كل المنتجات', (t) async {
    final haptics = <Object?>[];
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      if (c.method == 'HapticFeedback.vibrate') haptics.add(c.arguments);
      return null;
    });
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await open(t, _page);
    await tap(t, 'آيفون دو');
    expect(selected(t), 1);
    expect(source(t), [1, 2]);
    expect(bar(t).count, 2);
    expect(haptics, ['HapticFeedbackType.selectionClick']);
    expect(t.widget<Text>(tile('آيفون دو')).style!.fontWeight, FontWeight.w800);
    expect(t.widget<Text>(tile('الكل')).style!.fontWeight, FontWeight.w600);

    await tap(t, 'آيفون 18 برو ماكس');
    expect(source(t), [4]);
    await tap(t, 'آيفون 18 برو ماكس');
    expect(selected(t), isNull);
    expect(source(t), [1, 2, 3, 4, 5]);

    await tap(t, 'آيفون 17 برو ماكس');
    expect(source(t), [1, 3]);
    await tap(t, 'الكل');
    expect(selected(t), isNull);
    expect(bar(t).count, 5);
    expect(t.takeException(), isNull);
  });

  testWidgets('مع البحث والتصفية والترتيب', (t) async {
    await open(t, _page);
    await tap(t, 'آيفون 17 برو ماكس');
    await t.enterText(find.byType(TextField), 'احمر');
    await t.pump();
    expect(bar(t).count, 2);
    await tap(t, 'آيفون دو');
    expect(source(t), [1, 2]); // نطاق السعر والعلامات في التصفية من منتجات الجهاز فقط
    expect(bar(t).count, 1);
    await t.enterText(find.byType(TextField), '');
    bar(t).filter.max = 5;
    bar(t).onChanged();
    await t.pump();
    expect(bar(t).count, 1);
    await tap(t, 'الكل');
    expect(bar(t).count, 3);
    expect(t.takeException(), isNull);
  });

  testWidgets('مع رقاقة القسم الفرعي (عرض المزيد)', (t) async {
    await open(t, _page, kind: ListingKind.collection);
    await tap(t, 'آيفون دو');
    await t.tap(find.widgetWithText(PillChip, 'جلد'));
    await t.pump();
    expect(source(t), [2]);
    await tap(t, 'الكل');
    expect(source(t), [2, 3]);
    expect(t.takeException(), isNull);
  });

  testWidgets('تصفية باقية تخفي منتجات الجهاز: رسالة واضحة وزر يمسحها ويبقى الجهاز', (t) async {
    Future<void> clear() async {
      expect(bar(t).count, 0);
      expect(find.text('لا توجد منتجات بهذه التصفية.'), findsOneWidget);
      expect(find.text('لا توجد منتجات هنا حالياً.'), findsNothing);
      await t.tap(find.text('مسح التصفية'));
      await t.pump();
      expect(selected(t), 3);
      expect(source(t), [4]);
      expect(bar(t).count, 1);
      expect(find.text('لا توجد منتجات بهذه التصفية.'), findsNothing);
    }

    await open(t, _page);
    bar(t).filter.brands.add('Spigen');
    bar(t).filter.min = 5;
    bar(t).onChanged();
    await tap(t, 'آيفون 18 برو ماكس');
    await clear();
    expect(bar(t).filter.activeCount, 0);

    // رقاقة القسم الفرعي في «عرض المزيد»
    await t.pumpWidget(const SizedBox());
    await open(t, _page, kind: ListingKind.collection);
    await t.tap(find.widgetWithText(PillChip, 'جلد'));
    await t.pump();
    await tap(t, 'آيفون 18 برو ماكس');
    await clear();

    // قسم فاضي فعلاً بدون تصفية: الرسالة العادية
    await t.pumpWidget(const SizedBox());
    await open(t, () => {..._page(old: true), 'products': <Object>[]});
    expect(find.text('لا توجد منتجات هنا حالياً.'), findsOneWidget);
    expect(find.text('مسح التصفية'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('خادم قديم أو بدون أجهزة: الصفحة مثل قبل', (t) async {
    for (final page in [_page(old: true), _page(devices: const [])]) {
      await t.pumpWidget(const SizedBox());
      await open(t, () => page);
      expect(find.byType(DevicePicker), findsNothing);
      expect(find.text('شنو جهازك؟'), findsNothing);
      expect(source(t), [1, 2, 3, 4, 5]);
    }
    expect(t.takeException(), isNull);
  });

  testWidgets('سحب الصفحة للتحديث: الجهاز المختار يبقى، وإذا اختفى يرجع «الكل»', (t) async {
    var page = _page();
    await open(t, () => page);
    Future<void> refresh() async {
      unawaited(t.widget<RefreshIndicator>(find.byType(RefreshIndicator)).onRefresh());
      await settle(t);
    }

    await tap(t, 'آيفون دو');
    await refresh();
    expect(selected(t), 1);
    expect(source(t), [1, 2]);
    page = _page(devices: const [_p17, _p18]);
    await refresh();
    expect(selected(t), isNull);
    expect(source(t), [1, 2, 3, 4, 5]);
    await tap(t, 'آيفون 17 برو ماكس');
    page = _page(old: true);
    await refresh();
    expect(find.byType(DevicePicker), findsNothing);
    expect(source(t), [1, 2, 3, 4, 5]);
    expect(t.takeException(), isNull);
  });

  testWidgets('قارئ الشاشة: زر ومختار', (t) async {
    final handle = t.ensureSemantics();
    await open(t, _page);
    await tap(t, 'آيفون دو');
    for (final (name, on) in [('آيفون دو', true), ('الكل', false)]) {
      final flags = t
          .getSemantics(find.ancestor(of: tile(name), matching: find.byType(GestureDetector)).first)
          .getSemanticsData();
      expect(flags.label, name);
      expect(flags.flagsCollection.isButton, isTrue);
      expect(flags.flagsCollection.isSelected, on ? ui.Tristate.isTrue : ui.Tristate.isFalse, reason: name);
    }
    handle.dispose();
  });

  testWidgets('بدون فيضان: 320 بخط كبير، والآيباد، والليلي، والإنجليزي', (t) async {
    final long = {
      ..._duo,
      'id': 9,
      'name': 'سامسونج جالكسي زد فولد 8 ألترا إصدار خاص طويل جداً',
      'name_en': 'Samsung Galaxy Z Fold8 Ultra',
    };
    for (final dark in [false, true]) {
      for (final en in [false, true]) {
        for (final (w, scale) in [(320.0, 1.6), (320.0, 3.0), (393.0, 1.0), (1032.0, 1.0)]) {
          AppColors.dark = dark;
          L.en = en;
          await t.pumpWidget(const SizedBox());
          await open(
            t,
            () => _page(devices: [_duo, long, _p17, _p18]),
            size: Size(w, 1400),
            scale: scale,
          );
          final why = 'dark=$dark en=$en w=$w scale=$scale';
          expect(t.takeException(), isNull, reason: why);
          expect(find.text(en ? 'What\'s your device?' : 'شنو جهازك؟'), findsOneWidget, reason: why);
          final box = t.getRect(find.byType(DevicePicker));
          expect(
            box.bottom,
            greaterThanOrEqualTo(t.getRect(tile(en ? 'Samsung Galaxy Z Fold8 Ultra' : long['name'] as String)).bottom),
            reason: why,
          );
          final card = t.widget<Container>(
            find.descendant(of: find.byType(DevicePicker), matching: find.byType(Container)).first,
          );
          expect((card.decoration! as BoxDecoration).color, dark ? const Color(0xFF161B22) : Colors.white, reason: why);
          await tap(t, en ? 'iPhone Duo' : 'آيفون دو');
          expect(source(t), [1, 2], reason: why);
          expect(t.takeException(), isNull, reason: why);
        }
      }
    }
  });
}
