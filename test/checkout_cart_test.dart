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
import 'package:topad/core/discount.dart';
import 'package:topad/core/library.dart';
import 'package:topad/core/theme.dart';
import 'package:topad/screens/auth_screen.dart';
import 'package:topad/screens/cart_screen.dart';
import 'package:topad/screens/checkout_screen.dart';
import 'package:topad/screens/order_screen.dart';
import 'package:topad/widgets/bottom_bar.dart';
import 'package:topad/widgets/common.dart';
import 'package:topad/widgets/forms.dart';

/// السلة وإتمام الطلب: عدم تكرار الطلب، والعنوان المحفوظ، والكود، والحدود، والعمودين على الآيباد بالعرض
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

final _sent = <(String, Map<String, dynamic>)>[];
final _hold = <String, Completer<void>>{};
var _offline = false;
final _lost = <String>{}; // النت انقطع قبل الرد
final _reply = <String, (int, Object)>{};
double Function(Map<String, dynamic> body)? _discountOf;
List<Object> _addresses = [];

List<Map<String, dynamic>> _bodies(String p) => [
  for (final (path, body) in _sent)
    if (path.endsWith(p)) body,
];

class _Request implements HttpClientRequest {
  _Request(this.path);
  final String path;
  final _bytes = <int>[];
  @override
  final HttpHeaders headers = _Headers();
  @override
  Future<void> addStream(Stream<List<int>> stream) => stream.forEach(_bytes.addAll);
  @override
  Future<HttpClientResponse> close() async {
    final body = _bytes.isEmpty
        ? <String, dynamic>{}
        : Map<String, dynamic>.from(jsonDecode(utf8.decode(_bytes)) as Map);
    _sent.add((path, body));
    for (final e in _hold.entries.toList()) {
      if (path.endsWith(e.key)) await e.value.future;
    }
    if (_offline && path.endsWith('/orders')) throw const SocketException('Failed host lookup: x');
    if (_lost.any(path.endsWith)) throw const SocketException('lost');
    for (final e in _reply.entries) {
      if (path.endsWith(e.key)) return _Response(e.value.$1, jsonEncode(e.value.$2));
    }
    return _Response(path == 'POST /api/orders' ? 201 : 200, jsonEncode(_server(path, body)));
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

Map<String, Object?> _address({
  int id = 1,
  String city = 'حولي',
  String building = '22',
  String floor = '',
  String apartment = '',
  String street = '10',
  String notes = '',
  bool isDefault = true,
}) => {
  'id': id,
  'label': 'عنوان $id',
  'recipient': 'محمد العلي',
  'phone': '50000000',
  'country_code': 'KW',
  'city': city,
  'area': 'السالمية',
  'block': '5',
  'street': street,
  'building': building,
  'floor': floor,
  'apartment': apartment,
  'notes': notes,
  'is_default': isDefault,
};

const _order = {
  'number': '104821',
  'status': 'new',
  'status_ar': 'جديد',
  'total': 11.0,
  'created_at': '2026-12-30T10:00:00Z',
  'items': <Object>[],
  'history': <Object>[],
  'address': <String, Object>{'recipient': 'محمد'},
};

Object _server(String p, Map<String, dynamic> body) {
  if (p.endsWith('settings/public')) {
    return {
      'shipping_countries': ['KW', 'SA'],
      'payment_methods': [
        {
          'code': 'cod',
          'title': 'الدفع عند الاستلام',
          'countries': ['KW', 'SA'],
        },
      ],
      'min_order': {'KW': 0, 'SA': 500},
      'coupons_enabled': true,
    };
  }
  if (p.endsWith('shipping/quote')) {
    return {
      'available': true,
      'options': [
        {'id': 'standard', 'label': 'توصيل عادي', 'price': 1},
      ],
    };
  }
  if (p.endsWith('cart/discount')) {
    final d = _discountOf?.call(body) ?? 0;
    final code = body['code'];
    return {
      'codes_enabled': true,
      'coupon': code == null ? null : {'code': code, 'title': 'خصم', 'discount': d},
    };
  }
  if (p.endsWith('account/addresses')) return {'addresses': _addresses};
  if (p.endsWith('/orders') || p.contains('orders/view')) {
    return {'order': _order, 'view_url': '/order?n=104821&k=abc'};
  }
  return <String, Object>{};
}

class _Who extends Auth {
  Customer? who;
  @override
  Customer? get customer => who;
  @override
  bool get ready => true;
  @override
  Future<void> refresh() async {}
  void signIn() {
    who = _me;
    notifyListeners();
  }
}

final _me = Customer.fromJson({
  'id': 7,
  'name': 'محمد العلي',
  'email': 'mine@example.com',
  'phone': '50000000',
  'phone_country': 'KW',
  'created_at': '',
});

/// بيانات آخر طلب على الجوال (لشخص ثاني)
const _saved = {
  'country': 'KW',
  'name': 'سالم القديم',
  'phone_local': '60000000',
  'phone_country': 'KW',
  'email': 'old@example.com',
  'governorate': 'الجهراء',
  'area': 'النسيم',
  'block': '9',
  'street': '99',
  'house': '7',
};

Map<String, Object> _item(int id, int qty) => {
  'id': id,
  'slug': 'p$id',
  'name': 'منتج $id',
  'image': '',
  'price': 10,
  'qty': qty,
  'stock': 50,
};

const _phone = Size(393, 852), _landscape = Size(852, 393), _pad = Size(1194, 834), _padPortrait = Size(834, 1194);

late _Who _auth;
late Cart _cart;
Future<void>? _once;

Future<void> _wait(WidgetTester t, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
    await t.pump(const Duration(milliseconds: 130));
  }
}

Future<void> _show(WidgetTester t, Widget page, {Size size = _phone, int items = 1, bool signedIn = false}) async {
  addTearDown(t.view.reset);
  t.view
    ..physicalSize = size
    ..devicePixelRatio = 1
    ..padding = const FakeViewPadding(top: 40, bottom: 20)
    ..viewPadding = const FakeViewPadding(top: 40, bottom: 20);
  await t.runAsync(() => _once ??= Api.instance.init());
  _auth = _Who()..who = signedIn ? _me : null;
  if (items > 0) {
    await SharedPreferences.getInstance().then(
      (p) => p.setString('cart_v1', jsonEncode([for (var i = 1; i <= items; i++) _item(i, 1)])),
    );
  }
  _cart = Cart();
  await _cart.load();
  await _open(t, page);
}

/// يفتح الصفحة فوق صفحة ثانية (حتى يكون فيه رجوع)
Future<void> _open(WidgetTester t, Widget page) async {
  await t.pumpWidget(
    MultiProvider(
      key: UniqueKey(),
      providers: [
        ChangeNotifierProvider<Auth>.value(value: _auth),
        ChangeNotifierProvider(create: (_) => Library()),
        ChangeNotifierProvider.value(value: _cart),
      ],
      child: MaterialApp(
        key: UniqueKey(),
        theme: buildTheme(),
        builder: (c, app) => Directionality(textDirection: TextDirection.rtl, child: app!),
        home: Builder(
          builder: (c) => TextButton(
            onPressed: () => Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => page)),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await t.tap(find.text('open'));
  await _wait(t, 8);
}

Finder _field(String label) => find.descendant(
  of: find.ancestor(of: find.text(label), matching: find.byType(Column)).first,
  matching: find.byType(EditableText),
);

String _text(WidgetTester t, String label) => t.widget<EditableText>(_field(label)).controller.text;

const _house = 'المنزل / المبنى', _street = 'الشارع', _notes = 'ملاحظات للتوصيل (اختياري)', _name = 'الاسم الكامل';

Future<void> _confirm(WidgetTester t, [int n = 8]) async {
  await t.tap(find.widgetWithText(AmazonButton, 'تأكيد الطلب'));
  await _wait(t, n);
}

Future<void> _close(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 6));
}

void main() {
  setUpAll(() async {
    final font = FontLoader('Cairo');
    for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      font.addFont(File('assets/fonts/Cairo-$w.ttf').readAsBytes().then(ByteData.sublistView));
    }
    await font.load();
  });
  HttpOverrides? old;
  setUp(() {
    old = HttpOverrides.current;
    HttpOverrides.global = _Http();
    AppFont.style.value = 1;
    SharedPreferences.setMockInitialValues({'checkout_v1': jsonEncode(_saved)});
    _sent.clear();
    _hold.clear();
    _lost.clear();
    _reply.clear();
    _discountOf = null;
    _addresses = [];
    shellTab.value = 0;
  });
  tearDown(() {
    HttpOverrides.global = old;
    AppFont.style.value = 0;
  });

  group('الطلب لا يتكرر', () {
    testWidgets('ضاع الرد: رسالة واضحة، ونفس الرمز بعد فتح الصفحة وبعد فتح التطبيق', (t) async {
      await _show(t, const CheckoutScreen());
      _lost.add('/orders');
      await _confirm(t);
      expect(find.text('لم يصلنا رد المتجر'), findsOneWidget);
      expect(_cart.isEmpty, isFalse);
      final token = _bodies('/orders').single['token'];
      expect(token, matches(r'^[A-Za-z0-9-]{16,64}$'));

      // تسكّر التطبيق وانفتح
      _cart = Cart();
      await _cart.load();
      _lost.clear();
      await _open(t, const CheckoutScreen());
      await _confirm(t);
      expect(_bodies('/orders').last['token'], token);
      // المتجر يرد بالطلب الأول: نجاح عادي والسلة تفضى
      expect(find.byType(OrderScreen), findsOneWidget);
      expect(_cart.isEmpty, isTrue);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('cart_order_token_v1'), isNull);
      await _close(t);
    });

    testWidgets('بعد ضياع الرد: طلب ملغى يُرسل من جديد برمز جديد، وطلب بتفاصيل ثانية تظهر رسالته', (t) async {
      for (final cancelled in [true, false]) {
        _sent.clear();
        _reply.clear();
        await _show(t, const CheckoutScreen());
        _reply['/orders'] = (
          200,
          {
            'order': {..._order, 'status': cancelled ? 'cancelled' : 'new', 'total': 99.0},
            'view_url': '/order?n=104821&k=abc',
          },
        );
        await _confirm(t);
        final tokens = _bodies('/orders').map((b) => b['token']).toSet();
        expect(_bodies('/orders'), hasLength(cancelled ? 2 : 1));
        expect(tokens, hasLength(cancelled ? 2 : 1));
        expect(find.text('طلبك مسجّل من قبل'), findsOneWidget);
        await t.tap(find.text('حسناً'));
        await _wait(t, 8);
        expect(t.widget<OrderScreen>(find.byType(OrderScreen)).justPlaced, isFalse);
        expect(_cart.isEmpty, isTrue);
        await _close(t);
      }
    });

    testWidgets('بدون إنترنت أصلاً: رسالة الاتصال المعتادة', (t) async {
      await _show(t, const CheckoutScreen());
      _offline = true;
      addTearDown(() => _offline = false);
      await _confirm(t);
      expect(find.text('تعذّر إتمام الطلب'), findsOneWidget);
      expect(find.text('لم يصلنا رد المتجر'), findsNothing);
      await _close(t);
    });

    testWidgets('عطل 5xx بدون رمز خطأ = لا نعرف، ورفض المتجر برسالته يبقى كما هو', (t) async {
      await _show(t, const CheckoutScreen());
      _reply['/orders'] = (504, 'Gateway Timeout');
      await _confirm(t);
      expect(find.text('لم يصلنا رد المتجر'), findsOneWidget);
      await t.tap(find.text('حسناً'));
      await _wait(t);
      _reply['/orders'] = (422, {'message': 'رقم الجوال غير صحيح.'});
      await _confirm(t);
      expect(find.text('تعذّر إتمام الطلب'), findsOneWidget);
      expect(find.text('رقم الجوال غير صحيح.'), findsOneWidget);
      await _close(t);
    });

    testWidgets('ضغطتان = طلب واحد، ولا رجوع أثناء الإرسال', (t) async {
      await _show(t, const CheckoutScreen());
      _hold['/orders'] = Completer();
      final button = find.widgetWithText(AmazonButton, 'تأكيد الطلب');
      final tap = t.widget<AmazonButton>(button).onTap!;
      tap();
      tap();
      await _wait(t);
      expect(_bodies('/orders'), hasLength(1));
      await t.binding.handlePopRoute();
      await _wait(t);
      expect(find.byType(CheckoutScreen), findsOneWidget);
      _hold['/orders']!.complete();
      await _wait(t, 8);
      expect(find.byType(OrderScreen), findsOneWidget);
      await _close(t);
    });

    test('الرمز نفسه مع نفس الكميات، ويتغير معها، ويُنسى بعد تفريغ السلة', () async {
      Future<Cart> fresh(int qty) async {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('cart_v1', jsonEncode([_item(1, qty), _item(2, 1)]));
        final cart = Cart();
        await cart.load();
        return cart;
      }

      final cart = await fresh(1);
      final a = await cart.orderToken();
      expect(await cart.orderToken(), a);
      expect(await (await fresh(1)).orderToken(), a);
      cart.setQty('db-1', 2);
      final b = await cart.orderToken();
      expect(b, isNot(a));
      cart.clear();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(await (await fresh(2)).orderToken(), isNot(b));
    });

    testWidgets('منتج تغيّر سعره: تتحدث السلة والتوصيل والخصم، والتأكيد الثاني بنفس الرمز والسعر الجديد', (t) async {
      await _show(t, const CheckoutScreen());
      _reply['/orders'] = (
        409,
        {
          'error': {
            'code': 'cart_issues',
            'message': 'تغيّر منتج',
            'issues': [
              {'id': 'db-1', 'name': 'منتج 1', 'type': 'price_changed', 'price': 12, 'message': 'تغيّر السعر'},
            ],
          },
        },
      );
      await _confirm(t);
      final discounts = _bodies('cart/discount').length;
      await t.tap(find.text('حسناً'));
      await _wait(t);
      expect(_bodies('cart/discount').length, greaterThan(discounts));
      _reply.clear();
      await _confirm(t);
      final orders = _bodies('/orders');
      expect(orders.last['token'], orders.first['token']);
      expect(orders.last['expected_total'], 13);
      expect(find.byType(OrderScreen), findsOneWidget);
      await _close(t);
    });
  });

  group('بيانات العميل', () {
    testWidgets('الدخول من صفحة الدفع يمسح بيانات الشخص السابق', (t) async {
      await _show(t, const CheckoutScreen());
      expect(_text(t, _name), 'سالم القديم');
      await t.enterText(_field(_street), 'شارع كتبته');
      await t.tap(find.text('دخول'));
      await _wait(t);
      _auth.signIn();
      Navigator.of(t.element(find.byType(AuthScreen))).pop(true);
      await _wait(t, 8);
      expect(_text(t, _name), 'محمد العلي');
      expect(_text(t, 'البريد الإلكتروني'), 'mine@example.com');
      expect(_text(t, _house), '');
      expect(_text(t, 'المنطقة'), '');
      expect(_text(t, _street), 'شارع كتبته'); // المكتوب في هذه الزيارة يبقى
      expect(find.text('الجهراء'), findsNothing);
      await _close(t);
    });

    testWidgets('التوصيل يُحسب مع تحميل العناوين، والعنوان المتأخر لا يستبدل المكتوب', (t) async {
      _hold['account/addresses'] = Completer();
      _hold['shipping/quote'] = Completer();
      _addresses = [_address(street: '55')];
      await _show(t, const CheckoutScreen(), signedIn: true);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(find.text('التوصيل غير متاح حالياً.'), findsNothing);
      _hold['shipping/quote']!.complete();
      await _wait(t);
      expect(find.text('توصيل عادي'), findsOneWidget);
      // العنوان لم يصل: لا تأكيد على العنوان القديم
      expect(t.widget<AmazonButton>(find.byType(AmazonButton)).onTap, isNull);
      await t.enterText(_field(_street), 'كتبته الآن');
      _hold['account/addresses']!.complete();
      await _wait(t);
      expect(_text(t, _street), 'كتبته الآن');
      expect(t.widget<AmazonButton>(find.byType(AmazonButton)).onTap, isNotNull);
      await _close(t);
    });

    testWidgets('عنوان طويل ومحافظته خارج القائمة: لا خطأ، والدور والشقة تنتقل للملاحظات', (t) async {
      const building = 'مجمع الراية برج 3 المدخل الشرقي';
      _addresses = [
        _address(
          building: building,
          floor: '12',
          apartment: '45',
          city: 'محافظة قديمة',
          notes: 'الباب الخلفي',
          street: 'ش' * 100,
        ),
      ];
      await _show(t, const CheckoutScreen(), signedIn: true);
      expect(t.takeException(), isNull);
      expect(find.text('محافظة قديمة'), findsWidgets);
      expect(_text(t, _house), building);
      expect(_text(t, _notes), 'الدور 12، شقة 45\nالباب الخلفي');
      await _confirm(t);
      expect(find.text('النص طويل، الحد الأقصى 80 حرف.'), findsOneWidget);
      expect(_bodies('/orders'), isEmpty);
      await _close(t);
    });

    testWidgets('إرشادات المندوب تتبع العنوان، وتبقى إذا عدّلها العميل', (t) async {
      final home = _address(notes: 'الباب الخلفي'), work = _address(id: 2, notes: 'الاستقبال', isDefault: false);
      _addresses = [home, work];
      await _show(t, const CheckoutScreen(), signedIn: true);
      expect(_text(t, _notes), 'الباب الخلفي');
      Future<void> pick(String label) async {
        await Scrollable.ensureVisible(t.element(find.text('عناويني')), alignment: .5);
        await t.pump();
        await t.tap(find.text('عناويني'));
        await _wait(t, 8);
        await t.tap(find.text(label));
        await _wait(t, 8);
      }

      await pick('عنوان 2');
      expect(_text(t, _notes), 'الاستقبال');
      await t.enterText(_field(_notes), 'اتصل قبل');
      await _wait(t);
      await pick('عنوان 1');
      expect(_text(t, _notes), 'اتصل قبل');
      await _close(t);
    });

    testWidgets('صفر البداية يُحذف من الجوال المرسل والمحفوظ', (t) async {
      await _show(t, const CheckoutScreen());
      await t.enterText(find.descendant(of: find.byType(PhoneInput), matching: find.byType(EditableText)), '٠٥٥٥٥٥٥٥٥');
      await _wait(t);
      await _confirm(t);
      expect(_bodies('/orders').single['phone'], '+96555555555');
      final prefs = await SharedPreferences.getInstance();
      expect((jsonDecode(prefs.getString('checkout_v1')!) as Map)['phone_local'], '55555555');
      await _close(t);
    });

    testWidgets('خطأ في خانة بعيدة يُفحص وتطلع له الصفحة، والضغط على مكان فاضي يسكّر لوحة المفاتيح', (t) async {
      await _show(t, const CheckoutScreen(), items: 12);
      await t.enterText(find.descendant(of: find.byType(PhoneInput), matching: find.byType(EditableText)), '555');
      expect(t.testTextInput.isVisible, isTrue);
      await t.tap(find.text('عنوان التوصيل'));
      await _wait(t);
      expect(t.testTextInput.isVisible, isFalse);
      await t.drag(find.byType(SingleChildScrollView).first, const Offset(0, -4000));
      await _wait(t);
      await _confirm(t);
      expect(_bodies('/orders'), isEmpty);
      expect(t.getRect(find.byType(PhoneInput)).top, greaterThan(0));
      await _close(t);
    });
  });

  group('كود الخصم', () {
    testWidgets('فشل التحقق: رسالة ومنع التأكيد حتى يُعاد أو يُزال', (t) async {
      SharedPreferences.setMockInitialValues({'checkout_v1': jsonEncode(_saved), 'cart_coupon_v1': 'SAVE'});
      _lost.add('cart/discount');
      _discountOf = (_) => 2;
      await _show(t, const CheckoutScreen());
      const msg = 'تعذّر التحقق من كود الخصم SAVE. أعد المحاولة أو أزل الكود.';
      expect(find.text(msg), findsOneWidget);
      await _confirm(t);
      expect(_bodies('/orders'), isEmpty);
      await t.pump(const Duration(seconds: 6)); // الرسالة العائمة
      _lost.clear();
      await Scrollable.ensureVisible(t.element(find.text('إعادة المحاولة')), alignment: .5);
      await t.pump();
      await t.tap(find.text('إعادة المحاولة'));
      await _wait(t);
      expect(find.text(msg), findsNothing);
      await _confirm(t);
      expect(_bodies('/orders').single['coupon'], 'SAVE');
      expect(_bodies('/orders').single['expected_total'], 9);
      await _close(t);
    });

    testWidgets('فشل العرض التلقائي بدون كود لا يمنع التأكيد', (t) async {
      _lost.add('cart/discount');
      await _show(t, const CheckoutScreen());
      await _confirm(t);
      expect(_bodies('/orders'), hasLength(1));
      await _close(t);
    });

    testWidgets('+ ثم − بسرعة: خصم الكمية الصحيحة', (t) async {
      SharedPreferences.setMockInitialValues({'cart_coupon_v1': 'SAVE'});
      _discountOf = (b) => ((b['items'] as List).first as Map)['qty'] * 1.0 as double;
      await _show(t, const SizedBox());
      final d = DiscountState();
      Future<void> go({bool now = false}) async => d.refresh(_cart, now: now);
      await go(now: true);
      await _wait(t);
      expect(d.amount(100), 1);
      // المؤقت لم يبدأ
      _cart.setQty('db-1', 2);
      await go();
      _cart.setQty('db-1', 1);
      await go();
      await _wait(t);
      expect(d.amount(100), 1);
      // الطلب في الطريق
      _hold['cart/discount'] = Completer();
      _cart.setQty('db-1', 2);
      await go(now: true);
      await _wait(t, 2);
      _cart.setQty('db-1', 1);
      await go();
      expect(d.loading, isFalse);
      _hold['cart/discount']!.complete();
      await _wait(t);
      expect(d.amount(100), 1);
      d.dispose();
      await _close(t);
    });
  });

  group('المقاسات', () {
    testWidgets('السلة تقرأ الدولة من جديد كل ما ظهر التبويب', (t) async {
      shellTab.value = 3;
      await _show(t, const CartScreen(inTab: true));
      expect(find.textContaining('الحد الأدنى للطلب'), findsNothing);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('checkout_v1', jsonEncode({..._saved, 'country': 'SA'}));
      shellTab.value = 0;
      shellTab.value = 3;
      await _wait(t);
      expect(find.textContaining('الحد الأدنى للطلب'), findsOneWidget);
      expect(_bodies('cart/discount').last['country'], 'SA');
      await _close(t);
    });

    testWidgets('السلة: عمودان على الآيباد بالعرض، وسطر واحد على الجوال بالعرض', (t) async {
      final button = find.widgetWithText(AmazonButton, 'إتمام الطلب');
      await _show(t, const CartScreen(), size: _pad, items: 8);
      expect(t.takeException(), isNull);
      // عربي: المنتجات يمين والملخص يسار
      expect(t.getRect(button).right, lessThan(t.getRect(find.text('منتج 1')).left));
      await t.enterText(find.byType(EditableText), 'ABC');
      // لف الآيباد: الكود المكتوب يبقى
      t.view.physicalSize = _padPortrait;
      await _wait(t);
      expect(t.takeException(), isNull);
      expect(t.getRect(button).top, greaterThan(t.getRect(find.text('منتج 1')).bottom));
      await t.drag(find.byType(ListView), const Offset(0, -2000));
      await _wait(t);
      expect(find.text('ABC'), findsOneWidget);
      t.view.physicalSize = _landscape;
      await _wait(t);
      expect(t.takeException(), isNull);
      final bar = t.getRect(button);
      expect(_landscape.height - bar.top, lessThan(80));
      expect(bar.width, lessThan(260));
      await _close(t);
    });

    testWidgets('الدفع: عمودان على الآيباد بالعرض، واللف لا يمسح شيئاً', (t) async {
      final button = find.widgetWithText(AmazonButton, 'تأكيد الطلب');
      await _show(t, const CheckoutScreen(), size: _pad, items: 8);
      expect(t.takeException(), isNull);
      expect(t.getRect(button).right, lessThan(t.getRect(find.text(_name)).left));
      await t.enterText(_field(_street), 'شارع');
      t.view.physicalSize = _padPortrait;
      await _wait(t);
      expect(t.takeException(), isNull);
      expect(_text(t, _street), 'شارع');
      expect(t.getRect(button).top, greaterThan(1000));
      t.view.physicalSize = _pad;
      await _wait(t);
      // لوحة المفاتيح مفتوحة: لا يطفح العمود
      t.view.viewInsets = const FakeViewPadding(bottom: 420);
      await _wait(t);
      expect(t.takeException(), isNull);
      await _confirm(t);
      expect(_bodies('/orders').single['street'], 'شارع');
      await _close(t);
    });
  });
}
