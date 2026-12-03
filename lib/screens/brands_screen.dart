import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/models.dart';
import '../widgets/common.dart';
import 'listing_screen.dart';

class BrandTile extends StatelessWidget {
  const BrandTile({super.key, required this.brand, this.width});
  final Brand brand;
  final double? width;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: const BorderSide(color: Color(0xFFE3E6E6)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openListing(context, ListingKind.brand, brand.slug),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: brand.logo.isEmpty
              ? Center(
                  child: Text(brand.name, style: const TextStyle(fontWeight: FontWeight.w800)),
                )
              : NetImage(brand.logo),
        ),
      ),
    ),
  );
}

class BrandsScreen extends StatelessWidget {
  const BrandsScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('العلامات التجارية')),
    body: AsyncLoader<List<Brand>>(
      load: () async => toList((await Api.instance.get('brands'))['brands']).map(Brand.fromJson).toList(),
      builder: (context, brands, reload) => GridView.builder(
        padding: const EdgeInsets.all(12),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 200,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 0.95,
        ),
        itemCount: brands.length,
        itemBuilder: (_, i) {
          final b = brands[i];
          return Column(
            children: [
              Expanded(child: BrandTile(brand: b)),
              const SizedBox(height: 6),
              Text(
                b.nameAr.isEmpty ? b.name : b.nameAr,
                style: const TextStyle(fontWeight: FontWeight.w700),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text('${b.count} منتج', style: const TextStyle(fontSize: 12, color: Colors.black54)),
            ],
          );
        },
      ),
    ),
  );
}
