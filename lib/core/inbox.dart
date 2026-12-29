import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'models.dart';
import 'push.dart';

/// إشعار واحد في صفحة الإشعارات
class InboxItem {
  const InboxItem({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    required this.image,
    required this.link,
    required this.at,
    required this.read,
  });

  /// رقمه في المتجر: i12 (للعميل أو الجهاز) أو n5 (من اللوحة للجميع)
  final String id;

  /// order | return | review | question | cart | price | stock | offer
  final String kind;
  final String title, body, image, link;
  final DateTime at;
  final bool read;

  /// التبويب: طلباتي، العروض، منتجاتي
  String get tab => switch (kind) {
    'order' || 'return' || 'review' => 'orders',
    'price' || 'stock' || 'question' => 'products',
    _ => 'offers',
  };

  InboxItem asRead() =>
      InboxItem(id: id, kind: kind, title: title, body: body, image: image, link: link, at: at, read: true);

  factory InboxItem.fromJson(Map<String, dynamic> j) => InboxItem(
    id: toS(j['id']),
    kind: toS(j['kind']),
    title: toS(j['title']),
    body: toS(j['body']),
    image: toS(j['image']),
    link: toS(j['link']),
    at: DateTime.tryParse(toS(j['at']))?.toLocal() ?? DateTime.now(),
    read: j['read'] == true,
  );
}

/// سجل الإشعارات المرسلة للعميل (الجرس في الرئيسية). المتجر يحفظها، والتطبيق يعرضها ويجعلها مقروءة.
/// إشعارات الحساب تصل بالجلسة، وإشعارات الجهاز (العروض والسلة ونزول السعر) برمز الجهاز.
class Inbox extends ChangeNotifier with WidgetsBindingObserver {
  Inbox._();
  static final Inbox instance = Inbox._();

  List<InboxItem> _items = const [];
  bool _loaded = false, _failed = false;
  int _seq = 0;
  DateTime _last = DateTime(2000);

  /// انقرأت ولم يستلمها المتجر بعد (بدون إنترنت، أو قبل ما يجهز رمز الجهاز): تُرسل مع أول تحديث
  final Set<String> _waiting = {};

  List<InboxItem> get items => _items;
  bool get loaded => _loaded;
  bool get failed => _failed;
  int get unread => _items.where((i) => !i.read).length;

  /// يُستدعى مرة وحدة عند فتح التطبيق
  void watch() => WidgetsBinding.instance.addObserver(this);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // الرجوع للتطبيق: قد يكون وصل إشعار وهو في الخلفية
    if (state == AppLifecycleState.resumed && DateTime.now().difference(_last) > const Duration(seconds: 30)) load();
  }

  Map<String, dynamic> get _who => {'token': ?Push.token};

  Future<void> load() async {
    if (_waiting.isNotEmpty) return _sendRead();
    await _send('app/inbox', const {});
  }

  Future<void> _sendRead() async {
    final ids = _waiting.take(100).toList();
    final known = Push.token != null;
    if (await _send('app/inbox/read', {'ids': ids}) && known) _waiting.removeAll(ids);
  }

  /// يرجع true إذا وصل الطلب للمتجر. آخر طلب فقط يحدّث القائمة: رد قديم لا يرجّع إشعاراً انقرأ بعده
  Future<bool> _send(String path, Map<String, dynamic> body) async {
    final my = ++_seq;
    _last = DateTime.now();
    try {
      final r = await Api.instance.post(path, {..._who, ...body});
      if (my != _seq) return true;
      _items = toList(r['items']).map(InboxItem.fromJson).toList();
      _loaded = true;
      _failed = false;
    } catch (_) {
      if (my == _seq) {
        _failed = true;
        notifyListeners();
      }
      return false;
    }
    notifyListeners();
    return true;
  }

  Future<void> read(String id) async {
    if (id.isEmpty) return;
    if (_items.any((i) => i.id == id && i.read)) return;
    _items = [for (final i in _items) i.id == id ? i.asRead() : i];
    notifyListeners();
    _waiting.add(id);
    await _sendRead();
  }

  Future<void> readAll() async {
    if (unread == 0) return;
    _items = [for (final i in _items) i.read ? i : i.asRead()];
    notifyListeners();
    await _send('app/inbox/read', {'all': true});
  }

  /// دخول أو خروج: إشعارات الحساب السابق تختفي فوراً
  void customerChanged() {
    _items = const [];
    _loaded = _failed = false;
    notifyListeners();
    load();
  }

  @visibleForTesting
  void reset() {
    _seq++;
    _items = const [];
    _loaded = _failed = false;
    _waiting.clear();
  }
}
