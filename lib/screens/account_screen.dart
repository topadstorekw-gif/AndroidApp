import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/auth.dart';
import '../core/config.dart';
import '../core/i18n.dart';
import '../core/links.dart';
import '../core/models.dart';
import '../core/prefs.dart';
import '../core/push.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import '../widgets/order_extras.dart';
import 'addresses_screen.dart';
import 'auth_screen.dart';
import 'favorites_screen.dart';
import 'order_screen.dart';
import 'profile_screen.dart';
import 'track_screen.dart';

/// تبويب «حسابي»: الدخول أو معلومات الحساب، ثم التواصل والصفحات
class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<Auth>();
    final c = auth.customer;
    return Scaffold(
      appBar: AppBar(automaticallyImplyLeading: false, title: Text(tr('حسابي'))),
      body: RefreshIndicator(
        color: AppColors.orange,
        onRefresh: auth.refresh,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 24),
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
                    title: tr('طلباتي على هذا الجهاز'),
                    subtitle: tr('الطلبات التي أرسلتها بدون حساب'),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MyOrdersScreen())),
                  ),
                _Item(
                  icon: Icons.favorite_border_rounded,
                  title: tr('المفضلة'),
                  subtitle: tr('المنتجات التي حفظتها بالقلب ♡'),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const FavoritesScreen())),
                ),
                _Item(
                  icon: Icons.local_shipping_outlined,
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
                      if (ok == true && context.mounted) {
                        await context.read<Auth>().logout();
                        if (context.mounted) toast(context, tr('تم تسجيل الخروج'));
                      }
                    },
                  ),
                ],
              ),
            const SizedBox(height: 8),
            Center(
              child: Text(
                tr('{0} · الإصدار {1}', [L.en ? 'Topad' : AppConfig.appName, Push.version]),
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
    padding: const EdgeInsets.fromLTRB(20, 24, 20, 22),
    decoration: BoxDecoration(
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
        FilledButton(onPressed: () => openAuth(context), child: Text(tr('تسجيل الدخول'))),
        const SizedBox(height: 10),
        OutlinedButton(
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.white,
            side: const BorderSide(color: Color(0x88FFFFFF)),
            minimumSize: const Size.fromHeight(46),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          ),
          onPressed: () => openAuth(context, register: true),
          child: Text(tr('إنشاء حساب جديد')),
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
    padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
    decoration: BoxDecoration(
      gradient: LinearGradient(
        colors: [AppColors.header, AppColors.nav],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ),
    ),
    child: Row(
      children: [
        CircleAvatar(
          radius: 28,
          backgroundColor: AppColors.accent,
          child: Text(
            customer.firstName.isEmpty ? tr('؟') : customer.firstName.characters.first,
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: AppColors.text),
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
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 1.9,
        children: [
          for (final t in tiles)
            Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: AppColors.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: t.$4,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(t.$1, color: AppColors.icon, size: 24),
                      const SizedBox(height: 6),
                      Text(t.$2, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                      Text(t.$3, style: TextStyle(color: AppColors.muted, fontSize: 12)),
                    ],
                  ),
                ),
              ),
            ),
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
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
            child: Text(
              title!,
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.muted),
            ),
          ),
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) const Divider(height: 1, indent: 52),
                children[i],
              ],
            ],
          ),
        ),
      ],
    ),
  );
}

class _Item extends StatelessWidget {
  const _Item({
    required this.icon,
    required this.title,
    this.subtitle,
    required this.onTap,
    this.danger = false,
    this.external = false,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  final bool danger;
  final bool external;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(icon, color: danger ? AppColors.sale : AppColors.icon, size: 22),
    title: Text(
      title,
      style: TextStyle(fontWeight: FontWeight.w600, color: danger ? AppColors.sale : null),
    ),
    subtitle: subtitle == null ? null : Text(subtitle!, style: const TextStyle(fontSize: 12.5)),
    trailing: danger
        ? null
        : Icon(
            external ? Icons.open_in_new : (L.en ? Icons.chevron_right : Icons.chevron_left),
            size: external ? 18 : 22,
            color: AppColors.muted,
          ),
    onTap: onTap,
  );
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

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
    future: _site ??= Api.instance.get('site'),
    builder: (context, snap) {
      final site = snap.data;
      if (site == null) return const SizedBox.shrink();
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
                  title: tr('اتصل بنا'),
                  subtitle: '\u200E$phone', // اتجاه الرقم من اليسار
                  onTap: () => openExternal('tel:$phone'),
                ),
              if (email.isNotEmpty)
                _Item(
                  icon: Icons.mail_outline,
                  title: tr('البريد الإلكتروني'),
                  subtitle: email,
                  onTap: () => openExternal('mailto:$email'),
                ),
              for (final s in toList(footer['social']))
                _Item(
                  icon: _socialIcons[toS(s['type'])] ?? Icons.link,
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
                    title: toS(p['label']),
                    external: true,
                    onTap: () => openExternal(Api.page(toS(p['url']))),
                  ),
              ],
            ),
        ],
      );
    },
  );

  static Future<Map<String, dynamic>>? _site;
}

/// طلبات الحساب (من الخادم)
class AccountOrdersScreen extends StatefulWidget {
  const AccountOrdersScreen({super.key});

  @override
  State<AccountOrdersScreen> createState() => _AccountOrdersScreenState();
}

class _AccountOrdersScreenState extends State<AccountOrdersScreen> {
  String? _opening;

  Future<void> _open(String number) async {
    setState(() => _opening = number);
    try {
      // تفاصيل الطلب الكاملة بنفس شكل صفحة «تم الطلب» (عبر رابط الفاتورة الخاص بالطلب)
      final r = await Api.instance.get('account/orders/${Uri.encodeComponent(number)}');
      final o = Map<String, dynamic>.from(r['order'] as Map);
      final keys = orderKeys(toS(o['invoice_url']));
      final view = await Api.instance.get('orders/view', query: {'n': keys?.n ?? number, 'k': keys?.k ?? ''});
      // حالة تقييم كل منتج في الطلب المكتمل (قيّم المنتج / قيد المراجعة …)
      final reviews = <String, String>{
        for (final i in toList(o['items']))
          if (toS(i['product_slug']).isNotEmpty && toS(i['review']).isNotEmpty)
            toS(i['product_slug']): toS(i['review']),
      };
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => OrderScreen(
            order: Map<String, dynamic>.from(view['order'] as Map),
            reviews: reviews,
            viewN: keys?.n,
            viewK: keys?.k,
            invoicePath: toS(o['invoice_pdf_url']),
          ),
        ),
      );
    } catch (e) {
      if (mounted) toast(context, e.toString());
    } finally {
      if (mounted) setState(() => _opening = null);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(tr('طلباتي'))),
    body: AsyncLoader<List<Map<String, dynamic>>>(
      load: () async => toList((await Api.instance.get('account/orders'))['orders']),
      builder: (context, orders, reload) => RefreshIndicator(
        color: AppColors.orange,
        onRefresh: reload,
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
            : ListView.separated(
                padding: const EdgeInsets.all(12),
                itemCount: orders.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (_, i) {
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
                                _opening == n
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(strokeWidth: 2),
                                      )
                                    : Text(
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
