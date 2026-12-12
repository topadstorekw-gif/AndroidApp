import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../screens/listing_screen.dart';
import 'common.dart';

/// صف دوائر الأقسام تحت السلايدر في الرئيسية (يُسحب يمين ويسار)
class CategoryCircles extends StatefulWidget {
  const CategoryCircles({super.key});

  @override
  State<CategoryCircles> createState() => _CategoryCirclesState();
}

class _CategoryCirclesState extends State<CategoryCircles> {
  List<Category> _cats = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await Api.instance.get('categories');
      final cats = toList(r['categories']).map(Category.fromJson).where((c) => c.image.isNotEmpty).toList();
      if (mounted) setState(() => _cats = cats);
    } catch (_) {
      // بدون اتصال: لا يظهر الصف
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_cats.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 106,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
        itemCount: _cats.length,
        separatorBuilder: (_, _) => const SizedBox(width: 14),
        itemBuilder: (context, i) {
          final c = _cats[i];
          return InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => openListing(context, ListingKind.category, c.slug, title: c.name),
            child: SizedBox(
              width: 66,
              child: Column(
                children: [
                  Container(
                    width: 62,
                    height: 62,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      // صور الأقسام خلفيتها بيضاء حتى في الوضع الليلي
                      color: Colors.white,
                      border: Border.all(color: AppColors.orange.withValues(alpha: 0.5), width: 2),
                      boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 6, offset: Offset(0, 2))],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: NetImage(c.image, fit: BoxFit.cover),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    c.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 11.5),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
