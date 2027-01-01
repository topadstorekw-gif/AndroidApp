import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../screens/account_screen.dart';
import '../screens/cart_screen.dart';
import '../screens/favorites_screen.dart';
import '../screens/listing_screen.dart';
import '../screens/order_screen.dart';
import '../screens/product_screen.dart';
import '../screens/track_screen.dart';
import '../widgets/common.dart';
import '../widgets/order_extras.dart';
import 'api.dart';
import 'config.dart';

/// يفتح رابطاً من روابط المتجر داخل التطبيق (منتج، قسم، علامة، عروض)، وغيرها في المتصفح
void openLink(BuildContext context, String? link) {
  final l = (link ?? '').trim();
  if (l.isEmpty) return;
  // رابط كامل لموقع آخر (مثل إنستغرام في السلايدر) يُفتح في المتصفح كما هو
  final host = Uri.tryParse(l)?.host ?? '';
  final storeHost = Uri.parse(AppConfig.baseUrl).host.replaceFirst('www.', '');
  if (l.startsWith('http') && host.replaceFirst('www.', '') != storeHost) {
    openExternal(l);
    return;
  }
  final path = l.replaceFirst(RegExp(r'^https?://[^/]+'), '').replaceFirst(RegExp(r'^/+'), '');
  final seg = path.split('?').first.split('/');
  String slug() => Uri.decodeComponent(seg.length > 1 ? seg[1] : '');
  switch (seg.first) {
    case 'p':
      openProduct(context, slug());
      return;
    case 'c':
      openListing(context, ListingKind.category, slug());
      return;
    case 'b':
      openListing(context, ListingKind.brand, slug());
      return;
    case 'deals':
      openListing(context, ListingKind.deals, '');
      return;
    case 'products':
      openListing(context, ListingKind.all, '');
      return;
    case 'h':
      // «عرض المزيد» في بطاقة الأقسام: /h/{section}/{card}
      if (seg.length > 2 && int.tryParse(seg[1]) != null && int.tryParse(seg[2]) != null) {
        openListing(context, ListingKind.collection, '${seg[1]}/${seg[2]}');
        return;
      }
    case 'cart':
      // تذكير السلة المتروكة
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CartScreen()));
      return;
    case 'favorites':
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const FavoritesScreen()));
      return;
    case 'track':
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TrackOrderScreen()));
      return;
    case 'order':
      final q = Uri.tryParse('https://x/$path')?.queryParameters ?? const {};
      final n = q['n'] ?? '', k = q['k'] ?? '';
      if (n.isNotEmpty && k.isNotEmpty) {
        fetchOrderView(context, n, k).then(
          (o) {
            if (o != null && context.mounted) {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => OrderScreen(order: o, viewN: n, viewK: k),
                ),
              );
            }
          },
          onError: (Object e) {
            if (context.mounted) toast(context, e.toString());
          },
        );
        return;
      }
    case 'account':
      // إشعار حالة الطلب أو «قيّم طلبك»: /account/orders/رقم ← طلباتي ثم تفاصيل الطلب نفسه
      final n = seg.length > 2 && seg[1] == 'orders' ? Uri.decodeComponent(seg[2]) : null;
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => AccountOrdersScreen(open: n)));
      return;
  }
  openExternal(l.startsWith('http') ? l : Api.page(l));
}

Future<void> openExternal(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null) return;
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}
