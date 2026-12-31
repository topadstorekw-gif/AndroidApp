import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/auth.dart';
import '../core/countries.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../screens/product_screen.dart' show WhatsAppLogo;
import 'forgot_sheet.dart' show SheetClose, SheetLock;
import 'forms.dart';
import 'keyboard.dart';

/// نتيجة الدخول بواتساب: دخل، أو رقم غير مسجّل ← فتح حساب، أو حساب غير مفعّل
typedef WhatsAppLoginResult = ({String kind, String message, String phone, String country, String email});

const _green = Color(0xFF12A150);

/// زر «الدخول عن طريق واتساب» تحت زر تسجيل الدخول
class WhatsAppLoginButton extends StatelessWidget {
  const WhatsAppLoginButton({super.key, required this.onPressed});
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => OutlinedButton(
    onPressed: onPressed,
    style: OutlinedButton.styleFrom(
      minimumSize: const Size.fromHeight(50),
      foregroundColor: AppColors.dark ? const Color(0xFF4ADE80) : const Color(0xFF0B7A3B),
      backgroundColor: AppColors.dark ? const Color(0xFF0F2A1D) : const Color(0xFFEAFBF1),
      side: BorderSide(color: AppColors.dark ? const Color(0xFF1F5A3A) : const Color(0xFFBDEFD0)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
    ),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: const BoxDecoration(color: Color(0xFF25D366), shape: BoxShape.circle),
          child: const Center(child: WhatsAppLogo(size: 18)),
        ),
        const SizedBox(width: 10),
        Text(tr('الدخول عن طريق واتساب'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
      ],
    ),
  );
}

/// نافذة الدخول بواتساب: رقم الجوال ← رمز من 6 أرقام ← دخول (أو فتح حساب للرقم غير المسجّل)
Future<WhatsAppLoginResult?> showWhatsAppLogin(BuildContext context, {String phone = '', String country = 'KW'}) =>
    showModalBottomSheet<WhatsAppLoginResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => _Sheet(phone: phone, country: country),
    );

class _Sheet extends StatefulWidget {
  const _Sheet({required this.phone, required this.country});
  final String phone;
  final String country;

  @override
  State<_Sheet> createState() => _SheetState();
}

class _SheetState extends State<_Sheet> {
  late final _phone = TextEditingController(text: widget.phone);
  final _code = TextEditingController();
  final _form = GlobalKey<FormState>();
  late String _country = widget.country;
  bool _codeStep = false;
  bool _busy = false;
  String? _error;
  String? _info;
  Map<String, String> _fields = const {};
  int _wait = 0;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    _phone.dispose();
    _code.dispose();
    super.dispose();
  }

  void _startWait() {
    _timer?.cancel();
    setState(() => _wait = 60);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _wait = _wait > 0 ? _wait - 1 : 0);
      if (_wait == 0) t.cancel();
    });
  }

  Future<void> _run(Future<void> Function() job, {bool validate = true}) async {
    if (validate && !checkForm(_form)) return;
    hideKeyboard();
    setState(() {
      _busy = true;
      _error = null;
      _fields = const {};
    });
    try {
      await job();
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'unverified') {
        Navigator.pop(context, (kind: 'unverified', message: e.message, phone: '', country: '', email: e.email ?? ''));
        return;
      }
      setState(() {
        _fields = e.fields;
        _error = e.fields.isEmpty ? e.message : null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _send() => _run(validate: !_codeStep, () async {
    final r = await Api.instance.post('account/login-whatsapp', {
      'phone': localPhone(_phone.text),
      'phone_country': _country,
    });
    if (!mounted) return;
    setState(() {
      _codeStep = true;
      _info = toS(r['message']);
      _code.clear();
    });
    _startWait();
  });

  Future<void> _verify() => _run(() async {
    final phone = localPhone(_phone.text);
    final r = await context.read<Auth>().loginWhatsApp(
      phone: phone,
      phoneCountry: _country,
      code: digitsOnly(_code.text),
    );
    if (!mounted) return;
    if (r['register'] == true) {
      if (r['register_enabled'] == false) {
        setState(() => _error = toS(r['message']));
        return;
      }
      Navigator.pop(context, (
        kind: 'register',
        message: toS(r['message']),
        phone: toS(r['phone']).isEmpty ? phone : toS(r['phone']),
        country: toS(r['phone_country']).isEmpty ? _country : toS(r['phone_country']),
        email: '',
      ));
      return;
    }
    Navigator.pop(context, (kind: 'login', message: toS(r['message']), phone: phone, country: _country, email: ''));
  });

  @override
  Widget build(BuildContext context) {
    final dial = countryOf(_country).dial;
    final page = TapToHideKeyboard(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 14, 20, 18 + MediaQuery.viewInsetsOf(context).bottom),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Form(
              key: _form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(2)),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(colors: [Color(0xFF5FFC7B), Color(0xFF25D366)]),
                          shape: BoxShape.circle,
                        ),
                        child: const Center(child: WhatsAppLogo(size: 26)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tr('الدخول عن طريق واتساب'),
                              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.text),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _codeStep
                                  ? tr('أرسلنا الرمز إلى +{0} {1}', [dial, localPhone(_phone.text)])
                                  : tr('بدون كلمة مرور: يوصلك رمز على واتساب'),
                              style: TextStyle(fontSize: 12.5, color: AppColors.muted),
                            ),
                          ],
                        ),
                      ),
                      if (_codeStep) SheetClose(busy: _busy),
                    ],
                  ),
                  const SizedBox(height: 16),
                  FormMessage(_error),
                  FormMessage(_info, success: true),
                  if (!_codeStep) ...[
                    PhoneInput(
                      controller: _phone,
                      country: _country,
                      onCountry: (c) => setState(() => _country = c),
                      serverError: _fields['phone'],
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        tr('إذا ما عندك حساب بهذا الرقم، نفتح لك صفحة إنشاء حساب بعد التحقق.'),
                        style: TextStyle(fontSize: 12.5, color: AppColors.muted, height: 1.5),
                      ),
                    ),
                    BusyButton(label: tr('إرسال الرمز'), busy: _busy, onPressed: _send, color: _green),
                  ] else ...[
                    AppField(
                      controller: _code,
                      label: tr('رمز التحقق (6 أرقام)'),
                      keyboard: TextInputType.number,
                      ltr: true,
                      autofill: const [AutofillHints.oneTimeCode],
                      serverError: _fields['code'],
                      validator: (v) =>
                          RegExp(r'^\d{6}$').hasMatch(digitsOnly(v ?? '')) ? null : tr('اكتب الرمز المكوّن من 6 أرقام'),
                    ),
                    BusyButton(label: tr('دخول'), busy: _busy, onPressed: _verify, color: _green),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        TextButton(
                          style: TextButton.styleFrom(foregroundColor: AppColors.link),
                          onPressed: _busy
                              ? null
                              : () => setState(() {
                                  _codeStep = false;
                                  _info = null;
                                  _error = null;
                                }),
                          child: Text(tr('تغيير الرقم')),
                        ),
                        TextButton(
                          style: TextButton.styleFrom(foregroundColor: AppColors.link),
                          onPressed: _busy || _wait > 0 ? null : _send,
                          child: Text(_wait > 0 ? tr('إرسال رمز جديد ({0})', [_wait]) : tr('إرسال رمز جديد')),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return SheetLock(locked: _busy || _codeStep, child: page);
  }
}
