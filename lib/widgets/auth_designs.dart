import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/countries.dart';
import '../core/i18n.dart';
import '../core/theme.dart';
import '../screens/product_screen.dart' show WhatsAppLogo;
import 'forms.dart' show flagOf, pickCountry;
import 'keyboard.dart';

/// أشكال صفحة تسجيل الدخول (1.0.28): 0 = الحالي، والباقي بأرقام المعاينة اللي اعتمدها المالك:
/// 1 صور المنتجات، 2 أصفر كامل، 4 خطوة بخطوة، 6 فوق المتجر، 7 ليلي، 12 مرقّمة، 15 قسمين، 16 مع الفوائد.
/// يختارها المالك من لوحة التحكم ← التطبيق: تحكم وإحصاءات (settings/public.app.auth_style) وتتغير بدون تحديث التطبيق.
class AuthDesigns {
  AuthDesigns._();

  static const styles = [0, 1, 2, 4, 6, 7, 12, 15, 16];
  static final style = ValueNotifier<int>(0);
  static const _key = 'auth_style_v1';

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

const _yellow = Color(0xFFFADB3F);
const _ink = Color(0xFF14120A);
const _maxWidth = 440.0;

/// ألوان الشكل: فاتح وليلي. الشكل 7 ليلي دائماً، والشكل 2 أصفر في الفاتح.
class AuthPal {
  AuthPal(this.design) : dark = AppColors.dark || design == 7, sun = design == 2 && !AppColors.dark;

  final int design;
  final bool dark;
  final bool sun;

  Color get bg => sun ? _yellow : (dark ? Color(design == 7 ? 0xFF0C0B10 : 0xFF12161D) : Colors.white);
  Color get text => dark ? Colors.white : const Color(0xFF0F1111);
  Color get muted => sun ? const Color(0xFF4D430C) : (dark ? const Color(0xFFC4CCD6) : const Color(0xFF5B6167));
  Color get line => sun ? const Color(0x3314120A) : (dark ? const Color(0xFF465264) : const Color(0xFFE2E5E8));
  Color get link => sun ? _ink : (dark ? const Color(0xFF8FDCEA) : const Color(0xFF0F6B7C));

  bool get _outlined => design == 12 || design == 15 || design == 16;
  Color get field => dark ? const Color(0xFF29323E) : (sun || _outlined ? Colors.white : const Color(0xFFF3F5F7));
  Color get fieldLine =>
      dark ? const Color(0xFF74839A) : Color(_outlined ? 0xFFA9B0B7 : (sun ? 0xFFFFFFFF : 0xFFDADEE2));
  Color get fieldText => dark ? Colors.white : const Color(0xFF0F1111);
  Color get hint => dark ? const Color(0xFFB9C2CD) : const Color(0xFF5B6167);
  Color get focus => dark ? _yellow : const Color(0xFF0F1111);
  Color get icon => dark ? _yellow : const Color(0xFF5B6167);
  Color get error => dark ? const Color(0xFFFF9BAA) : const Color(0xFFB3203C);

  /// زر تسجيل الدخول
  Color get go => sun ? _ink : _yellow;
  Color get onGo => sun ? Colors.white : _ink;

  /// زر «افتح حساب جديد»: نفس المقاس بلون ثاني
  Color get alt => dark || sun ? Colors.white : _ink;
  Color get onAlt => dark || sun ? _ink : Colors.white;

  /// الأزرار الصغيرة وواتساب والبصمة
  Color get chip => sun ? const Color(0xFFFFF1AE) : (dark ? const Color(0xFF29323E) : const Color(0xFFF3F5F7));
  Color get plain => sun ? const Color(0xFFFFF1AE) : (dark ? const Color(0xFF222A34) : Colors.white);
  Color get plainLine => sun ? const Color(0xFFFFF1AE) : (dark ? const Color(0xFF5D6B7E) : const Color(0xFFD5D9DD));
}

/// زر بمقاس واحد لكل الأشكال (الأساسي، حساب جديد، واتساب، البصمة، والأزرار الصغيرة)
class AuthButton extends StatelessWidget {
  const AuthButton({
    super.key,
    required this.label,
    required this.onPressed,
    required this.bg,
    required this.fg,
    this.line,
    this.leading,
    this.busy = false,
    this.height = 50,
    this.size = 16,
  });

  final String label;
  final VoidCallback? onPressed;
  final Color bg;
  final Color fg;
  final Color? line;
  final Widget? leading;
  final bool busy;
  final double height;
  final double size;

  @override
  Widget build(BuildContext context) => FilledButton(
    style: FilledButton.styleFrom(
      backgroundColor: bg,
      foregroundColor: fg,
      disabledBackgroundColor: bg.withValues(alpha: busy ? 1 : 0.6),
      disabledForegroundColor: fg.withValues(alpha: 0.7),
      minimumSize: Size.fromHeight(height),
      tapTargetSize: MaterialTapTargetSize.padded,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      side: line == null ? null : BorderSide(color: line!),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(height / 2)),
      textStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: size, fontWeight: FontWeight.w700),
    ),
    onPressed: busy ? null : onPressed,
    child: busy
        ? SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: fg))
        : FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (leading != null) ...[leading!, const SizedBox(width: 8)],
                Text(label),
              ],
            ),
          ),
  );
}

/// زر «واتساب»
class AuthWhatsApp extends StatelessWidget {
  const AuthWhatsApp({super.key, required this.pal, required this.onPressed, this.short = false});
  final AuthPal pal;
  final VoidCallback? onPressed;
  final bool short;

  @override
  Widget build(BuildContext context) => AuthButton(
    label: short ? tr('واتساب') : tr('الدخول بواتساب'),
    onPressed: onPressed,
    bg: pal.plain,
    fg: pal.text,
    line: pal.plainLine,
    size: 15,
    leading: Container(
      width: 24,
      height: 24,
      decoration: const BoxDecoration(color: Color(0xFF25D366), shape: BoxShape.circle),
      child: const Center(child: WhatsAppLogo(size: 15)),
    ),
  );
}

/// «أو» بين خطين
class AuthOr extends StatelessWidget {
  const AuthOr({super.key, required this.pal, required this.text});
  final AuthPal pal;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Row(
      children: [
        Expanded(child: Divider(color: pal.line, height: 1)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(text, style: TextStyle(color: pal.muted, fontSize: 13.5)),
        ),
        Expanded(child: Divider(color: pal.line, height: 1)),
      ],
    ),
  );
}

/// رسالة خطأ أو نجاح واضحة فوق كل خلفية
class AuthNote extends StatelessWidget {
  const AuthNote(this.message, {super.key, required this.pal, this.success = false});
  final String? message;
  final AuthPal pal;
  final bool success;

  @override
  Widget build(BuildContext context) {
    if ((message ?? '').isEmpty) return const SizedBox.shrink();
    final (bg, fg) = switch ((pal.dark, success)) {
      (false, false) => (const Color(0xFFFDECEF), const Color(0xFFB3203C)),
      (false, true) => (const Color(0xFFE6F6EC), const Color(0xFF0B6B34)),
      (true, false) => (const Color(0xFF4B1C28), const Color(0xFFFFD3DA)),
      (true, true) => (const Color(0xFF14352A), const Color(0xFF9BE8B9)),
    };
    return Semantics(
      liveRegion: true,
      child: Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(success ? Icons.check_circle_rounded : Icons.error_rounded, color: fg, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(message!, style: TextStyle(color: fg, fontSize: 14.5, height: 1.45)),
            ),
          ],
        ),
      ),
    );
  }
}

/// حقل الدخول بشكل التصميم: بريد، اسم، كلمة مرور (مع زر العين)، أو جوال (مع زر الدولة)
class AuthField extends StatefulWidget {
  const AuthField({
    super.key,
    required this.pal,
    required this.controller,
    required this.label,
    required this.hint,
    required this.icon,
    this.validator,
    this.keyboard,
    this.autofill,
    this.serverError,
    this.onSubmit,
    this.secret = false,
    this.ltr = true,
    this.number,
    this.watch,
    this.showLabel = true,
    this.focus = false,
    this.country,
    this.onCountry,
  });

  final AuthPal pal;
  final TextEditingController controller;
  final String label;
  final String hint;
  final IconData icon;
  final String? Function(String?)? validator;
  final TextInputType? keyboard;
  final Iterable<String>? autofill;
  final String? serverError;

  /// زر «تم» في لوحة المفاتيح؛ بدونه ينتقل للخانة التالية
  final VoidCallback? onSubmit;
  final bool secret;
  final bool ltr;

  /// الشكل 12: رقم الخانة، ويصير علامة صح لما تنكتب صح
  final int? number;

  /// خانة ثانية تعتمد عليها علامة الصح (تأكيد كلمة المرور)
  final Listenable? watch;
  final bool showLabel;

  /// الشكل 4: الخانة تفتح جاهزة للكتابة
  final bool focus;
  final String? country;
  final ValueChanged<String>? onCountry;

  @override
  State<AuthField> createState() => _AuthFieldState();
}

class _AuthFieldState extends State<AuthField> {
  bool _hidden = true;
  final _node = FocusNode();

  @override
  void initState() {
    super.initState();
    if (widget.focus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _node.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  /// العلم والرمز: على يسار الرقم دائماً، بالعربي وبالإنجليزي (طلب المالك)
  Widget _dial(Country c) => Semantics(
    button: true,
    label: tr('اختر الدولة'),
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () async {
        final v = await pickCountry(context, widget.country!);
        if (v != null) widget.onCountry?.call(v);
      },
      child: SizedBox(
        height: 44,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          textDirection: TextDirection.ltr,
          children: [
            const SizedBox(width: 4),
            Text(flagOf(c.code), style: const TextStyle(fontSize: 18, height: 1.1)),
            const SizedBox(width: 5),
            Text(
              '+${c.dial}',
              textDirection: TextDirection.ltr,
              style: TextStyle(color: widget.pal.fieldText, fontSize: 15, fontWeight: FontWeight.w700),
            ),
            Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: widget.pal.hint),
          ],
        ),
      ),
    ),
  );

  Widget _lead() {
    final p = widget.pal;
    if (widget.number == null) return Icon(widget.icon, size: 21, color: p.icon);
    return ListenableBuilder(
      listenable: Listenable.merge([widget.controller, widget.watch]),
      builder: (_, _) {
        final v = widget.controller.text;
        final ok = v.isNotEmpty && widget.validator?.call(v) == null;
        return AuthNumber(widget.number!, done: ok, dark: p.dark);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.pal;
    final big = p.design == 4;
    OutlineInputBorder edge(Color c, [double w = 1.3]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(big ? 18 : 15),
      borderSide: BorderSide(color: c, width: w),
    );
    final c = widget.country == null ? null : countryOf(widget.country!);
    return Padding(
      padding: const EdgeInsets.only(top: 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.showLabel)
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(4, 0, 4, 5),
              child: Text(
                widget.label,
                style: TextStyle(color: p.text, fontSize: 14, fontWeight: FontWeight.w700, height: 1.3),
              ),
            ),
          Semantics(
            label: widget.showLabel ? null : widget.label,
            child: TextFormField(
              controller: widget.controller,
              focusNode: _node,
              // يبان طرف الخانة اللي بعدها فوق لوحة المفاتيح
              // (وفي 1 و7 ما ترجع تحت شريط الساعة وزر الإغلاق)
              scrollPadding: EdgeInsets.fromLTRB(
                20,
                p.design == 1 || p.design == 7 ? MediaQuery.paddingOf(context).top + 78 : 20,
                20,
                MediaQuery.sizeOf(context).height > 600 ? 84 : 20,
              ),
              selectionControls: pageDragControls(widget.controller),
              validator: widget.validator,
              keyboardType: widget.keyboard,
              keyboardAppearance: p.dark ? Brightness.dark : Brightness.light,
              textDirection: widget.ltr ? TextDirection.ltr : null,
              textAlign: L.en || c != null ? TextAlign.left : TextAlign.right,
              obscureText: widget.secret && _hidden,
              autocorrect: !widget.ltr,
              enableSuggestions: !widget.ltr,
              textInputAction: widget.onSubmit == null ? TextInputAction.next : TextInputAction.done,
              onFieldSubmitted: widget.onSubmit == null ? null : (_) => widget.onSubmit!(),
              autofillHints: widget.autofill,
              style: TextStyle(color: p.fieldText, fontSize: big ? 18 : 16, fontWeight: FontWeight.w500),
              cursorColor: p.focus,
              decoration: InputDecoration(
                hintText: widget.hint,
                hintStyle: TextStyle(color: p.hint, fontSize: big ? 17 : 15.5, fontWeight: FontWeight.w400),
                errorText: widget.serverError,
                errorMaxLines: 2,
                errorStyle: TextStyle(color: p.error, fontSize: 13, fontWeight: FontWeight.w600),
                filled: true,
                fillColor: p.field,
                isDense: true,
                contentPadding: EdgeInsets.symmetric(horizontal: 13, vertical: big ? 18 : 14.5),
                enabledBorder: edge(p.fieldLine),
                focusedBorder: edge(p.focus, 1.8),
                errorBorder: edge(p.error),
                focusedErrorBorder: edge(p.error, 1.8),
                prefixIconConstraints: BoxConstraints(minHeight: big ? 58 : 50),
                prefixIcon: Padding(
                  padding: const EdgeInsetsDirectional.only(start: 13, end: 10),
                  // «التالي» في لوحة المفاتيح يروح للخانة، مو لزر الدولة أو العين
                  child: ExcludeFocus(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _lead(),
                        if (c != null && L.en) ...[const SizedBox(width: 6), _dial(c)],
                      ],
                    ),
                  ),
                ),
                suffixIconConstraints: c == null ? null : BoxConstraints(minHeight: big ? 58 : 50),
                suffixIcon: !widget.secret
                    ? (c == null || L.en
                          ? null
                          : Padding(
                              padding: const EdgeInsets.only(left: 10, right: 8),
                              child: ExcludeFocus(child: _dial(c)),
                            ))
                    : ExcludeFocus(
                        child: IconButton(
                          tooltip: _hidden ? tr('إظهار') : tr('إخفاء'),
                          icon: Icon(
                            _hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                            size: 21,
                            color: p.icon,
                          ),
                          onPressed: () => setState(() => _hidden = !_hidden),
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// رقم الخطوة في دائرة (الشكل 12)
class AuthNumber extends StatelessWidget {
  const AuthNumber(this.number, {super.key, this.done = false, this.dark = false, this.onButton = false});
  final int number;
  final bool done;
  final bool dark;
  final bool onButton;

  @override
  Widget build(BuildContext context) {
    final bg = onButton ? _ink : (done ? Color(dark ? 0xFF4FDC8B : 0xFF0F7F43) : _yellow);
    final fg = onButton ? _yellow : (done && !dark ? Colors.white : _ink);
    return Container(
      width: 26,
      height: 26,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
      child: done
          ? Icon(Icons.check_rounded, size: 17, color: fg)
          : Text(
              '$number',
              textScaler: TextScaler.noScaling,
              style: TextStyle(color: fg, fontSize: 14, height: 1.1, fontWeight: FontWeight.w800),
            ),
    );
  }
}

/// الشكل 4: السؤال الكبير فوق الخانة
class AuthQuestion extends StatelessWidget {
  const AuthQuestion({super.key, required this.pal, required this.title, this.sub, this.who, this.onWho});
  final AuthPal pal;
  final String title;
  final String? sub;

  /// البريد أو الرقم اللي كتبه في الخطوة الأولى (زر يرجّعه لتعديله)
  final String? who;
  final VoidCallback? onWho;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const _Logo(68, radius: 20),
      const SizedBox(height: 14),
      Text(
        title,
        style: TextStyle(color: pal.text, fontSize: 28, height: 1.3, fontWeight: FontWeight.w800),
      ),
      if ((sub ?? '').isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text(sub!, style: TextStyle(color: pal.muted, fontSize: 15.5, height: 1.5)),
        ),
      if ((who ?? '').isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: TextButton.icon(
            onPressed: onWho,
            style: TextButton.styleFrom(
              backgroundColor: pal.chip,
              foregroundColor: pal.text,
              side: BorderSide(color: pal.plainLine),
              shape: const StadiumBorder(),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              minimumSize: const Size(0, 42),
            ),
            icon: Icon(Icons.edit_outlined, size: 18, color: pal.icon),
            label: Text(
              who!,
              textDirection: TextDirection.ltr,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
      const SizedBox(height: 8),
    ],
  );
}

class _Logo extends StatelessWidget {
  const _Logo(this.size, {this.radius = 18, this.border});
  final double size;
  final double radius;
  final BorderSide? border;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    padding: EdgeInsets.all(size * 0.08),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(radius),
      border: Border.fromBorderSide(border ?? const BorderSide(color: Color(0xFFE2E5E8))),
    ),
    child: Image.asset(
      'assets/logo.png',
      cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).round(),
      semanticLabel: tr('ملك المستقبل'),
    ),
  );
}

/// صفحة الدخول بالشكل المختار: الخلفية والعنوان وزر الإغلاق، وداخلها نموذج الدخول أو الحساب الجديد
class AuthShell extends StatelessWidget {
  const AuthShell({
    super.key,
    required this.design,
    required this.register,
    required this.step,
    required this.steps,
    required this.onClose,
    required this.onSwitch,
    required this.child,
    this.busy = false,
  });

  final int design;
  final bool register;

  /// الشكل 4: رقم السؤال. الشكل 7: 0 اختيار الطريقة، 1 الخانات
  final int step;
  final int steps;
  final VoidCallback onClose;
  final ValueChanged<bool> onSwitch;
  final Widget child;

  /// طلب الدخول أو الحساب شغال: التبديل بين النموذجين مقفل
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final p = AuthPal(design);
    // شريط الساعة: أبيض فوق الخلفيات الداكنة، وأسود فوق الأصفر (الشكل 1 أصفر حتى في الليلي)
    final lightBar = design == 6 || (p.dark && design != 1);
    final top = MediaQuery.paddingOf(context).top;
    final back = !register && step > 0 || design == 4 && step > 0;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: lightBar ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Material(
        color: p.bg,
        child: Stack(
          children: [
            // الخانات ما تمر تحت الساعة وزر الإغلاق وقت النزول
            Positioned.fill(
              top: _plainTop ? top + 58 : 0,
              // السحب ما يسكّر لوحة المفاتيح (كان يمنع النزول للخانة اللي بعدها ويهز الصفحة، بلاغ المالك).
              // تتسكر بالضغط على مكان فاضي: لوحة أرقام الآيفون ما فيها زر «تم»
              child: TapToHideKeyboard(
                child: design == 1 || design == 7
                    ? _UnderClock(
                        key: ValueKey(register),
                        color: p.bg,
                        dark: p.dark,
                        height: top + 58,
                        child: _body(context, p, top),
                      )
                    : _body(context, p, top),
              ),
            ),
            if (design == 4)
              Positioned.fill(
                bottom: null,
                child: Padding(
                  padding: EdgeInsetsDirectional.fromSTEB(76, top + 29, 24, 0),
                  child: _Progress(value: (step + 1) / steps, dark: p.dark),
                ),
              ),
            PositionedDirectional(
              top: top + 10,
              start: 14,
              child: IconButton.filled(
                tooltip: back ? tr('رجوع') : tr('إغلاق'),
                style: IconButton.styleFrom(
                  fixedSize: const Size(44, 44),
                  backgroundColor: p.dark
                      ? const Color(0xFF2F3946)
                      : (design == 1 || design == 6 || p.sun ? Colors.white : const Color(0xFFF3F5F7)),
                  foregroundColor: p.dark ? Colors.white : const Color(0xFF0F1111),
                ),
                icon: Icon(back ? Icons.arrow_back_rounded : Icons.close_rounded, size: 22),
                onPressed: onClose,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// أشكال بدون صورة فوق: مكان الساعة وزر الإغلاق ثابت
  bool get _plainTop => const [2, 4, 12, 15, 16].contains(design);

  Widget _body(BuildContext context, AuthPal p, double top) {
    final size = MediaQuery.sizeOf(context); // لا يتغير مع لوحة المفاتيح، فالصورة فوق ما تتحرك
    final bottom = MediaQuery.paddingOf(context).bottom + 20;
    // 12 و15 و16: الهامش يحدد العرض (وليس _narrow) حتى SliverFillRemaining تقيس الارتفاع بالعرض الحقيقي
    final side = math.max(20.0, (size.width - _maxWidth) / 2);
    switch (design) {
      case 1:
        final wall = top + (size.height * (register ? 0.15 : 0.22)).clamp(96.0, 260.0);
        return _scroll(
          Stack(
            children: [
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: wall,
                child: AuthWall(color: p.dark ? const Color(0xFFE9C931) : _yellow),
              ),
              Container(
                margin: EdgeInsets.only(top: wall - 32),
                padding: EdgeInsets.fromLTRB(20, 50, 20, bottom),
                decoration: BoxDecoration(
                  color: p.bg,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
                ),
                child: _narrow(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _title(p, register ? tr('افتح حسابك') : tr('هلا فيك من جديد'), 24, center: true),
                      _sub(p, register ? tr('دقيقة وحدة وتبدأ التسوق') : tr('ادخل وتابع طلباتك وعروضك'), center: true),
                      child,
                    ],
                  ),
                ),
              ),
              Positioned(
                top: wall - 32 - 38,
                left: 0,
                right: 0,
                child: Center(
                  child: _Logo(80, radius: 24, border: BorderSide(color: p.bg, width: 4)),
                ),
              ),
            ],
          ),
        );
      case 2:
        return _scroll(
          Padding(
            padding: EdgeInsets.fromLTRB(20, 12, 20, bottom),
            child: _narrow(
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          register ? tr('حيّاك\nمعنا') : tr('هلا فيك\nمن جديد'),
                          style: TextStyle(
                            color: p.dark ? _yellow : _ink,
                            fontSize: 32,
                            height: 1.25,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      const _Logo(84, radius: 26),
                    ],
                  ),
                  child,
                ],
              ),
            ),
          ),
        );
      case 4:
        return _scroll(Padding(padding: EdgeInsets.fromLTRB(22, 16, 22, bottom), child: _narrow(child)));
      case 6:
        return _overShop(context, p, top, bottom, size);
      case 7:
        final form = register || step > 0;
        final h = form ? 150.0 + top : top + (size.height * 0.36).clamp(150.0, 380.0);
        return _scroll(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(height: h, child: const AuthGlow()),
              Padding(
                padding: EdgeInsets.fromLTRB(20, 0, 20, bottom),
                child: _narrow(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _title(
                        p,
                        register
                            ? tr('افتح حسابك')
                            : form
                            ? tr('هلا فيك من جديد')
                            : tr('كل جديد التقنية\nيبدأ من حسابك'),
                        form ? 25 : 29,
                      ),
                      if (!form) _sub(p, tr('اختر طريقة الدخول')),
                      child,
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      case 15:
        return CustomScrollView(
          key: ValueKey(register),
          slivers: [
            SliverFillRemaining(
              hasScrollBody: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(side, 8, side, 20),
                      child: Center(child: _headed(p)),
                    ),
                  ),
                  _band(p, side, bottom),
                ],
              ),
            ),
          ],
        );
      default: // 12 و 16
        return CustomScrollView(
          key: ValueKey(register),
          slivers: [
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(side, 8, side, bottom),
                child: Center(child: _headed(p)),
              ),
            ),
          ],
        );
    }
  }

  Widget _scroll(Widget w) => SingleChildScrollView(key: ValueKey(register), child: w);

  /// الآيباد والجوال بالعرض: النموذج بعرض مريح في الوسط
  Widget _narrow(Widget w) => Center(
    heightFactor: 1,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: _maxWidth),
      child: SizedBox(width: double.infinity, child: w),
    ),
  );

  Widget _title(AuthPal p, String t, double s, {bool center = false}) => Text(
    t,
    textAlign: center ? TextAlign.center : null,
    style: TextStyle(color: p.text, fontSize: s, height: 1.35, fontWeight: FontWeight.w800),
  );

  Widget _sub(AuthPal p, String t, {bool center = false}) => Text(
    t,
    textAlign: center ? TextAlign.center : null,
    style: TextStyle(color: p.muted, fontSize: 14.5, height: 1.5),
  );

  /// 12 و 15 و 16: الشعار وجنبه العنوان
  Widget _headed(AuthPal p) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          const _Logo(58),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _title(p, register ? tr('حساب جديد') : (design == 15 ? tr('عندك حساب؟') : tr('سجّل دخولك')), 22),
                _sub(
                  p,
                  register
                      ? (design == 12 ? tr('خمس خطوات قدامك') : tr('دقيقة وحدة وتبدأ'))
                      : switch (design) {
                          12 => tr('ثلاث خطوات بس'),
                          15 => tr('سجّل دخولك هنا'),
                          _ => tr('وكل أمورك في مكان واحد'),
                        },
                ),
              ],
            ),
          ),
        ],
      ),
      if (design == 16 && !register) ...[
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, (icon, t)) in [
              (Icons.local_shipping_rounded, tr('تتابع طلباتك')),
              (Icons.favorite_rounded, tr('تحفظ المفضلة')),
              (Icons.location_on_rounded, tr('عناوينك جاهزة')),
            ].indexed) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
                  decoration: BoxDecoration(color: p.chip, borderRadius: BorderRadius.circular(16)),
                  child: Column(
                    children: [
                      Icon(icon, size: 23, color: p.dark ? _yellow : _ink),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          t,
                          style: TextStyle(color: p.text, fontSize: 13, height: 1.4, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
      child,
    ],
  );

  /// 15: القسم الثاني (حساب جديد، أو الرجوع لتسجيل الدخول)
  Widget _band(AuthPal p, double side, double bottom) => Container(
    padding: EdgeInsets.fromLTRB(side, 16, side, bottom),
    decoration: BoxDecoration(
      color: p.dark ? const Color(0xFF29323E) : _yellow,
      border: p.dark ? const Border(top: BorderSide(color: Color(0xFF74839A))) : null,
    ),
    child: _narrow(
      Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  register ? tr('عندك حساب؟') : tr('جديد عندنا؟'),
                  style: TextStyle(
                    color: p.dark ? Colors.white : _ink,
                    fontSize: 17,
                    height: 1.4,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  register ? tr('ارجع لتسجيل الدخول') : tr('الحساب مجاني وسريع'),
                  style: TextStyle(color: p.dark ? const Color(0xFFDFE5EC) : const Color(0xFF4D430C), fontSize: 13.5),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 138,
            child: AuthButton(
              label: register ? tr('سجّل دخولك') : tr('افتح حساب'),
              bg: p.dark ? Colors.white : _ink,
              fg: p.dark ? _ink : Colors.white,
              onPressed: busy ? null : () => onSwitch(!register),
            ),
          ),
        ],
      ),
    ),
  );

  /// 6: واجهة المتجر خلفها (صور ثابتة، بدون تحميل) والدخول ورقة من تحت. الآيباد: في وسط الشاشة.
  Widget _overShop(BuildContext context, AuthPal p, double top, double bottom, Size size) {
    final wide = size.width >= 700;
    return Stack(
      children: [
        // بارتفاع الشاشة دائماً، فما تنرسم من جديد مع لوحة المفاتيح
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: size.height,
          child: RepaintBoundary(
            child: _Shop(dark: p.dark, top: top),
          ),
        ),
        Positioned.fill(
          top: top + (wide ? 24 : 62),
          bottom: wide ? 24 : 0,
          child: Align(
            alignment: wide ? Alignment.center : Alignment.bottomCenter,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: MediaQuery.disableAnimationsOf(context) ? 0 : 1, end: 0),
              duration: const Duration(milliseconds: 320),
              curve: Curves.easeOutCubic,
              builder: (_, v, w) => FractionalTranslation(translation: Offset(0, v), child: w),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: wide ? 500 : 560),
                child: Material(
                  color: p.dark ? const Color(0xFF161B23) : Colors.white,
                  clipBehavior: Clip.antiAlias,
                  borderRadius: wide
                      ? BorderRadius.circular(30)
                      : const BorderRadius.vertical(top: Radius.circular(30)),
                  child: _scroll(
                    Padding(
                      padding: EdgeInsets.fromLTRB(20, wide ? 20 : 10, 20, wide ? 20 : bottom),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (!wide)
                            Center(
                              child: Container(
                                width: 42,
                                height: 5,
                                margin: const EdgeInsets.only(bottom: 12),
                                decoration: BoxDecoration(
                                  color: p.dark ? const Color(0xFF74839A) : const Color(0xFFD9DDE1),
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                            ),
                          _Segments(register: register, dark: p.dark, onSwitch: busy ? null : onSwitch),
                          child,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 1 و 7: الصورة تملأ فوق، ولما تطلع مع النزول يصير مكان الساعة وزر الإغلاق بلون الصفحة
class _UnderClock extends StatefulWidget {
  const _UnderClock({super.key, required this.color, required this.dark, required this.height, required this.child});
  final Color color;
  final bool dark;
  final double height;
  final Widget child;

  @override
  State<_UnderClock> createState() => _UnderClockState();
}

class _UnderClockState extends State<_UnderClock> {
  /// 0 مخفي و1 كامل: يظهر بالتدريج مع النزول، فما يومض
  final _cover = ValueNotifier<double>(0);

  @override
  void dispose() {
    _cover.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => NotificationListener<Notification>(
    onNotification: (n) {
      final (m, depth) = switch (n) {
        ScrollNotification() => (n.metrics, n.depth),
        ScrollMetricsNotification() => (n.metrics, n.depth), // الصفحة قصرت بدون سحب
        _ => (null, 0),
      };
      // تحرك النص داخل الخانة وقت الكتابة ليس نزولاً في الصفحة
      if (m == null || depth != 0 || m.axis != Axis.vertical) return false;
      // ارتداد الآيفون بعد آخر الصفحة لا يُحسب نزولاً
      final at = math.min(m.pixels, m.maxScrollExtent);
      _cover.value = ((at - 30) / 40).clamp(0.0, 1.0);
      return false;
    },
    child: Stack(
      children: [
        Positioned.fill(child: widget.child),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: widget.height,
          child: ValueListenableBuilder<double>(
            valueListenable: _cover,
            builder: (_, v, _) {
              if (v == 0) return const SizedBox.shrink();
              final box = ColoredBox(color: widget.color.withValues(alpha: v));
              if (v < 0.5) return IgnorePointer(child: box);
              return AnnotatedRegion<SystemUiOverlayStyle>(
                value: widget.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
                child: box,
              );
            },
          ),
        ),
      ],
    ),
  );
}

/// تسجيل الدخول | حساب جديد (الشكل 6)
class _Segments extends StatelessWidget {
  const _Segments({required this.register, required this.dark, required this.onSwitch});
  final bool register;
  final bool dark;
  final ValueChanged<bool>? onSwitch;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: dark ? const Color(0xFF0C0F14) : const Color(0xFFF3F5F7),
      borderRadius: BorderRadius.circular(26),
      border: Border.all(color: dark ? const Color(0xFF465264) : const Color(0xFFE2E5E8)),
    ),
    child: Row(
      children: [
        for (final v in [false, true])
          Expanded(
            child: Semantics(
              selected: register == v,
              child: AuthButton(
                label: v ? tr('حساب جديد') : tr('تسجيل الدخول'),
                height: 42,
                size: 15,
                bg: register == v ? _yellow : (dark ? const Color(0xFF0C0F14) : const Color(0xFFF3F5F7)),
                fg: register == v ? _ink : (dark ? Colors.white : const Color(0xFF5B6167)),
                onPressed: onSwitch == null
                    ? null
                    : () {
                        if (register != v) onSwitch!(v);
                      },
              ),
            ),
          ),
      ],
    ),
  );
}

class _Progress extends StatelessWidget {
  const _Progress({required this.value, required this.dark});
  final double value;
  final bool dark;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(3),
    child: TweenAnimationBuilder<double>(
      tween: Tween(end: value),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
      builder: (_, v, _) => LinearProgressIndicator(
        value: v,
        minHeight: 6,
        color: _yellow,
        backgroundColor: dark ? const Color(0xFF3A4554) : const Color(0xFFEDEFF2),
      ),
    ),
  );
}

const _shots = ['headset', 'cat-1', 'fan', 'earphones', 'cat-2', 'hub'];

/// صورة منتج مدموجة في التطبيق على بطاقة بيضاء، تُفك بمقاس العرض فقط
class _Shot extends StatelessWidget {
  const _Shot(this.name, {required this.size, this.radius = 24, this.pad = 8});
  final String name;
  final double size;
  final double radius;
  final double pad;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    padding: EdgeInsets.all(pad),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(radius)),
    child: Image.asset(
      'assets/auth/$name.webp',
      fit: BoxFit.contain,
      cacheHeight: math.min(500, (size * MediaQuery.devicePixelRatioOf(context)).round()),
      excludeFromSemantics: true,
    ),
  );
}

/// الشكل 1: صور منتجات تتحرك بهدوء. الحركة نقل صور جاهزة فقط (بدون إعادة بناء)،
/// وتقف وقت الكتابة، ومع «تقليل الحركة» في الجهاز.
class AuthWall extends StatefulWidget {
  const AuthWall({super.key, required this.color});
  final Color color;

  @override
  State<AuthWall> createState() => _AuthWallState();
}

class _AuthWallState extends State<AuthWall> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const _cell = 104.0, _gap = 12.0, _loop = (_cell + _gap) * 6;
  late final _c = AnimationController(vsync: this, duration: const Duration(seconds: 44));

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _move();
  }

  /// لوحة المفاتيح فتحت أو قفلت (من الشاشة نفسها: Scaffold يخفي مقاسها عن اللي داخله)
  @override
  void didChangeMetrics() => _move();

  void _move() {
    if (MediaQuery.disableAnimationsOf(context) || View.of(context).viewInsets.bottom > 0) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: ClipRect(
        child: ColoredBox(
          color: widget.color,
          child: LayoutBuilder(
            builder: (context, box) {
              final cols = (box.maxWidth / (_cell + _gap)).ceil() + 2;
              // الميلان يرفع طرف الصف ويخفض الثاني: نزيد فوق وتحت حتى ما يبان فراغ
              final h = box.maxHeight + box.maxWidth * 0.17 + 40;
              final rows = (h / (_cell + _gap)).ceil() + 6;
              return OverflowBox(
                maxWidth: double.infinity,
                maxHeight: double.infinity,
                child: Transform.rotate(
                  angle: -0.157,
                  child: SizedBox(
                    width: cols * (_cell + _gap),
                    height: h,
                    child: Row(
                      textDirection: TextDirection.ltr,
                      children: [
                        for (var i = 0; i < cols; i++)
                          SizedBox(
                            width: _cell + _gap,
                            height: h,
                            child: OverflowBox(
                              alignment: Alignment.topCenter,
                              maxHeight: double.infinity,
                              child: AnimatedBuilder(
                                animation: _c,
                                builder: (_, w) => Transform.translate(
                                  offset: Offset(0, -_loop * (i.isEven ? _c.value : 1 - _c.value)),
                                  child: w,
                                ),
                                child: RepaintBoundary(
                                  child: Column(
                                    children: [
                                      for (var r = 0; r < rows; r++)
                                        Padding(
                                          padding: const EdgeInsets.only(bottom: _gap),
                                          child: _Shot(_shots[(r + i * 2 + i ~/ 3) % 6], size: _cell),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    ),
  );
}

/// الشكل 7: منتج مضيء على خلفية سوداء (صورة ثابتة)
class AuthGlow extends StatelessWidget {
  const AuthGlow({super.key});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: LayoutBuilder(
        builder: (context, box) {
          final top = MediaQuery.paddingOf(context).top;
          final s = math.min(box.maxHeight - top * 0.6, 350.0);
          return DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(0, 0.1),
                radius: box.maxHeight / math.min(box.maxWidth, box.maxHeight) * 0.6,
                colors: const [Color(0xFF5A2BD6), Color(0xFF28115F), Color(0xFF0C0B10)],
                stops: const [0, 0.5, 1],
              ),
            ),
            child: Padding(
              padding: EdgeInsets.only(top: top * 0.6),
              child: Center(
                child: Image.asset(
                  'assets/auth/hub.webp',
                  width: s,
                  height: s,
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.medium,
                ),
              ),
            ),
          );
        },
      ),
    ),
  );
}

/// الشكل 6: خلفية المتجر (ثابتة)
class _Shop extends StatelessWidget {
  const _Shop({required this.dark, required this.top});
  final bool dark;
  final double top;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      color: dark ? const Color(0xFF0B0E12) : const Color(0xFFECEEEF),
      foregroundDecoration: const BoxDecoration(color: Color(0x9E0A0D12)),
      child: LayoutBuilder(
        builder: (context, box) {
          final cols = (box.maxWidth / 200).ceil().clamp(2, 6);
          final w = (box.maxWidth - 24 - (cols - 1) * 10) / cols;
          final rows = (box.maxHeight / (w + 10)).ceil();
          return SingleChildScrollView(
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(12, top + 14, 12, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const SizedBox(width: 56),
                    const _Logo(34, radius: 10),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        tr('ملك المستقبل'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: dark ? Colors.white : const Color(0xFF0F1111),
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                Container(
                  height: 44,
                  margin: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: dark ? const Color(0xFF12161D) : Colors.white,
                    borderRadius: BorderRadius.circular(22),
                  ),
                ),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (var i = 0; i < cols * rows; i++)
                      _Shot(_shots[(i + i ~/ cols) % 6], size: w.floorToDouble(), radius: 20, pad: 14),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    ),
  );
}
