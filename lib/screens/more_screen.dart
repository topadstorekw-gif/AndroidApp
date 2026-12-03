import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/config.dart';
import '../core/links.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import 'order_screen.dart';

/// المزيد: طلباتي، التواصل، والصفحات (من إعدادات الموقع)
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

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
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(automaticallyImplyLeading: false, title: const Text('المزيد')),
    body: AsyncLoader<Map<String, dynamic>>(
      load: () => Api.instance.get('site'),
      builder: (context, site, reload) {
        final store = site['store'] is Map ? Map<String, dynamic>.from(site['store'] as Map) : <String, dynamic>{};
        final footer = site['footer'] is Map ? Map<String, dynamic>.from(site['footer'] as Map) : <String, dynamic>{};
        final phone = toS(store['phone']);
        final email = toS(store['email']);
        final social = toList(footer['social']);
        final pages = <Map<String, dynamic>>[
          for (final col in toList(footer['columns']))
            ...toList(col['links']).where((l) => toS(l['url']).startsWith('/page/')),
          ...toList(footer['legal']),
        ];
        return ListView(
          padding: const EdgeInsets.all(12),
          children: [
            Card(
              child: ListTile(
                leading: const Icon(Icons.receipt_long_outlined, color: AppColors.orange),
                title: const Text('طلباتي', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: const Text('الطلبات التي أرسلتها من هذا الجهاز'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MyOrdersScreen())),
              ),
            ),
            const SizedBox(height: 14),
            const _Title('تواصل معنا'),
            Card(
              child: Column(
                children: [
                  if (phone.isNotEmpty)
                    ListTile(
                      leading: const Icon(Icons.call_outlined),
                      title: const Text('اتصل بنا'),
                      subtitle: Text(phone, textDirection: TextDirection.ltr, textAlign: TextAlign.start),
                      onTap: () => openExternal('tel:$phone'),
                    ),
                  if (email.isNotEmpty)
                    ListTile(
                      leading: const Icon(Icons.mail_outline),
                      title: const Text('البريد الإلكتروني'),
                      subtitle: Text(email),
                      onTap: () => openExternal('mailto:$email'),
                    ),
                  for (final s in social)
                    ListTile(
                      leading: Icon(_socialIcons[toS(s['type'])] ?? Icons.link),
                      title: Text(toS(s['label'])),
                      onTap: () => openExternal(toS(s['url'])),
                    ),
                ],
              ),
            ),
            if (pages.isNotEmpty) ...[
              const SizedBox(height: 14),
              const _Title('معلومات'),
              Card(
                child: Column(
                  children: [
                    for (final p in pages)
                      ListTile(
                        title: Text(toS(p['label'])),
                        trailing: const Icon(Icons.open_in_new, size: 18),
                        onTap: () => openExternal(Api.page(toS(p['url']))),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 20),
            Center(
              child: Text(
                '${toS(store['name']).isEmpty ? AppConfig.appName : toS(store['name'])} · الإصدار 0.1',
                style: const TextStyle(color: AppColors.muted, fontSize: 12),
              ),
            ),
          ],
        );
      },
    ),
  );
}

class _Title extends StatelessWidget {
  const _Title(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
    child: Text(
      text,
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.muted),
    ),
  );
}
