import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/account_data.dart';
import '../core/api.dart';
import '../core/auth.dart';
import '../core/biometric.dart';
import '../core/config.dart';
import '../core/i18n.dart';
import '../core/inbox.dart';
import '../core/library.dart';
import '../core/links.dart';
import '../core/models.dart';
import '../core/prefs.dart';
import '../core/push.dart';
import '../core/theme.dart';
import '../widgets/account_designs.dart';
import '../widgets/account_orders.dart';
import '../widgets/bottom_bar.dart';
import '../widgets/common.dart';
import '../widgets/order_extras.dart';
import '../widgets/product_card.dart';
import 'addresses_screen.dart';
import 'auth_screen.dart';
import 'favorites_screen.dart';
import 'info_page_screen.dart';
import 'my_activity_screen.dart';
import 'notifications_screen.dart';
import 'order_screen.dart';
import 'profile_screen.dart';
import 'track_screen.dart';
import '../widgets/app_gate.dart' show refreshStoreLook;
import '../widgets/keyboard.dart';

part 'account_home.dart';

/// تبويب «حسابي»: الدخول أو معلومات الحساب، ثم التواصل والصفحات
class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<Auth>();
    final c = auth.customer;
    if (AccountDesigns.on) return _AcHome(customer: c, ready: auth.ready);
    return Scaffold(
      appBar: AppBar(automaticallyImplyLeading: false, title: Text(tr('حسابي'))),
      body: RefreshIndicator(
        color: AppColors.orange,
        onRefresh: () {
          refreshStoreLook();
          SiteInfo.load();
          return auth.refresh();
        },
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            wideSide(context, 720),
            0,
            wideSide(context, 720),
            24 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            if (!auth.ready)
              const Padding(padding: EdgeInsets.all(40), child: LoadingView())
            else if (c == null)
              const _GuestHeader()
            else
              _CustomerHeader(customer: c),
            const SizedBox(height: 12),
            if (c != null) ...[const _Grid(), const SizedBox(height: 12)],
            _Group(
              children: [
                if (c == null)
                  _Item(
                    icon: Icons.receipt_long_outlined,
                    color: const Color(0xFF2F6FED),
                    title: tr('طلباتي على هذا الجهاز'),
                    subtitle: tr('الطلبات التي أرسلتها بدون حساب'),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MyOrdersScreen())),
                  ),
                _Item(
                  icon: Icons.favorite_border_rounded,
                  color: const Color(0xFFE5397B),
                  title: tr('المفضلة'),
                  subtitle: tr('المنتجات التي حفظتها بالقلب'),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const FavoritesScreen())),
                ),
                if (c != null) ...[
                  _Item(
                    icon: Icons.star_border_rounded,
                    color: const Color(0xFFF2A100),
                    title: tr('تقييماتي'),
                    subtitle: tr('تقييماتك للمنتجات ورد المتجر'),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MyReviewsScreen())),
                  ),
                  _Item(
                    icon: Icons.help_outline_rounded,
                    color: const Color(0xFF6E56CF),
                    title: tr('أسئلتي'),
                    subtitle: tr('أسئلتك عن المنتجات وجواب المتجر'),
                    onTap: () =>
                        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MyQuestionsScreen())),
                  ),
                ],
                _Item(
                  icon: Icons.local_shipping_outlined,
                  color: const Color(0xFF0F9D8A),
                  title: tr('تتبع طلبك'),
                  subtitle: tr('برقم الطلب أو بجوالك/بريدك'),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TrackOrderScreen())),
                ),
              ],
            ),
            const _Prefs(),
            const _Support(),
            if (c != null)
              _Group(
                children: [
                  _Item(
                    icon: Icons.logout,
                    title: tr('تسجيل الخروج'),
                    danger: true,
                    busy: auth.loggingOut,
                    onTap: () async {
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (d) => AlertDialog(
                          content: Text(tr('تريد تسجيل الخروج من حسابك؟')),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(d, false), child: Text(tr('إلغاء'))),
                            TextButton(
                              onPressed: () => Navigator.pop(d, true),
                              child: Text(tr('تسجيل الخروج'), style: TextStyle(color: AppColors.sale)),
                            ),
                          ],
                        ),
                      );
                      if (ok == true && context.mounted && !auth.loggingOut) {
                        await auth.logout();
                        if (context.mounted) toast(context, tr('تم تسجيل الخروج'));
                      }
                    },
                  ),
                ],
              ),
            const SizedBox(height: 8),
            Center(
              child: Text(
                tr('{0} · الإصدار {1}', [L.en ? 'King Future' : AppConfig.appName, Push.version]),
                style: TextStyle(color: AppColors.muted, fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GuestHeader extends StatelessWidget {
  const _GuestHeader();

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.fromLTRB(14, 12, 14, 4),
    padding: const EdgeInsets.fromLTRB(20, 24, 20, 22),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(20),
      boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 14, offset: Offset(0, 6))],
      gradient: LinearGradient(
        colors: [AppColors.header, AppColors.nav],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tr('أهلاً بك 👋'),
          style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Text(
          tr('سجّل دخولك لمتابعة طلباتك، وحفظ عناوينك، والطلب بسرعة.'),
          style: TextStyle(color: Color(0xFFD5D9D9), height: 1.5),
        ),
        const SizedBox(height: 18),
        // «تسجيل الدخول» زر أمازون الأصفر (0.11.46)، و«إنشاء حساب جديد» بنفس الخط والارتفاع وحجم الأيقونة
        AmazonButton(icon: Icons.login_rounded, label: tr('تسجيل الدخول'), onTap: () => openAuth(context)),
        const SizedBox(height: 10),
        _WelcomeButton(
          icon: Icons.person_add_alt_rounded,
          label: tr('إنشاء حساب جديد'),
          onTap: () => openAuth(context, register: true),
        ),
      ],
    ),
  );
}

class _CustomerHeader extends StatelessWidget {
  const _CustomerHeader({required this.customer});
  final Customer customer;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.fromLTRB(14, 12, 14, 4),
    padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(20),
      boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 14, offset: Offset(0, 6))],
      gradient: LinearGradient(
        colors: [AppColors.header, AppColors.nav],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ),
    ),
    child: Row(
      children: [
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.accent, width: 2),
          ),
          child: CircleAvatar(
            radius: 28,
            backgroundColor: AppColors.accent,
            child: Text(
              customer.firstName.isEmpty ? tr('؟') : customer.firstName.characters.first,
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: AppColors.text),
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr('أهلاً، {0}', [customer.firstName]),
                style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 2),
              Text(
                customer.email,
                style: const TextStyle(color: Color(0xFFD5D9D9), fontSize: 13),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// مربعات الحساب الأساسية
class _Grid extends StatelessWidget {
  const _Grid();

  @override
  Widget build(BuildContext context) {
    void go(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
    final tiles = [
      (Icons.inventory_2_outlined, tr('طلباتي'), tr('تتبّع طلباتك'), () => go(const AccountOrdersScreen())),
      (Icons.location_on_outlined, tr('عناويني'), tr('عناوين التوصيل'), () => go(const AddressesScreen())),
      (Icons.person_outline, tr('معلوماتي'), tr('الاسم والجوال'), () => go(const ProfileScreen())),
      (Icons.lock_outline, tr('الأمان'), tr('كلمة المرور والحساب'), () => go(const SecurityScreen())),
    ];
    const tc = [Color(0xFFE77600), Color(0xFF2F6FED), Color(0xFF6E56CF), Color(0xFF1E9E4A)];
    // أربعة في صف على الآيباد، وصفّان على الجوال. الارتفاع على قد المحتوى (الشاشة الصغيرة والخط المكبّر)،
    // وعلى الجوال لا يقل عن شكله المعتاد
    final width = MediaQuery.sizeOf(context).width.clamp(0.0, 720.0) - 28;
    final cols = width >= 640 ? 4 : 2;
    final low = cols == 4 ? 0.0 : ((width - 12) / 2 / 1.55).clamp(0.0, 126.0);
    Widget tile(int i) => Material(
      color: AppColors.card,
      elevation: 1.5,
      shadowColor: const Color(0x22000000),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: tiles[i].$4,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: tc[i].withValues(alpha: AppColors.dark ? .22 : .12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(tiles[i].$1, color: tc[i], size: 22),
              ),
              const SizedBox(height: 6),
              const Spacer(),
              Text(
                tiles[i].$2,
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppColors.text),
              ),
              Text(tiles[i].$3, style: TextStyle(color: AppColors.muted, fontSize: 12)),
            ],
          ),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
      child: Column(
        children: [
          for (var r = 0; r < tiles.length; r += cols) ...[
            if (r > 0) const SizedBox(height: 12),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = r; i < r + cols; i++) ...[
                    if (i > r) const SizedBox(width: 12),
                    Expanded(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: low),
                        child: tile(i),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.children, this.title});
  final List<Widget> children;
  final String? title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 2, 4, 10),
              child: Row(
                children: [
                  Container(
                    width: 4,
                    height: 18,
                    decoration: BoxDecoration(color: AppColors.orange, borderRadius: BorderRadius.circular(2)),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    title!,
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.text),
                  ),
                ],
              ),
            ),
          Material(
            color: AppColors.card,
            elevation: 1.5,
            shadowColor: const Color(0x22000000),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  // فاصل متوازن تحت النص فقط: يبدأ مع بداية العنوان وينتهي قبل السهم (0.11.39)
                  if (i > 0)
                    Divider(
                      height: 1,
                      thickness: 1,
                      indent: 68,
                      endIndent: 56,
                      color: AppColors.dark ? AppColors.border : const Color(0xFFEEF0F2),
                    ),
                  children[i],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({
    required this.icon,
    required this.title,
    this.subtitle,
    required this.onTap,
    this.danger = false,
    this.external = false,
    this.color,
    this.busy = false,
  });
  final Color? color;

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  final bool danger;
  final bool external;

  /// شغّال: دائرة في الطرف، والضغط لا يعيده
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final c = danger ? AppColors.sale : (color ?? AppColors.orange);
    final chev = Icon(
      external ? (L.en ? Icons.north_east_rounded : Icons.north_west_rounded) : Icons.chevron_right_rounded,
      size: external ? 15 : 20,
      color: AppColors.muted,
    );
    return InkWell(
      onTap: busy ? null : onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: c.withValues(alpha: AppColors.dark ? 0.22 : 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: c, size: 21),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: danger ? AppColors.sale : AppColors.text,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(subtitle!, style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
                  ],
                ],
              ),
            ),
            if (busy)
              SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.2, color: c))
            else if (!danger)
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(color: AppColors.soft, shape: BoxShape.circle),
                child: chev,
              ),
          ],
        ),
      ),
    );
  }
}

/// المظهر (فاتح / داكن / حسب الجهاز) واللغة (العربية / English)
class _Prefs extends StatelessWidget {
  const _Prefs();

  @override
  Widget build(BuildContext context) {
    final p = AppPrefs.instance;
    final themeName = switch (p.themeMode) {
      ThemeMode.light => tr('فاتح'),
      ThemeMode.dark => tr('داكن'),
      _ => tr('حسب إعدادات الجوال'),
    };
    return _Group(
      title: tr('المظهر واللغة'),
      children: [
        _Item(
          icon: AppColors.dark ? Icons.dark_mode_outlined : Icons.light_mode_outlined,
          color: const Color(0xFF6E56CF),
          title: tr('الوضع الليلي'),
          subtitle: themeName,
          onTap: () => _pick<ThemeMode>(context, tr('الوضع الليلي'), p.themeMode, {
            ThemeMode.system: tr('حسب إعدادات الجوال'),
            ThemeMode.light: tr('فاتح'),
            ThemeMode.dark: tr('داكن'),
          }, p.setTheme),
        ),
        _Item(
          icon: Icons.translate_rounded,
          color: const Color(0xFF0B8FC9),
          title: tr('اللغة'),
          subtitle: p.isEnglish ? 'English' : tr('العربية'),
          onTap: () => _pick<String>(context, tr('اللغة'), p.lang, {'ar': 'العربية', 'en': 'English'}, p.setLang),
        ),
      ],
    );
  }

  static Future<void> _pick<T>(
    BuildContext context,
    String title,
    T current,
    Map<T, String> options,
    Future<void> Function(T) onPick,
  ) async {
    final v = await showModalBottomSheet<T>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppColors.card,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            RadioGroup<T>(
              groupValue: current,
              onChanged: (x) => Navigator.pop(c, x),
              child: Column(
                children: [
                  for (final e in options.entries)
                    RadioListTile<T>(value: e.key, title: Text(e.value), activeColor: AppColors.orange),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (v != null && v != current) await onPick(v);
  }
}

/// التواصل والصفحات (من إعدادات الموقع)
class _Support extends StatelessWidget {
  const _Support();

  static const _socialIcons = {
    'whatsapp': Icons.chat_outlined,
    'instagram': Icons.camera_alt_outlined,
    'tiktok': Icons.music_note_outlined,
    'twitter': Icons.alternate_email,
    'x': Icons.alternate_email,
    'snapchat': Icons.photo_camera_front_outlined,
    'facebook': Icons.facebook,
    'youtube': Icons.play_circle_outline,
  };

  static const _socialColors = {
    'whatsapp': Color(0xFF25D366),
    'instagram': Color(0xFFD62976),
    'snapchat': Color(0xFFE6C200),
    'facebook': Color(0xFF1877F2),
    'youtube': Color(0xFFFF0000),
  };

  @override
  Widget build(BuildContext context) => SiteInfo(
    builder: (context, site) {
      final store = site['store'] is Map ? Map<String, dynamic>.from(site['store'] as Map) : <String, dynamic>{};
      final footer = site['footer'] is Map ? Map<String, dynamic>.from(site['footer'] as Map) : <String, dynamic>{};
      final phone = toS(store['phone']);
      final email = toS(store['email']);
      final pages = <Map<String, dynamic>>[
        for (final col in toList(footer['columns']))
          ...toList(col['links']).where((l) => toS(l['url']).startsWith('/page/')),
        ...toList(footer['legal']),
      ];
      return Column(
        children: [
          _Group(
            title: tr('تواصل معنا'),
            children: [
              if (phone.isNotEmpty)
                _Item(
                  icon: Icons.call_outlined,
                  color: const Color(0xFF1E9E4A),
                  title: tr('اتصل بنا'),
                  subtitle: '\u200E$phone', // اتجاه الرقم من اليسار
                  onTap: () => openExternal('tel:$phone'),
                ),
              if (email.isNotEmpty)
                _Item(
                  icon: Icons.mail_outline,
                  color: const Color(0xFFE77600),
                  title: tr('البريد الإلكتروني'),
                  subtitle: email,
                  onTap: () => openExternal('mailto:$email'),
                ),
              for (final s in toList(footer['social']))
                _Item(
                  icon: _socialIcons[toS(s['type'])] ?? Icons.link,
                  color: _socialColors[toS(s['type'])] ?? AppColors.text,
                  title: toS(s['label']),
                  external: true,
                  onTap: () => openExternal(toS(s['url'])),
                ),
            ],
          ),
          if (pages.isNotEmpty)
            _Group(
              title: tr('معلومات'),
              children: [
                for (final p in pages)
                  _Item(
                    icon: Icons.description_outlined,
                    color: const Color(0xFF64748B),
                    title: toS(p['label']),
                    onTap: () => openInfoPage(context, toS(p['url']), title: toS(p['label'])),
                  ),
              ],
            ),
        ],
      );
    },
  );
}

/// معلومات الموقع (التواصل والصفحات). إذا ما وصلت (انقطع النت) تُطلب مرة ثانية
/// عند فتح «حسابي» أو سحبها أو الرجوع للتطبيق، وتظهر أول ما توصل
class SiteInfo extends StatefulWidget {
  const SiteInfo({super.key, required this.builder});
  final Widget Function(BuildContext context, Map<String, dynamic> site) builder;

  static final _data = ValueNotifier<Map<String, dynamic>?>(null);
  static bool _busy = false;

  static Future<void> load() async {
    if (_busy || _data.value != null) return;
    _busy = true;
    try {
      _data.value = await Api.instance.get('site');
    } catch (_) {
    } finally {
      _busy = false;
    }
  }

  @visibleForTesting
  static void reset() => _data.value = null;

  @override
  State<SiteInfo> createState() => _SiteInfoState();
}

class _SiteInfoState extends State<SiteInfo> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    SiteInfo.load();
    shellTab.addListener(_onTab);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    shellTab.removeListener(_onTab);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _onTab() {
    if (shellTab.value == 4) SiteInfo.load();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _onTab();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: SiteInfo._data,
    builder: (context, site, _) => site == null ? const SizedBox.shrink() : widget.builder(context, site),
  );
}

/// فتح طلب من طلبات الحساب برقمه: الصفحة تنفتح مباشرة، والتفاصيل تجي داخلها. ينتهي بعد الرجوع منها
Future<void> openAccountOrder(BuildContext context, String number) async {
  if (_pushing) return; // إصبعين على طلبين بنفس اللحظة: صفحة وحدة
  _pushing = true;
  WidgetsBinding.instance.addPostFrameCallback((_) => _pushing = false);
  hideKeyboard();
  await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => AccountOrderScreen(number: number)));
  // صفحة الطلب جابت آخر حالة، فتتحدث القوائم معها
  if (AccountDesigns.on) unawaited(AccountData.instance.refreshOrders());
}

bool _pushing = false;

/// صفحة طلب من الحساب: تحميل، ثم [OrderScreen]، أو الخطأ مع إعادة المحاولة
class AccountOrderScreen extends StatefulWidget {
  const AccountOrderScreen({super.key, required this.number});
  final String number;

  @override
  State<AccountOrderScreen> createState() => _AccountOrderScreenState();
}

class _AccountOrderScreenState extends State<AccountOrderScreen> {
  OrderScreen? _page;
  String? _error;

  /// انتهى الدخول (إشعار طلب بعد الخروج مثلاً): زر الدخول بدل إعادة لا تنفع
  bool _signedOut = false;

  Future<void> _signIn() async {
    await openAuth(context);
    if (mounted && context.read<Auth>().customer != null) await _load();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_error != null) {
      setState(() {
        _error = null;
        _signedOut = false;
      });
    }
    try {
      final page = await _fetch();
      if (!mounted) return;
      setState(
        () => _page = OrderScreen(
          order: page.order,
          reviews: page.reviews,
          viewN: page.keys?.n,
          viewK: page.keys?.k,
          invoicePath: page.pdf,
          reload: () async {
            final r = await _fetch();
            return (order: r.order, reviews: r.reviews);
          },
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _signedOut = e is ApiException && e.status == 401;
        });
      }
    }
  }

  /// تفاصيل الطلب الكاملة بنفس شكل صفحة «تم الطلب» (عبر رابط الفاتورة الخاص بالطلب)
  Future<({Map<String, dynamic> order, Map<String, String> reviews, ({String n, String k})? keys, String pdf})>
  _fetch() async {
    final number = widget.number;
    final r = await Api.instance.get('account/orders/${Uri.encodeComponent(number)}');
    final o = Map<String, dynamic>.from(r['order'] as Map);
    final keys = orderKeys(toS(o['invoice_url']));
    final view = await Api.instance.get('orders/view', query: {'n': keys?.n ?? number, 'k': keys?.k ?? ''});
    return (
      order: Map<String, dynamic>.from(view['order'] as Map),
      // حالة تقييم كل منتج في الطلب المكتمل (قيّم المنتج / قيد المراجعة …)
      reviews: {
        for (final i in toList(o['items']))
          if (toS(i['product_slug']).isNotEmpty && toS(i['review']).isNotEmpty)
            toS(i['product_slug']): toS(i['review']),
      },
      keys: keys,
      pdf: toS(o['invoice_pdf_url']),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_page case final page?) return page;
    if (AccountDesigns.on) {
      return AcPage(
        width: 760,
        title: Text(orderNo(widget.number), overflow: TextOverflow.ellipsis),
        children: [
          if (_signedOut)
            AcEmpty(
              icon: 'box',
              title: tr('سجّل دخولك وتابع طلباتك واحفظ عناوينك.'),
              action: tr('تسجيل الدخول'),
              onAction: _signIn,
            )
          else
            AcLoad(error: _error, onRetry: _load),
        ],
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(tr('الطلب {0}', [widget.number]), overflow: TextOverflow.ellipsis)),
      body: _signedOut
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(tr('سجّل دخولك وتابع طلباتك واحفظ عناوينك.'), textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    FilledButton(onPressed: _signIn, child: Text(tr('تسجيل الدخول'))),
                  ],
                ),
              ),
            )
          : (_error == null ? const LoadingView() : ErrorView(message: _error!, onRetry: _load)),
    );
  }
}

/// طلبات الحساب (من الخادم)
class AccountOrdersScreen extends StatefulWidget {
  const AccountOrdersScreen({super.key, this.open});

  /// رقم طلب يُفتح مباشرة (من الإشعار: حالة الطلب أو «قيّم طلبك»)
  final String? open;

  @override
  State<AccountOrdersScreen> createState() => _AccountOrdersScreenState();
}

class _AccountOrdersScreenState extends State<AccountOrdersScreen> {
  @override
  void initState() {
    super.initState();
    final n = widget.open;
    if (n != null && n.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _open(n);
      });
    }
  }

  Future<void> Function()? _reload;

  /// بعد الرجوع من الطلب تتحدث القائمة (إلغاء، حالة جديدة). الأشكال 1–6 تتحدث من [openAccountOrder]
  Future<void> _open(String number) async {
    if (_pushing) return;
    await openAccountOrder(context, number);
    if (mounted && !AccountDesigns.on) await _reload?.call();
  }

  @override
  Widget build(BuildContext context) => AccountDesigns.on ? const _AcOrders() : _classic();

  Widget _classic() => Scaffold(
    appBar: AppBar(title: Text(tr('طلباتي'))),
    body: AsyncLoader<List<Map<String, dynamic>>>(
      load: () async => toList((await Api.instance.get('account/orders'))['orders']),
      builder: (context, orders, reload) => RefreshIndicator(
        color: AppColors.orange,
        onRefresh: _reload = reload,
        child: orders.isEmpty
            ? ListView(
                children: [
                  SizedBox(height: 140),
                  Icon(Icons.inventory_2_outlined, size: 64, color: Color(0xFFB0B5B5)),
                  SizedBox(height: 12),
                  Center(
                    child: Text(tr('لا توجد طلبات في حسابك بعد.'), style: TextStyle(color: AppColors.muted)),
                  ),
                ],
              )
            : WideCards(
                count: orders.length,
                item: (i) {
                  final o = orders[i];
                  final n = toS(o['number']);
                  final images = o['images'] is List ? (o['images'] as List).map(toS).toList() : <String>[];
                  return Card(
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => _open(n),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  tr('الطلب {0}', [n]),
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                                ),
                                CopyButton(text: n),
                                const Spacer(),
                                StatusChip(status: toS(o['status']), label: toS(o['status_ar'])),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              tr('{0} · {1} منتج', [orderDate(toS(o['created_at'])), toI(o['count'])]),
                              style: TextStyle(color: AppColors.muted, fontSize: 12.5),
                            ),
                            if (ShipmentBox.of(o['shipment']) case final ship?) ...[
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Icon(Icons.local_shipping_outlined, size: 16, color: AppColors.info),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      ship['is_courier'] == true
                                          ? tr('مع مندوب المتجر')
                                          : [
                                              toS(ship['carrier_name']),
                                              if (toS(ship['tracking_number']).isNotEmpty)
                                                tr('رقم التتبع {0}', [toS(ship['tracking_number'])]),
                                            ].join(' · '),
                                      style: TextStyle(color: AppColors.infoText, fontSize: 12.5),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                for (final img in images)
                                  Container(
                                    width: 52,
                                    height: 52,
                                    margin: const EdgeInsetsDirectional.only(end: 6),
                                    padding: const EdgeInsets.all(4),
                                    decoration: BoxDecoration(
                                      color: AppColors.soft,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: NetImage(img),
                                  ),
                                const Spacer(),
                                Text(
                                  kwd(toD(o['total'])),
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
      ),
    ),
  );
}

/// زرّا بطاقة الترحيب: الرئيسي («تسجيل الدخول») كبسولة متدرّجة أصفر→برتقالي بكلام داكن، والثانوي («إنشاء حساب جديد»)
/// شفاف بإطار أبيض خفيف؛ بدون توهج، ونفس الخط/الوزن/الحجم والأيقونة 20 للاثنين؛ يصغران قليلاً عند الضغط
class _WelcomeButton extends StatefulWidget {
  const _WelcomeButton({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  State<_WelcomeButton> createState() => _WelcomeButtonState();
}

class _WelcomeButtonState extends State<_WelcomeButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    const fg = Color(0xFFF1F3F5);
    return Semantics(
      button: true,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _down ? 0.97 : 1,
          duration: const Duration(milliseconds: 120),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            height: 50,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(25),
              color: Colors.white.withValues(alpha: _down ? 0.12 : 0.06),
              border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(widget.icon, size: 20, color: fg),
                const SizedBox(width: 8),
                Text(
                  widget.label,
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontSize: 15.5, fontWeight: FontWeight.w800, color: fg, height: 1.2),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// روابط المتجر من رد site
class _SiteLinks {
  _SiteLinks(this.site);
  final Map<String, dynamic> site;

  Map<String, dynamic> get _footer => toMap(site['footer']);
  String get phone => toS(toMap(site['store'])['phone']);
  String get email => toS(toMap(site['store'])['email']);
  List<Map<String, dynamic>> get social => toList(_footer['social']);
  List<Map<String, dynamic>> get pages => [
    for (final col in toList(_footer['columns']))
      ...toList(col['links']).where((l) => toS(l['url']).startsWith('/page/')),
    ...toList(_footer['legal']),
  ];
}
