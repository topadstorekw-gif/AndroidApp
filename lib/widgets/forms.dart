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
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: controller,
      validator: validator,
      keyboardType: keyboard,
      textDirection: ltr ? TextDirection.ltr : null,
      obscureText: obscure,
      maxLines: obscure ? 1 : maxLines,
      textInputAction: action,
      autofillHints: autofill,
      decoration: InputDecoration(labelText: label, hintText: hint, errorText: serverError, suffixIcon: suffix),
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
      icon: Icon(_hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 20),
      onPressed: () => setState(() => _hidden = !_hidden),
    ),
  );
}

/// رقم الجوال مع اختيار الدولة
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
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        keyboardType: TextInputType.phone,
        textDirection: TextDirection.ltr,
        autofillHints: const [AutofillHints.telephoneNumberNational],
        validator: (v) {
          final d = localPhone(v ?? '');
          if (d.isEmpty && !required) return null;
          return c.validPhone(d) ? null : 'الرقم ${c.len} أرقام ويبدأ بـ ${c.hint.substring(0, 1)}';
        },
        decoration: InputDecoration(
          labelText: label,
          hintText: c.hint,
          errorText: serverError,
          // رمز الدولة على يسار الرقم (اتجاه الأرقام من اليسار)
          suffixIcon: list.length <= 1
              ? Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    '+${c.dial}',
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(color: AppColors.muted, fontSize: 15),
                  ),
                )
              : DropdownButtonHideUnderline(
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(end: 6),
                    child: DropdownButton<String>(
                      value: country,
                      borderRadius: BorderRadius.circular(10),
                      items: [
                        for (final x in list)
                          DropdownMenuItem(
                            value: x.code,
                            child: Text('${x.name}  +${x.dial}', style: const TextStyle(fontSize: 14)),
                          ),
                      ],
                      selectedItemBuilder: (_) => [
                        for (final x in list)
                          Center(
                            child: Text(
                              '+${x.dial}',
                              textDirection: TextDirection.ltr,
                              style: const TextStyle(color: AppColors.text, fontSize: 15),
                            ),
                          ),
                      ],
                      onChanged: (v) => v == null ? null : onCountry(v),
                    ),
                  ),
                ),
          suffixIconConstraints: const BoxConstraints(minHeight: 40),
        ),
      ),
    );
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
