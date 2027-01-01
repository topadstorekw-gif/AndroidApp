import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/auth.dart';
import '../core/config.dart';
import '../core/i18n.dart';
import '../core/links.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import 'addresses_screen.dart';
import 'auth_screen.dart';
import 'profile_screen.dart';

/// صفحات المتجر (تواصل معنا، من نحن، الأسئلة الشائعة…) داخل التطبيق بزر إغلاق، بدل فتحها في المتصفح.
/// [path] مثل /page/about. الكلام من لوحة التحكم ← الصفحات كما هو في الموقع
void openInfoPage(BuildContext context, String path, {String title = ''}) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    fullscreenDialog: true,
    builder: (_) => InfoPageScreen(path: path, title: title),
  ),
);

/// محتوى الصفحة من رد الموقع: العنوان والنص وتاريخ آخر تحديث فقط (بدون رأس الموقع وقوائمه)
class InfoPage {
  const InfoPage({required this.title, required this.body, required this.updated});

  final String title;
  final String body;
  final String updated;

  static final _colors = RegExp(r'(?:^|(?<=;))\s*(?:background(?:-color)?|color)\s*:[^;]*;?', caseSensitive: false);

  static InfoPage? parse(String source) {
    final doc = html.parse(source);
    final body = doc.querySelector('.pg-body');
    if (body == null) return null;
    // ألوان المحرر والنص المنسوخ لا تلزم في التطبيق، ولا تبان في الليلي (المكتبة تقدّم لون العنصر على customStylesBuilder)
    for (final e in body.querySelectorAll('[style]')) {
      final style = e.attributes['style']!.replaceAll(_colors, '').trim();
      style.isEmpty ? e.attributes.remove('style') : e.attributes['style'] = style;
    }
    return InfoPage(
      title: doc.querySelector('.pg-title')?.text.trim() ?? '',
      body: body.innerHtml.trim(),
      updated: doc.querySelector('.pg-updated')?.text.trim() ?? '',
    );
  }
}

class InfoPageScreen extends StatefulWidget {
  const InfoPageScreen({super.key, required this.path, this.title = '', this.nested = false});

  final String path;

  /// الاسم من القائمة يظهر فوراً قبل ما توصل الصفحة
  final String title;

  /// صفحة انفتحت من رابط داخل صفحة ثانية: سهم رجوع بدل الإغلاق
  final bool nested;

  @override
  State<InfoPageScreen> createState() => _InfoPageScreenState();
}

class _InfoPageScreenState extends State<InfoPageScreen> {
  late String _title = widget.title;

  Future<InfoPage> _load() async {
    final page = InfoPage.parse(await Api.instance.pageHtml(widget.path));
    if (page == null) throw ApiException(tr('حدث خطأ. حاول مرة أخرى.'));
    if (mounted && page.title.isNotEmpty && page.title != _title) setState(() => _title = page.title);
    return page;
  }

  /// صفحة ثانية من صفحات المتجر تنفتح فوقها، والمنتجات والأقسام وطلباتي بصفحاتها في التطبيق،
  /// والاتصال والبريد وواتساب في تطبيقاتها
  Future<void> _open(String url) async {
    final u = Uri.tryParse(url);
    if (u == null) return;
    if (!u.scheme.startsWith('http')) {
      openExternal(url);
      return;
    }
    String host(String h) => h.replaceFirst('www.', '');
    if (host(u.host) != host(Uri.parse(AppConfig.baseUrl).host)) {
      openExternal(url);
    } else if (u.path.startsWith('/page/')) {
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => InfoPageScreen(path: u.path, nested: true)));
    } else if (u.path.isEmpty || u.path == '/') {
      if (u.hasFragment) return; // رابط لمكان في نفس الصفحة (#): لا يقفلها
      Navigator.of(context).popUntil((r) => r.isFirst);
      openHomeTab(context);
    } else if (u.path == '/account' || u.path.startsWith('/account/')) {
      // الزائر يسجل دخوله أولاً، ثم نفس تبويب الموقع (/account#addresses)
      if (!context.read<Auth>().loggedIn && !await openAuth(context)) return;
      if (!mounted) return;
      final Widget? tab = switch (u.path == '/account' ? u.fragment : '') {
        'addresses' => const AddressesScreen(),
        'profile' => const ProfileScreen(),
        'password' || 'delete' => const SecurityScreen(),
        _ => null,
      };
      tab == null
          ? openLink(context, u.removeFragment().toString())
          : Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => tab));
    } else {
      openLink(context, u.removeFragment().toString());
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.card,
    appBar: AppBar(
      leading: widget.nested
          ? null
          : IconButton(
              icon: const Icon(Icons.close_rounded),
              tooltip: tr('إغلاق'),
              onPressed: () => Navigator.maybePop(context),
            ),
      title: Text(_title),
    ),
    body: AsyncLoader<InfoPage>(
      load: _load,
      builder: (context, page, reload) {
        final side = wideSide(context, 720, 18);
        final ar = RegExp(r'[\u0600-\u06FF]').hasMatch(page.body);
        return Directionality(
          textDirection: ar ? TextDirection.rtl : Directionality.of(context),
          child: Scrollbar(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(side, 16, side, 28 + MediaQuery.paddingOf(context).bottom),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  HtmlWidget(
                    page.body,
                    baseUrl: Uri.parse('${AppConfig.baseUrl}/'),
                    textStyle: TextStyle(fontSize: 15, height: 1.8, color: AppColors.text),
                    customStylesBuilder: _styles,
                    rebuildTriggers: [AppColors.dark],
                    customWidgetBuilder: _custom,
                    onTapUrl: (url) {
                      _open(url);
                      return true;
                    },
                  ),
                  if (page.updated.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    Text(page.updated, style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    ),
  );

  static String _hex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

  Map<String, String>? _styles(dom.Element e) => switch (e.localName) {
    'h1' || 'h2' => {'font-size': '18px', 'font-weight': '700', 'margin': '16px 0 6px', 'line-height': '1.5'},
    'h3' || 'h4' => {'font-size': '16px', 'font-weight': '700', 'margin': '16px 0 4px', 'line-height': '1.5'},
    'p' => {'margin': '0 0 10px'},
    'ul' || 'ol' => {'margin': '0 0 10px', 'padding-inline-start': '20px'},
    'a' => {'color': _hex(AppColors.link), 'text-decoration': 'none'},
    _ => null,
  };

  Widget? _custom(dom.Element e) {
    if (e.classes.contains('pg-contact')) {
      return Column(children: [for (final a in e.querySelectorAll('a')) _Contact(a, onTap: _open)]);
    }
    if (e.classes.contains('pg-table')) return _Rows(e);
    if (e.localName == 'img') {
      final src = e.attributes['src'] ?? '';
      if (src.isEmpty) return null;
      // العرض المختار من محرر الصفحات (75% أو 50% أو 33%)
      final width = RegExp(r'(?:^|;)\s*width\s*:\s*([\d.]+)%').firstMatch(e.attributes['style'] ?? '')?.group(1);
      return FractionallySizedBox(
        widthFactor: ((double.tryParse(width ?? '') ?? 100) / 100).clamp(0.05, 1.0),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: NetImage(Api.img(src), fit: BoxFit.fitWidth, width: double.infinity),
          ),
        ),
      );
    }
    if (e.localName == 'iframe' && (e.attributes['src'] ?? '').isNotEmpty) {
      final src = e.attributes['src']!;
      return Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton.icon(
          onPressed: () => openExternal(src.startsWith('//') ? 'https:$src' : src),
          icon: const Icon(Icons.play_circle_outline_rounded),
          label: Text(tr('مشاهدة الفيديو')),
        ),
      );
    }
    return null;
  }
}

/// زر تواصل (واتساب، اتصال، بريد) من [contact_buttons]
class _Contact extends StatelessWidget {
  const _Contact(this.a, {required this.onTap});

  final dom.Element a;
  final void Function(String url) onTap;

  @override
  Widget build(BuildContext context) {
    final url = a.attributes['href'] ?? '';
    final sub = a.querySelector('small');
    final wa = a.classes.contains('pg-wa');
    final color = wa ? AppColors.success : AppColors.icon;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: AppColors.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: AppColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: url.isEmpty ? null : () => onTap(url),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            child: Row(
              children: [
                Icon(
                  wa
                      ? Icons.chat_bubble_outline_rounded
                      : url.startsWith('tel:')
                      ? Icons.call_outlined
                      : url.startsWith('mailto:')
                      ? Icons.mail_outline_rounded
                      : Icons.link_rounded,
                  size: 22,
                  color: color,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        a.querySelector('b')?.text.trim() ?? a.text.trim(),
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, height: 1.5),
                      ),
                      if (sub != null)
                        Text(
                          sub.attributes['dir'] == 'ltr' ? '\u200E${sub.text.trim()}' : sub.text.trim(),
                          style: TextStyle(fontSize: 13, color: AppColors.muted, height: 1.5),
                        ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// جدول أسعار الشحن: كل سطر صندوق (الدولة ثم السعر والمدة والمجاني)، فلا يضيق الجدول على الجوال
class _Rows extends StatelessWidget {
  const _Rows(this.table);

  final dom.Element table;

  @override
  Widget build(BuildContext context) {
    final heads = [for (final h in table.querySelectorAll('th')) h.text.trim()];
    final rows = [
      for (final r in table.querySelectorAll('tr'))
        if (r.querySelectorAll('td').isNotEmpty) [for (final d in r.querySelectorAll('td')) d.text.trim()],
    ];
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, r) in rows.indexed)
            Container(
              padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
              decoration: BoxDecoration(
                border: i == 0 ? null : Border(top: BorderSide(color: AppColors.border)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(r.first, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, height: 1.5)),
                  for (var c = 1; c < r.length; c++)
                    if (r[c].isNotEmpty && r[c] != '—')
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 2,
                              child: Text(
                                c < heads.length ? heads[c] : '',
                                style: TextStyle(fontSize: 13.5, color: AppColors.muted, height: 1.6),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(flex: 3, child: Text(r[c], style: const TextStyle(fontSize: 13.5, height: 1.6))),
                          ],
                        ),
                      ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
