import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import '../core/models.dart';
import '../core/theme.dart';
import 'common.dart';

/// أشكال «بطاقات الأقسام» من لوحة التحكم (نفس الموقع: home.js cardsHtml و css ‏.ac.st-*)
/// غير الموجود هنا (classic أو خادم قديم أو شكل جديد) = بطاقة التطبيق العادية في home_slider.dart
const categoryCardStyles = {'soft', 'circles', 'dark', 'pastel', 'feature'};

/// ألوان «باستيل» بالدور حسب مكان البطاقة في الصف: (خلفية، حبر) للنهار ثم لليل
const _tints = [
  (Color(0xFFE8F1FF), Color(0xFF1D4ED8)),
  (Color(0xFFFFF0E3), Color(0xFFC2410C)),
  (Color(0xFFE6F7EF), Color(0xFF047857)),
  (Color(0xFFF1EBFF), Color(0xFF6D28D9)),
];
const _tintsNight = [
  (Color(0xFF1A2A45), Color(0xFF8AB4FF)),
  (Color(0xFF3A2416), Color(0xFFFFA66B)),
  (Color(0xFF133328), Color(0xFF5FD3A5)),
  (Color(0xFF2A2145), Color(0xFFB69CFF)),
];

/// خلفية الصورة الكبيرة في «صورة كبيرة + صغيرة» بالنهار، وبياض الصورة يذوب فيها
const _featureBg = Color(0xFFF1F3F4);

/// بطاقة قسم بأحد الأشكال الخمسة. تتمدد بارتفاع جارتها: الزر يبقى تحت، ومربعات الصور على شكلها (الفراغ تحتها).
/// بدون LayoutBuilder (الصف داخل IntrinsicHeight)، لذلك العرض يأتي من الصف.
class StyledCategoryCard extends StatelessWidget {
  const StyledCategoryCard({
    super.key,
    required this.card,
    required this.index,
    required this.width,
    required this.wide,
    required this.onOpen,
  });

  final Map<String, dynamic> card;
  final int index;
  final double width;

  /// لوحدها في السطر: كل الأقسام في صف واحد
  final bool wide;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final style = toS(card['style']);
    final dark = AppColors.dark;
    final items = toList(card['items']).take(4).toList();
    final link = toS(card['link']);
    final big = width >= 230;
    final pad = style == 'feature' && !big ? 9.0 : (big ? 14.0 : 10.0);
    final inner = width - pad * 2;
    final (tint, ink) = (dark ? _tintsNight : _tints)[index % 4];

    final box = switch (style) {
      'soft' => BoxDecoration(
        color: dark ? const Color(0xFF161A1E) : const Color(0xFFF6F7F7),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: dark ? const Color(0xFF303842) : const Color(0xFFDDE1E1)),
      ),
      'dark' => BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment(-0.35, -1),
          end: Alignment(0.35, 1),
          colors: [Color(0xFF232F3E), Color(0xFF131921)],
        ),
        borderRadius: BorderRadius.circular(18),
        border: dark ? Border.all(color: const Color(0xFF2C3948)) : null,
        boxShadow: dark ? null : const [BoxShadow(color: Color(0x330F1111), blurRadius: 14, offset: Offset(0, 6))],
      ),
      'pastel' => BoxDecoration(color: tint, borderRadius: BorderRadius.circular(18)),
      _ => BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: dark ? Border.all(color: AppColors.border) : null,
        boxShadow: AppShadow.soft,
      ),
    };

    final titleText = _FitText(
      toS(card['title']),
      width: inner - (style == 'soft' ? 12 : 0),
      minScale: 0.8,
      style: TextStyle(
        fontSize: big ? 18 : 16,
        height: 1.35,
        fontWeight: FontWeight.w800,
        color: switch (style) {
          'dark' => Colors.white,
          'pastel' => ink,
          _ => AppColors.text,
        },
      ),
    );

    return DecoratedBox(
      decoration: box,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          pad,
          style == 'circles' ? 6 : pad + 2,
          pad,
          // مساحة ضغط الزر (44) أطول من شكله في هذين الشكلين
          link.isEmpty ? pad : (style == 'feature' ? 2 : (style == 'pastel' ? pad - 4 : pad)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (style == 'circles')
              _circlesHead(context, link, inner, big)
            else
              Semantics(
                header: true,
                child: style != 'soft'
                    ? titleText
                    : Row(
                        children: [
                          Container(
                            width: 4,
                            height: big ? 20 : 18,
                            decoration: BoxDecoration(color: AppColors.orange, borderRadius: BorderRadius.circular(2)),
                          ),
                          const SizedBox(width: 8),
                          Expanded(child: titleText),
                        ],
                      ),
              ),
            SizedBox(height: style == 'circles' ? 6 : (big ? 12 : 10)),
            Expanded(child: style == 'feature' ? _feature(items, inner, big) : _grid(style, items, inner, big)),
            if (link.isNotEmpty && style != 'circles')
              Padding(
                padding: EdgeInsets.only(top: style == 'feature' ? 0 : (style == 'pastel' ? 6 : 10)),
                child: _more(style, link, ink),
              ),
          ],
        ),
      ),
    );
  }

  /// «دوائر»: العنوان (حتى سطرين) وبجانبه «الكل». الارتفاع ثابت فتبقى الدوائر على مستوى واحد بين البطاقات
  Widget _circlesHead(BuildContext context, String link, double inner, bool big) {
    final fs = big ? 18.0 : 15.0;
    final scaler = MediaQuery.textScalerOf(context);
    final h = math.max(44.0, scaler.scale(fs) * 1.3 * 2 + 2);
    final linkW = link.isEmpty ? 0.0 : (44 * scaler.scale(13) / 13).clamp(44.0, inner * 0.4);
    return SizedBox(
      height: h,
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: _FitText(
                toS(card['title']),
                width: inner - linkW,
                lines: 2,
                minScale: 0.8,
                style: TextStyle(fontSize: fs, height: 1.3, fontWeight: FontWeight.w800, color: AppColors.text),
              ),
            ),
          ),
          if (link.isNotEmpty)
            _tap(
              link,
              label: '${tr('الكل')}: ${toS(card['title'])}',
              radius: 10,
              child: SizedBox(
                width: linkW,
                height: 44,
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: _label(tr('الكل'), AppColors.link, 13, FontWeight.w700, arrow: true),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// 2×2 في البطاقة الضيقة وصف واحد في العريضة. القسم الوحيد (أو الثالث الفردي) يملأ سطره بدل فراغ بجانبه
  Widget _grid(String style, List<Map<String, dynamic>> items, double inner, bool big) {
    final g = style == 'circles' ? 8.0 : (big ? 12.0 : 9.0);
    final perRow = wide ? math.max(1, items.length) : 2;
    final rows = [for (var i = 0; i < items.length; i += perRow) items.sublist(i, math.min(i + perRow, items.length))];
    // ارتفاع مربع الصورة: مربع في الوضع العادي، والعريض لا يطول أكثر من ربع البطاقة (أو 130 على الجوال)
    double height(double tw) =>
        wide ? math.min(tw, math.max((inner - g * 3) / 4, 130)) : (items.length > 1 ? (inner - g) / 2 : inner);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (r, row) in rows.indexed) ...[
          if (r > 0) const SizedBox(height: 8),
          if (style == 'circles')
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, it) in row.indexed) ...[
                    if (i > 0) SizedBox(width: g),
                    Expanded(
                      child: () {
                        final tw = (inner - g * (row.length - 1)) / row.length;
                        return _circle(it, tw, math.min(tw, height(tw)) * 0.88, big);
                      }(),
                    ),
                  ],
                ],
              ),
            )
          else
            // بدون تمديد: بطاقة فيها قسمين بجانب بطاقة فيها أربعة تبقى صورها مربعة وعلى مستوى أول سطر عند جارتها
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (i, it) in row.indexed) ...[
                  if (i > 0) SizedBox(width: g),
                  Expanded(
                    child: () {
                      final tw = (inner - g * (row.length - 1)) / row.length;
                      return _square(style, it, tw, height(tw), big);
                    }(),
                  ),
                ],
              ],
            ),
        ],
      ],
    );
  }

  /// اسم القسم بمساحة سطرين ثابتة، حتى تبقى الصفوف متوازنة لو اسم التف
  Widget _name(Map<String, dynamic> it, double tw, double fs, Color color, FontWeight weight) => _FitText(
    toS(it['name']),
    width: tw,
    lines: wide && toList(card['items']).length == 1 ? 1 : 2, // لوحده بعرض الشاشة: سطر يكفي
    minScale: 0.82,
    align: TextAlign.center,
    style: TextStyle(fontSize: fs, height: 1.3, fontWeight: weight, color: color),
  );

  Widget _square(String style, Map<String, dynamic> it, double tw, double h, bool big) {
    final dark = AppColors.dark;
    return _tapItem(
      it,
      radius: 12,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            // «صورة كبيرة» فقط: الصغيرة تملأ ارتفاع سطرها
            flex: style == 'feature' ? 1 : 0,
            fit: style == 'feature' ? FlexFit.tight : FlexFit.loose,
            child: AspectRatio(
              aspectRatio: tw / h,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white, // صور الأقسام على أبيض حتى في الليلي
                  borderRadius: BorderRadius.circular(style == 'pastel' ? 14 : 12),
                  border: dark
                      ? null
                      : switch (style) {
                          'soft' => Border.all(color: const Color(0xFFDFE3E3)),
                          'feature' => Border.all(color: const Color(0xFFE6E9E9)),
                          _ => null,
                        },
                  boxShadow: style == 'pastel' && !dark
                      ? const [BoxShadow(color: Color(0x0F0F1111), blurRadius: 10, offset: Offset(0, 3))]
                      : null,
                ),
                child: Padding(padding: EdgeInsets.all(style == 'feature' && !big ? 4 : 8), child: _Picture(it)),
              ),
            ),
          ),
          const SizedBox(height: 6),
          _name(
            it,
            tw,
            style == 'feature' ? (big ? 12.5 : 11) : (big ? 13.5 : 12.5),
            style == 'dark' ? const Color(0xFFE3E6E6) : AppColors.text,
            style == 'pastel' ? FontWeight.w700 : FontWeight.w600,
          ),
        ],
      ),
    );
  }

  Widget _circle(Map<String, dynamic> it, double tw, double d, bool big) => _tapItem(
    it,
    radius: 12,
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: d,
          height: d,
          padding: const EdgeInsets.all(3),
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: SweepGradient(
              transform: GradientRotation(110 * math.pi / 180),
              colors: [Color(0xFFFF9900), Color(0xFFFEBD69), Color(0xFFFF6A3D), Color(0xFFFF9900)],
            ),
          ),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.card, width: 3),
            ),
            padding: EdgeInsets.all(d * 0.12), // زوايا الصورة داخل الدائرة
            child: _Picture(it),
          ),
        ),
        const SizedBox(height: 7),
        _name(it, tw, big ? 13.5 : 12.5, AppColors.text, FontWeight.w700),
      ],
    ),
  );

  /// «صورة كبيرة + صغيرة»: الأول كبير واسمه فوق الصورة، والباقي تحته (بجانبه في البطاقة العريضة)
  Widget _feature(List<Map<String, dynamic>> items, double inner, bool big) {
    if (items.isEmpty) return const SizedBox.shrink();
    final g = big ? 8.0 : 6.0;
    final rest = items.sublist(1);
    // العريضة: الكبيرة 45% من العرض، ولوحدها تأخذه كله
    final mainW = wide && rest.isNotEmpty ? (inner - g) * 0.45 : inner;
    final mainH = wide && rest.isEmpty ? math.min(mainW / 1.6, 220.0) : mainW / 1.6;
    final main = _tapItem(
      items.first,
      radius: 12,
      child: AspectRatio(
        aspectRatio: mainW / mainH,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: AppColors.dark ? Colors.white : _featureBg,
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(12, big ? 12 : 8, 12, big ? 12 : 8),
                  child: _Picture(items.first, large: true),
                ),
              ),
              PositionedDirectional(
                bottom: big ? 10 : 6,
                start: big ? 10 : 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(color: const Color(0xD9131921), borderRadius: BorderRadius.circular(99)),
                  constraints: BoxConstraints(maxWidth: mainW - (big ? 20 : 12)),
                  child: Text(
                    toS(items.first['name']),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: big ? 13.5 : 12,
                      height: 1.4,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (rest.isEmpty) return main;
    final restW = wide ? inner - g - mainW : inner;
    final tw = (restW - g * (rest.length - 1)) / rest.length;
    // قسم أو قسمان فقط: مربعات أعرض بنفس الارتفاع تقريباً
    final th = math.min(tw, math.max((restW - g * 2) / 3, 64.0));
    final small = Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, it) in rest.indexed) ...[
          if (i > 0) SizedBox(width: g),
          Expanded(child: _square('feature', it, tw, th, big)),
        ],
      ],
    );
    return wide
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(width: mainW, child: main),
              SizedBox(width: g),
              Expanded(child: small),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: main),
              SizedBox(height: g),
              IntrinsicHeight(child: small),
            ],
          );
  }

  Widget _more(String style, String link, Color ink) {
    final dark = AppColors.dark;
    final label = '${tr('عرض المزيد')}: ${toS(card['title'])}';
    switch (style) {
      case 'dark':
        return _tap(
          link,
          label: '${tr('تسوّق الآن')}: ${toS(card['title'])}',
          radius: 10,
          color: AppColors.accent,
          child: _pill(_label(tr('تسوّق الآن'), const Color(0xFF131921), 14.5, FontWeight.w800), 44),
        );
      case 'soft':
        return _tap(
          link,
          label: label,
          radius: 99,
          color: dark ? const Color(0xFF252C35) : const Color(0xFFE6E9E9),
          child: _pill(_label(tr('عرض المزيد'), AppColors.text, 13.5, FontWeight.w700, arrow: true), 44),
        );
      case 'pastel':
        // الكبسولة 36 ومساحة الضغط 44
        return Align(
          alignment: AlignmentDirectional.centerStart,
          child: _tap(
            link,
            label: label,
            radius: 99,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: DecoratedBox(
                decoration: BoxDecoration(color: ink, borderRadius: BorderRadius.circular(99)),
                child: _pill(
                  _label(
                    tr('عرض المزيد'),
                    dark ? const Color(0xFF0F1111) : Colors.white,
                    13,
                    FontWeight.w700,
                    arrow: true,
                  ),
                  36,
                ),
              ),
            ),
          ),
        );
    }
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: _tap(
        link,
        label: label,
        radius: 10,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Align(
            widthFactor: 1,
            heightFactor: 1,
            child: _label(tr('عرض المزيد'), AppColors.link, 13.5, FontWeight.w700, arrow: true),
          ),
        ),
      ),
    );
  }

  static Widget _pill(Widget label, double h) => ConstrainedBox(
    constraints: BoxConstraints(minHeight: h),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: Align(widthFactor: 1, heightFactor: 1, child: label),
    ),
  );

  /// كلام الزر بسطر واحد (يصغر لو الخط مكبّر)، والسهم يشير لليسار بالعربي تلقائياً
  static Widget _label(String text, Color color, double fs, FontWeight weight, {bool arrow = false}) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          text,
          maxLines: 1,
          style: TextStyle(fontSize: fs, height: 1.3, fontWeight: weight, color: color),
        ),
        if (arrow) ...[const SizedBox(width: 4), Icon(Icons.arrow_forward_rounded, size: fs + 2, color: color)],
      ],
    ),
  );

  Widget _tapItem(Map<String, dynamic> it, {required double radius, required Widget child}) =>
      _tap(toS(it['link']), label: toS(it['name']), radius: radius, child: child);

  /// أثر الضغط فوق الصورة نفسها (وليس مخفياً تحت مربعها الأبيض)
  Widget _tap(String link, {required String label, required double radius, required Widget child, Color? color}) =>
      Semantics(
        button: true,
        label: label,
        onTap: () => onOpen(link),
        excludeSemantics: true,
        child: DecoratedBox(
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(radius)),
          child: Stack(
            fit: StackFit.passthrough,
            children: [
              child,
              Positioned.fill(
                child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(onTap: () => onOpen(link), borderRadius: BorderRadius.circular(radius)),
                ),
              ),
            ],
          ),
        ),
      );
}

/// صورة القسم: المصغّرة (400) تكفي، والأصلية للصورة الكبيرة فقط. بدون صورة = أول حرف من الاسم مثل الموقع
class _Picture extends StatelessWidget {
  const _Picture(this.item, {this.large = false});

  final Map<String, dynamic> item;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final image = toS(item['image']), thumb = toS(item['thumb']);
    final src = large || thumb.isEmpty ? image : thumb;
    if (src.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: large && !AppColors.dark
            ? NetImage(src, color: _featureBg, colorBlendMode: BlendMode.multiply)
            : NetImage(src),
      );
    }
    final name = toS(item['name']).trim();
    return Center(
      child: Text(
        name.isEmpty ? '' : name.characters.first,
        textScaler: TextScaler.noScaling,
        style: const TextStyle(fontSize: 24, height: 1, fontWeight: FontWeight.w700, color: Color(0xFFB0B5B5)),
      ),
    );
  }
}

/// نص يصغر قليلاً حتى لا تنكسر الكلمة في وسطها ولا يُقص، والأطول ينتهي بنقاط
/// أقل حجم = minScale من الحجم الأصلي قبل تكبير خط الجوال، فلا يُقص العنوان لو كبّر العميل الخط
class _FitText extends StatelessWidget {
  const _FitText(
    this.text, {
    required this.width,
    required this.style,
    required this.minScale,
    this.lines = 1,
    this.align,
  });

  final String text;
  final double width;
  final TextStyle style;
  final double minScale;
  final int lines;
  final TextAlign? align;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final full = DefaultTextStyle.of(context).style.merge(style);
    final fs = style.fontSize!;
    TextPainter layout(String part, double k, int maxLines, double maxWidth) => TextPainter(
      text: TextSpan(
        text: part,
        style: full.copyWith(fontSize: fs * k),
      ),
      textDirection: Directionality.of(context),
      textScaler: scaler,
      maxLines: maxLines,
    )..layout(maxWidth: maxWidth);

    var widest = 0.0;
    for (final part in lines == 1 ? [text] : text.split(RegExp(r'\s+'))) {
      final p = layout(part, 1, 1, double.infinity);
      widest = math.max(widest, p.width);
      p.dispose();
    }
    final least = minScale * math.min(1.0, fs / scaler.scale(fs));
    var k = widest > width - 1 ? ((width - 1) / widest).clamp(least, 1.0) : 1.0;
    // الكلمات تتسع لكن الأسطر لا تكفي: يصغر خطوة خطوة
    while (lines > 1 && k > least) {
      final p = layout(text, k, lines, width);
      final cut = p.didExceedMaxLines;
      p.dispose();
      if (!cut) break;
      k = math.max(least, k * 0.93);
    }
    return SizedBox(
      // الارتفاع حسب الحجم الأصلي: التصغير لا يزحزح الصفوف بين البطاقات المتجاورة
      height: scaler.scale(fs) * style.height! * lines + 2,
      child: Align(
        alignment: align == TextAlign.center ? Alignment.topCenter : AlignmentDirectional.centerStart,
        child: Text(
          text,
          maxLines: lines,
          overflow: TextOverflow.ellipsis,
          textAlign: align,
          style: style.copyWith(fontSize: fs * k),
        ),
      ),
    );
  }
}
