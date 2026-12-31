import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:quick_actions/quick_actions.dart';

import 'core/api.dart';
import 'core/auth.dart';
import 'core/cart.dart';
import 'core/config.dart';
import 'core/crash_report.dart';
import 'core/deep_links.dart';
import 'core/i18n.dart';
import 'core/inbox.dart';
import 'core/library.dart';
import 'core/prefs.dart';
import 'core/push.dart';
import 'core/theme.dart';
import 'core/touch_feel.dart';
import 'widgets/account_designs.dart';
import 'widgets/common.dart';
import 'screens/account_screen.dart';
import 'screens/cart_screen.dart';
import 'screens/categories_designs.dart';
import 'screens/product_screen.dart' show ProductDesigns;
import 'screens/categories_screen.dart';
import 'screens/favorites_screen.dart';
import 'screens/home_screen.dart';
import 'screens/listing_screen.dart';
import 'screens/search_screen.dart';
import 'screens/track_screen.dart';
import 'widgets/app_gate.dart';
import 'widgets/bottom_bar.dart';
import 'widgets/auth_designs.dart';
import 'widgets/brand_card.dart';
import 'widgets/listing_toolbar.dart';
import 'widgets/card_designs.dart';
import 'widgets/nav_designs.dart';
import 'widgets/search_suggest.dart';
import 'widgets/ship_bar.dart';
import 'widgets/splash.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Api.instance.init();
  CrashReport.init(); // أعطال التطبيق تُرسل للوحة التحكم
  await AppPrefs.instance.load(); // الوضع الليلي واللغة
  await CardDesigns.load(); // شكل بطاقة المنتج الذي اختاره المالك (آخر نسخة محفوظة)
  await AppFont.load(); // خط التطبيق الذي اختاره المالك
  await NavDesigns.load(); // شكل الشريط السفلي
  await ProductDesigns.load(); // شكل صفحة المنتج
  await BrandDesigns.load(); // شكل بطاقة العلامة في صفحة المنتج
  await AuthDesigns.load(); // شكل صفحة تسجيل الدخول
  await AccountDesigns.load(); // شكل صفحة حسابي وصفحاتها
  await CategoryDesigns.load(); // شكل صفحة الأقسام
  await ToolbarDesigns.load(); // شكل شريط البحث والتصفية في صفحات الأقسام
  await SuggestDesigns.load(); // شكل اقتراحات البحث أثناء الكتابة
  await CardDesigns.loadGallery(); // تقليب صور المنتج داخل البطاقة (تشغيل/إيقاف من لوحة التحكم)
  await ShipBar.load(); // شريط الشحن أعلى الرئيسية (تشغيل/إيقاف من لوحة التحكم)
  await CardDesigns.loadBadges(); // علامتا «جديد» و«الأكثر مبيعاً»
  await CardDesigns.loadLowStock(); // «آخر قطعة» شغّالة أو موقفة من إعدادات المتجر
  await FirstLook.load(); // أول فتح بعد التثبيت: البداية تنتظر أشكال المتجر
  final cart = Cart();
  final auth = Auth();
  await cart.load();
  auth.watch(); // ومع كل رجوع للتطبيق
  auth.onSignedOut = _signedOut;
  auth.refresh(); // حالة الدخول (بدون انتظار، حتى يفتح التطبيق بسرعة)
  // إشعارات العروض والطلبات: يربط الجهاز بحساب العميل عند الدخول أو الخروج
  auth.addListener(() => Push.customerChanged(auth.customer?.id));
  Push.onMismatch = auth.refresh;
  Inbox.instance.watch(); // صفحة الإشعارات (الجرس)
  Push.watchCart(cart); // تذكير السلة المتروكة
  final library = Library();
  await library.load();
  Push.watchFavorites(library); // تنبيه نزول السعر للمفضلة
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: cart),
        ChangeNotifierProvider.value(value: auth),
        ChangeNotifierProvider.value(value: library),
      ],
      child: const TopadApp(),
    ),
  );
  Push.init();
  DeepLinks.init(); // روابط الموقع المشتركة تفتح في التطبيق
}

/// سُجّل خروج هذا الجوال لأن الحساب داخل من أكثر من 3 جوالات
void _signedOut() => WidgetsBinding.instance.addPostFrameCallback((_) {
  final ctx = Push.navigatorKey.currentContext;
  if (ctx != null) showSignedOut(ctx);
});

class TopadApp extends StatefulWidget {
  const TopadApp({super.key});

  @override
  State<TopadApp> createState() => _TopadAppState();
}

class _TopadAppState extends State<TopadApp> {
  @override
  void initState() {
    super.initState();
    AppPrefs.instance.addListener(_changed);
    AppFont.style.addListener(_changed);
    AccountDesigns.style.addListener(_changed);
  }

  @override
  void dispose() {
    AppPrefs.instance.removeListener(_changed);
    AppFont.style.removeListener(_changed);
    AccountDesigns.style.removeListener(_changed);
    super.dispose();
  }

  /// تغيّر الوضع الليلي أو اللغة: الألوان والنصوص تُقرأ عند البناء، فنعيد بناء كل الشاشات المفتوحة
  void _changed() {
    setState(() {});
    void rebuild(Element e) {
      e.markNeedsBuild();
      e.visitChildren(rebuild);
    }

    WidgetsBinding.instance.addPostFrameCallback((_) => (context as Element).visitChildren(rebuild));
  }

  @override
  Widget build(BuildContext context) {
    final en = AppPrefs.instance.isEnglish;
    return MaterialApp(
      title: AppConfig.appName,
      navigatorKey: Push.navigatorKey,
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      scrollBehavior: const CalmScrollBehavior(),
      themeAnimationDuration: Duration.zero,
      locale: Locale(en ? 'en' : 'ar'),
      builder: (context, child) => Directionality(
        textDirection: en ? TextDirection.ltr : TextDirection.rtl,
        // يوزّع المسافة فوق وتحت النص بالتساوي (الخط العربي يبدو نازلاً بدونها)
        child: DefaultTextHeightBehavior(
          textHeightBehavior: const TextHeightBehavior(leadingDistribution: TextLeadingDistribution.even),
          child: SplashOverlay(child: AppGate(child: child!)),
        ),
      ),
      home: const Shell(),
    );
  }
}

/// التبويبات: الرئيسية، الأقسام، السلة، حسابي
class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  /// التبويب المختار مشترك (shellTab) حتى يغيّره الشريط داخل صفحة المنتج
  int get _tab => shellTab.value;
  final _visited = <int>{0};

  void _onTab() {
    NavAutoHide.show(); // تغيير التبويب يرجع الشريط السفلي
    if (mounted) setState(() => _visited.add(shellTab.value));
  }

  /// التبويبات: الرئيسية، الأقسام، التخفيضات (بالوسط)، السلة، حسابي
  static const _pages = [
    HomeScreen(),
    CategoriesScreen(),
    ListingScreen(kind: ListingKind.deals, slug: ''),
    CartScreen(inTab: true),
    AccountScreen(),
  ];
  static const _cartTab = 3;

  @override
  void initState() {
    super.initState();
    _initShortcuts();
    AppPrefs.instance.addListener(_initShortcuts); // تتغير أسماؤها مع اللغة
    homeTabRequests.addListener(_goHome);
    shellTab.addListener(_onTab);
  }

  void _goHome() => shellTab.value = 0;

  @override
  void dispose() {
    AppPrefs.instance.removeListener(_initShortcuts);
    homeTabRequests.removeListener(_goHome);
    shellTab.removeListener(_onTab);
    super.dispose();
  }

  /// اختصارات أيقونة التطبيق (ضغطة مطوّلة على الأيقونة): بحث، السلة، تتبع الطلب، المفضلة
  void _initShortcuts() {
    if (kIsWeb) return;
    try {
      const qa = QuickActions();
      qa.initialize(_shortcut);
      qa.setShortcutItems([
        ShortcutItem(type: 'search', localizedTitle: tr('بحث'), icon: 'ic_sc_search'),
        ShortcutItem(type: 'cart', localizedTitle: tr('السلة'), icon: 'ic_sc_cart'),
        ShortcutItem(type: 'track', localizedTitle: tr('تتبع طلبك'), icon: 'ic_sc_track'),
        ShortcutItem(type: 'favorites', localizedTitle: tr('المفضلة'), icon: 'ic_sc_favorite'),
      ]);
    } catch (_) {}
  }

  void _shortcut(String type) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = Push.navigatorKey.currentContext;
      if (ctx == null || !mounted) return;
      Navigator.of(ctx).popUntil((r) => r.isFirst);
      switch (type) {
        case 'search':
          openSearch(ctx);
        case 'cart':
          shellTab.value = _cartTab;
        case 'track':
          Navigator.of(ctx).push(MaterialPageRoute(builder: (_) => const TrackOrderScreen()));
        case 'favorites':
          Navigator.of(ctx).push(MaterialPageRoute(builder: (_) => const FavoritesScreen()));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final count = context.select<Cart, int>((c) => c.count);
    return PopScope(
      canPop: _tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) shellTab.value = 0;
      },
      child: Scaffold(
        extendBody: true, // الصفحات تمتد خلف الشريط العائم (بدون خلفية رمادية)
        // الشريط السفلي يختفي أثناء النزول (ما عدا السلة: ملخصها ملتصق بالشريط)
        body: NotificationListener<ScrollNotification>(
          onNotification: (n) {
            if (_tab != _cartTab) NavAutoHide.onScroll(n);
            return false;
          },
          child: IndexedStack(
            index: _tab,
            // HeroMode: صورة المنتج (Hero) لا تطير لتبويب مخفي عند الرجوع/تغيير التبويب (كانت تومض فوق الصفحة)
            children: [
              for (var i = 0; i < _pages.length; i++)
                HeroMode(enabled: i == _tab, child: _visited.contains(i) ? _pages[i] : const SizedBox()),
            ],
          ),
        ),
        bottomNavigationBar: AutoHideNav(
          child: AppBottomBar(index: _tab, onTap: (i) => shellTab.value = i, items: shellItems(count)),
        ),
      ),
    );
  }
}
