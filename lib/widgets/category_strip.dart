import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import '../core/links.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../core/touch_feel.dart';
import 'common.dart';

/// «شريط الأقسام» (1.0.24): كل أقسام البلوك في صف واحد يُسحب يمين ويسار، بعنوان واحد (head، والفارغ = بدون عنوان).
/// نفس الموقع (matjari home.js stripHtml و css ‏.cst-*): أي تغيير في الشكل يكون في الاثنين.
/// strip = مربعات ناعمة، strip-photo = صور كبيرة والاسم في شريط فوقها، strip-color = بطاقات ملوّنة والصورة طالعة من فوقها.
class CategoryStrip extends StatelessWidget {
  const CategoryStrip({super.key, required this.style, required this.cards, this.head = '', this.grid = false});

  static const styles = {'strip', 'strip-photo', 'strip-color'};

  final String style;
  final List<Map<String, dynamic>> cards;
  final String head;

  /// ثابت (view = grid): شبكة 3 في السطر على الجوال، و6 على الآيباد (4 للصور الكبيرة)
  final bool grid;

  static const _pad = 12.0;
  static const _tints = [Color(0xFFE6F0FB), Color(0xFFFDEEDA), Color(0xFFE4F4EA), Color(0xFFEFE9FB)];
  static const _tintsNight = [Color(0xFF1D2E42), Color(0xFF3B2C18), Color(0xFF1B3526), Color(0xFF2D2647)];

  /// مربع الصورة: رمادي فاتح حتى في الليلي، وبياض الصورة يذوب فيه
  static Color get _tile => AppColors.dark ? const Color(0xFFD5D9DE) : const Color(0xFFF1F3F4);

  @override
  Widget build(BuildContext context) {
    final items = [for (final c in cards) ...toList(c['items'])];
    if (items.isEmpty) return const SizedBox.shrink();
    return Container(
      color: AppColors.card,
      margin: const EdgeInsets.only(top: 14),
      padding: EdgeInsets.only(top: head.isEmpty ? 14 : 0, bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (head.isNotEmpty) ...[SectionHeader(title: tr(head)), const SizedBox(height: 6)],
          LayoutBuilder(builder: (context, c) => _row(context, items, c.maxWidth)),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, List<Map<String, dynamic>> items, double full) {
    final big = full >= 600;
    final gap = big ? 14.0 : 10.0;
    final inner = full - _pad * 2;
    final cols = style == 'strip-photo' ? (full >= 1100 ? 6 : (big ? 4 : 3)) : (full >= 1100 ? 8 : (big ? 6 : 3));
    // الجوال: يظهر طرف البطاقة التالية دائماً، فيعرف العميل أن الصف يُسحب
    final w = switch (style) {
      _ when grid => (inner - gap * (cols - 1)) / cols,
      'strip-photo' => big ? 178.0 : 138.0,
      'strip-color' => big ? 148.0 : math.max(100.0, (inner - gap * 2) / 3.35),
      _ => big ? 118.0 : math.max(76.0, (inner - gap * 3) / 4.4),
    };
    final text = DefaultTextStyle.of(context).style.merge(
      TextStyle(
        fontSize: switch (style) {
          'strip-photo' => big ? 15 : 13.5,
          'strip-color' => big ? 15 : 13.5,
          _ => big ? 14.5 : 12.5,
        },
        height: 1.35,
        fontWeight: FontWeight.w600,
        color: AppColors.text,
      ),
    );
    // ارتفاع الصف من أطول اسم (سطر أو سطرين)، حتى لا يبقى فراغ تحت الأسماء القصيرة ولا ينقص الخط المكبّر
    final textW = w - (style == 'strip-photo' ? 30 : (style == 'strip-color' ? 12 : 0));
    var nameH = 0.0;
    for (final it in items) {
      final p = TextPainter(
        text: TextSpan(text: toS(it['name']), style: text),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 2,
      )..layout(maxWidth: textW);
      nameH = math.max(nameH, p.height);
      p.dispose();
    }
    nameH = nameH.ceilToDouble();
    final pic = style == 'strip-color' ? math.min(big || grid ? 108.0 : 84.0, w - 16) : w;
    final h = switch (style) {
      'strip-photo' => math.max(grid ? w * 172 / 138 : (big ? 214.0 : 172.0), w * 0.72 + nameH + 26),
      'strip-color' => pic + 8 + nameH + 11,
      _ => pic + 7 + nameH,
    };
    Widget card(BuildContext context, int i) => SizedBox(
      width: w,
      height: h,
      child: CalmTap(
        child: Semantics(
          button: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => openLink(context, toS(items[i]['link'])),
            child: switch (style) {
              'strip-photo' => _photo(items[i], text, big),
              'strip-color' => _color(items[i], i, text, pic, nameH, big),
              _ => _soft(items[i], text, pic, nameH, big),
            },
          ),
        ),
      ),
    );
    if (grid) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: _pad),
        child: Wrap(
          spacing: gap - 0.01, // حتى لا ينزل آخر عمود لسطر جديد من كسور القسمة
          runSpacing: 12,
          children: [for (var i = 0; i < items.length; i++) card(context, i)],
        ),
      );
    }
    return SizedBox(
      height: h,
      child: ListView.separated(
        key: ValueKey('$style-$w'), // تغيّر العرض = مكان البطاقات من جديد
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: _pad),
        // سحب حر مع الإصبع: البطاقات صغيرة، والوقوف عند كل بطاقة (CardSnapPhysics) كان يعلّق السحب
        physics: const BouncingScrollPhysics(),
        itemCount: items.length,
        separatorBuilder: (_, _) => SizedBox(width: gap),
        itemBuilder: card,
      ),
    );
  }

  Widget _name(Map<String, dynamic> it, TextStyle text) =>
      Text(toS(it['name']), maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: text);

  /// الصورة وبياضها ممزوج بلون مربعها (اللون على بكسلات الصورة نفسها — لا ColorFiltered)، وبدون صورة: أول حرف من الاسم
  Widget _pic(Map<String, dynamic> it, Color bg) {
    final img = toS(it['thumb']).isNotEmpty ? toS(it['thumb']) : toS(it['image']);
    final name = toS(it['name']).trim();
    if (img.isEmpty) {
      return Center(
        child: Text(
          name.isEmpty ? '' : name.characters.first,
          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: Color(0xFF5B6470)),
        ),
      );
    }
    return NetImage(img, decode: NetImage.logo, color: bg, colorBlendMode: BlendMode.modulate);
  }

  Widget _soft(Map<String, dynamic> it, TextStyle text, double pic, double nameH, bool big) => Column(
    children: [
      Container(
        width: pic,
        height: pic,
        padding: EdgeInsets.all(big ? 13 : 9),
        decoration: BoxDecoration(color: _tile, borderRadius: BorderRadius.circular(big ? 26 : 20)),
        child: _pic(it, _tile),
      ),
      const SizedBox(height: 7),
      SizedBox(height: nameH, child: _name(it, text)),
    ],
  );

  Widget _photo(Map<String, dynamic> it, TextStyle text, bool big) => DecoratedBox(
    decoration: BoxDecoration(color: _tile, borderRadius: BorderRadius.circular(18)),
    child: Padding(
      padding: const EdgeInsets.all(7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Padding(padding: const EdgeInsets.fromLTRB(5, 5, 5, 7), child: _pic(it, _tile)),
          ),
          Container(
            constraints: const BoxConstraints(minHeight: 38),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.dark ? const Color(0xFF1B2026) : Colors.white,
              borderRadius: BorderRadius.circular(13),
            ),
            child: _name(it, text),
          ),
        ],
      ),
    ),
  );

  Widget _color(Map<String, dynamic> it, int i, TextStyle text, double pic, double nameH, bool big) {
    final c = (AppColors.dark ? _tintsNight : _tints)[i % 4];
    final box = AppColors.dark ? _tile : Colors.white;
    return Stack(
      children: [
        Positioned.fill(
          top: 26,
          child: DecoratedBox(
            decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(18)),
          ),
        ),
        Align(
          alignment: Alignment.topCenter,
          child: Column(
            children: [
              Container(
                width: pic,
                height: pic,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: box,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: c),
                ),
                child: _pic(it, box),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: SizedBox(height: nameH, child: _name(it, text)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
