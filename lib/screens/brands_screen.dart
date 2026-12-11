import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../widgets/common.dart';
import '../widgets/tiles.dart';
import 'listing_screen.dart';

/// كل العلامات التجارية: أربع في كل سطر
class BrandsScreen extends StatelessWidget {
  const BrandsScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(tr('العلامات التجارية'))),
    body: AsyncLoader<List<Brand>>(
      load: () async => toList((await Api.instance.get('brands'))['brands']).map(Brand.fromJson).toList(),
      builder: (context, brands, reload) => RefreshIndicator(
        onRefresh: reload,
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 14),
          children: [
            FourGrid(
              aspect: 0.7,
              children: [
                for (final b in brands)
                  BrandGridTile(
                    brand: b,
                    showCount: true,
                    onTap: () => openListing(context, ListingKind.brand, b.slug),
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
