import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/api.dart';
import 'core/auth.dart';
import 'core/cart.dart';
import 'core/config.dart';
import 'core/deep_links.dart';
import 'core/library.dart';
import 'core/push.dart';
import 'core/theme.dart';
import 'screens/account_screen.dart';
import 'screens/cart_screen.dart';
import 'screens/categories_screen.dart';
import 'screens/home_screen.dart';
import 'widgets/bottom_bar.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Api.instance.init();
  final cart = Cart();
  final auth = Auth();
  await cart.load();
  auth.refresh(); // حالة الدخول (بدون انتظار، حتى يفتح التطبيق بسرعة)
  // إشعارات العروض والطلبات: يربط الجهاز بحساب العميل عند الدخول أو الخروج
  auth.addListener(() => Push.customerChanged(auth.customer?.id));
  Push.watchCart(cart); // تذكير السلة المتروكة
  final library = Library();
  await library.load();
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

class TopadApp extends StatelessWidget {
  const TopadApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: AppConfig.appName,
    navigatorKey: Push.navigatorKey,
    debugShowCheckedModeBanner: false,
    theme: buildTheme(),
    locale: const Locale('ar'),
    builder: (context, child) => Directionality(
      textDirection: TextDirection.rtl,
      // يوزّع المسافة فوق وتحت النص بالتساوي (الخط العربي يبدو نازلاً بدونها)
      child: DefaultTextHeightBehavior(
        textHeightBehavior: const TextHeightBehavior(leadingDistribution: TextLeadingDistribution.even),
        child: child!,
      ),
    ),
    home: const Shell(),
  );
}

/// التبويبات: الرئيسية، الأقسام، السلة، حسابي
class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _tab = 0;
  final _visited = <int>{0};

  static const _pages = [HomeScreen(), CategoriesScreen(), CartScreen(inTab: true), AccountScreen()];

  @override
  Widget build(BuildContext context) {
    final count = context.select<Cart, int>((c) => c.count);
    return PopScope(
      canPop: _tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _tab = 0);
      },
      child: Scaffold(
        body: IndexedStack(
          index: _tab,
          children: [for (var i = 0; i < _pages.length; i++) _visited.contains(i) ? _pages[i] : const SizedBox()],
        ),
        bottomNavigationBar: AppBottomBar(
          index: _tab,
          onTap: (i) => setState(() {
            _tab = i;
            _visited.add(i);
          }),
          items: [
            const BottomItem(Icons.home_outlined, Icons.home_rounded, 'الرئيسية'),
            const BottomItem(Icons.grid_view_outlined, Icons.grid_view_rounded, 'الأقسام'),
            BottomItem(Icons.shopping_cart_outlined, Icons.shopping_cart_rounded, 'السلة', badge: count),
            const BottomItem(Icons.person_outline_rounded, Icons.person_rounded, 'حسابي'),
          ],
        ),
      ),
    );
  }
}
