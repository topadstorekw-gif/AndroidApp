import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../screens/account_screen.dart';
import '../screens/listing_screen.dart';
import '../screens/product_screen.dart';
import 'api.dart';

/// يفتح رابطاً من روابط المتجر داخل التطبيق (منتج، قسم، علامة، عروض)، وغيرها في المتصفح
void openLink(BuildContext context, String? link) {
  final l = (link ?? '').trim();
  if (l.isEmpty) return;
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
    case 'account':
      // إشعار تحديث حالة الطلب: /account/orders/رقم ← طلباتي
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AccountOrdersScreen()));
      return;
  }
  openExternal(l.startsWith('http') ? l : Api.page(l));
}

Future<void> openExternal(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null) return;
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}
