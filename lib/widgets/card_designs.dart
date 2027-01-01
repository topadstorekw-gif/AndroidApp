import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/api.dart';
import '../core/cart.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../core/touch_feel.dart';
import '../screens/product_screen.dart';
import 'cart_popup.dart';
import 'card_colors.dart';
import 'common.dart';
import 'favorite_button.dart';
import 'fly_to_cart.dart';
import 'photo_flight.dart';
import 'product_styles.dart' show PsPhoto;
import 'trimmed_photo.dart';

/// أشكال بطاقة المنتج: 0 = الأساسي (ProductCard)، و1–12 تصاميم أخرى.
/// الشكل يختاره المالك من لوحة التحكم ← التطبيق (settings/public.app.card_style) ويتغير بدون تحديث التطبيق،
/// ويُحفظ في الجهاز حتى يظهر نفس الشكل من أول فتح.
class CardDesigns {
  CardDesigns._();

  static final style = ValueNotifier<int>(0);
  static const _key = 'card_style_v1';

  static Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      style.value = (prefs.getInt(_key) ?? 0).clamp(0, 12);
    } catch (_) {}
  }

  static void set(int v) {
    v = v.clamp(0, 12);
    if (v == style.value) return;
    style.value = v;
    SharedPreferences.getInstance().then((p) => p.setInt(_key, v)).catchError((_) => false);
  }

  /// عبارة «آخر قطعة / آخر N قطع» حسب إعداد المتجر (الإعدادات ← low_stock و low_stock_max):
  /// 0 = موقفة، وغير ذلك = تظهر عندما تكون الكمية هذا الرقم أو أقل. تُحفظ في الجهاز حتى تُحترم من أول فتح.
  static final lowStock = ValueNotifier<int>(0);
  static const _lowKey = 'low_stock_v1';

  static Future<void> loadLowStock() async {
    try {
      lowStock.value = ((await SharedPreferences.getInstance()).getInt(_lowKey) ?? 0).clamp(0, 20);
    } catch (_) {}
  }

  static void setLowStock(bool on, int max) {
    final v = on ? max.clamp(1, 20) : 0;
    if (v == lowStock.value) return;
    lowStock.value = v;
    SharedPreferences.getInstance().then((p) => p.setInt(_lowKey, v)).catchError((_) => false);
  }

  /// علامة «جديد»: أرقام آخر 15 منتجاً أُضيف للمتجر (settings/public.new_products، نفسها في الموقع).
  /// null = متجر أقدم لا يرسلها، فتظهر لمدة 14 يوماً من إضافة المنتج. تُحفظ في الجهاز حتى تظهر من أول فتح.
  static final newest = ValueNotifier<Set<int>?>(null);
  static const _newKey = 'new_products_v1';

  /// علامة «الأكثر مبيعاً»: أكثر 10 منتجات بيعاً آخر 6 أشهر (settings/public.best_products، نفسها في الموقع)
  static final best = ValueNotifier<Set<int>>(const {});
  static const _bestKey = 'best_products_v1';

  static Future<void> loadBadges() async {
    try {
      final p = await SharedPreferences.getInstance();
      final n = p.getStringList(_newKey), b = p.getStringList(_bestKey);
      if (n != null) newest.value = n.map(int.parse).toSet();
      if (b != null) best.value = b.map(int.parse).toSet();
    } catch (_) {}
  }

  static void setNewest(Object? ids) => _setIds(ids, newest, _newKey);
  static void setBest(Object? ids) => _setIds(ids, best, _bestKey);

  static void _setIds(Object? ids, ValueNotifier<Set<int>?> to, String key) {
    if (ids is! List) return;
    final v = ids.map(toI).toSet();
    if (setEquals(to.value, v)) return;
    to.value = v;
    SharedPreferences.getInstance()
        .then((p) => p.setStringList(key, [for (final i in v) '$i']))
        .catchError((_) => false);
  }

  /// تقليب صور المنتج داخل البطاقة بالسحب (لوحة التحكم ← التطبيق: تحكم وإحصاءات، settings/public.app.card_gallery).
  static final gallery = ValueNotifier<bool>(true);
  static const _galKey = 'card_gallery_v1';

  static Future<void> loadGallery() async {
    try {
      gallery.value = (await SharedPreferences.getInstance()).getBool(_galKey) ?? true;
    } catch (_) {}
  }

  static void setGallery(bool on) {
    if (on == gallery.value) return;
    gallery.value = on;
    SharedPreferences.getInstance().then((p) => p.setBool(_galKey, on)).catchError((_) => false);
  }

  static Widget build(BuildContext context, Product p, int v) => switch (v) {
    1 => _D1(p),
    2 => _D2(p),
    3 => _D3(p),
    4 => _D4(p),
    5 => _D5(p),
    6 => _D6(p),
    7 => _D7(p),
    8 => _D8(p),
    9 => _D9(p),
    10 => _D10(p),
    11 => _D11(p),
    _ => _D12(p),
  };
}

/// رقم مميز لكل بطاقة (لحركة الصورة Hero بين البطاقة وصفحة المنتج — يجب ألا يتكرر في نفس الصفحة)
class CardScope extends InheritedWidget {
  /// [CalmTap]: كل بطاقة منتج لا تنفتح من سحبة قصيرة
  CardScope({super.key, required this.tag, required Widget child}) : super(child: CalmTap(child: child));
  final Object tag;

  static Object? tagOf(BuildContext c) => c.getInheritedWidgetOfExactType<CardScope>()?.tag;

  @override
  bool updateShouldNotify(CardScope old) => old.tag != tag;
}

/// الإضافة للسلة من البطاقة: اهتزاز خفيف، المنتج يطير للسلة، ونافذة «تمت الإضافة»
/// [price]: السعر الظاهر في النافذة إذا كان غير سعر المنتج (سعر «كمّل جهازك» الخاص — السلة تأخذ السعر العادي والخادم يخصم الفرق)
/// منتج له خيارات: تفتح صفحته حتى يختار اللون (مثل الموقع)
void addFromCard(BuildContext c, Product p, {double? price}) {
  if (p.options) {
    openProduct(c, p.slug, preview: p);
    return;
  }
  final added = c.read<Cart>().add(p, 1);
  if (added > 0) {
    HapticFeedback.lightImpact();
    CartFly.fly(c, p.image);
    CartPopup.show(c, product: p, price: price);
  } else {
    toast(c, tr('لا توجد كمية إضافية متوفرة'));
  }
}

bool _isNew(String created) {
  final d = DateTime.tryParse(created);
  return d != null && DateTime.now().difference(d).inDays < 14;
}

/// علامتا «جديد» (أخضر) و«الأكثر مبيعاً» (برتقالي) أعلى يمين صورة المنتج، في كل البطاقات وداخل صفحة المنتج.
/// المنتج الذي له الاثنتان تظهران فوق بعض. نفس شكلهما في الموقع `.nw-b`
class NewBadge extends StatelessWidget {
  const NewBadge(this.id, {super.key, this.created = '', this.big = false, this.tight = false});
  NewBadge.of(Product p, {super.key, this.tight = false}) : id = p.id, created = p.created, big = false;

  final int id;
  final String created;

  /// داخل صفحة المنتج
  final bool big;

  /// صورة صغيرة لا تتسع لعبارة «الأكثر مبيعاً»: أيقونة النار فقط
  final bool tight;

  static final changes = Listenable.merge([CardDesigns.newest, CardDesigns.best]);
  static bool isNew(int id, String created) => CardDesigns.newest.value?.contains(id) ?? _isNew(created);
  static bool isBest(int id) => CardDesigns.best.value.contains(id);
  static int count(int id, String created) => (isNew(id, created) ? 1 : 0) + (isBest(id) ? 1 : 0);

  static const _gap = 3.0;

  /// ارتفاع العلامة الواحدة مع المسافة تحتها (لا تكبر مع خط الجهاز حتى لا تغطي المفضلة)
  static const height = 16 + _gap;

  Widget _pill(String text, IconData icon, Color bg, {bool iconOnly = false}) => Container(
    padding: iconOnly
        ? const EdgeInsets.symmetric(horizontal: 5, vertical: 2)
        : big
        ? const EdgeInsetsDirectional.fromSTEB(8, 3, 10, 3)
        : const EdgeInsetsDirectional.fromSTEB(5, 2, 7, 2),
    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: big ? 14 : (iconOnly ? 12 : 11), color: Colors.white, semanticLabel: iconOnly ? text : null),
        if (!iconOnly) ...[
          SizedBox(width: big ? 4 : 2),
          Text(
            text,
            textScaler: TextScaler.noScaling,
            maxLines: 1,
            style: TextStyle(color: Colors.white, fontSize: big ? 12.5 : 10, fontWeight: FontWeight.w800, height: 1.2),
          ),
        ],
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: changes,
    builder: (context, _) {
      final n = isNew(id, created), b = isBest(id);
      if (!n && !b) return const SizedBox.shrink();
      return IgnorePointer(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (n) _pill(tr('جديد'), Icons.auto_awesome_rounded, const Color(0xFF067D62)),
            if (n && b) SizedBox(height: big ? 5 : _gap),
            if (b)
              _pill(
                L.en ? 'Best seller' : tr('الأكثر مبيعاً'),
                Icons.local_fire_department_rounded,
                const Color(0xFFD95300),
                iconOnly: tight,
              ),
          ],
        ),
      );
    },
  );
}

/// ما كان مكانه أعلى يمين الصورة (الخصم) ينزل تحت علامتي «جديد» و«الأكثر مبيعاً»
class UnderNew extends StatelessWidget {
  const UnderNew(this.p, {super.key, this.dy = 0, required this.child});
  final Product p;

  /// فرق مكان العلامة عن مكان [child]
  final double dy;
  final Widget child;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: NewBadge.changes,
    child: child,
    builder: (context, child) {
      final n = NewBadge.count(p.id, p.created);
      return n == 0
          ? child!
          : Padding(
              padding: EdgeInsets.only(top: n * NewBadge.height + dy),
              child: child,
            );
    },
  );
}

/// شارة «آخر N قطع» أسفل صورة المنتج
class CardBadge extends StatelessWidget {
  const CardBadge(this.p, {super.key});
  final Product p;

  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder<int>(valueListenable: CardDesigns.lowStock, builder: (context, _, _) => _badge());

  Widget _badge() {
    if (p.isPreorder || !p.inStock) return const SizedBox.shrink();
    final String text;
    final Color bg;
    final IconData icon;
    final low = CardDesigns.lowStock.value;
    if (low > 0 && p.stock <= low && !p.options) {
      text = p.stock == 1 ? tr('آخر قطعة') : tr('آخر {0} قطع', ['${p.stock}']);
      bg = const Color(0xFFE77600);
      icon = Icons.local_fire_department_rounded;
    } else {
      return const SizedBox.shrink();
    }
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(5, 2, 7, 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: Colors.white),
          const SizedBox(width: 2),
          Text(
            text,
            style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800, height: 1.2),
          ),
        ],
      ),
    );
  }
}

/// صورة المنتج في البطاقة: على أبيض (حتى في الليلي)، مع الشارة وحركة Hero لصفحة المنتج
class CardImage extends StatelessWidget {
  const CardImage(
    this.p, {
    super.key,
    this.radius = 12,
    this.pad = 8,
    this.border,
    this.decode = NetImage.card,
    this.badges = true,
  });

  /// العلامات على الصورة: «جديد» فوق و«آخر N قطع» تحت
  final bool badges;

  final Product p;
  final double radius;
  final double pad;
  final Border? border;

  /// حجم الصورة في الذاكرة ([NetImage.full] للبطاقة الكبيرة)
  final int decode;

  @override
  Widget build(BuildContext context) {
    if (p.images.length > 1) {
      // في كل مكان، ومنها الصفوف الأفقية (0.11.61): السحب على الصورة يقلّب الصور، وبعد آخر صورة يكمل تمرير الصف (CardGallery)
      return ValueListenableBuilder<bool>(
        valueListenable: CardDesigns.gallery,
        builder: (context, on, _) => on
            ? Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(radius),
                  border: border,
                ),
                clipBehavior: Clip.antiAlias,
                child: CardGallery(p, pad: pad, decode: decode, badges: badges, key: ValueKey((p.id, p.color))),
              )
            : _single(context),
      );
    }
    return _single(context);
  }

  Widget _single(BuildContext context) {
    final tag = CardScope.tagOf(context);
    Widget img = NetImage(p.image, trim: true, decode: decode);
    if (tag != null) img = _photoHero(tag, p.image, img, decode);
    return Container(
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(radius), border: border),
      clipBehavior: Clip.antiAlias,
      padding: EdgeInsets.all(pad),
      child: Stack(
        fit: StackFit.expand,
        children: [
          img,
          if (badges) ...[
            PositionedDirectional(top: 0, start: 0, child: NewBadge.of(p)),
            PositionedDirectional(bottom: 0, start: 0, child: CardBadge(p)),
          ],
        ],
      ),
    );
  }
}

/// انتقال صورة البطاقة لصفحة المنتج والرجوع: تتحول بالتدريج من «بدون فراغ» (البطاقة) إلى الصورة كاملة (الصفحة) بلا قفزة
Widget _photoHero(Object tag, String path, Widget child, int decode) => Hero(
  tag: tag,
  flightShuttleBuilder: Api.img(path).isEmpty
      ? null
      : (_, animation, _, _, _) =>
            PhotoMelt(animation, child: TrimmedPhoto(photoOf(Api.img(path), decode), toFull: animation)),
  child: child,
);

const _ink = Color(0xFF0F1111);

void _open(BuildContext c, Product p) => openProduct(c, p.slug, preview: p, heroTag: CardScope.tagOf(c));
void _add(BuildContext c, Product p) => addFromCard(c, p);

/// الصورة على أبيض
Widget _pic(Product p, {double radius = 12, double pad = 8, Border? border}) =>
    CardImage(p, radius: radius, pad: pad, border: border);

/// السعر: الرقم كبير والعملة صغيرة
Widget _price(Product p, {double size = 17, Color? color}) {
  final c = color ?? (p.onSale ? AppColors.sale : AppColors.text);
  return FittedBox(
    fit: BoxFit.scaleDown,
    alignment: AlignmentDirectional.centerStart,
    child: Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: p.price.toStringAsFixed(3),
            style: TextStyle(fontSize: size, fontWeight: FontWeight.w800, color: c, height: 1.1),
          ),
          TextSpan(
            text: L.en ? ' KWD' : ' د.ك',
            style: TextStyle(fontSize: size * 0.6, fontWeight: FontWeight.w700, color: c),
          ),
        ],
      ),
    ),
  );
}

Widget _old(Product p, {double size = 11}) => p.onSale
    ? Text(
        kwd(p.old!),
        style: TextStyle(fontSize: size, color: AppColors.muted, decoration: TextDecoration.lineThrough, height: 1.3),
      )
    : const SizedBox.shrink();

Widget _name(Product p, {double size = 12.5, FontWeight w = FontWeight.w600, double h = 34}) => SizedBox(
  height: h,
  child: Text(
    p.name,
    maxLines: 2,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(fontSize: size, fontWeight: w, height: 1.35, color: AppColors.text),
  ),
);

Widget _pill(String t, Color bg, {Color fg = Colors.white, double size = 10.5}) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
  decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
  child: Text(
    t,
    textDirection: t.startsWith('-') ? TextDirection.ltr : null,
    style: TextStyle(color: fg, fontSize: size, fontWeight: FontWeight.w800, height: 1.2),
  ),
);

Color get _line => AppColors.dark ? const Color(0xFF2D3540) : const Color(0xFFE6E8EB);

// ===== 1) الأنيق الناعم: ظل ناعم، زوايا 18، زر سلة دائري أصفر متدرّج =====
class _D1 extends StatelessWidget {
  const _D1(this.p);
  final Product p;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: AppColors.dark ? _line : const Color(0xFFEEF0F2)),
      boxShadow: const [BoxShadow(color: Color(0x12000000), blurRadius: 16, offset: Offset(0, 6))],
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => _open(context, p),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(child: _pic(p, radius: 14, pad: 10)),
                  if (p.onSale)
                    PositionedDirectional(
                      top: 6,
                      start: 6,
                      child: UnderNew(p, dy: 4, child: _pill('-${p.discountPercent}%', const Color(0xFFE11D48))),
                    ),
                  PositionedDirectional(top: 2, end: 2, child: FavoriteButton(product: p, size: 30)),
                ],
              ),
            ),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 3), child: CardColors(p)),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 3), child: _name(p, size: 13)),
            const SizedBox(height: 4),
            Row(
              children: [
                const SizedBox(width: 3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _price(p, size: 17, color: AppColors.text),
                      _old(p),
                    ],
                  ),
                ),
                if (p.canBuy)
                  GestureDetector(
                    onTap: () => _add(context, p),
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(colors: [Color(0xFFFFE066), Color(0xFFFFC107)]),
                        boxShadow: [BoxShadow(color: Color(0x40FFB300), blurRadius: 10, offset: Offset(0, 4))],
                      ),
                      child: const Icon(Icons.add_shopping_cart_rounded, size: 19, color: _ink),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

// ===== 2) الكلاسيكي: إطار رمادي، زر «أضف للسلة» أصفر بعرض البطاقة =====
class _D2 extends StatelessWidget {
  const _D2(this.p);
  final Product p;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: AppColors.dark ? _line : const Color(0xFFDDE1E4)),
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => _open(context, p),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                children: [
                  // بلاطة رمادية مثل باقي الأشكال: طبقة شفافة فوق الأبيض (PsPhoto)
                  Positioned.fill(
                    child: Container(
                      foregroundDecoration: BoxDecoration(color: PsPhoto.tile, borderRadius: BorderRadius.circular(8)),
                      child: _pic(p, radius: 8, pad: 5),
                    ),
                  ),
                  PositionedDirectional(top: 4, end: 4, child: FavoriteButton(product: p, size: 28)),
                ],
              ),
            ),
            CardColors(p, gap: 7),
            _name(p, size: 13, h: 36), // حجم الاسم مثل باقي الأشكال (PsName)
            // السعر بمنتصف المسافة بين الاسم والزر، بخصم أو بدونه؛ وارتفاعه ثابت حتى تتساوى صور الصف
            SizedBox(
              height: 40,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        _price(p, size: 16),
                        if (p.onSale) ...[
                          const SizedBox(width: 6),
                          Text(
                            tr('خصم {0}%', ['${p.discountPercent}']),
                            style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: AppColors.sale),
                          ),
                        ],
                      ],
                    ),
                    _old(p, size: 10.5),
                  ],
                ),
              ),
            ),
            if (p.canBuy)
              SizedBox(
                height: 32,
                child: Material(
                  color: const Color(0xFFFFD814),
                  shape: const StadiumBorder(side: BorderSide(color: Color(0xFFF7CA00))),
                  child: InkWell(
                    customBorder: const StadiumBorder(),
                    onTap: () => _add(context, p),
                    child: Center(
                      child: Text(
                        p.options ? tr('عرض الخيارات') : tr('أضف للسلة'),
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: _ink),
                      ),
                    ),
                  ),
                ),
              )
            else
              const SizedBox(height: 32),
          ],
        ),
      ),
    ),
  );
}

// ===== 3) الفاخر: السعر بكبسولة داكنة فوق الصورة، زر سلة أسود =====
class _D3 extends StatelessWidget {
  const _D3(this.p);
  final Product p;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: AppColors.dark ? _line : const Color(0xFFECEEF1)),
      boxShadow: const [BoxShadow(color: Color(0x0D000000), blurRadius: 12, offset: Offset(0, 4))],
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: () => _open(context, p),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(child: _pic(p, radius: 16, pad: 10)),
                  if (p.onSale)
                    PositionedDirectional(
                      top: 8,
                      start: 8,
                      child: UnderNew(
                        p,
                        dy: 2,
                        child: _pill(tr('خصم {0}%', ['${p.discountPercent}']), const Color(0xFFFF7A00)),
                      ),
                    ),
                  PositionedDirectional(top: 4, end: 4, child: FavoriteButton(product: p, size: 30)),
                  PositionedDirectional(
                    bottom: 8,
                    start: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: const Color(0xFF111827),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: _price(p, size: 13.5, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
            CardColors(p, gap: 9),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _name(p, size: 13, w: FontWeight.w700, h: 35),
                      SizedBox(
                        height: 16,
                        child: p.onSale
                            ? _old(p, size: 11)
                            : Text(p.brand, style: TextStyle(fontSize: 11, color: AppColors.muted)),
                      ),
                    ],
                  ),
                ),
                if (p.canBuy) ...[
                  const SizedBox(width: 6),
                  GestureDetector(
                    onTap: () => _add(context, p),
                    child: Container(
                      width: 36,
                      height: 36,
                      margin: const EdgeInsets.only(top: 6),
                      decoration: BoxDecoration(
                        color: AppColors.dark ? const Color(0xFFFFC107) : const Color(0xFF111827),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.shopping_bag_outlined, size: 18, color: AppColors.dark ? _ink : Colors.white),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

// ===== 4) الملصق: دائرة خصم صفراء على الزاوية، سعر برتقالي، زر مربع بإطار أصفر =====
class _D4 extends StatelessWidget {
  const _D4(this.p);
  final Product p;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.dark ? _line : const Color(0xFFE9ECEF)),
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => _open(context, p),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(child: _pic(p, radius: 12, pad: 10)),
                  if (p.onSale)
                    PositionedDirectional(
                      top: -2,
                      start: -2,
                      child: UnderNew(
                        p,
                        dy: 12,
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: const BoxDecoration(
                            color: Color(0xFFFFC107),
                            shape: BoxShape.circle,
                            boxShadow: [BoxShadow(color: Color(0x33000000), blurRadius: 6, offset: Offset(0, 2))],
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '-${p.discountPercent}%',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: _ink),
                          ),
                        ),
                      ),
                    ),
                  PositionedDirectional(top: 2, end: 2, child: FavoriteButton(product: p, size: 30)),
                ],
              ),
            ),
            CardColors(p),
            _name(p, size: 12.5),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _price(p, size: 17, color: const Color(0xFFE77600)),
                      _old(p),
                    ],
                  ),
                ),
                if (p.canBuy)
                  GestureDetector(
                    onTap: () => _add(context, p),
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFFFC107), width: 2),
                        color: AppColors.dark ? Colors.transparent : const Color(0xFFFFFBEB),
                      ),
                      child: Icon(Icons.add_shopping_cart_rounded, size: 19, color: AppColors.text),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

// ===== 5) البسيط: بدون بطاقة، الصورة بإطار وزر «+» عائم على زاويتها =====
class _D5 extends StatelessWidget {
  const _D5(this.p);
  final Product p;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(16),
    onTap: () => _open(context, p),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(
                child: _pic(
                  p,
                  radius: 18,
                  pad: 12,
                  border: Border.all(color: AppColors.dark ? _line : const Color(0xFFE8EAED)),
                ),
              ),
              if (p.onSale)
                PositionedDirectional(
                  top: 8,
                  start: 8,
                  child: UnderNew(p, dy: 4, child: _pill(tr('خصم {0}%', ['${p.discountPercent}']), AppColors.sale)),
                ),
              PositionedDirectional(top: 4, end: 4, child: FavoriteButton(product: p, size: 30)),
              if (p.canBuy)
                PositionedDirectional(
                  bottom: 8,
                  end: 8,
                  child: GestureDetector(
                    onTap: () => _add(context, p),
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [BoxShadow(color: Color(0x2E000000), blurRadius: 10, offset: Offset(0, 3))],
                      ),
                      child: const Icon(Icons.add_rounded, size: 22, color: _ink),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: CardColors(p)),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: _name(p, size: 13)),
        const SizedBox(height: 2),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(child: _price(p, size: 16.5)),
              const SizedBox(width: 6),
              _old(p, size: 11),
            ],
          ),
        ),
        const SizedBox(height: 4),
      ],
    ),
  );
}

// ===== 6) الزر العريض الداكن: العلامة فوق الاسم، زر «أضف للسلة» داكن بأيقونة صفراء =====
class _D6 extends StatelessWidget {
  const _D6(this.p);
  final Product p;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: _line),
      boxShadow: const [BoxShadow(color: Color(0x0A000000), blurRadius: 10, offset: Offset(0, 3))],
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => _open(context, p),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(child: _pic(p, radius: 14, pad: 8)),
                  if (p.onSale)
                    PositionedDirectional(
                      top: 6,
                      start: 6,
                      child: UnderNew(p, dy: 2, child: _pill(tr('خصم {0}%', ['${p.discountPercent}']), AppColors.sale)),
                    ),
                  PositionedDirectional(top: 2, end: 2, child: FavoriteButton(product: p, size: 30)),
                ],
              ),
            ),
            CardColors(p, gap: 6),
            Text(
              p.brand.toUpperCase(),
              maxLines: 1,
              style: TextStyle(fontSize: 10, letterSpacing: 0.6, fontWeight: FontWeight.w700, color: AppColors.muted),
            ),
            _name(p, size: 12.5, h: 33),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Flexible(child: _price(p, size: 16)),
                const SizedBox(width: 6),
                _old(p, size: 10.5),
              ],
            ),
            const SizedBox(height: 6),
            if (p.canBuy)
              SizedBox(
                height: 34,
                child: Material(
                  color: AppColors.dark ? const Color(0xFFFFC107) : const Color(0xFF131921),
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => _add(context, p),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.shopping_cart_outlined,
                          size: 16,
                          color: AppColors.dark ? _ink : const Color(0xFFFFC107),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          p.options ? tr('عرض الخيارات') : tr('أضف للسلة'),
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.dark ? _ink : Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else
              const SizedBox(height: 34),
          ],
        ),
      ),
    ),
  );
}

/// زر سلة دائري
Widget _cartCircle(
  BuildContext c,
  Product p, {
  double size = 34,
  Color? bg,
  Color? fg,
  Gradient? gradient,
  bool shadow = true,
}) => GestureDetector(
  onTap: () => _add(c, p),
  child: Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: bg,
      gradient: gradient,
      boxShadow: shadow ? const [BoxShadow(color: Color(0x26000000), blurRadius: 8, offset: Offset(0, 3))] : null,
    ),
    child: Icon(Icons.add_shopping_cart_rounded, size: size * 0.5, color: fg ?? _ink),
  ),
);

const _sun = LinearGradient(colors: [Color(0xFFFFE066), Color(0xFFFFC107)]);

// ===== 7) الغامر: صورة كبيرة ولوحة معلومات عائمة فوق أسفلها =====
class _D7 extends StatelessWidget {
  const _D7(this.p);
  final Product p;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.card,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: BorderSide(color: _line),
    ),
    child: InkWell(
      onTap: () => _open(context, p),
      child: Stack(
        children: [
          Positioned(
            top: 6,
            left: 6,
            right: 6,
            bottom: 64 + (p.hasColors ? CardColors.height - 7 : 0), // اللوحة أطول بصف الألوان
            child: _pic(p, radius: 16, pad: 10),
          ),
          if (p.onSale)
            PositionedDirectional(
              top: 12,
              start: 12,
              child: UnderNew(p, dy: 4, child: _pill('-${p.discountPercent}%', const Color(0xFFFF6A00))),
            ),
          PositionedDirectional(top: 8, end: 8, child: FavoriteButton(product: p, size: 30)),
          Positioned(
            left: 6,
            right: 6,
            bottom: 6,
            child: Container(
              padding: const EdgeInsets.fromLTRB(9, 0, 9, 7),
              decoration: BoxDecoration(
                color: AppColors.card,
                borderRadius: BorderRadius.circular(16),
                boxShadow: const [BoxShadow(color: Color(0x1F000000), blurRadius: 14, offset: Offset(0, -2))],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  CardColors(p, gap: 7),
                  _name(p, size: 12.5, w: FontWeight.w700, h: 33),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _price(p, size: 16, color: AppColors.text),
                            _old(p, size: 10),
                          ],
                        ),
                      ),
                      if (p.canBuy)
                        _cartCircle(context, p, size: 32, bg: const Color(0xFF131921), fg: const Color(0xFFFFC107)),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

// ===== 8) الإطار المتدرّج: إطار ذهبي برتقالي، كل شيء بالوسط، زر كبسولة متدرّج =====
class _D8 extends StatelessWidget {
  const _D8(this.p);
  final Product p;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(1.6),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(18),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFFFD54F), Color(0xFFFF8A00)],
      ),
    ),
    child: Material(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(16.4),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _open(context, p),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            children: [
              Expanded(
                child: Stack(
                  children: [
                    Positioned.fill(child: _pic(p, radius: 12, pad: 8)),
                    if (p.onSale)
                      PositionedDirectional(
                        top: 0,
                        start: 0,
                        child: UnderNew(
                          p,
                          dy: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(colors: [Color(0xFFFF8A00), Color(0xFFFF5722)]),
                              borderRadius: BorderRadiusDirectional.only(
                                topStart: Radius.circular(12),
                                bottomEnd: Radius.circular(12),
                              ),
                            ),
                            child: Text(
                              '-${p.discountPercent}%',
                              style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                      ),
                    PositionedDirectional(top: 0, end: 0, child: FavoriteButton(product: p, size: 28)),
                  ],
                ),
              ),
              CardColors(p, gap: 6),
              SizedBox(
                height: 32,
                child: Text(
                  p.name,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, height: 1.35, color: AppColors.text),
                ),
              ),
              const SizedBox(height: 2),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Flexible(child: _price(p, size: 16, color: AppColors.text)),
                  if (p.onSale) ...[const SizedBox(width: 5), _old(p, size: 10)],
                ],
              ),
              const SizedBox(height: 6),
              if (p.canBuy)
                GestureDetector(
                  onTap: () => _add(context, p),
                  child: Container(
                    height: 30,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(30),
                      gradient: const LinearGradient(colors: [Color(0xFFFFC107), Color(0xFFFF9800)]),
                      boxShadow: const [BoxShadow(color: Color(0x33FF9800), blurRadius: 8, offset: Offset(0, 3))],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.add_rounded, size: 17, color: _ink),
                        const SizedBox(width: 3),
                        Text(
                          p.options ? tr('الخيارات') : tr('أضف'),
                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: _ink),
                        ),
                      ],
                    ),
                  ),
                )
              else
                const SizedBox(height: 30),
            ],
          ),
        ),
      ),
    ),
  );
}

// ===== 9) الملوّن الهادئ: خلفية بلون باستيل لكل منتج والصورة على أبيض =====
const _tints = [Color(0xFFFFF1E6), Color(0xFFE6F6EE), Color(0xFFE9F1FF), Color(0xFFFFF6D6), Color(0xFFFDEBF1)];

class _D9 extends StatelessWidget {
  const _D9(this.p);
  final Product p;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.dark ? AppColors.soft : _tints[p.id % _tints.length],
    borderRadius: BorderRadius.circular(20),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => _open(context, p),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(child: _pic(p, radius: 16, pad: 10)),
                  if (p.onSale)
                    PositionedDirectional(
                      top: 6,
                      start: 6,
                      child: UnderNew(p, dy: 4, child: _pill('-${p.discountPercent}%', _ink)),
                    ),
                  PositionedDirectional(top: 2, end: 2, child: FavoriteButton(product: p, size: 30)),
                ],
              ),
            ),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 3), child: CardColors(p)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: _name(p, size: 12.5, w: FontWeight.w700),
            ),
            const SizedBox(height: 2),
            Row(
              children: [
                const SizedBox(width: 3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _price(p, size: 16.5, color: AppColors.text),
                      _old(p, size: 10),
                    ],
                  ),
                ),
                if (p.canBuy) _cartCircle(context, p, size: 34, bg: AppColors.card, fg: AppColors.text),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

// ===== 10) شريط السعر: شريط أصفر بعرض البطاقة في الأسفل فيه السعر والسلة =====
class _D10 extends StatelessWidget {
  const _D10(this.p);
  final Product p;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.card,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: BorderSide(color: _line),
    ),
    child: InkWell(
      onTap: () => _open(context, p),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: Padding(padding: const EdgeInsets.fromLTRB(8, 8, 8, 0), child: _pic(p, radius: 10, pad: 8)),
                ),
                if (p.onSale)
                  PositionedDirectional(
                    top: 16,
                    start: 0,
                    child: UnderNew(
                      p,
                      dy: 0,
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(8, 4, 10, 4),
                        decoration: const BoxDecoration(
                          color: Color(0xFFE11D48),
                          borderRadius: BorderRadiusDirectional.horizontal(end: Radius.circular(20)),
                        ),
                        child: Text(
                          tr('خصم {0}%', ['${p.discountPercent}']),
                          style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ),
                PositionedDirectional(top: 10, end: 10, child: FavoriteButton(product: p, size: 28)),
              ],
            ),
          ),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: CardColors(p, gap: 6)),
          Padding(padding: const EdgeInsets.fromLTRB(10, 0, 10, 6), child: _name(p, size: 12.5, h: 34)),
          Container(
            height: 44,
            padding: const EdgeInsetsDirectional.only(start: 10, end: 6),
            decoration: BoxDecoration(gradient: p.canBuy ? _sun : null, color: p.canBuy ? null : AppColors.soft),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _price(p, size: 15.5, color: p.canBuy ? _ink : AppColors.text),
                      if (p.onSale)
                        Text(
                          kwd(p.old!),
                          style: TextStyle(
                            fontSize: 9.5,
                            color: p.canBuy ? const Color(0xB30F1111) : AppColors.muted,
                            decoration: TextDecoration.lineThrough,
                            height: 1.2,
                          ),
                        ),
                    ],
                  ),
                ),
                if (p.canBuy) _cartCircle(context, p, size: 32, bg: Colors.white, shadow: false),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

// ===== 11) التذكرة: فاصل منقّط بقصّتين نصف دائرية، شارة «وفّر» خضراء =====
const _ticketInfo = 80.0;

class _TicketPainter extends CustomPainter {
  _TicketPainter(this.fill, this.stroke, this.dash);
  final Color fill, stroke, dash;

  @override
  void paint(Canvas canvas, Size s) {
    final y = s.height - _ticketInfo;
    final card = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(14)));
    final holes = Path()
      ..addOval(Rect.fromCircle(center: Offset(0, y), radius: 8))
      ..addOval(Rect.fromCircle(center: Offset(s.width, y), radius: 8));
    final shape = Path.combine(PathOperation.difference, card, holes);
    canvas.drawShadow(shape, const Color(0x33000000), 3, false);
    canvas.drawPath(shape, Paint()..color = fill);
    canvas.drawPath(
      shape,
      Paint()
        ..color = stroke
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    final d = Paint()
      ..color = dash
      ..strokeWidth = 1.2;
    for (var x = 14.0; x < s.width - 14; x += 8) {
      canvas.drawLine(Offset(x, y), Offset(x + 4, y), d);
    }
  }

  @override
  bool shouldRepaint(_TicketPainter o) => o.fill != fill || o.stroke != stroke || o.dash != dash;
}

class _D11 extends StatelessWidget {
  const _D11(this.p);
  final Product p;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _TicketPainter(AppColors.card, _line, AppColors.dark ? const Color(0xFF3A4450) : const Color(0xFFCDD2D6)),
    child: InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => _open(context, p),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Padding(
              padding: EdgeInsets.fromLTRB(8, 8, 8, p.hasColors ? 2 : 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Stack(
                      children: [
                        Positioned.fill(child: _pic(p, radius: 10, pad: 8)),
                        if (p.onSale)
                          PositionedDirectional(
                            top: 6,
                            start: 6,
                            child: UnderNew(
                              p,
                              dy: 2,
                              child: _pill(
                                tr('وفّر {0}', [kwd(p.old! - p.price)]),
                                AppColors.dark ? const Color(0xFF134E3F) : const Color(0xFFDDF5EA),
                                fg: AppColors.dark ? const Color(0xFF6EE7B7) : const Color(0xFF067D62),
                                size: 10,
                              ),
                            ),
                          ),
                        PositionedDirectional(top: 0, end: 0, child: FavoriteButton(product: p, size: 28)),
                      ],
                    ),
                  ),
                  Padding(padding: const EdgeInsets.symmetric(horizontal: 3), child: CardColors(p, gap: 0)),
                ],
              ),
            ),
          ),
          SizedBox(
            height: _ticketInfo,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(11, 8, 11, 7), // 65 = الاسم 33 + زر السلة 32
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _name(p, size: 12.5, h: 33),
                  const Spacer(),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [_price(p, size: 15.5), if (p.onSale) _old(p, size: 9.5)],
                        ),
                      ),
                      if (p.canBuy)
                        GestureDetector(
                          onTap: () => _add(context, p),
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(9),
                              border: Border.all(color: const Color(0xFFE77600), width: 1.5),
                            ),
                            child: const Icon(Icons.add_shopping_cart_rounded, size: 17, color: Color(0xFFE77600)),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

// ===== 12) الكبسولة العائمة: السعر والسلة في كبسولة بيضاء فوق حافة الصورة =====
class _D12 extends StatelessWidget {
  const _D12(this.p);
  final Product p;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(22),
      boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 18, offset: Offset(0, 8))],
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: () => _open(context, p),
      child: Padding(
        padding: const EdgeInsets.all(7),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    bottom: 17,
                    child: _pic(p, radius: 18, pad: 10, border: Border.all(color: _line)),
                  ),
                  if (p.onSale)
                    PositionedDirectional(
                      top: 7,
                      start: 7,
                      child: UnderNew(
                        p,
                        dy: 3,
                        child: _pill('-${p.discountPercent}%', Colors.white, fg: const Color(0xFFE11D48)),
                      ),
                    ),
                  PositionedDirectional(top: 3, end: 3, child: FavoriteButton(product: p, size: 30)),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Container(
                          padding: const EdgeInsetsDirectional.only(start: 12, end: 4, top: 3, bottom: 3),
                          decoration: BoxDecoration(
                            color: AppColors.card,
                            borderRadius: BorderRadius.circular(30),
                            border: Border.all(color: _line),
                            boxShadow: const [
                              BoxShadow(color: Color(0x22000000), blurRadius: 10, offset: Offset(0, 4)),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _price(p, size: 15),
                              const SizedBox(width: 8),
                              if (p.canBuy) _cartCircle(context, p, size: 28, gradient: _sun, shadow: false),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 3), child: CardColors(p, gap: 7)),
            SizedBox(
              height: 32,
              child: Text(
                p.name,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, height: 1.35, color: AppColors.text),
              ),
            ),
            if (p.onSale) Center(child: _old(p, size: 10)) else const SizedBox(height: 14),
          ],
        ),
      ),
    ),
  );
}

/// تقليب صور المنتج داخل البطاقة (0.11.58، الشكل 1 «نقاط صفراء» الذي اعتمده المالك):
/// السحب يمين/يسار بين صور المنتج، والضغط يفتح المنتج كالعادة؛ نقاط صغيرة على كبسولة بيضاء أسفل الصورة والحالية خط أصفر أطول.
class CardGallery extends StatefulWidget {
  const CardGallery(this.p, {super.key, this.pad = 8, this.decode = NetImage.card, this.badges = true});

  final bool badges;

  final Product p;
  final double pad;
  final int decode;

  @override
  State<CardGallery> createState() => _CardGalleryState();
}

class _CardGalleryState extends State<CardGallery> {
  final _pages = PageController();
  int _i = 0;

  /// السحب انتقل لتمرير الصف الأفقي (وصل لأول/آخر صورة)
  bool _handed = false;

  /// داخل صف أفقي: عند أول/آخر صورة يكمل السحب تمرير الصف، وعند الإفلات يقف الصف على بطاقة (فيزياء الصف نفسه)
  bool _onScroll(ScrollNotification n, ScrollableState row) {
    if (n.depth != 0) return false;
    final pos = row.position;
    if (n is ScrollStartNotification) {
      _handed = false;
    } else if (n is OverscrollNotification && n.dragDetails != null) {
      _handed = true;
      pos.jumpTo((pos.pixels + n.overscroll).clamp(pos.minScrollExtent, pos.maxScrollExtent));
      // الإصبع باقي على الشاشة: الصف يثبت تحته ولا يرجع لبداية بطاقة إلا بعد الإفلات
      if (pos is ScrollPositionWithSingleContext) pos.goIdle();
    } else if (n is ScrollEndNotification && _handed) {
      _handed = false;
      final v = n.dragDetails?.primaryVelocity ?? 0;
      if (pos is ScrollPositionWithSingleContext) {
        final sim = pos.physics.createBallisticSimulation(pos, axisDirectionIsReversed(pos.axisDirection) ? v : -v);
        // true = لمس الصف وهو يتحرك يوقفه فقط ولا يفتح منتجاً (goBallistic هنا يترك البطاقات تستقبل اللمس)
        if (sim != null) pos.beginActivity(BallisticScrollActivity(pos, sim, pos.context.vsync, true));
      }
    }
    return false;
  }

  bool _warm = false;

  /// الصورة التالية تتحمل في الخلفية، فلما يسحب العميل تطلع فوراً (0.11.62)
  void _preloadNext(int i) {
    final g = widget.p.images;
    if (i + 1 < g.length) preloadImage(context, g[i + 1], decode: widget.decode);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_warm) {
      _warm = true;
      _preloadNext(0);
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.p.images;
    final tag = CardScope.tagOf(context);
    final row = Scrollable.maybeOf(context);
    final inRow = row != null && axisDirectionToAxis(row.axisDirection) == Axis.horizontal;
    Widget pages = PageView.builder(
      controller: _pages,
      itemCount: g.length,
      // في الصف الأفقي بلا ارتداد حتى يصل السحب الزائد للصف
      physics: inRow ? const PageScrollPhysics(parent: ClampingScrollPhysics()) : null,
      onPageChanged: (v) {
        setState(() => _i = v);
        _preloadNext(v);
      },
      itemBuilder: (_, k) {
        Widget img = NetImage(g[k], trim: true, decode: widget.decode);
        // طيران الصورة لصفحة المنتج من الصورة الظاهرة فقط
        if (k == _i && tag != null) {
          img = k == 0
              ? _photoHero(tag, g[0], img, widget.decode)
              : Hero(tag: tag, flightShuttleBuilder: PhotoMelt.shuttle, child: img);
        }
        return Padding(padding: EdgeInsets.all(widget.pad), child: img);
      },
    );
    pages = CalmTap.reset(context, child: pages);
    if (inRow) pages = NotificationListener<ScrollNotification>(onNotification: (n) => _onScroll(n, row), child: pages);
    return Stack(
      fit: StackFit.expand,
      children: [
        pages,
        if (widget.badges) ...[
          PositionedDirectional(top: widget.pad, start: widget.pad, child: NewBadge.of(widget.p)),
          PositionedDirectional(bottom: 22, start: widget.pad, child: CardBadge(widget.p)),
        ],
        Positioned(
          left: 0,
          right: 0,
          bottom: 6,
          child: IgnorePointer(
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xE6FFFFFF),
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: const [BoxShadow(color: Color(0x1A000000), blurRadius: 4)],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var k = 0; k < g.length; k++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        width: k == _i ? 14 : 5,
                        height: 5,
                        decoration: BoxDecoration(
                          color: k == _i ? const Color(0xFFFFC107) : const Color(0xFFC4C8C8),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
