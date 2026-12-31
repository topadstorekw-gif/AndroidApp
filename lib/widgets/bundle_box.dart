import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/cart.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../core/touch_feel.dart';
import '../screens/product_screen.dart';
import 'card_designs.dart';
import 'common.dart';
import 'fly_to_cart.dart';
import 'product_week_hero.dart';

const _ink = Color(0xFF131921);
const _yellow = Color(0xFFFFD814);

/// كمالية في «كمّل جهازك» وسعرها الخاص (null = السعر العادي)
class BundleItem {
  BundleItem(this.product, this.special, [this.mainId = 0]);

  factory BundleItem.fromJson(Map<String, dynamic> j, [int mainId = 0]) {
    final p = Product.fromJson(j);
    final s = toDN(j['special']);
    return BundleItem(p, s != null && s > 0 && s < p.price ? s : null, mainId);
  }

  final Product product;
  final double? special;

  /// الجهاز المطلوب في السلة ليُحسب السعر الخاص (0 = بدون شرط)
  final int mainId;

  double get price => special ?? product.price;
}

/// قسم «كمّل جهازك» في الرئيسية (sections[].type = bundle): الجهاز فوق وكمالياته تحته، زر «+» لكل كمالية وزر يضيفها كلها.
/// تُضاف للسلة بالسعر العادي دائماً، والخادم يحسب السعر الخاص خصماً في السلة (cart/discount ← «كمّل جهازك»).
class BundleBox extends StatelessWidget {
  const BundleBox({super.key, required this.section});

  final Map<String, dynamic> section;

  @override
  Widget build(BuildContext context) {
    final main = Product.fromJson(toMap(section['main']));
    final withMain = section['require_main'] == true;
    final items = [for (final j in toList(section['items'])) BundleItem.fromJson(j, withMain ? main.id : 0)]
        .where((i) => i.product.canBuy)
        .toList();
    if (main.id == 0 || items.isEmpty) return const SizedBox.shrink();
    final title = toS(section['title']).trim().isEmpty ? tr('كمّل جهازك') : toS(section['title']).trim();
    final subtitle = toS(section['subtitle']).trim();
    final n = items.length;
    final foot = _Footer(main: main, items: items, withMain: withMain);

    return LayoutBuilder(
      builder: (context, c) {
        // الآيباد بالطول مع كماليات كثيرة: الجهاز فوق والكماليات عمودين تحته (جنب الجهاز يضيق الاسم)
        final two = c.maxWidth >= 700 && c.maxWidth < 1000 && n > 4;
        final wide = c.maxWidth >= 700 && !two;
        // الشاشة الكبيرة: كمالية أو ثنتان لا تتمدد على كل العرض
        final max = n == 1 ? 760.0 : (n == 2 ? 960.0 : 1400.0);
        final side = math.max(12.0, (c.maxWidth - max) / 2);
        final box = c.maxWidth - side * 2;
        return Container(
          margin: EdgeInsets.fromLTRB(side, 18, side, 0),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF232F3E), _ink],
            ),
            borderRadius: BorderRadius.circular(28),
          ),
          foregroundDecoration: AppColors.dark
              ? BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: AppColors.border),
                )
              : null,
          child: wide
              ? _wide(context, box, main, title, subtitle, items, foot)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    CalmTap(
                      child: _Header(main: main, title: title, subtitle: subtitle),
                    ),
                    if (two)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: _grid(items, 2, (i) => CalmTap(child: _Item(i))),
                      )
                    else
                      Container(
                        margin: const EdgeInsets.symmetric(horizontal: 12),
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(20)),
                        child: _list(items),
                      ),
                    Padding(padding: const EdgeInsets.all(12), child: foot),
                  ],
                ),
        );
      },
    );
  }

  Widget _list(List<BundleItem> items) => Column(
    children: [
      for (final (i, it) in items.indexed) ...[
        if (i > 0)
          Divider(
            height: 1,
            indent: 10,
            endIndent: 10,
            color: AppColors.dark ? AppColors.border : const Color(0xFFEDEFF1),
          ),
        CalmTap(child: _Item(it)),
      ],
    ],
  );

  /// كل كمالية في بطاقة، [cols] في الصف
  Widget _grid(List<BundleItem> items, int cols, Widget Function(BundleItem) tile) {
    const gap = 10.0;
    final n = items.length;
    return Column(
      children: [
        for (var r = 0; r < n; r += cols) ...[
          if (r > 0) const SizedBox(height: gap),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = r; i < r + cols; i++) ...[
                  if (i > r) const SizedBox(width: gap),
                  Expanded(
                    child: i >= n
                        ? const SizedBox.shrink()
                        : DecoratedBox(
                            decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(20)),
                            child: ClipRRect(borderRadius: BorderRadius.circular(20), child: tile(items[i])),
                          ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  /// الآيباد والأفقي: الجهاز وعنوانه في جهة، والكماليات في الجهة الثانية (قائمة أو 2-3 أعمدة) والزر تحتها
  Widget _wide(
    BuildContext context,
    double box,
    Product main,
    String title,
    String subtitle,
    List<BundleItem> items,
    Widget foot,
  ) {
    final n = items.length;
    final head = (box * 0.32).clamp(230.0, 380.0);
    final inner = box - head - 14;
    final cards = n == 1 || (inner >= 560 && n <= 3); // قليلة والمساحة واسعة: بطاقات جنب بعض
    final cols = cards
        ? n
        : n <= 4 && inner < 700
        ? 1
        : math.min(n, inner >= 780 && n != 4 ? 3 : 2);
    final sc = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.5);
    final minH = 236.0 * sc;
    Widget panel;
    if (cols == 1 && !cards) {
      panel = Container(
        constraints: BoxConstraints(minHeight: minH),
        padding: const EdgeInsets.symmetric(vertical: 4),
        clipBehavior: Clip.antiAlias,
        alignment: AlignmentDirectional.center,
        decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(20)),
        child: _list(items),
      );
    } else {
      panel = _grid(items, cols, (i) => CalmTap(child: cards ? _ItemCard(i, minHeight: minH) : _Item(i)));
    }
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: minH + 88),
      child: Stack(
        children: [
          PositionedDirectional(
            start: 0,
            top: 0,
            bottom: 0,
            width: head,
            child: CalmTap(
              child: _Header(main: main, title: title, subtitle: subtitle, tall: true),
            ),
          ),
          Padding(
            padding: EdgeInsetsDirectional.fromSTEB(head, 14, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [panel, const SizedBox(height: 12), foot],
            ),
          ),
        ],
      ),
    );
  }
}

/// العنوان وصورة الجهاز (يفتح الجهاز). [tall]: الشاشة العريضة، الصورة تحت العنوان
class _Header extends StatelessWidget {
  const _Header({required this.main, required this.title, required this.subtitle, this.tall = false});

  final Product main;
  final String title;
  final String subtitle;
  final bool tall;

  @override
  Widget build(BuildContext context) {
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: Colors.white, fontSize: tall ? 25 : 22, fontWeight: FontWeight.w700, height: 1.35),
        ),
        if (subtitle.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: const Color(0xFFC3CAD3), fontSize: tall ? 14.5 : 13, height: 1.5),
          ),
        ],
      ],
    );
    // الصورة بخلفية بيضاء تظهر بطاقة بزوايا ناعمة، والشفافة كما هي
    final image = Stack(
      children: [
        ClipRRect(borderRadius: BorderRadius.circular(16), child: NetImage(main.image)),
        PositionedDirectional(top: 7, start: 7, child: NewBadge.of(main)),
      ],
    );
    return Semantics(
      button: true,
      label: main.name,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => preloadProduct(context, main),
        onTap: () => openProduct(context, main.slug, preview: main),
        child: tall
            ? Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    text,
                    const SizedBox(height: 12),
                    Expanded(
                      child: Center(
                        child: ConstrainedBox(constraints: const BoxConstraints(maxHeight: 340), child: image),
                      ),
                    ),
                  ],
                ),
              )
            : Stack(
                children: [
                  // الصورة تنزل خلف لوح الكماليات مثل التصميم
                  PositionedDirectional(
                    end: 12,
                    top: 10,
                    width: 142,
                    height: 160,
                    child: Align(alignment: Alignment.topCenter, child: image),
                  ),
                  Container(
                    width: double.infinity,
                    constraints: const BoxConstraints(minHeight: 112),
                    padding: const EdgeInsetsDirectional.fromSTEB(18, 16, 160, 14),
                    child: text,
                  ),
                ],
              ),
      ),
    );
  }
}

/// السعر: الخاص كبير والعادي مشطوب بجانبه، وإلا العادي (والقديم مشطوب إن وُجد)
class _Price extends StatelessWidget {
  const _Price(this.item);

  final BundleItem item;

  @override
  Widget build(BuildContext context) {
    final p = item.product;
    final was = item.special != null ? p.price : (p.onSale ? p.old : null);
    if (was == null) {
      return Text(
        kwd(p.price),
        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, height: 1.45, color: AppColors.muted),
      );
    }
    return Wrap(
      spacing: 7,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        BigPrice(item.price, size: 21, color: AppColors.sale),
        Text(
          was.toStringAsFixed(3),
          style: TextStyle(
            fontSize: 12.5,
            height: 1.4,
            color: AppColors.muted,
            decoration: TextDecoration.lineThrough,
            decorationColor: AppColors.muted,
          ),
        ),
      ],
    );
  }
}

class _Name extends StatelessWidget {
  const _Name(this.product);

  final Product product;

  @override
  Widget build(BuildContext context) => Text(
    shortName(product.name),
    maxLines: 3,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, height: 1.4, color: AppColors.text),
  );
}

/// الصورة على أبيض حتى في الليلي
Widget _pic(Product p, {double? size, double pad = 3}) => Container(
  width: size,
  height: size,
  padding: EdgeInsets.all(pad),
  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
  child: NetImage(p.image, decode: NetImage.card),
);

/// كمالية في صف: الصورة، الاسم والسعر، وزر «+»
class _Item extends StatelessWidget {
  const _Item(this.item);

  final BundleItem item;

  @override
  Widget build(BuildContext context) {
    final p = item.product;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => openProduct(context, p.slug, preview: p),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(10, 8, 6, 8),
          child: Row(
            children: [
              Stack(
                children: [
                  _pic(p, size: 62),
                  PositionedDirectional(top: 3, start: 3, child: NewBadge.of(p, tight: true)),
                ],
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [_Name(p), const SizedBox(height: 2), _Price(item)],
                ),
              ),
              const SizedBox(width: 6),
              _Plus(item),
            ],
          ),
        ),
      ),
    );
  }
}

/// كمالية في بطاقة (الشاشة العريضة مع كماليات قليلة): الصورة فوق
class _ItemCard extends StatelessWidget {
  const _ItemCard(this.item, {required this.minHeight});

  final BundleItem item;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    final p = item.product;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => openProduct(context, p.slug, preview: p),
        child: Container(
          constraints: BoxConstraints(minHeight: minHeight),
          padding: const EdgeInsetsDirectional.fromSTEB(12, 12, 8, 8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    height: 128,
                    width: double.infinity,
                    child: Stack(
                      children: [
                        Positioned.fill(child: _pic(p, pad: 6)),
                        PositionedDirectional(top: 7, start: 7, child: NewBadge.of(p)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  _Name(p),
                ],
              ),
              Row(
                children: [
                  Expanded(child: _Price(item)),
                  _Plus(item),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// زر «+» الأصفر الدائري (مساحة لمس 48)
class _Plus extends StatelessWidget {
  const _Plus(this.item);

  final BundleItem item;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '${tr('أضف للسلة')}: ${item.product.name}',
    child: InkResponse(
      radius: 26,
      onTap: () {
        // النافذة تعرض ما سيدفعه: السعر الخاص، إلا إذا مشروط بجهاز ليس في السلة
        final special = item.mainId == 0 || context.read<Cart>().qtyOf(item.mainId) > 0;
        addFromCard(context, item.product, price: special ? item.price : null);
      },
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Container(
          width: 40,
          height: 40,
          decoration: const BoxDecoration(color: _yellow, shape: BoxShape.circle),
          child: const Icon(Icons.add_rounded, color: _ink),
        ),
      ),
    ),
  );
}

/// زر إضافة الكل (ومعه الجهاز إذا السعر الخاص مشروط بشرائه)
class _Footer extends StatelessWidget {
  const _Footer({required this.main, required this.items, required this.withMain});

  final Product main;
  final List<BundleItem> items;
  final bool withMain;

  /// [withMain]: الزر يضيف الجهاز أيضاً (مشروط وليس في السلة بعد)
  String _label(bool withMain) {
    final total = items.fold(withMain ? main.price : 0.0, (a, i) => a + i.price);
    final text = withMain
        ? tr('أضف الجهاز مع الكماليات')
        : switch (items.length) {
            1 => tr('أضف للسلة'),
            2 => tr('أضف الاثنين'),
            3 => tr('أضف الثلاثة'),
            _ => tr('أضف الكل'),
          };
    return '$text · ${kwd(total)}';
  }

  /// كلها بالسعر العادي: اهتزاز واحد وحركة واحدة ورسالة واحدة
  void _addAll(BuildContext context) {
    final cart = context.read<Cart>();
    final all = [if (withMain && cart.qtyOf(main.id) == 0) main, for (final i in items) i.product];
    // منتج له خيارات: نضيف الباقي ونفتح صفحته يختار لونه (مثل الموقع)
    final choices = all.where((p) => p.options);
    if (choices.isNotEmpty) {
      final pick = choices.firstWhere((p) => cart.qtyOf(p.id) == 0, orElse: () => choices.first);
      for (final p in all) {
        if (!p.options && cart.qtyOf(p.id) == 0) cart.add(p, 1);
      }
      openProduct(context, pick.slug, preview: pick);
      return;
    }
    final added = all.where((p) => cart.add(p, 1) > 0).length;
    if (added == 0) {
      toast(context, tr('لا توجد كمية إضافية متوفرة'));
      return;
    }
    HapticFeedback.lightImpact();
    CartFly.fly(context, all.first.image);
    toast(context, added == all.length ? tr('تمت الإضافة إلى السلة بنجاح') : tr('أضفنا المتوفر للسلة'));
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (withMain && items.any((i) => i.special != null))
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 0, 6, 10),
          child: Text(
            tr('السعر الخاص للكماليات عند شراء الجهاز معها'),
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFFFFE066), fontSize: 13, fontWeight: FontWeight.w600, height: 1.4),
          ),
        ),
      Builder(
        builder: (c) => AmazonButton(
          // الجهاز في السلة: الزر للكماليات فقط (لا يضيف جهازاً ثانياً)
          label: _label(withMain && c.select<Cart, bool>((x) => x.qtyOf(main.id) == 0)),
          icon: Icons.add_shopping_cart_rounded,
          height: 50,
          fit: true,
          onTap: () => _addAll(c),
        ),
      ),
    ],
  );
}
