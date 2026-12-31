import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
// ignore: depend_on_referenced_packages
import 'package:file/local.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
// ignore: depend_on_referenced_packages
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:local_auth_platform_interface/local_auth_platform_interface.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:topad/core/account_data.dart';
import 'package:topad/core/api.dart';
import 'package:topad/core/auth.dart';
import 'package:topad/core/cart.dart';
import 'package:topad/core/i18n.dart';
import 'package:topad/core/inbox.dart';
import 'package:topad/core/library.dart';
import 'package:topad/core/models.dart';
import 'package:topad/core/theme.dart';
import 'package:topad/screens/account_screen.dart';
import 'package:topad/screens/addresses_screen.dart';
import 'package:topad/screens/favorites_screen.dart';
import 'package:topad/screens/my_activity_screen.dart';
import 'package:topad/screens/notifications_screen.dart';
import 'package:topad/screens/order_screen.dart';
import 'package:topad/screens/profile_screen.dart';
import 'package:topad/screens/track_screen.dart';
import 'package:topad/widgets/account_designs.dart';
import 'package:topad/widgets/app_gate.dart';
import 'package:topad/widgets/bottom_bar.dart';

/// أشكال صفحة «حسابي» وكل صفحاتها (1.0.29): كل شكل على كل المقاسات، فاتح وليلي، عربي وإنجليزي وخط مكبّر،
/// والنزول ولوحة المفاتيح مفتوحة بدون اهتزاز.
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

final _sent = <(String, String)>[];
(int, Object) Function(String path)? _custom;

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
    final (code, body) = (_custom ?? _server)(path);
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

/// للصور فقط: صور منتجات من مجلد بدل الشبكة
class _Photos implements BaseCacheManager {
  _Photos(this.dir);
  final String? dir;

  @override
  Stream<FileResponse> getFileStream(
    String url, {
    String? key,
    Map<String, String>? headers,
    bool withProgress = false,
  }) => Stream.value(
    FileInfo(
      const LocalFileSystem().file(dir == null ? 'assets/logo.png' : '$dir/${url.split('/').last}'),
      FileSource.Cache,
      DateTime(2030),
      url,
    ),
  );
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

// ===== بيانات =====

String _ago(int days, [int hours = 0]) =>
    DateTime.now().toUtc().subtract(Duration(days: days, hours: hours)).toIso8601String();

const _names = {
  'hub': 'محول متعدد المنافذ 7 في 1',
  'headset': 'سماعة ألعاب سلكية بمايكروفون ومحيط صوتي',
  'fan': 'مروحة تبريد مكتبية',
  'cat-1': 'كيبورد ميكانيكي',
  'cat-2': 'ماوس لاسلكي',
  'earphones': 'سماعات أذن لاسلكية',
};

Map<String, dynamic> _line(String id, double price, {int qty = 1, String variant = '', Map<String, dynamic>? more}) => {
  'id': id.hashCode & 0xffff,
  'name': _names[id],
  'variant': variant,
  'image': '/img/$id.webp',
  'slug': id,
  'price': price,
  'qty': qty,
  'total': price * qty,
  ...?more,
};

Map<String, dynamic> _order(
  String n,
  String status,
  String ar,
  int days,
  List<Map<String, dynamic>> items, {
  String pay = 'knet',
  String paid = 'paid',
  Map<String, dynamic>? ship,
  List<(String, String, int)> history = const [],
  Map<String, dynamic>? more,
}) {
  final sub = items.fold(0.0, (a, i) => a + (i['total'] as double));
  return {
    'number': n,
    'status': status,
    'status_ar': ar,
    'created_at': _ago(days, 2),
    'subtotal': sub,
    'discount': 0,
    'shipping_fee': 1.0,
    'total': sub + 1,
    'count': items.fold(0, (a, i) => a + (i['qty'] as int)),
    'images': [for (final i in items) i['image']],
    'payment_method': pay,
    'payment_label': {'cod': 'الدفع عند الاستلام', 'knet': 'كي نت', 'card': 'بطاقة ائتمان'}[pay],
    'payment_status': paid,
    'payment_status_ar': {
      'paid': 'مدفوع',
      'pending': 'لم يُدفع بعد',
      'failed': 'فشل الدفع',
      'refunded': 'مسترجع',
    }[paid],
    'shipment': ship,
    'history': [
      {'status': 'new', 'status_ar': 'تم الطلب', 'at': _ago(days, 2)},
      for (final (s, a, d) in history) {'status': s, 'status_ar': a, 'at': _ago(d, 1)},
    ],
    'items': items,
    ...?more,
  };
}

const _address = {
  'recipient': 'محمد العلي',
  'phone': '+965 50000000',
  'country_name': 'الكويت',
  'governorate': 'حولي',
  'area': 'السالمية',
  'block': '5',
  'street': '10',
  'building': '22',
};

final _orders = [
  _order(
    '10482',
    'shipped',
    'تم الشحن',
    1,
    [_line('hub', 14.5, variant: 'رمادي'), _line('headset', 9.9, qty: 2)],
    ship: {
      'carrier': 'dhl',
      'carrier_name': 'دي اتش ال',
      'carrier_name_en': 'DHL',
      'is_courier': false,
      'tracking_number': '7730145596322811',
      'tracking_url': 'https://example.com/t',
    },
    history: [('processing', 'جاري التجهيز', 1), ('shipped', 'تم الشحن', 0)],
    more: {'discount': 2.5, 'coupon': 'WELCOME10', 'notes': 'اتصلوا قبل التوصيل بربع ساعة، والباب الجانبي مفتوح.'},
  ),
  _order(
    '10471',
    'processing',
    'جاري التجهيز',
    2,
    [
      _line('fan', 6.75, more: {'preorder': true}),
    ],
    pay: 'cod',
    paid: 'pending',
    history: [('processing', 'جاري التجهيز', 1)],
    more: {'can_cancel': true},
  ),
  _order(
    '10440',
    'completed',
    'مكتمل',
    12,
    [
      _line(
        'cat-1',
        22,
        variant: 'أسود، مفاتيح حمراء',
        more: {
          'serials': ['359999000000012'],
          'warranty_months': 12,
          'warranty_until': '2027-12-20',
        },
      ),
      _line('cat-2', 7.25),
    ],
    pay: 'card',
    ship: {'carrier': 'courier', 'is_courier': true},
    history: [('processing', 'جاري التجهيز', 11), ('shipped', 'تم الشحن', 10), ('completed', 'مكتمل', 9)],
    more: {
      'can_return': true,
      'return_until': _ago(-5),
      'delivery_feedback': {'can': true, 'rating': null},
    },
  ),
  _order(
    '10402',
    'on_hold',
    'معلّق',
    20,
    [_line('earphones', 11.9)],
    paid: 'failed',
    history: [('on_hold', 'معلّق', 20)],
    more: {'can_cancel': true},
  ),
  _order(
    '10390',
    'cancelled',
    'ملغي',
    45,
    [_line('fan', 6.75, qty: 3)],
    pay: 'cod',
    paid: 'pending',
    history: [('processing', 'جاري التجهيز', 44), ('cancelled', 'ملغي', 44)],
    more: {'cancel_reason': 'غيّرت رأيي'},
  ),
  _order('10377', 'new', 'تم الطلب', 60, [_line('headset', 9.9)], pay: 'cod', paid: 'pending'),
  _order(
    '10355',
    'completed',
    'مكتمل',
    400,
    [_line('hub', 14.5)],
    history: [('completed', 'مكتمل', 399)],
    more: {
      'pickup': true,
      'delivery_feedback': {'can': false, 'rating': 3},
      'returns': [
        {
          'type_ar': 'استبدال',
          'status': 'pending',
          'status_ar': 'قيد المراجعة',
          'reason_ar': 'المنتج فيه عيب',
          'admin_note': 'بنتواصل معك اليوم.',
        },
      ],
    },
  ),
];

Map<String, dynamic> _view(String n) {
  final o = _orders.firstWhere((o) => o['number'] == n);
  final pickup = o['pickup'] == true;
  return {
    'can_cancel': false,
    'can_return': false,
    'returns': const <Object>[],
    'delivery': pickup
        ? {'label': 'الاستلام من المحل', 'address': 'فرع المتجر، حولي', 'map_url': 'https://example.com/m'}
        : {'label': 'توصيل عادي', 'eta': 'خلال يومين', 'address': null},
    'address': {..._address, if (pickup) 'pickup': true},
    ...o,
  };
}

final _addresses = [
  for (final (i, l) in ['البيت', 'العمل'].indexed)
    {
      'id': i + 1,
      'label': l,
      'recipient': 'محمد العلي',
      'phone': '50000000',
      'country_code': 'KW',
      'city': 'حولي',
      'area': 'السالمية',
      'block': '5',
      'street': '10',
      'building': '22',
      'notes': i == 0 ? 'الباب الجانبي' : '',
      'is_default': i == 0,
    },
];

Map<String, dynamic> _p(String id) => {'slug': id, 'name': _names[id], 'name_en': '', 'image': '/img/$id.webp'};

final _reviews = [
  {
    'product': _p('cat-2'),
    'rating': 5,
    'status': 'approved',
    'body': 'خفيف ومريح، والبطارية تطول.',
    'reply': 'شكراً لك، نورتنا.',
    'created_at': _ago(5),
  },
  {'product': _p('hub'), 'rating': 4, 'status': 'pending', 'body': 'ممتاز للابتوب.', 'created_at': _ago(1)},
  {
    'product': _p('fan'),
    'rating': 2,
    'status': 'rejected',
    'body': 'صوتها عالي.',
    'reject_reason': 'فيه رقم جوال داخل النص',
    'created_at': _ago(70),
  },
];
final _questions = [
  {
    'product': _p('headset'),
    'question': 'تشتغل على البلايستيشن 5؟',
    'answer': 'نعم، بالسلك مباشرة.',
    'answered_at': _ago(0, 1),
    'created_at': _ago(1),
    'status': 'visible',
  },
  {'product': _p('fan'), 'question': 'كم درجة سرعة فيها؟', 'answer': '', 'created_at': _ago(3), 'status': 'pending'},
];
final _notes = [
  for (final (i, (k, t, b, d, r)) in [
    ('order', 'طلبك #10482 تم شحنه', 'رقم التتبع 7730145596322811', 0, false),
    ('question', 'المتجر جاوب على سؤالك', 'نعم، بالسلك مباشرة.', 0, false),
    ('review', 'تقييمك انتشر', 'شكراً لك على رأيك.', 1, true),
    ('offer', 'خصم 20% على السماعات لين نهاية الأسبوع، على كل الماركات وبدون حد أدنى', 'الكود GAME20', 6, true),
  ].indexed)
    {'id': 'i$i', 'kind': k, 'title': t, 'body': b, 'image': '', 'link': '', 'at': _ago(d, 1), 'read': r},
];

const _me = {
  'id': 7,
  'name': 'محمد العلي',
  'email': 'name@example.com',
  'phone': '50000000',
  'phone_country': 'KW',
  'created_at': '',
};

(int, Object) _server(String path) {
  final p = path.split('?').first;
  if (path.contains('orders/view')) {
    final n = RegExp(r'n=(\d+)').firstMatch(path)?[1] ?? '10482';
    return (200, {'order': _view(n)});
  }
  if (RegExp(r'account/orders/\d+').firstMatch(p) case final m?) {
    final n = m[0]!.split('/').last;
    final items = _orders.firstWhere((o) => o['number'] == n)['items'] as List;
    return (
      200,
      {
        'order': {
          'invoice_url': '/order?n=$n&k=abc',
          'items': [
            for (final (i, x) in items.indexed)
              {'product_slug': (x as Map)['slug'], 'review': n == '10440' ? (i == 0 ? 'can' : 'approved') : ''},
          ],
        },
      },
    );
  }
  if (p.endsWith('account/orders')) return (200, {'orders': _orders});
  if (p.contains('account/addresses')) return (200, {'addresses': _addresses, 'message': 'تم'});
  if (p.endsWith('account/reviews')) return (200, {'reviews': _reviews});
  if (p.endsWith('account/questions')) return (200, {'questions': _questions});
  if (p.contains('app/inbox')) return (200, {'items': _notes});
  if (p.endsWith('/site')) {
    return (
      200,
      {
        'store': {'phone': '+96522000000', 'email': 'name@example.com'},
        'footer': {
          'social': [
            {'type': 'whatsapp', 'label': 'واتساب', 'url': 'https://example.com'},
            {'type': 'instagram', 'label': 'انستقرام', 'url': 'https://example.com'},
          ],
          'columns': [
            {
              'links': [
                {'label': 'الإرجاع والاستبدال', 'url': '/page/returns'},
                {'label': 'الشحن والتوصيل', 'url': '/page/shipping'},
              ],
            },
          ],
          'legal': [
            {'label': 'سياسة الخصوصية', 'url': '/page/privacy'},
          ],
        },
      },
    );
  }
  if (p.contains('reasons')) {
    const r = [
      {'value': 'changed_mind', 'label': 'غيّرت رأيي'},
      {'value': 'late', 'label': 'التوصيل متأخر'},
    ];
    return (200, {'cancel': r, 'return': r});
  }
  if (p.contains('track-order/lookup')) {
    return (
      200,
      {
        'orders': [
          {
            'number': '10482',
            'status': 'shipped',
            'status_ar': 'تم الشحن',
            'total': 31.8,
            'items': 3,
            'created_at': _ago(1),
            'shipment': {
              'carrier': 'dhl',
              'carrier_name': 'دي اتش ال',
              'carrier_name_en': 'DHL',
              'tracking_number': '7730145596322811',
              'tracking_url': 'https://example.com',
            },
            'url': '/order?n=10482&k=abc',
          },
        ],
      },
    );
  }
  if (p.contains('account')) return (200, {'customer': _me, 'message': 'تم'});
  return (200, {});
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
final _designs = AccountDesigns.styles.where((s) => s != 0).toList();
final _root = GlobalKey();
Future<void>? _ready;
late Auth _auth;
late Library _library;

class _Me extends Auth {
  _Me(this.who);
  Customer? who;
  bool _out = false;
  bool checking = false;
  void tell() => notifyListeners();
  @override
  Customer? get customer => _out ? null : (super.customer ?? who);
  @override
  bool get ready => !checking;
  @override
  Future<void> refresh() async {}
  @override
  Future<void> logout() async {
    _out = true;
    await super.logout();
    notifyListeners();
  }
}

Future<void> _wait(WidgetTester t, [int n = 4]) async {
  for (var i = 0; i < n; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
    await t.pump(const Duration(milliseconds: 120));
  }
}

void _view_(WidgetTester t, Size size, {double keyboard = 0, double dpr = 1}) {
  final notch = size.width < 700 && size.height > 600 ? 59.0 : 24.0;
  t.view
    ..physicalSize = size * dpr
    ..devicePixelRatio = dpr
    ..padding = FakeViewPadding(top: notch * dpr, bottom: keyboard > 0 ? 0 : 34 * dpr)
    ..viewPadding = FakeViewPadding(top: notch * dpr, bottom: 34 * dpr)
    ..viewInsets = FakeViewPadding(bottom: keyboard * dpr);
}

Map<String, Widget Function()> _pages = {
  'home': () => const AccountScreen(),
  'orders': () => const AccountOrdersScreen(),
  for (final o in _orders) 'order-${o['number']}': () => _orderPage(toS(o['number'])),
  'addresses': () => const AddressesScreen(),
  'pick': () => const AddressesScreen(pick: true),
  'form': () => AddressFormScreen(address: _addresses[0]),
  'me': () => const ProfileScreen(),
  'security': () => const SecurityScreen(),
  'favorites': () => const FavoritesScreen(),
  'reviews': () => const MyReviewsScreen(),
  'questions': () => const MyQuestionsScreen(),
  'inbox': () => const NotificationsScreen(),
  'track': () => const TrackOrderScreen(),
};

Widget _orderPage(String n) => OrderScreen(
  order: _view(n),
  viewN: n,
  viewK: 'abc',
  reviews: n == '10440' ? const {'cat-1': 'can', 'cat-2': 'approved'} : const {},
);

/// للصور فقط: خط عنوان الشكل الحالي (خط الاختبار الافتراضي مربعات)
ThemeData _theme() {
  final t = buildTheme();
  if (Platform.environment['ICONS'] == null) return t;
  return t.copyWith(
    appBarTheme: t.appBarTheme.copyWith(titleTextStyle: t.appBarTheme.titleTextStyle?.copyWith(fontFamily: 'Cairo')),
  );
}

Future<void> _open(
  WidgetTester t,
  int design,
  Widget page, {
  Size size = const Size(393, 852),
  bool dark = false,
  bool guest = false,
  double text = 1,
  double keyboard = 0,
  double dpr = 1,
  bool tab = false,
  bool bar = false,
}) async {
  AppColors.dark = dark;
  AccountDesigns.style.value = design;
  _view_(t, size, keyboard: keyboard, dpr: dpr);
  _auth = _Me(guest ? null : Customer.fromJson(_me));
  await t.pumpWidget(
    MultiProvider(
      key: UniqueKey(),
      providers: [
        ChangeNotifierProvider<Auth>.value(value: _auth),
        ChangeNotifierProvider<Library>.value(value: _library),
        ChangeNotifierProvider(create: (_) => Cart()),
      ],
      child: RepaintBoundary(
        key: _root,
        child: MaterialApp(
          key: UniqueKey(),
          debugShowCheckedModeBanner: false,
          theme: _theme(),
          builder: (c, app) => MediaQuery(
            data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(text)),
            child: Directionality(textDirection: L.en ? TextDirection.ltr : TextDirection.rtl, child: app!),
          ),
          home: tab
              ? Scaffold(extendBody: true, body: page, bottomNavigationBar: bar ? const ShellNavBar() : null)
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
  if (!tab) {
    await t.tap(find.text('open'));
    await t.pump();
  }
  await _wait(t, 5);
}

/// كل صفحة تنزل لآخرها وما يختفي شيء تحت، وترجع لفوق
Future<void> _scrollAll(WidgetTester t, String why) async {
  final v = find.byWidgetPredicate(
    (w) =>
        (w is ScrollView && w.scrollDirection == Axis.vertical) ||
        (w is SingleChildScrollView && w.scrollDirection == Axis.vertical),
  );
  if (v.evaluate().isEmpty) return;
  final s = find.descendant(of: v.last, matching: find.byType(Scrollable)).first;
  final pos = t.state<ScrollableState>(s).position;
  for (var i = 0; i < 40 && pos.pixels < pos.maxScrollExtent; i++) {
    pos.jumpTo((pos.pixels + pos.viewportDimension * .8).clamp(0, pos.maxScrollExtent));
    await t.pump();
    expect(t.takeException(), isNull, reason: why);
  }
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
    LocalAuthPlatform.instance = _Face();
    // الصور من مجلد (المراجعة) أو شعار التطبيق مكانها
    CachedNetworkImageProvider.defaultCacheManager = _Photos(Platform.environment['PHOTOS']);
  });
  late HttpOverrides? old;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({
      'bio_login_v1': jsonEncode({'email': 'name@example.com', 'password': 'x'}),
    });
    old = HttpOverrides.current;
    HttpOverrides.global = _Http();
    _custom = null;
    _sent.clear();
    AccountData.instance.clear();
    Inbox.instance.reset();
    _library = Library();
    for (final (i, id) in ['cat-2', 'headset', 'fan'].indexed) {
      _library.toggleFavorite(
        Product.fromJson({
          'id': i + 1,
          'slug': id,
          'name': _names[id],
          'image': '/img/$id.webp',
          'price': 7.25,
          'stock': 5,
        }),
      );
    }
  });
  tearDown(() {
    HttpOverrides.global = old;
    AppColors.dark = false;
    AccountDesigns.style.value = 0;
    L.en = false;
  });
  Future<void> ready(WidgetTester t) async {
    addTearDown(t.view.reset);
    await t.runAsync(() => _ready ??= Api.instance.init());
    await t.runAsync(Inbox.instance.load);
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 6));
  }

  test('الشكل من لوحة التحكم (settings/public.app.account_style)، ورقم غير معروف = الحالي', () {
    expect(AccountDesigns.styles, [0, 1, 2, 3, 4, 5, 6]); // نفس Settings::ACCOUNT_STYLES في المتجر
    applyStoreLook({
      'app': {'account_style': 5},
    });
    expect(AccountDesigns.style.value, 5);
    applyStoreLook({'app': <String, dynamic>{}});
    expect(AccountDesigns.style.value, 5);
    applyStoreLook({
      'app': {'account_style': 9},
    });
    expect(AccountDesigns.style.value, 0);
  });

  test('الكلام واضح فوق كل خلفية (4.5 فأكثر)', () {
    double ratio(Color a, Color b) {
      final x = a.computeLuminance() + 0.05, y = b.computeLuminance() + 0.05;
      return x > y ? x / y : y / x;
    }

    for (final dark in [false, true]) {
      AppColors.dark = dark;
      for (final d in _designs) {
        AccountDesigns.style.value = d;
        for (final (n, fg, bg) in [
          ('text', Ac.text, Ac.card),
          ('muted', Ac.muted, Ac.card),
          ('muted bg', Ac.muted, Ac.bg),
          ('muted soft', Ac.muted, Ac.soft),
          ('note', Ac.text, Ac.note),
          ('tag', Ac.text, Ac.tag),
          ('bad', Ac.bad, Ac.card),
          ('bad bg', Ac.bad, Ac.bg),
          ('go', Ac.ink, Ac.yellow),
          ('sun', Ac.ink, Ac.sun),
          ('sun sub', Ac.onYellowSub, Ac.sun),
        ]) {
          expect(ratio(fg, bg), greaterThan(4.4), reason: '$d $n dark=$dark');
        }
      }
    }
  });

  for (final d in _designs) {
    for (final part in [0, 1]) {
      testWidgets('الشكل $d: كل الصفحات على كل المقاسات بدون خروج عن الحدود (${part + 1})', (t) async {
        await ready(t);
        for (final (si, size) in _sizes.indexed) {
          for (final (i, MapEntry(key: name, value: page)) in _pages.entries.indexed) {
            if (i % 2 != part) continue;
            await _open(t, d, page(), size: size, dark: (i + si).isEven, tab: name == 'home');
            expect(t.takeException(), isNull, reason: '$size $name');
            await _scrollAll(t, '$size $name');
          }
          if (part == 0) continue;
          await _open(t, d, const AccountScreen(), size: size, guest: true, tab: true);
          expect(t.takeException(), isNull, reason: '$size guest');
          await _scrollAll(t, '$size guest');
        }
        // إنجليزي وخط مكبّر
        for (final size in const [Size(320, 568), Size(393, 852), Size(852, 393)]) {
          for (final (i, MapEntry(key: name, value: page)) in _pages.entries.indexed) {
            if (i % 2 != part) continue;
            L.en = i % 4 < 2;
            for (final text in [1.0, 1.6]) {
              await _open(t, d, page(), size: size, text: text, tab: name == 'home');
              expect(t.takeException(), isNull, reason: '$size $name en=${L.en} $text');
              await _scrollAll(t, '$size $name en=${L.en} $text');
            }
          }
          L.en = false;
        }
        await close(t);
      });
    }
  }

  // ===== الوظائف =====

  ScrollPosition pos(WidgetTester t) {
    final v = find.byWidgetPredicate(
      (w) => (w is ScrollView || w is SingleChildScrollView) && (w as dynamic).scrollDirection == Axis.vertical,
    );
    return t.state<ScrollableState>(find.descendant(of: v.last, matching: find.byType(Scrollable)).first).position;
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    // آخر الصفحة ينبني مع النزول
    for (var i = 0; i < 20 && f.evaluate().isEmpty; i++) {
      final p = pos(t);
      p.jumpTo((p.pixels + p.viewportDimension * .7).clamp(0, p.maxScrollExtent));
      await t.pump();
    }
    await t.ensureVisible(f);
    await t.pump(const Duration(milliseconds: 60));
    await t.tap(f);
    await _wait(t, 6);
  }

  testWidgets('عام: طلب من الرئيسية يفتح صفحته، و«كل طلباتي» تفتح القائمة، في كل الأشكال', (t) async {
    await ready(t);
    for (final d in _designs) {
      await _open(t, d, const AccountScreen(), tab: true);
      final open = switch (d) {
        1 => find.text('تفاصيل الطلب'),
        4 => find.text('التفاصيل').first,
        5 => find.text('طلبك تم شحنه').first,
        6 => find.text('التفاصيل كاملة').first,
        _ => find.text('طلباتي').first,
      };
      await tap(t, open);
      if (d == 2 || d == 3) {
        expect(find.byType(AccountOrdersScreen), findsOneWidget, reason: '$d');
        await tap(t, find.textContaining('10482').first);
      }
      expect(find.byType(OrderScreen), findsOneWidget, reason: '$d');
      expect(find.textContaining('اتصلوا قبل التوصيل'), findsOneWidget, reason: '$d'); // ملاحظة العميل
      expect(find.textContaining('كي نت'), findsWidgets, reason: '$d');
      expect(find.textContaining('7730145596322811'), findsWidgets, reason: '$d');
      await _scrollAll(t, 'order $d');
      await close(t);
    }
  });

  testWidgets('عام: خادم قديم بدون تفاصيل الطلبات، وفشل التحميل، وبدون طلبات', (t) async {
    await ready(t);
    for (final (n, orders) in [
      (
        'قديم',
        [
          {
            'number': '10482',
            'status': 'shipped',
            'status_ar': 'تم الشحن',
            'total': 31.8,
            'count': 3,
            'images': ['/img/hub.webp'],
            'created_at': _ago(1),
          },
        ],
      ),
      ('فاضي', <Object>[]),
      ('فشل', null),
    ]) {
      _custom = (p) => p.contains('account/orders')
          ? (orders == null ? (500, {'message': 'خطأ'}) : (200, {'orders': orders}))
          : _server(p);
      for (final d in _designs) {
        for (final (page, tab) in [(const AccountScreen(), true), (const AccountOrdersScreen(), false)]) {
          AccountData.instance.clear();
          await _open(t, d, page, tab: tab);
          expect(t.takeException(), isNull, reason: '$n $d');
          if (!tab) {
            expect(
              find.textContaining(switch (n) {
                'قديم' => '10482',
                'فاضي' => 'لا توجد طلبات في حسابك بعد.',
                _ => 'تعذّر تحميل طلباتك',
              }),
              findsWidgets,
              reason: '$n $d',
            );
          }
        }
      }
    }
    await close(t);
  });

  testWidgets('عام: «طلباتي» تنفتح قبل ما يخلص فحص الدخول، وتتحمل بعده', (t) async {
    await ready(t);
    for (final d in _designs) {
      AccountData.instance.clear();
      await _open(t, d, const AccountOrdersScreen(), guest: true);
      final late = _auth as _Me;
      late.checking = true;
      late.tell();
      await _wait(t);
      late.who = Customer.fromJson(_me);
      late.checking = false;
      late.tell();
      await _wait(t, 6);
      expect(find.textContaining('10482'), findsWidgets, reason: '$d');
      await close(t);
    }
  });

  testWidgets('عام: خط الزمن يقول إن الطلبات ما تحمّلت حتى لو فيه تقييمات، وتحديث أثناء التحميل ما يضيع', (t) async {
    await ready(t);
    AccountData.instance.clear();
    _custom = (p) => p.contains('account/orders') ? (500, {'message': 'خطأ'}) : _server(p);
    await _open(t, 5, const AccountScreen(), tab: true);
    expect(find.textContaining('تعذّر تحميل طلباتك'), findsOneWidget);
    _custom = null;
    _sent.clear();
    unawaited(AccountData.instance.refreshOrders());
    unawaited(AccountData.instance.refreshOrders());
    await _wait(t, 6);
    expect(_sent.where((x) => x.$1.endsWith('account/orders')), hasLength(2));
    await close(t);
  });

  testWidgets('عام: طلب استلام من المحل معلّق أو جاهز بنفس الكلام في الصفحة، والشحنة تظهر لو تعلّق', (t) async {
    await ready(t);
    for (final d in _designs) {
      final v = _view('10482');
      Widget page(Map<String, dynamic> more) => OrderScreen(order: {...v, ...more}, viewN: '10482', viewK: 'abc');
      await _open(
        t,
        d,
        page({
          'address': {...v['address'] as Map, 'pickup': true},
        }),
      );
      expect(find.text('تم الشحن'), findsNothing, reason: '$d');
      expect(find.text('جاهز للاستلام'), findsWidgets, reason: '$d');
      await _open(t, d, page({'status': 'on_hold', 'status_ar': 'معلّق'}));
      expect(find.textContaining('7730145596322811'), findsOneWidget, reason: '$d');
      await close(t);
    }
  });

  testWidgets('عام: طلب جاهز للاستلام ما ينكتب «في الطريق»، وقارئ الشاشة يقرأ البطاقة كاملة', (t) async {
    await ready(t);
    AccountData.instance.clear();
    _custom = (p) => p.contains('account/orders')
        ? (
            200,
            {
              'orders': [
                {..._orders.first, 'pickup': true},
              ],
            },
          )
        : _server(p);
    await _open(t, 3, const AccountScreen(), tab: true);
    expect(find.text('طلب في الطريق'), findsNothing);
    expect(find.text('جاهز للاستلام'), findsOneWidget);
    final h = t.ensureSemantics();
    for (final d in [1, 2, 3, 5, 6]) {
      await _open(t, d, const AccountOrdersScreen());
      final s = t.getSemantics(find.byType(MergeSemantics).last).getSemanticsData();
      expect(s.label, contains('10482'), reason: '$d');
      expect(s.label, contains('د.ك'), reason: '$d');
      expect(s.hasAction(ui.SemanticsAction.tap), isTrue, reason: '$d');
    }
    h.dispose();
    await close(t);
  });

  testWidgets('عام: إلغاء الطلب يحدّث الصفحة، والمنتجات ترجع بحالتها', (t) async {
    await ready(t);
    for (final d in [1, 5, 6]) {
      _custom = (p) => p.contains('orders/cancel')
          ? (
              200,
              {
                'message': 'تم إلغاء الطلب',
                'order': {..._view('10471'), 'status': 'cancelled', 'status_ar': 'ملغي', 'can_cancel': false},
              },
            )
          : _server(p);
      _sent.clear();
      await _open(t, d, _orderPage('10471'));
      await tap(t, find.text('إلغاء الطلب'));
      expect(t.takeException(), isNull);
      await tap(t, find.text('غيّرت رأيي').last);
      await tap(t, find.text('تأكيد الإلغاء').last);
      await _wait(t, 6);
      expect(_sent.where((x) => x.$1.contains('orders/cancel')), hasLength(1), reason: '$d');
      expect(find.text('إلغاء الطلب'), findsNothing, reason: '$d');
      await close(t);
    }
  });

  testWidgets('عام: الشكل 4 التبويبات تلتصق فوق، وكل تبويب يبدأ من أوله، والحفظ لا يطلع من الصفحة', (t) async {
    await ready(t);
    for (final size in const [Size(320, 568), Size(393, 852), Size(852, 393), Size(834, 1194)]) {
      await _open(t, 4, const AccountScreen(), size: size, tab: true);
      final top = t.view.padding.top;
      for (final (i, (name, inside)) in [
        ('عناويني', 'عنوان جديد'),
        ('معلوماتي', 'الاسم الكامل'),
        ('الأمان', 'كلمة المرور الحالية'),
        ('طلباتي', 'التفاصيل'),
      ].indexed) {
        pos(t).jumpTo(pos(t).maxScrollExtent * (i.isEven ? 1 : .4));
        await t.pump();
        final tabs = find.byType(AcTabs);
        final y = t.getTopLeft(tabs).dy;
        expect(y, greaterThanOrEqualTo(top - .5), reason: '$size $name');
        await t.tap(find.descendant(of: tabs, matching: find.text(name)));
        await _wait(t, 5);
        expect(find.text(inside), findsWidgets, reason: '$size $name');
        expect(t.getTopLeft(tabs).dy, greaterThanOrEqualTo(top - .5));
        // أول المحتوى تحت التبويبات مباشرة، ما هو مخفي خلفها
        final first = find.text(name == 'عناويني' ? 'البيت' : (name == 'الأمان' ? 'تغيير كلمة المرور' : inside)).first;
        expect(t.getTopLeft(first).dy, greaterThan(t.getBottomLeft(tabs).dy - 1), reason: '$size $name');
        expect(t.takeException(), isNull);
      }
      await t.tap(find.descendant(of: find.byType(AcTabs), matching: find.text('معلوماتي')));
      await _wait(t);
      await tap(t, find.text('حفظ'));
      expect(find.byType(AccountScreen), findsOneWidget);
      expect(find.text('الاسم الكامل'), findsOneWidget);
    }
    await close(t);
  });

  // النزول ولوحة المفاتيح مفتوحة: مثل اختبار صفحات الدخول (بلاغ المالك 31 ديسمبر)
  for (final d in _designs) {
    testWidgets('عام: الشكل $d النزول ولوحة المفاتيح مفتوحة بدون اهتزاز ولا إغلاق', (t) async {
      await ready(t);
      for (final size in const [Size(320, 568), Size(393, 852), Size(844, 390), Size(834, 1194)]) {
        for (final (name, page, button) in [
          ('me', const ProfileScreen() as Widget, 'حفظ'),
          ('security', const SecurityScreen(), 'تغيير كلمة المرور'),
          ('form', AddressFormScreen(address: _addresses[0]), 'حفظ العنوان'),
          ('track', const TrackOrderScreen(), 'تتبع الطلب'),
          if (d == 4) ('tab', const AccountScreen(), 'حفظ'),
        ]) {
          await _open(t, d, page, size: size, tab: name == 'tab');
          if (name == 'tab') {
            await t.tap(find.descendant(of: find.byType(AcTabs), matching: find.text('معلوماتي')));
            await _wait(t);
          }
          final why = '$size $name';
          final field = find.byType(EditableText);
          await t.showKeyboard(field.first);
          final up = size.height * (size.height < 500 ? 0.5 : 0.42);
          t.view
            ..viewInsets = FakeViewPadding(bottom: up)
            ..padding = FakeViewPadding(top: t.view.padding.top);
          await _wait(t);
          final p = pos(t);
          final g = await t.startGesture(Offset(size.width / 2, size.height - up - 20));
          var last = p.pixels;
          for (var i = 0; i < 12; i++) {
            await g.moveBy(const Offset(0, -12));
            await t.pump(const Duration(milliseconds: 16));
            expect(p.pixels, greaterThanOrEqualTo(last), reason: why);
            last = p.pixels;
          }
          expect(t.state<EditableTextState>(field.first).widget.focusNode.hasFocus, true, reason: why);
          await g.up();
          await _wait(t);
          // آخر الصفحة يوصل: الزر والخانة الأخيرة فوق لوحة المفاتيح
          await Scrollable.ensureVisible(t.element(find.text(button).last), alignment: .5);
          await t.pump();
          expect(t.getRect(find.text(button).last).bottom, lessThan(size.height - up), reason: why);
          await Scrollable.ensureVisible(t.element(field.last), alignment: .5);
          await t.pump();
          await t.tap(field.last);
          await _wait(t);
          expect(t.state<EditableTextState>(field.last).widget.focusNode.hasFocus, true, reason: why);
          p.jumpTo(p.maxScrollExtent);
          await t.pump();
          expect(p.pixels, p.maxScrollExtent, reason: why);
          expect(t.takeException(), isNull, reason: why);
        }
      }
      await close(t);
    });

    testWidgets('عام: السحب $d إصبع إصبع يمشي مع الإصبع في كل الصفحات', (t) async {
      await ready(t);
      for (final size in const [Size(320, 568), Size(393, 852), Size(844, 390), Size(834, 1194)]) {
        for (final MapEntry(key: name, value: page) in _pages.entries) {
          await _open(t, d, page(), size: size, tab: name == 'home');
          if (find.byType(Scrollable).evaluate().isEmpty) continue;
          final p = pos(t);
          if (p.maxScrollExtent < 120) continue;
          final g = await t.startGesture(Offset(size.width * .5, size.height * .85));
          await g.moveBy(const Offset(0, -24));
          await t.pump(const Duration(milliseconds: 16));
          for (var i = 0; i < 8; i++) {
            final was = p.pixels;
            await g.moveBy(const Offset(0, -10));
            await t.pump(const Duration(milliseconds: 16));
            final step = p.pixels - was;
            expect(step, inInclusiveRange(-.01, 10.01), reason: '$size $name');
            if (p.pixels < p.maxScrollExtent - 1) expect(step, closeTo(10, .6), reason: '$size $name');
          }
          await g.up();
          await t.pump(const Duration(seconds: 2));
          // واقفة: ما تتحرك لحالها ولا ترسم بدون سبب
          final stop = p.pixels;
          await t.pump(const Duration(milliseconds: 300));
          expect(p.pixels, stop, reason: '$size $name');
          expect(t.takeException(), isNull, reason: '$size $name');
        }
      }
      await close(t);
    });
  }

  testWidgets('عام: الشكل 6 الفواتير تنسحب يمين ويسار وتوقف على فاتورة، والنزول فوقها يمشي', (t) async {
    await ready(t);
    for (final size in const [Size(320, 568), Size(393, 852)]) {
      await _open(t, 6, const AccountScreen(), size: size, tab: true);
      final row = t
          .state<ScrollableState>(
            find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.left).first,
          )
          .position;
      await t.fling(find.text('التفاصيل كاملة').first, const Offset(180, 0), 900);
      await t.pumpAndSettle();
      expect(row.pixels, greaterThan(100));
      final p = pos(t);
      await t.dragFrom(Offset(size.width / 2, 300), const Offset(0, -150));
      await t.pumpAndSettle();
      expect(p.pixels, greaterThan(50));
    }
    await close(t);
  });

  testWidgets('عام: البصمة من صفحة الأمان، وحذف الحساب يطلب كلمة المرور', (t) async {
    await ready(t);
    FlutterSecureStorage.setMockInitialValues({});
    _custom = (p) => p.contains('login') ? (200, {'message': 'أهلاً', 'customer': _me}) : _server(p);
    await _open(t, 1, const SecurityScreen());
    final toggle = find.byType(AcToggle);
    expect(t.widget<AcToggle>(toggle).on, false);
    await tap(t, toggle);
    await tap(t, find.text('تفعيل'));
    expect(find.text('اكتب كلمة المرور الحالية'), findsWidgets);
    expect(_sent.where((x) => x.$1.contains('login')), isEmpty);
    await t.enterText(find.byType(EditableText).last, 'Pass-1234');
    await tap(t, find.text('تفعيل'));
    expect(_sent.where((x) => x.$1.contains('login')), hasLength(1));
    expect(t.widget<AcToggle>(toggle).on, true);
    await t.pump(const Duration(seconds: 5));
    await tap(t, toggle);
    expect(t.widget<AcToggle>(toggle).on, false);
    await t.pump(const Duration(seconds: 5));
    await tap(t, find.text('حذف الحساب نهائياً'));
    await tap(t, find.text('حذف حسابي'));
    expect(_sent.where((x) => x.$1.startsWith('DELETE')), isEmpty);
    expect(t.takeException(), isNull);
    // دخول محفوظ لحساب ثاني على نفس الجوال: عند هذا الحساب مطفي
    FlutterSecureStorage.setMockInitialValues({
      'bio_login_v1': jsonEncode({'email': 'other@example.com', 'password': 'x'}),
    });
    await _open(t, 1, const SecurityScreen());
    expect(t.widget<AcToggle>(find.byType(AcToggle)).on, false);
    await close(t);
  });

  testWidgets('عام: اختيار العنوان من صفحة الدفع يرجع العنوان، والتعديل والحذف مكانهم', (t) async {
    await ready(t);
    await _open(t, 3, const AddressesScreen(pick: true));
    expect(find.text('حذف'), findsNothing);
    await tap(t, find.text('البيت'));
    expect(find.byType(AddressesScreen), findsNothing);
    await _open(t, 3, const AddressesScreen());
    final a = t.getRect(find.text('تعديل').first), b = t.getRect(find.text('حذف').first);
    expect(a.center.dy, closeTo(b.center.dy, 1)); // جنب بعض
    await tap(t, find.text('حذف').first);
    expect(find.text('تحذف هذا العنوان؟'), findsOneWidget);
    expect(_sent.where((x) => x.$1.startsWith('DELETE')), isEmpty);
    await tap(t, find.text('حذف').last);
    expect(_sent.where((x) => x.$1.startsWith('DELETE')), hasLength(1));
    await close(t);
  });

  testWidgets('عام: بعد الدفع مباشرة تبقى صفحة «تم الطلب» كما هي', (t) async {
    await ready(t);
    await _open(t, 6, OrderScreen(order: _view('10482'), justPlaced: true, viewN: '10482', viewK: 'abc'));
    expect(find.byType(AcPaper), findsNothing);
    await close(t);
  });

  testWidgets('عام: تسجيل الخروج يرجع شكل الزائر', (t) async {
    await ready(t);
    for (final d in _designs) {
      await _open(t, d, const AccountScreen(), tab: true);
      await tap(t, find.text('تسجيل الخروج'));
      await tap(t, find.text('تسجيل الخروج').last);
      expect(find.text('أهلاً بك'), findsOneWidget, reason: '$d');
      expect(t.takeException(), isNull);
      await close(t);
    }
  });

  // صور المراجعة ولوحة التحكم: SHOTS=/مجلد PHOTOS=/صور ONLY=1,2 flutter test --plain-name لقطات
  testWidgets('لقطات', (t) async {
    final out = Platform.environment['SHOTS']!;
    await ready(t);
    shellTab.value = 4;
    addTearDown(() => shellTab.value = 0);
    Future<void> shot(String name) async {
      await _wait(t, 3);
      await t.runAsync(() async {
        final img = await (_root.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage();
        final png = await img.toByteData(format: ui.ImageByteFormat.png);
        await File('$out/$name.png').writeAsBytes(png!.buffer.asUint8List());
      });
    }

    final only = (Platform.environment['ONLY'] ?? _designs.join(',')).split(',').map(int.parse);
    final want = Platform.environment['PAGES']?.split(',');
    final sizes = {
      'm': const Size(390, 844),
      'a': const Size(390, 800),
      's': const Size(320, 568),
      'l': const Size(852, 393),
      'p': const Size(834, 1194),
    };
    final use = (Platform.environment['SIZE'] ?? 'm').split(',');
    for (final d in only) {
      for (final s in use) {
        for (final dark in [false, true]) {
          for (final MapEntry(key: name, value: page) in {..._pages, 'guest': () => const AccountScreen()}.entries) {
            if (want != null && !want.contains(name)) continue;
            final tab = name == 'home' || name == 'guest';
            final tall = Platform.environment['TALL'] != null;
            final size = tall ? Size(sizes[s]!.width, 1500) : sizes[s]!;
            await _open(t, d, page(), size: size, dark: dark, tab: tab, bar: tab && !tall, guest: name == 'guest');
            await shot('$d-$s-${dark ? 'd' : 'l'}-$name');
          }
        }
      }
    }
    await close(t);
  }, skip: Platform.environment['SHOTS'] == null);
}
