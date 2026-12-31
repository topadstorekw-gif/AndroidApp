import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/store_settings.dart';
import '../core/theme.dart';
import 'forms.dart';
import 'keyboard.dart';

/// نتيجة «نسيت كلمة المرور»: رسالة للعرض في نموذج الدخول، والبريد لتعبئته
typedef ForgotResult = ({String message, String? email, bool changed});

/// نافذة من تحت لا تنسحب ولا تتسكر باللمس خارجها أو بالرجوع طول ما [locked] (طلب شغال، أو العميل يكتب الرمز):
/// كانت تتسكر بالغلط وتضيع النتيجة أو خطوة الرمز
class SheetLock extends StatelessWidget {
  const SheetLock({super.key, required this.locked, required this.child});
  final bool locked;
  final Widget child;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !locked,
    // سحب النافذة لا يمر على PopScope، فنأخذه بدلها. النزول داخل المحتوى يبقى
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onVerticalDragUpdate: locked ? (_) {} : null,
      child: child,
    ),
  );
}

/// زر إغلاق واضح للنافذة المقفلة
class SheetClose extends StatelessWidget {
  const SheetClose({super.key, required this.busy});
  final bool busy;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tr('إغلاق'),
    style: IconButton.styleFrom(
      backgroundColor: AppColors.soft,
      disabledBackgroundColor: AppColors.soft,
      foregroundColor: AppColors.text,
      fixedSize: const Size(40, 40),
    ),
    onPressed: busy ? null : () => Navigator.pop(context),
    icon: const Icon(Icons.close, size: 22),
  );
}

/// «نسيت كلمة المرور» مثل الموقع: رابط على البريد، أو رمز على واتساب
/// (يظهر تبويب واتساب فقط إذا فعّله المدير: settings/public.reset_whatsapp)
Future<ForgotResult?> showForgotSheet(
  BuildContext context, {
  String email = '',
  String phone = '',
  String country = 'KW',
  bool byPhone = false,
}) async {
  Map<String, dynamic>? s;
  try {
    s = await StoreSettings.get();
  } catch (_) {}
  if (!context.mounted) return null;
  return showModalBottomSheet<ForgotResult>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.card,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
    builder: (_) => _ForgotSheet(
      email: email,
      phone: phone,
      country: country,
      whatsapp: s?['reset_whatsapp'] == true,
      startPhone: byPhone,
    ),
  );
}

class _ForgotSheet extends StatefulWidget {
  const _ForgotSheet({
    required this.email,
    required this.phone,
    required this.country,
    required this.whatsapp,
    required this.startPhone,
  });

  final String email;
  final String phone;
  final String country;
  final bool whatsapp;
  final bool startPhone;

  @override
  State<_ForgotSheet> createState() => _ForgotSheetState();
}

enum _Step { start, code, password }

class _ForgotSheetState extends State<_ForgotSheet> {
  late final _email = TextEditingController(text: widget.email);
  late final _phone = TextEditingController(text: widget.phone);
  final _code = TextEditingController();
  final _pass = TextEditingController();
  final _pass2 = TextEditingController();
  final _form = GlobalKey<FormState>();
  late bool _byPhone = widget.whatsapp && widget.startPhone;
  late String _country = widget.country;
  _Step _step = _Step.start;
  bool _busy = false;
  String? _error;
  String? _info;
  Map<String, String> _fields = const {};

  @override
  void dispose() {
    for (final c in [_email, _phone, _code, _pass, _pass2]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _run(Future<void> Function() job) async {
    if (!checkForm(_form)) return;
    hideKeyboard();
    setState(() {
      _busy = true;
      _error = null;
      _fields = const {};
    });
    try {
      await job();
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _fields = e.fields;
          _error = e.fields.isEmpty ? e.message : null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Map<String, dynamic> get _phoneBody => {'phone': localPhone(_phone.text), 'phone_country': _country};

  Future<void> _sendEmail() => _run(() async {
    final r = await Api.instance.post('account/forgot', {'email': _email.text.trim()});
    if (!mounted) return;
    Navigator.pop(context, (
      message: tr('{0}\nافتح الرابط من بريدك واختر كلمة مرور جديدة، ثم سجّل دخولك هنا.', [toS(r['message'])]),
      email: _email.text.trim(),
      changed: false,
    ));
  });

  Future<void> _sendCode() => _run(() async {
    final r = await Api.instance.post('account/forgot-phone', _phoneBody);
    if (!mounted) return;
    setState(() {
      _step = _Step.code;
      _info = toS(r['message']);
    });
  });

  Future<void> _verify() => _run(() async {
    await Api.instance.post('account/forgot-phone/verify', {..._phoneBody, 'code': digitsOnly(_code.text)});
    if (!mounted) return;
    setState(() {
      _step = _Step.password;
      _info = null;
    });
  });

  Future<void> _save() => _run(() async {
    final r = await Api.instance.post('account/reset', {'password': _pass.text, 'password_confirmation': _pass2.text});
    if (!mounted) return;
    Navigator.pop(context, (
      message: toS(r['message']).isEmpty ? tr('تم تغيير كلمة المرور بنجاح. سجّل دخولك') : toS(r['message']),
      email: toS(r['email']).isEmpty ? null : toS(r['email']),
      changed: true,
    ));
  });

  @override
  Widget build(BuildContext context) {
    final title = Text(
      _step == _Step.password ? tr('كلمة مرور جديدة') : tr('نسيت كلمة المرور؟'),
      style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
    );
    final page = TapToHideKeyboard(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 18, 20, 18 + MediaQuery.viewInsetsOf(context).bottom),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Form(
              key: _form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_step == _Step.start)
                    title
                  else
                    Row(
                      children: [
                        Expanded(child: title),
                        SheetClose(busy: _busy),
                      ],
                    ),
                  const SizedBox(height: 12),
                  if (widget.whatsapp && _step == _Step.start) ...[
                    SegmentedButton<bool>(
                      showSelectedIcon: false,
                      segments: [
                        ButtonSegment(value: false, label: Text(tr('البريد الإلكتروني'))),
                        ButtonSegment(value: true, label: Text(tr('واتساب'))),
                      ],
                      selected: {_byPhone},
                      onSelectionChanged: (v) => setState(() {
                        _byPhone = v.first;
                        _error = null;
                        _fields = const {};
                      }),
                    ),
                    const SizedBox(height: 14),
                  ],
                  FormMessage(_error),
                  FormMessage(_info, success: true),
                  ..._body(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return SheetLock(locked: _busy || _step != _Step.start, child: page);
  }

  List<Widget> _body() {
    switch (_step) {
      case _Step.start when !_byPhone:
        return [
          Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Text(
              tr('اكتب بريدك الإلكتروني، ونرسل لك رابطاً لاختيار كلمة مرور جديدة.'),
              style: TextStyle(color: AppColors.muted, height: 1.5),
            ),
          ),
          AppField(
            controller: _email,
            label: tr('البريد الإلكتروني'),
            keyboard: TextInputType.emailAddress,
            ltr: true,
            serverError: _fields['email'],
            validator: (v) => validEmail(v ?? '') ? null : tr('اكتب بريداً إلكترونياً صحيحاً'),
          ),
          BusyButton(label: tr('إرسال الرابط'), busy: _busy, onPressed: _sendEmail),
        ];
      case _Step.start:
        return [
          Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Text(
              tr('اكتب رقم جوالك المسجّل في حسابك، ونرسل لك رمزاً من 6 أرقام على واتساب.'),
              style: TextStyle(color: AppColors.muted, height: 1.5),
            ),
          ),
          PhoneInput(
            controller: _phone,
            country: _country,
            onCountry: (c) => setState(() => _country = c),
            serverError: _fields['phone'],
          ),
          BusyButton(label: tr('إرسال الرمز'), busy: _busy, onPressed: _sendCode),
        ];
      case _Step.code:
        return [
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
          BusyButton(label: tr('تأكيد الرمز'), busy: _busy, onPressed: _verify),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.link),
            onPressed: _busy
                ? null
                : () => setState(() {
                    _step = _Step.start;
                    _info = null;
                    _code.clear();
                  }),
            child: Text(tr('تغيير الرقم أو إرسال رمز جديد')),
          ),
        ];
      case _Step.password:
        return [
          PasswordField(controller: _pass, isNew: true, validator: passwordRule, serverError: _fields['password']),
          PasswordField(
            controller: _pass2,
            label: tr('تأكيد كلمة المرور'),
            isNew: true,
            validator: (v) => v == _pass.text ? null : tr('كلمتا المرور غير متطابقتين'),
          ),
          BusyButton(label: tr('حفظ كلمة المرور'), busy: _busy, onPressed: _save),
        ];
    }
  }
}
