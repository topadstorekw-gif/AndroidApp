import 'dart:math' as math;

import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/i18n.dart';
import '../core/inbox.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../screens/notifications_screen.dart';
import 'common.dart';
import 'keyboard.dart';

part 'account_icons.dart';

/// أشكال صفحة «حسابي» وكل صفحاتها (1.0.29): 0 = الحالي، والباقي بأرقام المعاينة اللي اعتمدها المالك:
/// 1 الطلب أولاً، 2 رأس أصفر، 3 قائمة نظيفة، 4 كل شي بصفحة، 5 خط الزمن، 6 فاتورة.
/// يختارها المالك من لوحة التحكم ← التطبيق: تحكم وإحصاءات ← واجهات أخرى (settings/public.app.account_style)
/// وتتغير بدون تحديث التطبيق.
class AccountDesigns {
  AccountDesigns._();

  static const styles = [0, 1, 2, 3, 4, 5, 6];
  static final style = ValueNotifier<int>(0);
  static const _key = 'account_style_v1';

  static bool get on => style.value != 0;

  /// رقم غير معروف (شكل جديد ونسخة قديمة) = الحالي
  static int _known(int v) => styles.contains(v) ? v : 0;

  static Future<void> load() async {
    try {
      style.value = _known((await SharedPreferences.getInstance()).getInt(_key) ?? 0);
    } catch (_) {}
  }

  static void set(int v) {
    v = _known(v);
    if (v == style.value) return;
    style.value = v;
    SharedPreferences.getInstance().then((p) => p.setInt(_key, v)).catchError((_) => false);
  }
}

/// ألوان أشكال «حسابي» (فاتح وليلي). تُقرأ وقت البناء، فلا تخزّنها في static final.
class Ac {
  Ac._();

  static int get d => AccountDesigns.style.value;
  static bool get dark => AppColors.dark;
  static Color _p(int light, int night) => Color(dark ? night : light);

  static const yellow = Color(0xFFFADB3F);
  static const ink = Color(0xFF14120A); // الكلام فوق الأصفر
  static const onYellowSub = Color(0xFF4B420F);
  static const badge = Color(0xFFBF2F45);

  static Color get bg => _p(d == 3 || d == 5 ? 0xFFFFFFFF : (d == 6 ? 0xFFE9EBED : 0xFFF5F6F7), 0xFF0F1317);
  static Color get card => _p(0xFFFFFFFF, 0xFF1A2027);
  static Color get text => _p(0xFF14161A, 0xFFF4F6F8);
  static Color get muted => _p(0xFF5E656D, 0xFFAAB3BD);
  static Color get line => _p(0xFFE4E7EA, 0xFF343E49);
  static Color get soft => _p(0xFFF3F4F6, 0xFF262E37);
  static Color get icon => _p(0xFF22262B, 0xFFEEF1F4);
  static Color get tag => _p(0xFFFFF6CF, 0xFF3A3418);
  static Color get note => _p(0xFFFFF6CF, 0xFF2A313A);
  static Color get bad => _p(0xFFBF2F45, 0xFFFF8C9C);
  static Color get ok => _p(0xFF1B8A4B, 0xFF58D08D);
  static Color get sun => _p(0xFFFADB3F, 0xFFE6C62E); // رأس الشكل 2
  static Color get dash => _p(0xFFB9BFC6, 0xFF56626F);
  static Color get field => _p(0xFFFFFFFF, 0xFF262E37);
  static Color get fieldLine => _p(0xFFC5CAD0, 0xFF74839A);
  static const wait = Color(0xFFE0B400); // نقطة الحالة قبل التوصيل

  /// مسافة الكلام خارج الصناديق عن طرف الصفحة
  static double get side => d == 3 ? 20 : 14;
}

/// نص: المقاس والوزن واللون (الخط من التطبيق)
Text tx(
  String s, {
  double size = 15,
  FontWeight w = FontWeight.w400,
  Color? c,
  int? lines,
  TextAlign? a,
  double h = 1.5,
  bool under = false,
  TextDirection? dir,
}) => Text(
  s,
  textDirection: dir,
  maxLines: lines,
  overflow: lines == null ? null : TextOverflow.ellipsis,
  textAlign: a,
  style: TextStyle(
    fontSize: size,
    fontWeight: w,
    color: c ?? Ac.text,
    height: h,
    decoration: under ? TextDecoration.underline : null,
    decorationColor: under ? (c ?? Ac.text) : null,
  ),
);

/// نص رمادي صغير
Text txm(String s, {double size = 14, int? lines, TextAlign? a, Color? c, TextDirection? dir}) =>
    tx(s, size: size, c: c ?? Ac.muted, lines: lines, a: a, dir: dir);

const w5 = FontWeight.w500, w6 = FontWeight.w600, w7 = FontWeight.w700;

/// رقم أو بريد أو جوال: يبقى من اليسار داخل الكلام العربي
String ltr(String s) => s.isEmpty ? s : '\u2066$s\u2069';

/// «طلب #10482»
String orderNo(String n) => L.en ? tr('الطلب {0}', [ltr('#$n')]) : 'طلب ${ltr('#$n')}';

/// مرحلة الشحن («الشحن» وحدها في الترجمة = شحن البطارية)
String get acShipping => L.en ? 'Shipping' : 'الشحن';

/// عدد مع كلمته حسب العربي: واحد، اثنان، 3–10، 11 فأكثر
String acCount(int n, String one, String two, String few, String many) =>
    n == 1 ? tr(one) : (n == 2 ? tr(two) : tr(n >= 3 && n <= 10 ? few : many, [n]));

String productsCount(int n) => acCount(n, 'منتج واحد', 'منتجان', '{0} منتجات', '{0} منتج');

/// وقت من الخادم (ISO أو «2026-12-29 13:20:00» بتوقيت UTC) بتوقيت الجوال
DateTime? acTime(String iso) => iso.isEmpty
    ? null
    : DateTime.tryParse(iso.contains('T') ? iso : (iso.contains(' ') ? '${iso.replaceFirst(' ', 'T')}Z' : iso))
          ?.toLocal();

const _months = [
  'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', //
  'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
];

String acDay(DateTime d) => '${d.day} ${tr(_months[d.month - 1])}';
String acDayYear(DateTime d) => '${acDay(d)} ${d.year}';
String acClock(DateTime d) =>
    '${d.hour % 12 == 0 ? 12 : d.hour % 12}:${d.minute.toString().padLeft(2, '0')} ${tr(d.hour < 12 ? 'ص' : 'م')}';

/// «29 ديسمبر 2026، 4:20 م»
String acFull(String iso) {
  final d = acTime(iso);
  return d == null ? '' : tr('{0}، {1}', [acDayYear(d), acClock(d)]);
}

/// «29 ديسمبر، 4:20 م» (والسنة تظهر إذا ليست الحالية)
String acShort(String iso) {
  final d = acTime(iso);
  if (d == null) return '';
  return tr('{0}، {1}', [d.year == DateTime.now().year ? acDay(d) : acDayYear(d), acClock(d)]);
}

/// أيقونة من مجموعة «حسابي»
class AcIcon extends StatelessWidget {
  const AcIcon(this.name, {super.key, this.size = 22, this.color, this.plain = false});

  final String name;
  final double size;
  final Color? color;

  /// بدون اللمسة الصفراء
  final bool plain;

  static String _hex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

  @override
  Widget build(BuildContext context) {
    final accent = !plain && (Ac.d == 1 || Ac.d == 4 || Ac.d == 5);
    final path = _icons[name] ?? _icons['doc']!;
    final fill = accent ? 'fill="${Ac.dark ? '#8d7a1c' : '#fadb3f'}" stroke="none"' : 'fill="none" stroke="none"';
    final svg = SvgPicture.string(
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="${_hex(color ?? Ac.icon)}" '
      'stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round">${path.replaceAll('class="a"', fill)}</svg>',
      width: size,
      height: size,
      excludeFromSemantics: true,
    );
    // السهمان مرسومان للعربي
    final flip = (name == 'chev' || name == 'back') && Directionality.of(context) == TextDirection.ltr;
    return flip ? Transform.flip(flipX: true, child: svg) : svg;
  }
}

/// علامة «داخل صفحات حسابي»: الحقول والأزرار المشتركة (forms.dart) تأخذ شكلها منها
class AcScope extends InheritedWidget {
  const AcScope({super.key, required super.child});

  static bool on(BuildContext context) =>
      AccountDesigns.on && context.dependOnInheritedWidgetOfExactType<AcScope>() != null;

  @override
  bool updateShouldNotify(AcScope old) => false;
}

InputDecoration acDecoration({String? hint, String? error, Widget? suffix, BoxConstraints? suffixConstraints}) {
  OutlineInputBorder line(Color c, [double w = 1.3]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: BorderSide(color: c, width: w),
  );
  return InputDecoration(
    hintText: hint,
    hintStyle: TextStyle(color: Ac.muted, fontSize: 15),
    errorText: error,
    errorMaxLines: 2,
    errorStyle: TextStyle(color: Ac.bad, fontSize: 13),
    filled: true,
    fillColor: Ac.field,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    suffixIcon: suffix,
    suffixIconConstraints: suffixConstraints,
    border: line(Ac.fieldLine),
    enabledBorder: line(Ac.fieldLine),
    disabledBorder: line(Ac.line),
    focusedBorder: line(Ac.dark ? Ac.yellow : Ac.text, 1.5),
    errorBorder: line(Ac.bad),
    focusedErrorBorder: line(Ac.bad, 1.5),
  );
}

ThemeData acTheme(BuildContext context) {
  final t = Theme.of(context);
  final deco = acDecoration();
  return t.copyWith(
    scaffoldBackgroundColor: Ac.bg,
    highlightColor: Ac.soft.withValues(alpha: .7),
    splashColor: Ac.soft.withValues(alpha: .5),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: Ac.dark ? Ac.yellow : Ac.text),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: Ac.dark ? Ac.yellow : Ac.text,
      selectionHandleColor: Ac.dark ? Ac.yellow : Ac.text,
      selectionColor: Ac.yellow.withValues(alpha: .4),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Ac.field,
      isDense: true,
      hintStyle: deco.hintStyle,
      contentPadding: deco.contentPadding! as EdgeInsets,
      border: deco.border! as OutlineInputBorder,
      enabledBorder: deco.enabledBorder! as OutlineInputBorder,
      disabledBorder: deco.disabledBorder! as OutlineInputBorder,
      focusedBorder: deco.focusedBorder! as OutlineInputBorder,
      errorBorder: deco.errorBorder! as OutlineInputBorder,
      focusedErrorBorder: deco.focusedErrorBorder! as OutlineInputBorder,
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Ac.yellow : null),
      checkColor: const WidgetStatePropertyAll(Ac.ink),
      side: BorderSide(color: Ac.dark ? const Color(0xFF8D99A6) : const Color(0xFF9AA2AB), width: 2),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
    ),
  );
}

/// صفحة داخل «حسابي»: عنوان ثابت فوق ورجوع، والمحتوى ينزل تحته.
/// [children] كلها في صفحة وحدة (نماذج)، أو [count]+[item] لقائمة طويلة.
class AcPage extends StatelessWidget {
  const AcPage({
    super.key,
    required this.title,
    this.actions,
    this.children,
    this.count = 0,
    this.item,
    this.onRefresh,
    this.body,
    this.width = 720,
  });

  /// محتوى ينزل بنفسه
  final Widget? body;

  final Widget title;
  final List<Widget>? actions;
  final List<Widget>? children;
  final int count;
  final IndexedWidgetBuilder? item;
  final Future<void> Function()? onRefresh;
  final double width;

  @override
  Widget build(BuildContext context) => AcScope(
    child: Builder(
      builder: (context) => Theme(
        data: acTheme(context),
        child: Scaffold(
          backgroundColor: Ac.bg,
          appBar: acBar(context, title, actions),
          body: TapToHideKeyboard(
            child:
                body ??
                Builder(
                  builder: (context) {
                    final pad = acInsets(context, width: width);
                    const always = AlwaysScrollableScrollPhysics();
                    final page = item != null
                        ? ListView.builder(
                            padding: pad,
                            physics: onRefresh == null ? null : always,
                            itemCount: count,
                            itemBuilder: item!,
                          )
                        : SingleChildScrollView(
                            padding: pad,
                            physics: onRefresh == null ? null : always,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: children ?? const [],
                            ),
                          );
                    return onRefresh == null
                        ? page
                        : RefreshIndicator(
                            color: Ac.ink,
                            backgroundColor: Ac.yellow,
                            onRefresh: onRefresh!,
                            child: page,
                          );
                  },
                ),
          ),
        ),
      ),
    ),
  );
}

/// أطراف الصفحة: بعرض مريح في الوسط على الآيباد، وبعيد عن حافة الجوال بالعرض
EdgeInsets acInsets(BuildContext context, {double width = 720, double top = 4}) {
  final safe = MediaQuery.paddingOf(context);
  final side = wideSide(context, width);
  return EdgeInsets.fromLTRB(math.max(side, safe.left), top, math.max(side, safe.right), 28 + safe.bottom);
}

AppBar acBar(BuildContext context, Widget title, List<Widget>? actions) => AppBar(
  toolbarHeight: 52,
  backgroundColor: Ac.bg,
  foregroundColor: Ac.text,
  shape: const Border(),
  titleSpacing: Navigator.of(context).canPop() ? 0 : 18,
  leadingWidth: 50,
  leading: Navigator.of(context).canPop()
      ? IconButton(
          tooltip: tr('رجوع'),
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const AcIcon('back', plain: true),
        )
      : null,
  title: DefaultTextStyle.merge(
    style: TextStyle(
      fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily,
      fontSize: 20,
      fontWeight: w7,
      color: Ac.text,
    ),
    child: title,
  ),
  actions: actions == null ? null : [...actions, const SizedBox(width: 6)],
);

/// عنصر خارج الصناديق: يبعد عن طرف الصفحة
Widget acPad(Widget child, {double top = 0, double bottom = 0}) =>
    Padding(padding: EdgeInsets.fromLTRB(Ac.side, top, Ac.side, bottom), child: child);

/// عنوان مجموعة
Widget acSec(String s) => Padding(
  padding: EdgeInsets.fromLTRB(Ac.d == 3 ? 20 : 18, 20, Ac.d == 3 ? 20 : 18, 8),
  child: tx(s, size: 14, w: w6, c: Ac.muted),
);

/// سطح أبيض قابل للضغط بدون ظل
class AcSurface extends StatelessWidget {
  const AcSurface({
    super.key,
    required this.child,
    this.onTap,
    this.radius = 16,
    this.color,
    this.line = true,
    this.padding = EdgeInsets.zero,
    this.label,
  });

  final Widget child;
  final VoidCallback? onTap;
  final double radius;
  final Color? color;
  final bool line;
  final EdgeInsetsGeometry padding;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final body = Padding(padding: padding, child: child);
    return Semantics(
      button: onTap != null,
      label: label,
      child: Material(
        color: color ?? Ac.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: line ? BorderSide(color: Ac.line) : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: onTap == null ? body : InkWell(onTap: onTap, child: body),
      ),
    );
  }
}

/// صندوق الصفوف: في الشكل 3 خطوط من الطرف للطرف بدون صندوق، وفي 6 بدون إطار وفواصله متقطعة
class AcBox extends StatelessWidget {
  const AcBox({super.key, required this.children, this.padding = EdgeInsets.zero, this.indent = 49, this.top = 0});

  final List<Widget> children;
  final EdgeInsets padding;

  /// بداية الفاصل بعد الأيقونة
  final double indent;
  final double top;

  @override
  Widget build(BuildContext context) {
    final d = Ac.d;
    final rows = Padding(
      padding: d == 3 ? padding.copyWith(left: padding.left * 20 / 14, right: padding.right * 20 / 14) : padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              d == 6
                  ? const Padding(padding: EdgeInsets.symmetric(horizontal: 14), child: AcDash())
                  : Divider(
                      height: 1,
                      thickness: 1,
                      indent: indent == 0 ? 0 : (d == 3 ? 55 : indent),
                      endIndent: 0,
                      color: Ac.line,
                    ),
            children[i],
          ],
        ],
      ),
    );
    if (d == 3) {
      return Padding(
        padding: EdgeInsets.only(top: top),
        child: Material(
          type: MaterialType.transparency,
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border.symmetric(horizontal: BorderSide(color: Ac.line)),
            ),
            child: rows,
          ),
        ),
      );
    }
    return Padding(
      padding: EdgeInsets.fromLTRB(14, top, 14, 0),
      child: AcSurface(radius: d == 6 ? 14 : 16, line: d != 6, child: rows),
    );
  }
}

/// صف قائمة: أيقونة واسم وقيمة وسهم
class AcRow extends StatelessWidget {
  const AcRow({
    super.key,
    required this.icon,
    required this.label,
    this.value = '',
    this.onTap,
    this.danger = false,
    this.trailing,
  });

  final String icon;
  final String label;
  final String value;
  final VoidCallback? onTap;
  final bool danger;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Container(
      constraints: BoxConstraints(minHeight: Ac.d == 3 ? 54 : 52),
      padding: EdgeInsets.symmetric(horizontal: Ac.side, vertical: 8),
      child: Row(
        children: [
          AcIcon(icon, color: danger ? Ac.bad : null, plain: danger),
          const SizedBox(width: 13),
          Expanded(
            child: value.isEmpty
                ? tx(label, w: w5, c: danger ? Ac.bad : null)
                : Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(flex: 2, child: tx(label, w: w5)),
                      const SizedBox(width: 8),
                      Flexible(flex: 3, child: txm(value, lines: 1)),
                    ],
                  ),
          ),
          if (trailing != null)
            trailing!
          else if (!danger) ...[
            const SizedBox(width: 8),
            AcIcon('chev', size: 18, color: Ac.muted, plain: true),
          ],
        ],
      ),
    ),
  );
}

enum AcKind { go, alt, dark }

/// زر بارتفاع 46: أصفر أو أبيض بإطار. [run] عمل ينتظر (تظهر دائرة حتى ينتهي)، و[onTap] فتح مباشر.
class AcButton extends StatefulWidget {
  const AcButton(
    this.label, {
    super.key,
    this.onTap,
    this.run,
    this.icon,
    this.kind = AcKind.go,
    this.danger = false,
    this.height = 46,
    this.size = 15,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onTap;
  final Future<void> Function()? run;
  final String? icon;
  final AcKind kind;
  final bool danger;
  final double height;
  final double size;
  final bool busy;

  @override
  State<AcButton> createState() => _AcButtonState();
}

class _AcButtonState extends State<AcButton> {
  bool _busy = false;

  Future<void> _run() async {
    setState(() => _busy = true);
    try {
      await widget.run!();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = _busy || widget.busy;
    final (bg, fg) = switch (widget.kind) {
      AcKind.go => (Ac.yellow, Ac.ink),
      AcKind.dark => (Ac.ink, Colors.white),
      AcKind.alt => (Ac.card, widget.danger ? Ac.bad : Ac.text),
    };
    final tap = widget.run != null ? _run : widget.onTap;
    return TextButton(
      style: TextButton.styleFrom(
        backgroundColor: bg,
        disabledBackgroundColor: busy ? bg : bg.withValues(alpha: .55),
        foregroundColor: fg,
        disabledForegroundColor: fg.withValues(alpha: busy ? 1 : .6),
        minimumSize: Size.fromHeight(widget.height),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        tapTargetSize: MaterialTapTargetSize.padded,
        side: widget.kind == AcKind.alt ? BorderSide(color: Ac.line) : null,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(widget.height / 2)),
      ),
      onPressed: busy ? null : tap,
      child: busy
          ? SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.2, color: fg))
          : FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.icon != null) ...[AcIcon(widget.icon!, color: fg, size: 20), const SizedBox(width: 8)],
                  tx(widget.label, size: widget.size, w: w6, c: fg, h: 1.3),
                ],
              ),
            ),
    );
  }
}

/// زر نصي («تعديل»، «حذف»)
class AcLink extends StatelessWidget {
  const AcLink(this.label, {super.key, required this.onTap, this.danger = false, this.under = false, this.size = 15});
  final String label;
  final VoidCallback? onTap;
  final bool danger;
  final bool under;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        constraints: BoxConstraints(minHeight: under ? 36 : 44),
        padding: EdgeInsets.symmetric(horizontal: under ? 0 : 8),
        child: Align(
          widthFactor: 1,
          heightFactor: 1,
          alignment: under ? AlignmentDirectional.centerStart : Alignment.center,
          child: tx(label, size: size, w: w6, c: danger ? Ac.bad : null, under: under, a: TextAlign.center),
        ),
      ),
    ),
  );
}

/// زرّان جنب بعض
class AcTwo extends StatelessWidget {
  const AcTwo(this.a, this.b, {super.key});
  final Widget a, b;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: a),
      const SizedBox(width: 8),
      Expanded(child: b),
    ],
  );
}

/// أعلى الحالة: نقطة ملونة واسمها. ok وصل، no خارج المسار، وغيرها أصفر.
class AcDot extends StatelessWidget {
  const AcDot(this.label, {super.key, this.ok = false, this.no = false});
  final String label;
  final bool ok, no;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(shape: BoxShape.circle, color: ok ? Ac.ok : (no ? Ac.muted : Ac.wait)),
      ),
      const SizedBox(width: 7),
      Flexible(child: tx(label, size: 14.5, w: w6, lines: 1)),
    ],
  );
}

/// صورة منتج على أبيض (حتى بالليلي)
class AcPic extends StatelessWidget {
  const AcPic(this.url, {super.key, this.size = 58});
  final String url;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    padding: const EdgeInsets.all(5),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: Ac.line),
    ),
    child: NetImage(url, decode: NetImage.thumb),
  );
}

/// صف صور منتجات الطلب
class AcPics extends StatelessWidget {
  const AcPics(this.urls, {super.key});
  final List<String> urls;

  @override
  Widget build(BuildContext context) => Wrap(spacing: 7, runSpacing: 7, children: [for (final u in urls) AcPic(u)]);
}

/// صندوق ملاحظة أصفر خفيف
class AcNote extends StatelessWidget {
  const AcNote({super.key, this.title = '', this.text = '', this.child});
  final String title;
  final String text;
  final Widget? child;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
    decoration: BoxDecoration(color: Ac.note, borderRadius: BorderRadius.circular(14)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (title.isNotEmpty) tx(title, size: 14, w: w6),
        if (text.isNotEmpty) tx(text),
        ?child,
      ],
    ),
  );
}

/// رد المتجر أو جوابه
class AcReply extends StatelessWidget {
  const AcReply({super.key, required this.title, required this.text});
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(top: 9),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
    decoration: BoxDecoration(color: Ac.soft, borderRadius: BorderRadius.circular(12)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        tx(title, size: 13.5, w: w6),
        tx(text, size: 14.5),
      ],
    ),
  );
}

/// سطر في جدول التفاصيل
class AcKv {
  const AcKv(this.label, this.value, {this.bad = false, this.total = false, this.copy = false});
  final String label;
  final String value;
  final bool bad;
  final bool total;

  /// مع زر نسخ (رقم التتبع)
  final bool copy;
}

/// جدول: الاسم رمادي والقيمة في الطرف الثاني. [tight] داخل الفاتورة أو خط الزمن (بدون مسافة جانبية)
class AcKvs extends StatelessWidget {
  const AcKvs(this.rows, {super.key, this.tight = false});
  final List<AcKv> rows;
  final bool tight;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final r in rows)
        Container(
          margin: EdgeInsets.only(top: r.total && !tight ? 5 : 0),
          padding: EdgeInsets.symmetric(horizontal: tight ? 0 : Ac.side, vertical: tight ? 3 : (r.total ? 12 : 7)),
          decoration: r.total && !tight
              ? BoxDecoration(
                  border: Border(top: BorderSide(color: Ac.line)),
                )
              : null,
          // العنوان بعرضه (حتى النصف) والباقي كله للقيمة
          child: Table(
            columnWidths: const {0: MinColumnWidth(IntrinsicColumnWidth(), FractionColumnWidth(.5))},
            children: [
              TableRow(
                children: [
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 14),
                    child: tx(
                      r.label,
                      size: r.total ? (tight ? 19 : 16.5) : 15,
                      w: r.total ? w7 : FontWeight.w400,
                      c: r.total ? null : Ac.muted,
                    ),
                  ),
                  Align(
                    alignment: AlignmentDirectional.topEnd,
                    child: r.copy
                        ? Copyable(
                            text: r.value,
                            builder: (context, done) => Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: tx(done ? tr('تم النسخ') : ltr(r.value), w: w5, a: TextAlign.end),
                                ),
                                const SizedBox(width: 6),
                                AcIcon('copy', size: 17, color: done ? Ac.ok : null),
                              ],
                            ),
                          )
                        : tx(
                            r.value,
                            size: r.total ? (tight ? 19 : 16.5) : 15,
                            w: r.total ? w7 : (r.bad ? w6 : FontWeight.w400),
                            c: r.bad ? Ac.bad : null,
                            a: TextAlign.end,
                          ),
                  ),
                ],
              ),
            ],
          ),
        ),
    ],
  );
}

/// علامة صغيرة («الافتراضي»)
class AcTag extends StatelessWidget {
  const AcTag(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
    decoration: BoxDecoration(color: Ac.tag, borderRadius: BorderRadius.circular(11)),
    child: tx(text, size: 13, w: w6),
  );
}

/// ختم الحالة على الفاتورة
class AcStamp extends StatelessWidget {
  const AcStamp(this.text, {super.key, this.ok = false, this.no = false});
  final String text;
  final bool ok, no;

  @override
  Widget build(BuildContext context) {
    final c = ok ? Ac.ok : (no ? Ac.muted : Ac.text);
    return Transform.rotate(
      angle: -4 * math.pi / 180,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 1),
        decoration: BoxDecoration(
          border: Border.all(color: c, width: 2),
          borderRadius: BorderRadius.circular(8),
        ),
        child: tx(text, size: 14, w: w7, c: c, lines: 1),
      ),
    );
  }
}

/// خط متقطع
class AcDash extends StatelessWidget {
  const AcDash({super.key, this.gap = 0, this.vertical = false});
  final double gap;
  final bool vertical;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(vertical: gap),
    child: CustomPaint(size: const Size(double.infinity, 1.5), painter: _DashPainter(Ac.dash)),
  );
}

class _DashPainter extends CustomPainter {
  const _DashPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1.5;
    for (var x = 0.0; x < size.width; x += 8) {
      canvas.drawLine(Offset(x, size.height / 2), Offset(math.min(x + 4.5, size.width), size.height / 2), p);
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.color != color;
}

/// ورقة فاتورة: زوايا علوية وأسفلها مسنّن
class AcPaper extends StatelessWidget {
  const AcPaper({super.key, required this.child, this.onTap});
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ClipPath(
    clipper: const _Teeth(),
    child: Material(
      color: Ac.card,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.fromLTRB(18, 18, 18, 26), child: child),
      ),
    ),
  );
}

class _Teeth extends CustomClipper<Path> {
  const _Teeth();

  @override
  Path getClip(Size s) {
    const r = Radius.circular(14);
    const h = 8.0;
    final n = math.max(1, (s.width / 18).round());
    final w = s.width / n;
    final p = Path()
      ..moveTo(0, 14)
      ..arcToPoint(const Offset(14, 0), radius: r)
      ..lineTo(s.width - 14, 0)
      ..arcToPoint(Offset(s.width, 14), radius: r)
      ..lineTo(s.width, s.height - h);
    for (var i = n; i > 0; i--) {
      p
        ..lineTo((i - .5) * w, s.height)
        ..lineTo((i - 1) * w, s.height - h);
    }
    return p..close();
  }

  @override
  bool shouldReclip(_Teeth old) => false;
}

/// خطوة في خط (مراحل الطلب، وخط الزمن في الشكل 5): نقطة وخط على الطرف والمحتوى بجانبها
class AcStep extends StatelessWidget {
  const AcStep({
    super.key,
    required this.child,
    this.fill,
    this.next,
    this.last = false,
    this.onTap,
    this.big = false,
    this.bottom,
  });

  final Widget child;

  /// لون النقطة، وبدونه فاضية
  final Color? fill;

  /// لون الخط لليّ بعدها
  final Color? next;
  final bool last;
  final VoidCallback? onTap;

  /// مقاس خط الزمن
  final bool big;
  final double? bottom;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _StepPainter(
      dot: fill ?? Ac.line,
      inside: fill ?? Ac.card,
      line: last ? null : (next ?? Ac.line),
      big: big,
      rtl: Directionality.of(context) == TextDirection.rtl,
    ),
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsetsDirectional.only(start: big ? 30 : 26, bottom: bottom ?? (last ? 0 : (big ? 20 : 15))),
        child: child,
      ),
    ),
  );
}

class _StepPainter extends CustomPainter {
  const _StepPainter({
    required this.dot,
    required this.inside,
    required this.line,
    required this.big,
    required this.rtl,
  });
  final Color dot, inside;
  final Color? line;
  final bool big, rtl;

  @override
  void paint(Canvas canvas, Size s) {
    final r = big ? 6.5 : 6.0;
    final x = rtl ? s.width - (big ? 9.5 : 8) : (big ? 9.5 : 8.0);
    const y = 12.0;
    if (line != null) {
      canvas.drawLine(
        Offset(x, y),
        Offset(x, s.height + y),
        Paint()
          ..color = line!
          ..strokeWidth = big ? 1.5 : 2,
      );
    }
    canvas
      ..drawCircle(Offset(x, y), r, Paint()..color = dot)
      ..drawCircle(Offset(x, y), r - (big ? 3 : 2), Paint()..color = inside);
  }

  @override
  bool shouldRepaint(_StepPainter o) => o.dot != dot || o.inside != inside || o.line != line || o.rtl != rtl;
}

/// مفتاح تشغيل
class AcToggle extends StatelessWidget {
  const AcToggle(this.on, {super.key});
  final bool on;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 180),
    width: 46,
    height: 27,
    padding: const EdgeInsets.all(3),
    alignment: on ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(14),
      color: on ? Ac.yellow : (Ac.dark ? const Color(0xFF4A5663) : const Color(0xFFD0D3D6)),
    ),
    child: Container(
      width: 21,
      height: 21,
      decoration: BoxDecoration(shape: BoxShape.circle, color: on && Ac.dark ? Ac.ink : Colors.white),
    ),
  );
}

/// جرس الإشعارات بعدد غير المقروء
class AcBell extends StatelessWidget {
  const AcBell({super.key, this.onSun = false});

  /// فوق الأصفر (الشكل 2)
  final bool onSun;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Inbox.instance,
    builder: (context, _) {
      final n = Inbox.instance.unread;
      void open() {
        hideKeyboard();
        Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const NotificationsScreen()));
      }

      return Semantics(
        button: true,
        label: n > 0 ? tr('الإشعارات، {0} غير مقروءة', [n]) : tr('الإشعارات'),
        excludeSemantics: true,
        onTap: open,
        child: SizedBox.square(
          dimension: 44,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: Material(
                  color: onSun ? Colors.white : Ac.card,
                  shape: CircleBorder(side: onSun ? BorderSide.none : BorderSide(color: Ac.line)),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: open,
                    child: Center(child: AcIcon('bell', color: onSun ? const Color(0xFF22262B) : null)),
                  ),
                ),
              ),
              if (n > 0)
                PositionedDirectional(
                  top: -3,
                  start: -3,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 19),
                    height: 19,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: Ac.badge, borderRadius: BorderRadius.circular(10)),
                    child: Text(
                      n > 9 ? '9+' : '$n',
                      textScaler: TextScaler.noScaling,
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: w6, height: 1.2),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}

/// حرف الاسم في دائرة
class AcAvatar extends StatelessWidget {
  const AcAvatar(this.name, {super.key, this.size = 46, this.color = Ac.yellow});
  final String name;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(shape: BoxShape.circle, color: color),
    child: Text(
      name.trim().isEmpty ? tr('؟') : name.trim().characters.first.toUpperCase(),
      textScaler: TextScaler.noScaling,
      style: const TextStyle(fontSize: 19, fontWeight: w7, color: Ac.ink, height: 1.2),
    ),
  );
}

/// صفحة فاضية أو خطأ
class AcEmpty extends StatelessWidget {
  const AcEmpty({super.key, required this.icon, required this.title, this.text = '', this.action, this.onAction});
  final String icon;
  final String title;
  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(28, 44, 28, 20),
    child: Column(
      children: [
        AcIcon(icon, size: 44, color: Ac.muted),
        const SizedBox(height: 10),
        tx(title, size: 17, w: w7, a: TextAlign.center),
        if (text.isNotEmpty) ...[const SizedBox(height: 3), txm(text, a: TextAlign.center)],
        if (action != null) ...[
          const SizedBox(height: 16),
          SizedBox(width: 220, child: AcButton(action!, onTap: onAction)),
        ],
      ],
    ),
  );
}

/// تحميل صفحة كاملة: دائرة، ثم المحتوى أو الخطأ مع إعادة المحاولة
class AcLoad extends StatelessWidget {
  const AcLoad({super.key, this.error, required this.onRetry});
  final String? error;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) => error == null
      ? const Padding(
          padding: EdgeInsets.only(top: 60),
          child: Center(child: CircularProgressIndicator(strokeWidth: 2.6)),
        )
      : Padding(
          padding: const EdgeInsets.fromLTRB(28, 44, 28, 20),
          child: Column(
            children: [
              tx(error!, w: w6, a: TextAlign.center),
              const SizedBox(height: 16),
              SizedBox(width: 220, child: AcButton(tr('إعادة المحاولة'), run: onRetry)),
            ],
          ),
        );
}

/// نافذة من تحت بشكل «حسابي»
Future<T?> acSheet<T>(BuildContext context, WidgetBuilder builder, {bool drag = true}) {
  hideKeyboard(); // حتى ما ترجع تنفتح بعد ما تتسكر النافذة
  return showModalBottomSheet<T>(
    context: context,
    enableDrag: drag,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Ac.card,
    barrierColor: const Color(0x99000000),
    elevation: 0,
    constraints: const BoxConstraints(maxWidth: 560),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (context) => AcScope(
      child: Builder(
        builder: (context) => Theme(
          data: acTheme(context),
          child: Builder(builder: builder),
        ),
      ),
    ),
  );
}

/// محتوى نافذة: ينزل إذا زاد عن الشاشة، ويرتفع فوق الكيبورد
class AcSheetBody extends StatelessWidget {
  const AcSheetBody({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: TapToHideKeyboard(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(16, 20, 16, 16 + MediaQuery.viewPaddingOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    ),
  );
}

/// سؤال تأكيد من تحت (خروج، حذف)
Future<bool> acConfirm(BuildContext context, String text, String ok) async =>
    await acSheet<bool>(
      context,
      (c) => AcSheetBody(
        children: [
          Padding(padding: const EdgeInsets.fromLTRB(4, 0, 4, 16), child: tx(text)),
          AcTwo(
            AcButton(tr('رجوع'), kind: AcKind.alt, onTap: () => Navigator.pop(c, false)),
            AcButton(ok, kind: AcKind.alt, danger: true, onTap: () => Navigator.pop(c, true)),
          ),
        ],
      ),
    ) ==
    true;

/// خيار من قائمة (دائرة تنملي أصفر)
class AcRadio extends StatelessWidget {
  const AcRadio({super.key, required this.label, required this.on, required this.onTap});
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    inMutuallyExclusiveGroup: true,
    checked: on,
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        child: Row(
          children: [
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: on ? Ac.yellow : null,
                border: Border.all(
                  color: on ? (Ac.dark ? Ac.yellow : Ac.ink) : const Color(0xFF9AA2AB),
                  width: on ? 1.5 : 2,
                ),
              ),
              alignment: Alignment.center,
              child: on
                  ? Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: Ac.dark ? Ac.ink : Colors.white),
                    )
                  : null,
            ),
            const SizedBox(width: 11),
            Expanded(child: tx(label, w: w5)),
          ],
        ),
      ),
    ),
  );
}

/// اختيار واحد من قائمة في نافذة (الوضع الليلي، اللغة)
Future<T?> acChoose<T>(BuildContext context, String title, T current, Map<T, String> options) => acSheet<T>(
  context,
  (c) => AcSheetBody(
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
        child: tx(title, size: 18, w: w7),
      ),
      for (final e in options.entries)
        AcRadio(label: e.value, on: e.key == current, onTap: () => Navigator.pop(c, e.key)),
    ],
  ),
);

/// تبويبات داخل مسار رمادي والمختار أصفر
class AcTabs extends StatelessWidget {
  const AcTabs({super.key, required this.labels, required this.index, required this.onTap});
  final List<String> labels;
  final int index;
  final ValueChanged<int> onTap;

  static const height = 50.0;

  @override
  Widget build(BuildContext context) => Container(
    height: height,
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: Ac.soft,
      borderRadius: BorderRadius.circular(25),
      border: Border.all(color: Ac.line),
    ),
    child: Row(
      children: [
        for (var i = 0; i < labels.length; i++)
          Expanded(
            child: Semantics(
              selected: i == index,
              button: true,
              child: Material(
                color: i == index ? Ac.yellow : Colors.transparent,
                shape: const StadiumBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => onTap(i),
                  child: Container(
                    height: 40,
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    alignment: Alignment.center,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: tx(labels[i], size: 14.5, w: w6, c: i == index ? Ac.ink : null, h: 1.2),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// بطاقات الشكل الأساسي («طلباتي» و«عناويني»): عمود بعرض مريح في الوسط، وعمودان على الشاشة العريضة
class WideCards extends StatelessWidget {
  const WideCards({super.key, required this.count, required this.item, this.bottom = 12});
  final int count;
  final Widget Function(int i) item;
  final double bottom;

  @override
  Widget build(BuildContext context) {
    final two = MediaQuery.sizeOf(context).width >= 740;
    final side = wideSide(context, two ? 1100 : 740, 12);
    return ListView.separated(
      padding: EdgeInsets.fromLTRB(side, 12, side, bottom),
      itemCount: two ? (count + 1) ~/ 2 : count,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, i) => two
          ? IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: item(i * 2)),
                  const SizedBox(width: 10),
                  Expanded(child: i * 2 + 1 < count ? item(i * 2 + 1) : const SizedBox()),
                ],
              ),
            )
          : item(i),
    );
  }
}

/// اسم المنتج بلغة التطبيق
String acName(Map<String, dynamic> p) => pickName(toS(p['name']), toS(p['name_en']));

/// صفحة قائمة من الخادم: تحميل، خطأ مع إعادة، فاضية، أو العناصر. تتحدث بالسحب
class AcListPage extends StatefulWidget {
  const AcListPage({
    super.key,
    required this.title,
    required this.load,
    required this.empty,
    required this.item,
    this.initial,
  });

  /// قائمة وصلت من قبل: تظهر مباشرة وتتحدث بهدوء
  final List<Map<String, dynamic>>? initial;
  final String title;
  final Future<List<Map<String, dynamic>>> Function() load;
  final Widget empty;
  final Widget Function(BuildContext context, Map<String, dynamic> row, Future<void> Function() reload) item;

  @override
  State<AcListPage> createState() => _AcListPageState();
}

class _AcListPageState extends State<AcListPage> {
  /// الفاضية ما نعتمد عليها: ممكن العميل كتب أول تقييم أو سؤال بعدها
  late List<Map<String, dynamic>>? _list = (widget.initial?.isEmpty ?? true) ? null : widget.initial;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await widget.load();
      if (mounted) {
        setState(() {
          _list = r;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = _list ?? const [];
    return AcPage(
      title: Text(widget.title),
      onRefresh: _load,
      count: list.isEmpty ? 1 : list.length,
      item: (context, i) => _list == null
          ? AcLoad(error: _error, onRetry: _load)
          : (list.isEmpty
                ? widget.empty
                : Padding(
                    padding: EdgeInsets.only(top: i == 0 ? 0 : 12),
                    child: widget.item(context, list[i], _load),
                  )),
    );
  }
}
