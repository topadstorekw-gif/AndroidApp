import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/api.dart';
import '../core/i18n.dart';
import '../core/links.dart';
import '../core/models.dart';
import '../core/push.dart';
import '../core/store_settings.dart';
import '../core/theme.dart';
import 'account_designs.dart';
import 'auth_designs.dart';
import 'brand_card.dart';
import 'card_designs.dart';
import '../screens/categories_designs.dart';
import '../screens/product_screen.dart' show ProductDesigns;
import 'listing_toolbar.dart';
import 'nav_designs.dart';
import 'search_suggest.dart';
import 'ship_bar.dart';
import 'common.dart';
import 'splash.dart';

/// الأشكال والخيارات من لوحة التحكم (settings/public) تُطبّق مباشرة:
/// عند فتح التطبيق، والرجوع له، وعند سحب الرئيسية (1.0.7) أو «حسابي» (1.0.30) للتحديث
void applyStoreLook(Map<String, dynamic> s) {
  final app = toMap(s['app']);
  // شكل بطاقة المنتج من لوحة التحكم ← التطبيق (يتغير بدون تحديث التطبيق)
  if (app.containsKey('card_style')) CardDesigns.set(toI(app['card_style']));
  if (app.containsKey('card_gallery')) CardDesigns.setGallery(app['card_gallery'] != false);
  if (app.containsKey('font_style')) AppFont.set(toI(app['font_style']));
  // شكل الشريط السفلي وصفحة الأقسام من لوحة التحكم
  if (app.containsKey('nav_style')) NavDesigns.set(toI(app['nav_style']));
  if (app.containsKey('product_style')) ProductDesigns.set(toI(app['product_style'])); // شكل صفحة المنتج
  if (app.containsKey('brand_style')) BrandDesigns.set(toI(app['brand_style'])); // بطاقة العلامة في صفحة المنتج
  if (app.containsKey('auth_style')) AuthDesigns.set(toI(app['auth_style'])); // صفحة تسجيل الدخول
  if (app.containsKey('account_style')) AccountDesigns.set(toI(app['account_style'])); // صفحة حسابي وصفحاتها
  if (app.containsKey('cats_style')) CategoryDesigns.set(toI(app['cats_style']));
  if (app.containsKey('bar_style')) ToolbarDesigns.set(toI(app['bar_style'])); // شريط البحث في الأقسام
  if (app.containsKey('suggest_style')) SuggestDesigns.set(toI(app['suggest_style'])); // اقتراحات البحث
  if (app.containsKey('ship_bar')) ShipBar.set(app['ship_bar'] != false); // شريط الشحن أعلى الرئيسية
  // «آخر قطعة / آخر N قطع»: تظهر فقط إذا كانت شغّالة في إعدادات المتجر
  if (s.containsKey('new_products')) CardDesigns.setNewest(s['new_products']); // علامة «جديد» على صور آخر المنتجات
  if (s.containsKey('best_products')) CardDesigns.setBest(s['best_products']); // و«الأكثر مبيعاً»
  if (s.containsKey('low_stock')) CardDesigns.setLowStock(s['low_stock'] == true, toI(s['low_stock_max']));
}

/// آخر شكل من لوحة التحكم الآن وبهدوء (بدون إنترنت يبقى الشكل المحفوظ)
void refreshStoreLook() => StoreSettings.get(fresh: true).then(applyStoreLook, onError: (_) {});

/// بوابة التطبيق: تُفحص عند الفتح وعند الرجوع للتطبيق
/// - لا يوجد إنترنت ← شاشة «لا يوجد اتصال» مع إعادة المحاولة
/// - الصيانة (من لوحة التحكم) ← شاشة صيانة
/// - إصدار أقدم من min_version ← تحديث إجباري، أقدم من latest_version ← تنبيه يمكن إغلاقه
/// - النافذة الإعلانية app_popup (مرة واحدة / يومياً / كل فتح)
class AppGate extends StatefulWidget {
  const AppGate({super.key, required this.child});

  final Widget child;

  @override
  State<AppGate> createState() => _AppGateState();
}

enum _Block { none, offline, maintenance, update }

class _AppGateState extends State<AppGate> with WidgetsBindingObserver {
  _Block _block = _Block.none;
  bool _checking = false;
  Timer? _again; // إعادة وحدة تلقائية بعد فتح التطبيق
  bool _retried = false;
  bool _popupShown = false; // في هذه الجلسة
  DateTime _lastCheck = DateTime(2000);
  bool _away = false; // طلع من التطبيق فعلاً (مو مركز التحكم أو بصمة الوجه)
  Map<String, dynamic> _app = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _again?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _away = true;
    if (state != AppLifecycleState.resumed) return;
    final back = _away;
    _away = false;
    // عند الرجوع للتطبيق: فحص جديد كل 5 دقائق (أو فوراً إذا كان محجوباً)
    if (_block != _Block.none || DateTime.now().difference(_lastCheck) > const Duration(minutes: 5)) {
      _check();
    } else if (back && !_checking) {
      // قبل الخمس دقائق: الأشكال فقط، ولا تظهر «لا يوجد إنترنت» إذا ما وصل الرد
      refreshStoreLook();
    }
  }

  Future<void> _check() async {
    if (_checking) return;
    setState(() => _checking = true);
    _lastCheck = DateTime.now();
    try {
      final s = await StoreSettings.get(fresh: true);
      if (!mounted) return;
      _app = toMap(s['app']);
      applyStoreLook(s);
      FirstLook.done(saved: true);
      final v = Push.version;
      final block = _app['maintenance'] == true
          ? _Block.maintenance
          : (isOlder(v, toS(_app['min_version'])) ? _Block.update : _Block.none);
      final back = _block != _Block.none && block == _Block.none;
      setState(() {
        _block = block;
        _checking = false;
      });
      if (back) connectionBack.value++; // الصفحة تحت الشاشة تعيد طلبها إذا كانت على خطأ
      if (block == _Block.none) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _afterOpen(s));
      }
    } catch (e) {
      FirstLook.done();
      if (!mounted) return;
      final was = _block;
      setState(() {
        // بدون رد من الخادم = لا يوجد إنترنت (أو الخادم لا يصل). خطأ آخر من الخادم لا يحجب التطبيق
        _block = e is ApiException && e.status == null ? _Block.offline : _Block.none;
        _checking = false;
      });
      if (was != _Block.none && _block == _Block.none) connectionBack.value++;
      // الشبكة تتأخر أحياناً أول ما ينفتح التطبيق: نجرب مرة ثانية وحدة بدون ما يضغط العميل
      if (_block == _Block.offline && !_retried) {
        _retried = true;
        _again = Timer(const Duration(milliseconds: 1400), () {
          if (_block == _Block.offline) _check();
        });
      }
    }
  }

  /// بعد الفتح: تنبيه التحديث الاختياري ثم النافذة الإعلانية
  Future<void> _afterOpen(Map<String, dynamic> s) async {
    final ctx = Push.navigatorKey.currentContext;
    if (ctx == null || !mounted) return;
    final prefs = await SharedPreferences.getInstance();
    final latest = toS(_app['latest_version']);
    if (isOlder(Push.version, latest) && prefs.getString('update_seen_v1') != latest) {
      await prefs.setString('update_seen_v1', latest);
      if (!ctx.mounted) return;
      await showDialog<void>(
        context: ctx,
        builder: (c) => AlertDialog(
          icon: Icon(Icons.system_update_rounded, size: 40, color: AppColors.accentDark),
          title: Text(tr('تحديث جديد متوفر')),
          content: Text(toS(_app['update_message'])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: Text(tr('لاحقاً'))),
            FilledButton(
              onPressed: () {
                Navigator.pop(c);
                _openStore();
              },
              child: Text(tr('حدّث الآن')),
            ),
          ],
        ),
      );
    }
    final popup = toMap(s['app_popup']);
    if (_popupShown || popup.isEmpty || toS(popup['image']).isEmpty) return;
    final id = toI(popup['id']);
    final freq = toS(popup['frequency']);
    final today = DateTime.now().toIso8601String().substring(0, 10);
    final seenId = prefs.getInt('popup_id_v1');
    final seenDay = prefs.getString('popup_day_v1');
    final show = switch (freq) {
      'always' => true,
      'daily' => seenId != id || seenDay != today,
      _ => seenId != id,
    };
    if (!show) return;
    _popupShown = true;
    await prefs.setInt('popup_id_v1', id);
    await prefs.setString('popup_day_v1', today);
    final c2 = Push.navigatorKey.currentContext;
    if (c2 == null || !c2.mounted) return;
    showDialog<void>(
      context: c2,
      builder: (_) => PopupAd(popup: popup),
    );
  }

  void _openStore() {
    final url = defaultTargetPlatform == TargetPlatform.iOS ? toS(_app['ios_url']) : toS(_app['android_url']);
    if (url.isNotEmpty) openExternal(url);
  }

  @override
  Widget build(BuildContext context) {
    final cover = switch (_block) {
      _Block.none => null,
      _Block.offline => BlockScreen(
        icon: Icons.wifi_off_rounded,
        title: tr('لا يوجد اتصال بالإنترنت'),
        message: tr('تأكد من اتصالك بالواي فاي أو بيانات الجوال ثم حاول مرة أخرى.'),
        button: tr('إعادة المحاولة'),
        busy: _checking,
        onPressed: _check,
      ),
      _Block.maintenance => BlockScreen(
        icon: Icons.construction_rounded,
        title: tr('نعود قريباً'),
        message: toS(_app['maintenance_message']),
        button: tr('إعادة المحاولة'),
        busy: _checking,
        onPressed: _check,
      ),
      _Block.update => BlockScreen(
        icon: Icons.system_update_rounded,
        title: tr('يلزم تحديث التطبيق'),
        message: toS(_app['update_message']),
        button: tr('حدّث الآن'),
        buttonIcon: Icons.download_rounded,
        busy: false,
        onPressed: _openStore,
      ),
    };
    return Stack(
      children: [
        widget.child,
        if (cover != null) Positioned.fill(child: cover),
      ],
    );
  }
}

/// هل الإصدار a أقدم من b؟ (b فارغ = لا)
bool isOlder(String a, String b) {
  if (b.trim().isEmpty) return false;
  List<int> p(String v) => v.split('+').first.split('.').map((x) => int.tryParse(x.trim()) ?? 0).toList();
  final x = p(a), y = p(b);
  for (var i = 0; i < 3; i++) {
    final m = i < x.length ? x[i] : 0, n = i < y.length ? y[i] : 0;
    if (m != n) return m < n;
  }
  return false;
}

/// شاشة تغطي التطبيق كله (لا إنترنت / صيانة / تحديث إجباري)
class BlockScreen extends StatelessWidget {
  const BlockScreen({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    required this.button,
    this.buttonIcon = Icons.refresh_rounded,
    required this.busy,
    required this.onPressed,
  });

  final IconData icon;
  final String title, message, button;
  final IconData buttonIcon;
  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.page,
    child: SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 110,
                height: 110,
                decoration: BoxDecoration(color: AppColors.accent.withValues(alpha: .15), shape: BoxShape.circle),
                child: Icon(icon, size: 54, color: AppColors.accentDark),
              ),
              const SizedBox(height: 22),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, color: AppColors.muted, height: 1.6),
              ),
              const SizedBox(height: 26),
              SizedBox(
                width: 220,
                height: 48,
                child: FilledButton.icon(
                  onPressed: busy ? null : onPressed,
                  icon: busy
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : Icon(buttonIcon),
                  label: Text(button),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// النافذة الإعلانية عند فتح التطبيق
class PopupAd extends StatelessWidget {
  const PopupAd({super.key, required this.popup});

  final Map<String, dynamic> popup;

  @override
  Widget build(BuildContext context) {
    final link = toS(popup['link']);
    void go() {
      Navigator.pop(context);
      if (link.isNotEmpty) openLink(context, link);
    }

    return Dialog(
      clipBehavior: Clip.antiAlias,
      insetPadding: const EdgeInsets.all(28),
      backgroundColor: AppColors.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            children: [
              GestureDetector(
                onTap: link.isEmpty ? null : go,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .6),
                  child: NetImage(toS(popup['image']), fit: BoxFit.cover, width: double.infinity),
                ),
              ),
              PositionedDirectional(
                top: 8,
                end: 8,
                child: IconButton.filled(
                  style: IconButton.styleFrom(backgroundColor: Colors.black45, foregroundColor: Colors.white),
                  tooltip: tr('إغلاق'),
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ),
            ],
          ),
          if (link.isNotEmpty && toS(popup['button']).isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(14),
              child: FilledButton(onPressed: go, child: Text(toS(popup['button']))),
            ),
        ],
      ),
    );
  }
}
