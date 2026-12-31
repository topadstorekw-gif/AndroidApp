import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import '../core/inbox.dart';
import '../core/links.dart';
import '../core/theme.dart';
import '../widgets/account_designs.dart';
import '../widgets/common.dart';

/// جرس الإشعارات في رأس الرئيسية، وعليه عدد غير المقروء
class InboxBell extends StatelessWidget {
  const InboxBell({super.key});

  static const size = 44.0;

  static void _open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const NotificationsScreen()));

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Inbox.instance,
    builder: (context, _) {
      final n = Inbox.instance.unread;
      return Semantics(
        button: true,
        label: n > 0 ? tr('الإشعارات، {0} غير مقروءة', [n]) : tr('الإشعارات'),
        excludeSemantics: true,
        onTap: () => _open(context),
        child: SizedBox.square(
          dimension: size,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: Material(
                  color: AppColors.card,
                  shape: CircleBorder(side: BorderSide(color: AppColors.border)),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => _open(context),
                    child: Icon(Icons.notifications_none_rounded, size: 25, color: AppColors.text),
                  ),
                ),
              ),
              if (n > 0)
                PositionedDirectional(top: -1, start: -2, child: IgnorePointer(child: InboxCount(n, border: true))),
            ],
          ),
        ),
      );
    },
  );
}

/// دائرة العدد الحمراء
class InboxCount extends StatelessWidget {
  const InboxCount(this.n, {super.key, this.border = false});
  final int n;
  final bool border;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minWidth: 18),
    height: 18,
    padding: const EdgeInsets.symmetric(horizontal: 4),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: const Color(0xFFCC0C39),
      borderRadius: BorderRadius.circular(9),
      border: border ? Border.all(color: AppColors.card, width: 1.5) : null,
    ),
    child: Text(
      n > 9 ? '9+' : '$n',
      textScaler: TextScaler.noScaling,
      style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w700, height: 1.1),
    ),
  );
}

/// صفحة الإشعارات: تبويبات، وإشعارات كل يوم داخل مربع واحد (الشكل 2، اعتمده المالك 29 ديسمبر)
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _box = Inbox.instance;
  String _tab = '';
  final Set<String> _open = {}; // إشعار بدون رابط: الضغط يعرض نصه كاملاً

  @override
  void initState() {
    super.initState();
    _box.load();
  }

  void _tap(InboxItem i) {
    _box.read(i.id);
    if (i.link.trim().isEmpty) {
      setState(() => _open.contains(i.id) ? _open.remove(i.id) : _open.add(i.id));
    } else {
      openLink(context, i.link);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _box,
    builder: (context, _) {
      final all = _box.items;
      final list = _tab.isEmpty ? all : all.where((i) => i.tab == _tab).toList();
      final now = DateTime.now();
      final days = <String, List<InboxItem>>{};
      for (final i in list) {
        (days[inboxDay(i.at, now)] ??= []).add(i);
      }
      if (AccountDesigns.on) return _designed(all, list, days, now);
      final side = MediaQuery.paddingOf(context);
      final pad = EdgeInsets.only(left: 10 + side.left, right: 10 + side.right);
      return Scaffold(
        appBar: AppBar(
          toolbarHeight: 48, // بدون فراغ زائد (طلب المالك)
          title: Text(tr('الإشعارات'), style: TextStyle(fontFamily: AppFont.family)),
          actions: [
            if (_box.unread > 0)
              TextButton(
                onPressed: _box.readAll,
                style: TextButton.styleFrom(foregroundColor: AppColors.link),
                child: Text(tr('قراءة الكل')),
              ),
          ],
        ),
        body: RefreshIndicator(
          color: AppColors.orange,
          onRefresh: _box.load,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              if (all.isNotEmpty) SliverToBoxAdapter(child: _tabs(all, side)),
              if (list.isEmpty)
                SliverToBoxAdapter(child: _empty())
              else
                for (final MapEntry(key: day, value: items) in days.entries) ...[
                  SliverPadding(
                    padding: pad.add(const EdgeInsets.fromLTRB(6, 9, 6, 5)),
                    sliver: SliverToBoxAdapter(
                      child: Text(
                        tr(day),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.muted,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: pad,
                    sliver: DecoratedSliver(
                      decoration: BoxDecoration(
                        color: AppColors.card,
                        border: Border.all(color: AppColors.border),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      sliver: SliverList.separated(
                        itemCount: items.length,
                        separatorBuilder: (_, _) => Divider(height: 1, thickness: 1, color: AppColors.border),
                        itemBuilder: (_, n) => _InboxRow(
                          key: ValueKey(items[n].id),
                          item: items[n],
                          now: now,
                          open: _open.contains(items[n].id),
                          radius: BorderRadius.vertical(
                            top: Radius.circular(n == 0 ? 16 : 0),
                            bottom: Radius.circular(n == items.length - 1 ? 16 : 0),
                          ),
                          onTap: () => _tap(items[n]),
                        ),
                      ),
                    ),
                  ),
                ],
              SliverPadding(padding: EdgeInsets.only(bottom: 10 + side.bottom)),
            ],
          ),
        ),
      );
    },
  );

  static const _names = [('', 'الكل'), ('orders', 'طلباتي'), ('offers', 'العروض'), ('products', 'منتجاتي')];

  Widget _designed(List<InboxItem> all, List<InboxItem> list, Map<String, List<InboxItem>> days, DateTime now) {
    final rows = <Widget>[
      if (all.isNotEmpty)
        acPad(
          AcTabs(
            labels: [for (final x in _names) tr(x.$2)],
            index: _names.indexWhere((x) => x.$1 == _tab),
            onTap: (i) => setState(() => _tab = _names[i].$1),
          ),
        ),
      if (list.isEmpty)
        if (!_box.loaded)
          AcLoad(error: _box.failed ? tr('تعذّر تحميل الإشعارات') : null, onRetry: _box.load)
        else
          AcEmpty(icon: 'bell', title: tr('لا توجد إشعارات للحين'))
      else
        for (final MapEntry(key: day, value: items) in days.entries) ...[
          acSec(tr(day)),
          AcBox(
            children: [
              for (final i in items)
                _AcInboxRow(key: ValueKey(i.id), item: i, now: now, open: _open.contains(i.id), onTap: () => _tap(i)),
            ],
          ),
        ],
    ];
    return AcPage(
      title: Text(tr('الإشعارات')),
      onRefresh: _box.load,
      actions: [if (_box.unread > 0) AcLink(tr('قراءة الكل'), onTap: _box.readAll)],
      children: rows,
    );
  }

  Widget _tabs(List<InboxItem> all, EdgeInsets side) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: EdgeInsets.fromLTRB(10 + side.left, 6, 10 + side.right, 0),
    child: Row(
      children: [
        for (final (key, name) in const [
          ('', 'الكل'),
          ('orders', 'طلباتي'),
          ('offers', 'العروض'),
          ('products', 'منتجاتي'),
        ])
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 6),
            child: _Tab(
              name: tr(name),
              on: _tab == key,
              count: key.isEmpty ? 0 : all.where((i) => !i.read && i.tab == key).length,
              onTap: () => setState(() => _tab = key),
            ),
          ),
      ],
    ),
  );

  Widget _empty() {
    if (!_box.loaded && !_box.failed) {
      return const Padding(
        padding: EdgeInsets.only(top: 40),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    final failed = _box.failed && !_box.loaded;
    return Padding(
      padding: const EdgeInsets.fromLTRB(30, 40, 30, 20),
      child: Column(
        children: [
          Icon(failed ? Icons.wifi_off_rounded : Icons.notifications_none_rounded, size: 52, color: AppColors.muted),
          const SizedBox(height: 10),
          Text(
            failed ? tr('تعذّر تحميل الإشعارات') : tr('ما عندك إشعارات'),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.text),
          ),
          if (failed)
            TextButton(onPressed: _box.load, child: Text(tr('إعادة المحاولة')))
          else
            Text(
              tr('تحديثات طلباتك والعروض تظهر لك هنا.'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: AppColors.muted),
            ),
        ],
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({required this.name, required this.on, required this.count, required this.onTap});
  final String name;
  final bool on;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: on,
    button: true,
    child: Material(
      color: on ? AppColors.text : AppColors.card,
      shape: StadiumBorder(side: BorderSide(color: on ? AppColors.text : AppColors.border)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              Text(
                name,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: on ? AppColors.card : AppColors.text,
                ),
              ),
              if (count > 0) ...[const SizedBox(width: 6), InboxCount(count)],
            ],
          ),
        ),
      ),
    ),
  );
}

class _InboxRow extends StatelessWidget {
  const _InboxRow({
    super.key,
    required this.item,
    required this.now,
    required this.open,
    required this.radius,
    required this.onTap,
  });
  final InboxItem item;
  final DateTime now;
  final bool open;
  final BorderRadius radius;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final unread = !item.read;
    final muted = unread ? AppColors.muted : AppColors.muted.withValues(alpha: .85);
    final (icon, light, night) = switch (item.kind) {
      'order' => (Icons.local_shipping_outlined, 0xFF0066C0, 0xFF6AB4F5),
      'return' => (Icons.assignment_return_outlined, 0xFF0066C0, 0xFF6AB4F5),
      'review' => (Icons.star_border_rounded, 0xFF9A6B00, 0xFFF0C14B),
      'question' => (Icons.chat_bubble_outline_rounded, 0xFF6B3FA0, 0xFFC09BEA),
      'cart' => (Icons.shopping_cart_outlined, 0xFFB35A00, 0xFFF0A35A),
      'price' => (Icons.trending_down_rounded, 0xFF0A7D4B, 0xFF4CCB9A),
      'stock' => (Icons.inventory_2_outlined, 0xFF0A7D4B, 0xFF4CCB9A),
      _ => (Icons.local_offer_outlined, 0xFF0A7D4B, 0xFF4CCB9A),
    };
    final color = Color(AppColors.dark ? night : light);
    final align = L.en ? TextAlign.left : TextAlign.right;
    final body = Text(
      item.body,
      textDirection: _dir(item.body),
      textAlign: align,
      maxLines: open ? null : 2,
      overflow: open ? null : TextOverflow.ellipsis,
      style: TextStyle(fontSize: 13.5, height: 1.45, color: muted),
    );
    return Semantics(
      button: true,
      label: unread ? tr('غير مقروء') : null,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: item.image.isEmpty ? color.withValues(alpha: .14) : Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: item.image.isEmpty ? null : Border.all(color: AppColors.border),
                  ),
                  child: item.image.isEmpty
                      ? Icon(icon, size: 22, color: color)
                      : Padding(
                          padding: const EdgeInsets.all(3),
                          child: NetImage(item.image, decode: NetImage.thumb),
                        ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              item.title,
                              textDirection: _dir(item.title),
                              textAlign: align,
                              maxLines: open ? null : 2,
                              overflow: open ? null : TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14.5,
                                height: 1.4,
                                fontWeight: unread ? FontWeight.w700 : FontWeight.w500,
                                color: unread ? AppColors.text : AppColors.text.withValues(alpha: .85),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              inboxTime(item.at, now),
                              style: TextStyle(
                                fontSize: 11.5,
                                height: 1.5,
                                fontWeight: unread ? FontWeight.w600 : FontWeight.w400,
                                color: unread ? AppColors.link : muted,
                              ),
                            ),
                          ),
                          if (unread)
                            Container(
                              width: 8,
                              height: 8,
                              margin: const EdgeInsetsDirectional.only(start: 6, top: 7),
                              decoration: BoxDecoration(color: AppColors.info, shape: BoxShape.circle),
                            ),
                        ],
                      ),
                      if (item.body.isNotEmpty) body,
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// نص الإشعار بلغته: العربي يبقى من اليمين حتى لو التطبيق بالإنجليزي (وإلا تنقلب الأرقام والعلامات)
TextDirection _dir(String s) => RegExp(r'[\u0600-\u06FF]').hasMatch(s) ? TextDirection.rtl : TextDirection.ltr;

/// إشعار بشكل «حسابي» المختار: غير المقروء عريض وبجانبه نقطة
class _AcInboxRow extends StatelessWidget {
  const _AcInboxRow({super.key, required this.item, required this.now, required this.open, required this.onTap});
  final InboxItem item;
  final DateTime now;
  final bool open;
  final VoidCallback onTap;

  TextAlign get side => L.en ? TextAlign.left : TextAlign.right;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: EdgeInsets.symmetric(horizontal: Ac.side, vertical: 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AcIcon(switch (item.kind) {
            'order' || 'return' => 'box',
            'review' => 'star',
            'question' => 'ask',
            _ => 'tag',
          }),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                tx(item.title, w: item.read ? w5 : w7, lines: open ? null : 2, a: side, dir: _dir(item.title)),
                if (item.body.isNotEmpty) txm(item.body, lines: open ? null : 2, a: side, dir: _dir(item.body)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              txm(inboxTime(item.at, now), size: 13),
              if (!item.read)
                Semantics(
                  label: tr('غير مقروء'),
                  child: Container(
                    width: 8,
                    height: 8,
                    margin: const EdgeInsets.only(top: 5),
                    decoration: const BoxDecoration(shape: BoxShape.circle, color: Ac.wait),
                  ),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}

/// اليوم، أمس، أقدم (حسب يوم الجهاز)
String inboxDay(DateTime at, DateTime now) {
  final d = DateTime.utc(now.year, now.month, now.day).difference(DateTime.utc(at.year, at.month, at.day)).inDays;
  return d <= 0 ? 'اليوم' : (d == 1 ? 'أمس' : 'أقدم');
}

/// اليوم: «قبل 12 دقيقة»، أمس: «6:20 م»، أقدم: «25 ديسمبر»
String inboxTime(DateTime at, DateTime now) {
  switch (inboxDay(at, now)) {
    case 'اليوم':
      final m = now.difference(at).inMinutes;
      if (m < 1) return tr('الآن');
      if (m < 60) return _ago(m, 'قبل دقيقة', 'قبل دقيقتين', 'قبل {0} دقائق', 'قبل {0} دقيقة');
      return _ago(m ~/ 60, 'قبل ساعة', 'قبل ساعتين', 'قبل {0} ساعات', 'قبل {0} ساعة');
    case 'أمس':
      final h = at.hour % 12 == 0 ? 12 : at.hour % 12;
      return '$h:${at.minute.toString().padLeft(2, '0')} ${tr(at.hour < 12 ? 'ص' : 'م')}';
  }
  const months = [
    'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', //
    'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
  ];
  return '${at.day} ${tr(months[at.month - 1])}';
}

String _ago(int n, String one, String two, String few, String many) =>
    n == 1 ? tr(one) : (n == 2 ? tr(two) : tr(n <= 10 ? few : many, [n]));
