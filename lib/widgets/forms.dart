import 'package:material_ui/material_ui.dart';

import '../core/countries.dart';
import '../core/theme.dart';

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
  if (p.length < 8) return 'كلمة المرور 8 أحرف على الأقل';
  if (!RegExp(r'\d').hasMatch(p)) return 'أضف رقماً واحداً على الأقل';
  if (!RegExp(r'[^\d\s]').hasMatch(p)) return 'أضف حرفاً واحداً على الأقل';
  return null;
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

InputDecoration siteDecoration({String? hint, String? error, Widget? suffix, BoxConstraints? suffixConstraints}) =>
    InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFF9AA0A0), fontSize: 15),
      errorText: error,
      errorMaxLines: 2,
      errorStyle: const TextStyle(color: _fieldError, fontSize: 12),
      filled: true,
      fillColor: Colors.white,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      suffixIcon: suffix,
      suffixIconConstraints: suffixConstraints,
      border: const SiteBorder(borderSide: BorderSide(color: _fieldBorder)),
      enabledBorder: const SiteBorder(borderSide: BorderSide(color: _fieldBorder)),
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

/// عنوان الحقل فوقه (مثل الموقع)
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(text, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, height: 1.3)),
  );
}

const _fieldText = TextStyle(fontSize: 16, color: AppColors.text);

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
  });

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
          validator: validator,
          keyboardType: keyboard,
          textDirection: ltr ? TextDirection.ltr : null,
          textAlign: ltr ? TextAlign.left : TextAlign.start,
          obscureText: obscure,
          maxLines: obscure ? 1 : maxLines,
          textInputAction: action,
          autofillHints: autofill,
          style: _fieldText,
          cursorColor: _fieldFocus,
          decoration: siteDecoration(hint: hint, error: serverError, suffix: suffix),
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
  });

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
    label: widget.label,
    obscure: _hidden,
    ltr: true,
    validator: widget.validator,
    serverError: widget.serverError,
    autofill: [widget.isNew ? AutofillHints.newPassword : AutofillHints.password],
    suffix: IconButton(
      tooltip: _hidden ? 'إظهار' : 'إخفاء',
      icon: Icon(
        _hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined,
        size: 20,
        color: _hidden ? const Color(0xFF6F7373) : _fieldFocus,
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
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FieldLabel(label),
          TextFormField(
            controller: controller,
            keyboardType: TextInputType.phone,
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.left,
            style: _fieldText.copyWith(letterSpacing: 0.5),
            cursorColor: _fieldFocus,
            autofillHints: const [AutofillHints.telephoneNumberNational],
            validator: (v) {
              final d = localPhone(v ?? '');
              if (d.isEmpty && !required) return null;
              return c.validPhone(d) ? null : 'الرقم ${c.len} أرقام ويبدأ بـ ${c.hint.substring(0, 1)}';
            },
            // زر الدولة داخل الحقل على اليسار: العلم والرمز، بخلفية رمادية فاتحة وفاصل (مثل الموقع)
            decoration: siteDecoration(
              hint: c.hint,
              error: serverError,
              suffixConstraints: const BoxConstraints(minHeight: 46),
              suffix: Padding(
                padding: const EdgeInsets.all(1),
                child: Material(
                  color: const Color(0xFFF7F8F8),
                  borderRadius: const BorderRadiusDirectional.horizontal(end: Radius.circular(_fieldRadius - 1)),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: canPick ? () => _pick(context, list) : null,
                    child: Container(
                      height: 46,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: const BoxDecoration(
                        border: BorderDirectional(start: BorderSide(color: Color(0xFFE3E6E6))),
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
                            style: const TextStyle(color: AppColors.text, fontSize: 15, fontWeight: FontWeight.w600),
                          ),
                          if (canPick) ...[
                            const SizedBox(width: 2),
                            const Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: Color(0xFF6F7373)),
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
    FocusScope.of(context).unfocus();
    final v = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text('اختر الدولة', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final x in list)
                    ListTile(
                      onTap: () => Navigator.pop(ctx, x.code),
                      leading: Text(flagOf(x.code), style: const TextStyle(fontSize: 26)),
                      title: Text(x.name, style: const TextStyle(fontSize: 15)),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '+${x.dial}',
                            textDirection: TextDirection.ltr,
                            style: const TextStyle(color: AppColors.muted, fontSize: 15),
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
    if (v != null && v != country) onCountry(v);
  }
}

/// زر رئيسي مع مؤشر انتظار
class BusyButton extends StatelessWidget {
  const BusyButton({super.key, required this.label, required this.busy, required this.onPressed, this.color});

  final String label;
  final bool busy;
  final VoidCallback? onPressed;
  final Color? color;

  @override
  Widget build(BuildContext context) => FilledButton(
    style: color == null ? null : FilledButton.styleFrom(backgroundColor: color),
    onPressed: busy ? null : onPressed,
    child: busy
        ? const SizedBox(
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
    final color = success ? AppColors.green : AppColors.sale;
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
