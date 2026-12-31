import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
// ignore: depend_on_referenced_packages
import 'package:file/local.dart';
import 'package:flutter/rendering.dart';
// ignore: depend_on_referenced_packages
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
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
import 'package:topad/screens/order_screen.dart';
import 'package:topad/screens/product_screen.dart';
import 'package:topad/screens/track_screen.dart';
import 'package:topad/widgets/account_designs.dart';
import 'package:topad/widgets/order_requests.dart';

/// إصلاحات صفحات الطلب والعناوين و«حسابي»: التحديث، الحالة بالعربي، أسباب الإلغاء، التأكيد، الحدود، الآيباد، ألوان الليلي
class _Http extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _Client();
}

class _Client implements HttpClient {
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async =>
      _Request('$method ${url.path}${url.query.isEmpty ? '' : '?${url.query}'}');
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

final _sent = <String>[];
int _count(String s) => _sent.where((x) => x.contains(s)).length;

/// حالة الخادم الآن
String _status = 'new', _review = 'can';
bool _down = false, _noReasons = false;
Completer<void>? _slow;

const _names = {'new': 'تم الطلب', 'processing': 'جاري التجهيز', 'cancelled': 'ملغي', 'completed': 'مكتمل'};

Map<String, dynamic> _order({String? status, List<Object>? history}) => {
  'number': '10482',
  'status': status ?? _status,
  'status_ar': _names[status ?? _status] ?? 'معلّق',
  'created_at': '2026-12-20T10:00:00Z',
  'total': 12.5,
  'subtotal': 11.5,
  'shipping_fee': 1,
  'count': 1,
  'payment_label': 'كي نت',
  'payment_status_ar': 'مدفوع',
  'items': [
    {'id': 1, 'name': 'محول', 'slug': 'hub', 'image': '/img/hub.webp', 'price': 11.5, 'qty': 1, 'total': 11.5},
  ],
  'images': ['/img/hub.webp', '/img/b.webp'],
  'history': history ?? [],
  'can_cancel': (status ?? _status) == 'new',
};

Map<String, dynamic> _summary(String n) => {
  'number': n,
  'status': _status,
  'status_ar': _names[_status],
  'created_at': '2026-12-20T10:00:00Z',
  'total': 12.5,
  'count': 1,
  'items': 1,
  'images': ['/img/hub.webp', '/img/b.webp'],
  'url': '/order?n=$n&k=abc',
  if (n == '10481') 'shipment': {'carrier_name': 'DHL', 'tracking_number': '7730'},
};

final _addresses = [
  for (final i in [1, 2, 3])
    {
      'id': i,
      'label': i == 1 ? 'البيت' : 'العمل $i',
      'recipient': 'محمد العلي',
      'phone': '50000000',
      'country_code': 'KW',
      'city': 'حولي',
      'area': 'السالمية',
      'block': '5',
      'street': '10',
      'building': '22',
      'is_default': i == 1,
      if (i == 2) 'floor': '3',
    },
];

(int, Object) _server(String path) {
  final p = path.split('?').first;
  if (_down) {
    return (
      500,
      {
        'error': {'message': 'الخادم متوقف'},
      },
    );
  }
  if (p.endsWith('orders/view')) return (200, {'order': _order()});
  if (p.endsWith('orders/reasons')) {
    if (_noReasons) {
      return (
        500,
        {
          'error': {'message': 'ما وصلت الأسباب'},
        },
      );
    }
    return (
      200,
      {
        'cancel': [
          {'code': 'mind', 'label': 'غيّرت رأيي'},
        ],
        'return': [
          {'code': 'bad', 'label': 'المنتج فيه عيب'},
        ],
      },
    );
  }
  if (p.contains('account/orders/')) {
    return (
      200,
      {
        'order': {
          'invoice_url': '/order?n=10482&k=abc',
          'items': [
            {'product_slug': 'hub', 'review': _review},
          ],
        },
      },
    );
  }
  if (p.endsWith('account/orders')) {
    return (
      200,
      {
        'orders': [
          for (final n in ['10482', '10481', '10480']) _summary(n),
        ],
      },
    );
  }
  if (p.contains('track-order/')) {
    return (
      200,
      {
        'orders': [_summary('10482'), _summary('10481')],
      },
    );
  }
  if (p.contains('account/addresses')) return (200, {'addresses': _addresses, 'message': 'تم'});
  return (200, <String, dynamic>{});
}

class _Request implements HttpClientRequest {
  _Request(this.path);
  final String path;
  @override
  final HttpHeaders headers = _Headers();
  @override
  Future<void> addStream(Stream<List<int>> stream) => stream.forEach((_) {});
  @override
  void add(List<int> data) {}
  @override
  Future<HttpClientResponse> close() async {
    _sent.add(path);
    if (path.contains('logout')) await _slow?.future;
    final (code, body) = _server(path);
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

class _Me extends Auth {
  bool _out = false;
  @override
  Customer? get customer => _out
      ? null
      : Customer.fromJson({'id': 1, 'full_name': 'محمد العلي', 'email': 'name@example.com', 'phone': '50000000'});
  @override
  bool get ready => true;
  @override
  Future<void> refresh() async {}
  @override
  Future<void> logout() async {
    await super.logout();
    _out = true;
    notifyListeners();
  }
}

final _root = GlobalKey();

/// الشاشة كاملة بدون نزول (القوائم الكسولة تبني اللي يبان فقط)
const _tall = Size(393, 1900);
Future<void>? _ready;

Future<void> _wait(WidgetTester t, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
    await t.pump(const Duration(milliseconds: 120));
  }
}

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await _wait(t);
}

Future<void> _open(
  WidgetTester t,
  int design,
  Widget page, {
  Size size = const Size(393, 852),
  bool dark = false,
  double text = 1,
  bool tab = false,
}) async {
  AppColors.dark = dark;
  AccountDesigns.style.value = design;
  t.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MultiProvider(
      key: UniqueKey(),
      providers: [
        ChangeNotifierProvider<Auth>(create: (_) => _Me()),
        ChangeNotifierProvider(create: (_) => Library()),
        ChangeNotifierProvider(create: (_) => Cart()),
      ],
      child: RepaintBoundary(
        key: _root,
        child: MaterialApp(
          key: UniqueKey(),
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          builder: (c, app) => MediaQuery(
            data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(text)),
            child: Directionality(textDirection: TextDirection.rtl, child: app!),
          ),
          home: tab
              ? page
              : Builder(
                  builder: (c) => TextButton(
                    onPressed: () => Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => page)),
                    child: const Text('open'),
                  ),
                ),
        ),
      ),
    ),
  );
  if (!tab) await t.tap(find.text('open'));
  await _wait(t);
}

/// SHOTS=مجلد لحفظ الصور (للمراجعة بالعين)
Future<void> _shot(WidgetTester t, String name) async {
  final dir = Platform.environment['SHOTS'];
  if (dir == null) return;
  final b = _root.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await t.runAsync(() async {
    final img = await b.toImage();
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    await File('$dir/$name.png').writeAsBytes(data!.buffer.asUint8List());
  });
}

Future<void> _close(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 6));
}

Future<void> _pull(WidgetTester t) async {
  final at = t.getSize(find.byType(MaterialApp));
  await t.flingFrom(Offset(at.width / 2, 200), Offset(0, at.height * .45), 1200);
  await t.pump();
  await _wait(t, 14);
}

Future<void> _resume(WidgetTester t) async {
  for (final s in [AppLifecycleState.inactive, AppLifecycleState.resumed]) {
    t.binding.handleAppLifecycleStateChanged(s);
  }
  await _wait(t);
}

double _contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return (math.max(x, y) + .05) / (math.min(x, y) + .05);
}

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
    CachedNetworkImageProvider.defaultCacheManager = _Photos();
  });
  late HttpOverrides? old;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    old = HttpOverrides.current;
    HttpOverrides.global = _Http();
    _sent.clear();
    _status = 'new';
    _review = 'can';
    _down = _noReasons = false;
    _slow = null;
    AccountData.instance.clear();
    Inbox.instance.reset();
    resetOrderReasons();
    OrderScreen.resumeGap = const Duration(seconds: 30);
  });
  tearDown(() {
    HttpOverrides.global = old;
    AppColors.dark = false;
    AccountDesigns.style.value = 0;
  });
  Future<void> ready(WidgetTester t) => t.runAsync(() => _ready ??= Api.instance.init());

  Widget guestOrder() => OrderScreen(
    order: _order(status: 'new'),
    viewN: '10482',
    viewK: 'abc',
  );

  for (final d in [0, 1, 2, 3, 4, 5, 6]) {
    testWidgets('الشكل $d: صفحة الطلب تتحدث بالسحب، والفشل يبقي المعروض مع رسالة', (t) async {
      await ready(t);
      await _open(t, d, guestOrder(), size: _tall);
      expect(find.text('إلغاء الطلب'), findsOneWidget);
      _status = 'processing';
      await _pull(t);
      expect(_count('orders/view?n=10482&k=abc'), 1);
      expect(find.text('إلغاء الطلب'), findsNothing);
      _down = true;
      await _pull(t);
      expect(find.text('الخادم متوقف'), findsOneWidget);
      expect(find.text('المنتجات').evaluate().length + find.text('محول').evaluate().length, greaterThan(0));
      expect(t.takeException(), isNull);
      await _close(t);
    });
  }

  testWidgets('الرجوع للتطبيق يحدّث الطلب، مو أكثر من مرة كل 30 ثانية، وبدون رسالة إذا فشل', (t) async {
    await ready(t);
    for (final d in [0, 1]) {
      _sent.clear();
      _status = 'new';
      OrderScreen.resumeGap = const Duration(seconds: 30);
      await _open(t, d, guestOrder(), size: _tall);
      await _resume(t);
      expect(_count('orders/view'), 0);
      OrderScreen.resumeGap = Duration.zero;
      _down = true;
      await _resume(t);
      expect(_count('orders/view'), 1);
      expect(find.text('الخادم متوقف'), findsNothing);
      expect(find.text('إلغاء الطلب'), findsOneWidget);
      _down = false;
      _status = 'processing';
      await _resume(t);
      expect(find.text('إلغاء الطلب'), findsNothing);
      await _close(t);
    }
  });

  testWidgets('بعد الرجوع من كتابة التقييم تتحدث حالته', (t) async {
    await ready(t);
    for (final d in [0, 1]) {
      _status = 'completed';
      _review = 'can';
      await _open(t, d, const AccountOrderScreen(number: '10482'), size: _tall);
      expect(find.text('قيّم المنتج'), findsWidgets);
      await t.ensureVisible(find.text('قيّم المنتج').last);
      await t.tap(find.text('قيّم المنتج').last);
      await _wait(t);
      expect(find.byType(ProductScreen), findsOneWidget);
      _review = 'pending';
      t.state<NavigatorState>(find.byType(Navigator)).pop();
      await _wait(t);
      expect(find.text('قيّم المنتج'), findsNothing, reason: '$d');
      expect(find.text('تقييمك قيد المراجعة'), findsOneWidget, reason: '$d');
      await _close(t);
    }
  });

  testWidgets('«طلباتي» الأساسية ونتائج التتبع تتحدث بعد الرجوع من الطلب', (t) async {
    await ready(t);
    await _open(t, 0, const AccountOrdersScreen());
    expect(find.text('تم الطلب'), findsNWidgets(3));
    await _tap(t, find.text('الطلب 10482'));
    expect(find.byType(OrderScreen), findsOneWidget);
    _status = 'cancelled';
    t.state<NavigatorState>(find.byType(Navigator)).pop();
    await _wait(t);
    expect(find.text('ملغي'), findsNWidgets(3));
    await _close(t);

    for (final d in [0, 1]) {
      _status = 'new';
      await _open(t, d, const TrackOrderScreen());
      await t.enterText(find.byType(EditableText).first, '10482');
      await _tap(t, find.text('تتبع الطلب'));
      expect(find.text('تم الطلب'), findsNWidgets(2), reason: '$d');
      await _tap(t, find.textContaining('10482').first);
      expect(find.byType(OrderScreen), findsOneWidget);
      _status = 'cancelled';
      t.state<NavigatorState>(find.byType(Navigator)).pop();
      await _wait(t);
      expect(find.text('ملغي'), findsOneWidget, reason: '$d');
      expect(find.text('تم الطلب'), findsOneWidget, reason: '$d');
      await _close(t);
    }
  });

  testWidgets('طلب ملغي أو مسترجع أو معلّق بدون سجل: الحالة بالعربي', (t) async {
    await ready(t);
    for (final (st, ar) in [('cancelled', 'ملغي'), ('refunded', 'مسترجع'), ('on_hold', 'معلّق')]) {
      for (final label in [ar, '']) {
        await _open(
          t,
          0,
          OrderScreen(
            order: {
              ..._order(status: st),
              'status_ar': label,
            },
            viewN: '10482',
            viewK: 'abc',
          ),
        );
        expect(find.text(st), findsNothing);
        expect(find.text(ar), findsNWidgets(label.isEmpty ? 1 : 2));
        await _close(t);
      }
    }
  });

  testWidgets('أسباب الإلغاء إذا ما وصلت: رسالة وزر إعادة المحاولة', (t) async {
    await ready(t);
    for (final d in [0, 1]) {
      resetOrderReasons();
      _noReasons = true;
      await _open(t, d, guestOrder(), size: _tall);
      await _tap(t, find.text('إلغاء الطلب'));
      expect(find.text('ما وصلت الأسباب'), findsOneWidget);
      _noReasons = false;
      await _tap(t, find.text('إعادة المحاولة'));
      expect(find.text('ما وصلت الأسباب'), findsNothing);
      expect(find.text('غيّرت رأيي'), findsOneWidget);
      expect(t.takeException(), isNull);
      await _close(t);
    }
  });

  testWidgets('حذف العنوان في الشكل الأساسي يسأل أولاً', (t) async {
    await ready(t);
    await _open(t, 0, const AddressesScreen());
    Future<void> menu() async {
      await _tap(t, find.byType(PopupMenuButton<String>).first);
      await _tap(t, find.text('حذف'));
      expect(find.text('تحذف هذا العنوان؟'), findsOneWidget);
    }

    await menu();
    expect(_count('DELETE'), 0);
    await _tap(t, find.text('إلغاء'));
    expect(_count('DELETE'), 0);
    await menu();
    await _tap(t, find.text('حذف'));
    expect(_count('DELETE'), 1);
    await _close(t);
  });

  testWidgets('حدود العنوان مثل حدود الطلب، مع رسالة', (t) async {
    await ready(t);
    for (final d in [0, 1]) {
      _sent.clear();
      final a = {..._addresses.first, 'street': 'ش' * 81, 'apartment': '1' * 21};
      await _open(t, d, AddressFormScreen(address: a), size: _tall);
      await _tap(t, find.text('حفظ العنوان'));
      expect(_count('PUT'), 0);
      expect(find.text('أقصى حد 80 حرف'), findsOneWidget);
      expect(find.text('الدور / الشقة: أقصى حد 20 حرف'), findsOneWidget);
      await _open(t, d, AddressFormScreen(address: {...a, 'street': 'ش' * 80, 'apartment': '1' * 20}), size: _tall);
      await _tap(t, find.text('حفظ العنوان'));
      expect(_count('PUT'), 1);
      await _close(t);
    }
  });

  testWidgets('تسجيل الخروج: دائرة، والضغط مرة ثانية ما يعيده', (t) async {
    await ready(t);
    for (final d in [0, 1, 6]) {
      _sent.clear();
      _slow = Completer();
      await _open(t, d, const AccountScreen(), tab: true);
      // آخر الصفحة في القائمة الكسولة
      await t.drag(find.byType(Scrollable).first, const Offset(0, -3000));
      await _wait(t, 2);
      await _tap(t, find.text('تسجيل الخروج'));
      await _tap(t, find.text('تسجيل الخروج').last);
      expect(_count('logout'), 1);
      expect(find.byType(CircularProgressIndicator), findsWidgets, reason: '$d');
      await _tap(t, find.text('تسجيل الخروج'));
      expect(find.text('تريد تسجيل الخروج من حسابك؟'), findsNothing);
      expect(_count('logout'), 1);
      _slow!.complete();
      await _wait(t);
      expect(find.text('تسجيل الدخول'), findsOneWidget);
      await _close(t);
    }
  });

  testWidgets('الشكل الأساسي على الآيباد: عمودان بالطول والعرض', (t) async {
    await ready(t);
    for (final dark in [false, true]) {
      for (final (name, page, card) in <(String, Widget, Finder)>[
        ('orders', const AccountOrdersScreen(), find.textContaining('الطلب 1048')),
        ('addr', const AddressesScreen(), find.byType(PopupMenuButton<String>)),
      ]) {
        Finder cards() => find.ancestor(of: card, matching: find.byType(Card));
        for (final size in const [Size(320, 568), Size(393, 852), Size(834, 1194), Size(1024, 768), Size(1194, 834)]) {
          await _open(t, 0, page, size: size, dark: dark);
          final r = [for (var i = 0; i < 3; i++) t.getRect(cards().at(i))];
          if (size.width < 600) {
            expect(r[0].left, 12);
            expect(r[0].width, size.width - 24);
          } else {
            expect(r[0].top, r[1].top);
            expect(r[0].height, r[1].height);
            expect(r[0].left, greaterThan(r[1].right));
            expect(r[2].top, greaterThan(r[0].bottom));
            expect(size.width - r[0].right, closeTo(r[1].left, .5));
          }
          if (size.width < 600) expect(r[1].top - r[0].bottom, closeTo(10, .01));
          expect(t.takeException(), isNull, reason: '$name $size');
          await _shot(t, '${name}_${size.width.toInt()}${dark ? '_d' : ''}');
        }
      }
    }
    await _close(t);
  });

  testWidgets('مربعات «حسابي» الأساسي على قد محتواها: بدون قص ولا فراغ كبير', (t) async {
    await ready(t);
    for (final text in [1.0, 1.4, 2.0]) {
      for (final w in [320.0, 360.0, 375.0, 393.0, 430.0, 600.0, 744.0, 834.0, 1194.0]) {
        await _open(t, 0, const AccountScreen(), size: Size(w, 1000), text: text, tab: true);
        expect(t.takeException(), isNull, reason: '$w $text');
        final r = [
          for (final n in ['طلباتي', 'عناويني', 'معلوماتي', 'الأمان'])
            t.getRect(find.ancestor(of: find.text(n), matching: find.byType(InkWell)).first),
        ];
        expect(r.map((x) => x.top).toSet(), hasLength(w >= 700 ? 1 : 2), reason: '$w');
        if (text == 1) {
          expect(r[0].height, lessThanOrEqualTo(126), reason: '$w');
          if (w == 393 || w == 430) expect(r[0].height, closeTo((w - 40) / 2 / 1.55, .01)); // كما كانت
          await _shot(t, 'acc_${w.toInt()}');
        }
      }
    }
    await _close(t);
  });

  testWidgets('الشكل 6 على الآيباد: فاتورتان كاملتان، والباقي لطرف الشاشة', (t) async {
    await ready(t);
    for (final size in const [Size(393, 852), Size(834, 1194), Size(1194, 834)]) {
      await _open(t, 6, const AccountScreen(), size: size, tab: true);
      final row = find.ancestor(of: find.byType(AcPaper).first, matching: find.byType(Scrollable)).first;
      expect(t.getSize(row).width, size.width);
      if (size.width > 700) {
        final a = t.getRect(find.byType(AcPaper).at(0)), b = t.getRect(find.byType(AcPaper).at(1));
        final left = (size.width - 720) / 2 + 14;
        expect(b.left, closeTo(left, .5));
        expect(a.right, closeTo(size.width - left, .5));
      } else {
        expect(t.getSize(find.byType(AcPaper).first).width, closeTo(393 * .86 - 4, .01));
      }
      expect(t.takeException(), isNull);
      await _shot(t, 'acc6_${size.width.toInt()}');
    }
    await _close(t);
  });

  test('ألوان الحالات بالليلي واضحة (4.5 فأكثر)، والفاتح كما هو', () {
    AppColors.dark = true;
    for (final s in ['new', 'processing', 'on_hold', 'shipped', 'completed', 'cancelled', 'refunded']) {
      final c = StatusChip.colorOf(s);
      expect(_contrast(c, Color.alphaBlend(c.withValues(alpha: .1), AppColors.card)), greaterThan(4.5), reason: s);
    }
    AppColors.dark = false;
    expect(StatusChip.colorOf('processing'), const Color(0xFFC45500));
    expect(StatusChip.colorOf('on_hold'), const Color(0xFF8A6D00));
  });
}
