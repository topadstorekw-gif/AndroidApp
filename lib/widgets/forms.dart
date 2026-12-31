import 'package:material_ui/material_ui.dart';

import '../core/countries.dart';
import '../core/i18n.dart';
import '../core/theme.dart';
import 'account_designs.dart';
import 'keyboard.dart';

/// تحويل الأرقام العربية إلى إنجليزية وحذف أي شيء غير الأرقام
String digitsOnly(String s) {
  const ar = '٠١٢٣٤٥٦٧٨٩';
  return s.split('').map((c) => ar.contains(c) ? '${ar.indexOf(c)}' : c).join().replaceAll(RegExp(r'\D'), '');
}

/// رقم جوال محلي بدون رمز الدولة وبدون صفر البداية
String localPhone(String s) => digitsOnly(s).replaceFirst(RegExp(r'^0+'), '');

bool validEmail(String s) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(s.trim());

/// كلمة المرور: 8 أحرف على الأقل، فيها حرف ورقم (نفس شرط الموقع)
String? passwordRule(String? v) {
  final p = v ?? '';
  if (p.length < 8) return tr('كلمة المرور 8 أحرف على الأقل');
  if (!RegExp(r'\d').hasMatch(p)) return tr('أضف رقماً واحداً على الأقل');
  if (!RegExp(r'[^\d\s]').hasMatch(p)) return tr('أضف حرفاً واحداً على الأقل');
  return null;
}

/// رقم الجوال حسب الدولة: عدد الأرقام وبدايتها
String? Function(String?) phoneRule(String country) {
  final c = countryOf(country);
  return (v) =>
      c.validPhone(localPhone(v ?? '')) ? null : tr('الرقم {0} أرقام ويبدأ بـ {1}', [c.len, c.hint.substring(0, 1)]);
}

/// ===== تصميم الحقول مثل المتجر أونلاين =====
/// ارتفاع 48، حدود #C4C8C8 بزوايا 10، ظل خفيف، وعند الكتابة حدود برتقالية مع هالة ناعمة
const _fieldBorder = Color(0xFFC4C8C8);
const _fieldFocus = Color(0xFFE77600);
const _fieldError = Color(0xFFCC0C39);
const _fieldRadius = 10.0;

/// حدود الحقل مع ظل خفيف، وهالة ملوّنة حوله عند التركيز أو الخطأ
class SiteBorder extends OutlineInputBorder {
  const SiteBorder({super.borderSide, this.glow})
    : super(borderRadius: const BorderRadius.all(Radius.circular(_fieldRadius)));

  final Color? glow;

  @override
  SiteBorder copyWith({BorderSide? borderSide, BorderRadius? borderRadius, double? gapPadding}) =>
      SiteBorder(borderSide: borderSide ?? this.borderSide, glow: glow);

  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) => t < 0.5 && a != null ? a : this;

  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) => t < 0.5 || b == null ? this : b;

  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    double? gapStart,
    double gapExtent = 0.0,
    double gapPercentage = 0.0,
    TextDirection? textDirection,
  }) {
    final r = borderRadius.toRRect(rect);
    // ظل خفيف تحت الحقل
    canvas.drawRRect(
      r.shift(const Offset(0, 1)),
      Paint()
        ..color = const Color(0x14000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.outer, 2.5),
    );
    // الهالة (مثل box-shadow: 0 0 0 3px في الموقع)
    if (glow != null) {
      canvas.drawRRect(
        r.inflate(1.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = glow!,
      );
    }
    super.paint(
      canvas,
      rect,
      gapStart: gapStart,
      gapExtent: gapExtent,
      gapPercentage: gapPercentage,
      textDirection: textDirection,
    );
  }
}

InputDecoration siteDecoration({String? hint, String? error, Widget? suffix, BoxConstraints? suffixConstraints}) {
  // الليلي: إطار أهدأ (الرمادي الفاتح كان قوياً على الخلفية الداكنة)، والتلميح أوضح قليلاً للقراءة (0.11.45)
  final edge = AppColors.dark ? const Color(0xFF3A434F) : _fieldBorder;
  return InputDecoration(
    hintText: hint,
    hintStyle: TextStyle(color: AppColors.dark ? const Color(0xFF7D8590) : const Color(0xFF8A9091), fontSize: 15),
    errorText: error,
    errorMaxLines: 2,
    errorStyle: const TextStyle(color: _fieldError, fontSize: 12),
    filled: true,
    fillColor: AppColors.card,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    suffixIcon: suffix,
    suffixIconConstraints: suffixConstraints,
    border: SiteBorder(borderSide: BorderSide(color: edge)),
    enabledBorder: SiteBorder(borderSide: BorderSide(color: edge)),
    focusedBorder: const SiteBorder(
      borderSide: BorderSide(color: _fieldFocus, width: 1.4),
      glow: Color(0x38E47911),
    ),
    errorBorder: const SiteBorder(borderSide: BorderSide(color: _fieldError)),
    focusedErrorBorder: const SiteBorder(
      borderSide: BorderSide(color: _fieldError, width: 1.4),
      glow: Color(0x2ECC0C39),
    ),
  );
}

/// عنوان الحقل فوقه (مثل الموقع)
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => AcScope.on(context)
      ? Padding(
          padding: const EdgeInsets.fromLTRB(3, 0, 3, 5),
          child: tx(text, size: 14, w: w6, h: 1.4),
        )
      : Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(text, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, height: 1.3)),
        );
}

TextStyle get _fieldText => TextStyle(fontSize: 16, color: AppColors.text);

/// حقل نص موحّد الشكل
class AppField extends StatelessWidget {
  const AppField({
    super.key,
    required this.controller,
    required this.label,
    this.hint,
    this.validator,
    this.keyboard,
    this.ltr = false,
    this.obscure = false,
    this.maxLines = 1,
    this.serverError,
    this.suffix,
    this.action,
    this.autofill,
    this.onSubmit,
  });

  /// زر «تم» في لوحة المفاتيح
  final VoidCallback? onSubmit;

  final TextEditingController controller;
  final String label;
  final String? hint;
  final String? Function(String?)? validator;
  final TextInputType? keyboard;
  final bool ltr;
  final bool obscure;
  final int maxLines;
  final String? serverError;
  final Widget? suffix;
  final TextInputAction? action;
  final Iterable<String>? autofill;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FieldLabel(label),
        TextFormField(
          controller: controller,
          selectionControls: pageDragControls(controller),
          onFieldSubmitted: onSubmit == null ? null : (_) => onSubmit!(),
          validator: validator,
          keyboardType: keyboard,
          textDirection: ltr ? TextDirection.ltr : null,
          textAlign: ltr ? TextAlign.left : TextAlign.start,
          obscureText: obscure,
          maxLines: obscure ? 1 : maxLines,
          textInputAction: action,
          autofillHints: autofill,
          style: _fieldText,
          cursorColor: AcScope.on(context) ? null : _fieldFocus,
          decoration: AcScope.on(context)
              ? acDecoration(hint: hint, error: serverError, suffix: suffix)
              : siteDecoration(hint: hint, error: serverError, suffix: suffix),
        ),
      ],
    ),
  );
}

/// حقل كلمة مرور مع زر إظهار/إخفاء
class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.controller,
    this.label = 'كلمة المرور',
    this.validator,
    this.serverError,
    this.isNew = false,
    this.onSubmit,
  });

  final VoidCallback? onSubmit;

  final TextEditingController controller;
  final String label;
  final String? Function(String?)? validator;
  final String? serverError;
  final bool isNew;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) => AppField(
    controller: widget.controller,
    label: tr(widget.label),
    obscure: _hidden,
    ltr: true,
    validator: widget.validator,
    serverError: widget.serverError,
    onSubmit: widget.onSubmit,
    autofill: [widget.isNew ? AutofillHints.newPassword : AutofillHints.password],
    suffix: IconButton(
      tooltip: _hidden ? tr('إظهار') : tr('إخفاء'),
      icon: Icon(
        _hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined,
        size: 20,
        color: AcScope.on(context) ? Ac.muted : (_hidden ? AppColors.muted : _fieldFocus),
      ),
      onPressed: () => setState(() => _hidden = !_hidden),
    ),
  );
}

/// علم الدولة (إيموجي من رمز الدولة: KW ← 🇰🇼)
String flagOf(String code) =>
    code.length == 2 ? String.fromCharCodes(code.toUpperCase().codeUnits.map((c) => 0x1F1E6 + c - 65)) : '';

/// رقم الجوال مع اختيار الدولة:
/// زر الدولة (العلم + الرمز) بجانب الحقل على اليسار، والضغط عليه يفتح قائمة الدول بأعلامها
class PhoneInput extends StatelessWidget {
  const PhoneInput({
    super.key,
    required this.controller,
    required this.country,
    required this.onCountry,
    this.label = 'رقم الجوال',
    this.allowed,
    this.serverError,
    this.required = true,
  });

  final TextEditingController controller;
  final String country;
  final ValueChanged<String> onCountry;
  final String label;
  final List<String>? allowed;
  final String? serverError;
  final bool required;

  @override
  Widget build(BuildContext context) {
    final c = countryOf(country);
    final list = countries.where((x) => allowed == null || allowed!.contains(x.code)).toList();
    final canPick = list.length > 1;
    final ac = AcScope.on(context);
    final decoration = ac ? acDecoration : siteDecoration;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FieldLabel(tr(label)),
          TextFormField(
            controller: controller,
            selectionControls: pageDragControls(controller),
            keyboardType: TextInputType.phone,
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.left,
            style: _fieldText.copyWith(letterSpacing: 0.5),
            cursorColor: ac ? null : _fieldFocus,
            autofillHints: const [AutofillHints.telephoneNumberNational],
            validator: (v) {
              final d = localPhone(v ?? '');
              if (d.isEmpty && !required) return null;
              return c.validPhone(d) ? null : tr('الرقم {0} أرقام ويبدأ بـ {1}', [c.len, c.hint.substring(0, 1)]);
            },
            // زر الدولة داخل الحقل على اليسار: العلم والرمز، بخلفية رمادية فاتحة وفاصل (مثل الموقع)
            decoration: decoration(
              hint: c.hint,
              error: serverError,
              suffixConstraints: const BoxConstraints(minHeight: 46),
              suffix: Padding(
                padding: const EdgeInsets.all(1),
                child: Material(
                  color: ac ? Ac.soft : AppColors.soft,
                  borderRadius: BorderRadiusDirectional.horizontal(end: Radius.circular(ac ? 12.5 : _fieldRadius - 1)),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: canPick ? () => _pick(context, list) : null,
                    child: Container(
                      height: 46,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        border: BorderDirectional(start: BorderSide(color: ac ? Ac.line : AppColors.border)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        textDirection: TextDirection.ltr,
                        children: [
                          Text(flagOf(c.code), style: const TextStyle(fontSize: 21, height: 1.1)),
                          const SizedBox(width: 7),
                          Text(
                            '+${c.dial}',
                            textDirection: TextDirection.ltr,
                            style: TextStyle(color: AppColors.text, fontSize: 15, fontWeight: FontWeight.w600),
                          ),
                          if (canPick) ...[
                            const SizedBox(width: 2),
                            Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: AppColors.muted),
                          ],
                        ],
                      ),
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

  Future<void> _pick(BuildContext context, List<Country> list) async {
    final v = await pickCountry(context, country, list);
    if (v != null) onCountry(v);
  }
}

/// قائمة الدول بأعلامها. يرجع رمز الدولة الجديدة، أو null إذا لم تتغير
Future<String?> pickCountry(BuildContext context, String country, [List<Country> list = countries]) async {
  hideKeyboard();
  final v = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    backgroundColor: AppColors.card,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(tr('اختر الدولة'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final x in list)
                  ListTile(
                    onTap: () => Navigator.pop(ctx, x.code),
                    leading: Text(flagOf(x.code), style: const TextStyle(fontSize: 26)),
                    title: Text(x.label, style: const TextStyle(fontSize: 15)),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '+${x.dial}',
                          textDirection: TextDirection.ltr,
                          style: TextStyle(color: AppColors.muted, fontSize: 15),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          Icons.check_rounded,
                          size: 20,
                          color: x.code == country ? AppColors.orange : Colors.transparent,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
  return v == country ? null : v;
}

/// زر رئيسي مع مؤشر انتظار
class BusyButton extends StatelessWidget {
  const BusyButton({super.key, required this.label, required this.busy, required this.onPressed, this.color});

  final String label;
  final bool busy;
  final VoidCallback? onPressed;
  final Color? color;

  @override
  Widget build(BuildContext context) => AcScope.on(context)
      ? AcButton(label, onTap: onPressed, busy: busy)
      : FilledButton(
          style: color == null ? null : FilledButton.styleFrom(backgroundColor: color),
          onPressed: busy ? null : onPressed,
          child: busy
              ? SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.text),
                )
              : Text(label),
        );
}

/// رسالة خطأ عامة فوق الزر
class FormMessage extends StatelessWidget {
  const FormMessage(this.message, {super.key, this.success = false});

  final String? message;
  final bool success;

  @override
  Widget build(BuildContext context) {
    if (message == null || message!.isEmpty) return const SizedBox.shrink();
    final ac = AcScope.on(context);
    final color = success ? (ac ? Ac.ok : AppColors.green) : (ac ? Ac.bad : AppColors.sale);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        border: Border.all(color: color.withValues(alpha: 0.5)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(success ? Icons.check_circle_outline : Icons.error_outline, color: color, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(message!, style: TextStyle(color: color, height: 1.45)),
          ),
        ],
      ),
    );
  }
}
