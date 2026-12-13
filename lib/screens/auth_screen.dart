import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/auth.dart';
import '../core/biometric.dart';
import '../core/countries.dart';
import '../core/config.dart';
import '../core/i18n.dart';
import '../core/links.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import '../widgets/forgot_sheet.dart';
import '../widgets/forms.dart';

/// يفتح شاشة الدخول ويرجع true إذا دخل العميل
Future<bool> openAuth(BuildContext context, {bool register = false}) async {
  final r = await Navigator.of(context)
      .push<bool>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => AuthScreen(startWithRegister: register)));
  return r == true;
}

/// تسجيل الدخول وإنشاء حساب
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, this.startWithRegister = false});

  final bool startWithRegister;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  late bool _register = widget.startWithRegister;

  /// بعد إنشاء حساب يحتاج تفعيل، أو محاولة دخول بحساب غير مفعّل
  String? _verifyEmail;
  bool _justRegistered = false;

  @override
  Widget build(BuildContext context) {
    Widget form(bool register) => AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      child: register
          ? _RegisterForm(
              key: const ValueKey('reg'),
              onVerify: (email) => setState(() {
                _verifyEmail = email;
                _justRegistered = true;
              }),
            )
          : _LoginForm(
              key: const ValueKey('login'),
              onUnverified: (email) => setState(() {
                _verifyEmail = email;
                _justRegistered = false;
              }),
            ),
    );
    // صفحة دخول بأسلوب أمازون: شعار بالأعلى، عنوان كبير، وخياران (دخول / حساب جديد) بأزرار راديو،
    // ونموذج الخيار المختار داخل صندوقه
    return Scaffold(
      backgroundColor: AppColors.card,
      appBar: AppBar(
        backgroundColor: AppColors.card,
        foregroundColor: AppColors.text,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        leading: IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context, false)),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset('assets/logo.png', width: 32, height: 32),
            ),
            const SizedBox(width: 8),
            Text(
              AppConfig.appName,
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.text),
            ),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(3),
          child: Container(
            height: 3,
            decoration: const BoxDecoration(
              gradient: LinearGradient(colors: [Color(0xFFFEBD69), Color(0xFFF3A847), Color(0xFFE77600)]),
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
          children: [
            if (_verifyEmail != null)
              _VerifyPanel(
                email: _verifyEmail!,
                justRegistered: _justRegistered,
                onBack: () => setState(() {
                  _verifyEmail = null;
                  _register = false;
                }),
              )
            else ...[
              Text(
                _register ? tr('إنشاء حساب') : tr('أهلاً بك'),
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w600, height: 1.3, color: AppColors.text),
              ),
              const SizedBox(height: 4),
              Text(
                _register
                    ? tr('أنشئ حسابك خلال دقيقة وتابع طلباتك وعروضك الخاصة.')
                    : tr('سجّل دخولك لمتابعة طلباتك، المفضلة والعروض الخاصة بك.'),
                style: TextStyle(fontSize: 14, color: AppColors.muted, height: 1.5),
              ),
              const SizedBox(height: 18),
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.border),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Option(
                      selected: !_register,
                      title: tr('تسجيل الدخول'),
                      subtitle: tr('لديك حساب بالفعل؟'),
                      onTap: () => setState(() => _register = false),
                      child: _register ? null : form(false),
                    ),
                    Divider(height: 1, thickness: 1, color: AppColors.border),
                    _Option(
                      selected: _register,
                      title: tr('إنشاء حساب'),
                      subtitle: tr('جديد على المتجر؟'),
                      onTap: () => setState(() => _register = true),
                      child: _register ? form(true) : null,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Icon(Icons.lock_outline_rounded, size: 16, color: AppColors.muted),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      tr('اتصالك بالمتجر آمن ومشفّر.'),
                      style: TextStyle(fontSize: 12.5, color: AppColors.muted),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              const Divider(height: 1),
              const SizedBox(height: 14),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 18,
                children: [
                  for (final (label, path) in [
                    (tr('الشروط والأحكام'), '/page/terms'),
                    (tr('سياسة الخصوصية'), '/page/privacy'),
                    (tr('تواصل معنا'), '/page/contact'),
                  ])
                    InkWell(
                      onTap: () => openExternal(Api.page(path)),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Text(label, style: TextStyle(fontSize: 13, color: AppColors.link)),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Center(
                child: Text('© ${AppConfig.appName}', style: TextStyle(fontSize: 11.5, color: AppColors.muted)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// خيار بزر راديو برتقالي (أمازون)، والمختار تكون خلفيته رمادية فاتحة ونموذجه بداخله
class _Option extends StatelessWidget {
  const _Option({required this.selected, required this.title, required this.subtitle, required this.onTap, this.child});

  final bool selected;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Widget? child;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 200),
    color: selected ? AppColors.card : AppColors.soft,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            child: Row(
              children: [
                Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.card,
                    border: Border.all(
                      color: selected ? const Color(0xFFE77600) : const Color(0xFF888C8C),
                      width: selected ? 6 : 1.4,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: title,
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                      ),
                      TextSpan(
                        text: '  $subtitle',
                        style: TextStyle(fontSize: 13.5, color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        if (child != null) Padding(padding: const EdgeInsets.fromLTRB(14, 0, 14, 16), child: child),
      ],
    ),
  );
}

class _LoginForm extends StatefulWidget {
  const _LoginForm({super.key, required this.onUnverified});

  final ValueChanged<String> onUnverified;

  @override
  State<_LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends State<_LoginForm> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  bool _byPhone = false;
  String _country = 'KW';
  bool _busy = false;
  String? _error;

  /// الدخول بالبصمة: الحساب المحفوظ (بدون كلمة المرور) ونوع البصمة في الجهاز
  Map<String, dynamic>? _bio;
  bool _bioDevice = false;
  String _bioLabel = tr('البصمة');

  @override
  void initState() {
    super.initState();
    _loadBio();
  }

  Future<void> _loadBio() async {
    final can = await Biometric.available();
    if (!can) return;
    final saved = await Biometric.saved();
    final label = await Biometric.label();
    if (mounted) {
      setState(() {
        _bioDevice = true;
        _bio = saved;
        _bioLabel = label;
      });
    }
  }

  Future<void> _bioLogin() async {
    final c = await Biometric.unlock();
    if (c == null || !mounted) return;
    await _login(
      email: toS(c['email']).isEmpty ? null : toS(c['email']),
      phone: toS(c['phone']).isEmpty ? null : toS(c['phone']),
      country: toS(c['country']).isEmpty ? null : toS(c['country']),
      password: toS(c['password']),
      fromBio: true,
    );
  }

  @override
  void dispose() {
    _email.dispose();
    _phone.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    await _login(
      email: _byPhone ? null : _email.text.trim(),
      phone: _byPhone ? localPhone(_phone.text) : null,
      country: _byPhone ? _country : null,
      password: _password.text,
    );
  }

  Future<void> _login({
    String? email,
    String? phone,
    String? country,
    required String password,
    bool fromBio = false,
  }) async {
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      final msg = await context.read<Auth>().login(
        email: email,
        phone: phone,
        phoneCountry: country,
        password: password,
      );
      if (!mounted) return;
      if (!fromBio && _bioDevice) {
        final same = _bio != null && (_bio!['email'] == email && _bio!['phone'] == phone);
        // نفس الحساب: نحدّث كلمة المرور المحفوظة بهدوء. حساب آخر أو لا شيء محفوظ: نسأل
        if (same || await _askBio()) {
          await Biometric.save(email: email, phone: phone, country: country, password: password);
        }
        if (!mounted) return;
      }
      toast(context, msg.isEmpty ? tr('أهلاً بعودتك!') : msg);
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'unverified') {
        widget.onUnverified(e.email ?? email ?? '');
        return;
      }
      if (fromBio && (e.status == 401 || e.status == 422)) {
        // تغيّرت كلمة المرور: نوقف الدخول بالبصمة حتى يدخل بكلمة المرور الجديدة
        await Biometric.clear();
        if (!mounted) return;
        setState(() {
          _bio = null;
          _byPhone = phone != null;
          if (email != null) _email.text = email;
          if (phone != null) _phone.text = phone;
        });
      }
      setState(() {
        _busy = false;
        _error = fromBio && (e.status == 401 || e.status == 422)
            ? tr('تغيّرت كلمة المرور. ادخل بكلمة المرور الجديدة ثم فعّل {0} من جديد.', [_bioLabel])
            : e.message;
      });
    }
  }

  Future<bool> _askBio() async =>
      await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
          icon: Icon(
            _bioLabel == tr('بصمة الوجه') ? Icons.face_retouching_natural : Icons.fingerprint,
            size: 44,
            color: AppColors.orange,
          ),
          title: Text(tr('الدخول ب{0}؟', [_bioLabel])),
          content: Text(
            tr('في المرة القادمة ادخل لحسابك ب{0} بدون كتابة كلمة المرور. تُحفظ بياناتك مشفّرة في جوالك فقط.', [
              _bioLabel,
            ]),
            style: const TextStyle(height: 1.6),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: Text(tr('ليس الآن'))),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(100, 42)),
              onPressed: () => Navigator.pop(d, true),
              child: Text(tr('تفعيل')),
            ),
          ],
        ),
      ) ??
      false;

  /// رسالة نجاح (بعد تغيير كلمة المرور أو إرسال رابط الاستعادة)
  String? _notice;

  Future<void> _forgot() async {
    final r = await showForgotSheet(context, email: _byPhone ? '' : _email.text.trim(), byPhone: _byPhone);
    if (r == null || !mounted) return;
    setState(() {
      _notice = r.message;
      _error = null;
      if (r.email != null && r.email!.isNotEmpty) {
        _byPhone = false;
        _email.text = r.email!;
      }
      if (r.changed) _password.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return AutofillGroup(
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_bio != null) ...[
              BioLoginButton(
                label: _bioLabel,
                account: toS(_bio!['email']).isNotEmpty
                    ? toS(_bio!['email'])
                    : '+${countryOf(toS(_bio!['country'])).dial} ${toS(_bio!['phone'])}',
                busy: _busy,
                onTap: _bioLogin,
              ),
              Padding(
                padding: EdgeInsets.symmetric(vertical: 14),
                child: Row(
                  children: [
                    Expanded(child: Divider()),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 10),
                      child: Text(tr('أو بكلمة المرور'), style: TextStyle(color: AppColors.muted)),
                    ),
                    Expanded(child: Divider()),
                  ],
                ),
              ),
            ],
            if (_byPhone)
              PhoneInput(controller: _phone, country: _country, onCountry: (v) => setState(() => _country = v))
            else
              AppField(
                controller: _email,
                label: tr('البريد الإلكتروني'),
                keyboard: TextInputType.emailAddress,
                ltr: true,
                action: TextInputAction.next,
                autofill: const [AutofillHints.email],
                validator: (v) => validEmail(v ?? '') ? null : tr('اكتب بريداً إلكترونياً صحيحاً'),
              ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: AppColors.link, padding: EdgeInsets.zero),
                onPressed: () => setState(() => _byPhone = !_byPhone),
                icon: Icon(_byPhone ? Icons.alternate_email : Icons.smartphone, size: 18),
                label: Text(_byPhone ? tr('الدخول بالبريد الإلكتروني') : tr('الدخول برقم الجوال')),
              ),
            ),
            const SizedBox(height: 4),
            PasswordField(controller: _password, validator: (v) => (v ?? '').isEmpty ? tr('اكتب كلمة المرور') : null),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(
                style: TextButton.styleFrom(foregroundColor: AppColors.link),
                onPressed: _forgot,
                child: Text(tr('نسيت كلمة المرور؟')),
              ),
            ),
            const SizedBox(height: 8),
            FormMessage(_notice, success: true),
            FormMessage(_error),
            BusyButton(label: tr('متابعة'), busy: _busy, onPressed: _submit),
          ],
        ),
      ),
    );
  }
}

class _RegisterForm extends StatefulWidget {
  const _RegisterForm({super.key, required this.onVerify});

  final ValueChanged<String> onVerify;

  @override
  State<_RegisterForm> createState() => _RegisterFormState();
}

class _RegisterFormState extends State<_RegisterForm> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _password2 = TextEditingController();
  String _country = 'KW';
  bool _terms = false;
  bool _busy = false;
  String? _error;
  Map<String, String> _fields = {};

  @override
  void dispose() {
    for (final c in [_name, _email, _phone, _password, _password2]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _fields = {});
    if (!(_form.currentState?.validate() ?? false)) return;
    if (!_terms) {
      setState(() => _error = tr('يجب الموافقة على الشروط والأحكام.'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await context.read<Auth>().register(
        name: _name.text.trim(),
        email: _email.text.trim(),
        phoneCountry: _country,
        phone: localPhone(_phone.text),
        password: _password.text,
      );
      if (!mounted) return;
      if (r == RegisterResult.verifyEmail) {
        widget.onVerify(_email.text.trim().toLowerCase());
      } else {
        toast(context, tr('تم إنشاء حسابك. أهلاً بك!'));
        Navigator.pop(context, true);
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.message;
        _fields = e.fields;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AutofillGroup(
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppField(
              controller: _name,
              label: tr('الاسم الكامل'),
              action: TextInputAction.next,
              autofill: const [AutofillHints.name],
              serverError: _fields['full_name'],
              validator: (v) => (v ?? '').trim().length < 2 ? tr('اكتب اسمك') : null,
            ),
            AppField(
              controller: _email,
              label: tr('البريد الإلكتروني'),
              keyboard: TextInputType.emailAddress,
              ltr: true,
              action: TextInputAction.next,
              autofill: const [AutofillHints.email],
              serverError: _fields['email'],
              validator: (v) => validEmail(v ?? '') ? null : tr('اكتب بريداً إلكترونياً صحيحاً'),
            ),
            PhoneInput(
              controller: _phone,
              country: _country,
              onCountry: (v) => setState(() => _country = v),
              serverError: _fields['phone'],
            ),
            PasswordField(
              controller: _password,
              isNew: true,
              validator: passwordRule,
              serverError: _fields['password'],
            ),
            PasswordField(
              controller: _password2,
              label: tr('تأكيد كلمة المرور'),
              isNew: true,
              validator: (v) => v == _password.text ? null : tr('كلمتا المرور غير متطابقتين'),
            ),
            Row(
              children: [
                const Icon(Icons.info_outline_rounded, size: 17, color: Color(0xFF007185)),
                const SizedBox(width: 6),
                Text(tr('8 أحرف على الأقل، وفيها حرف ورقم.'), style: TextStyle(color: AppColors.text, fontSize: 12.5)),
              ],
            ),
            const SizedBox(height: 10),
            InkWell(
              onTap: () => setState(() => _terms = !_terms),
              child: Row(
                children: [
                  Checkbox(value: _terms, onChanged: (v) => setState(() => _terms = v ?? false)),
                  Text(tr('أوافق على ')),
                  GestureDetector(
                    onTap: () => openExternal(Api.page('/page/terms')),
                    child: Text(
                      tr('الشروط والأحكام'),
                      style: TextStyle(color: AppColors.link, decoration: TextDecoration.underline),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            FormMessage(_error),
            BusyButton(label: tr('إنشاء الحساب'), busy: _busy, onPressed: _submit),
          ],
        ),
      ),
    );
  }
}

/// «أرسلنا رابط التفعيل إلى بريدك»
class _VerifyPanel extends StatefulWidget {
  const _VerifyPanel({required this.email, required this.justRegistered, required this.onBack});

  final String email;
  final bool justRegistered;
  final VoidCallback onBack;

  @override
  State<_VerifyPanel> createState() => _VerifyPanelState();
}

class _VerifyPanelState extends State<_VerifyPanel> {
  bool _busy = false;
  String? _msg;
  bool _ok = false;

  Future<void> _resend() async {
    setState(() => _busy = true);
    try {
      final m = await context.read<Auth>().resendVerification(widget.email);
      if (mounted) {
        setState(() {
          _msg = m;
          _ok = true;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _msg = e.toString();
          _ok = false;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Icon(Icons.mark_email_unread_outlined, size: 56, color: AppColors.orange),
      const SizedBox(height: 12),
      Text(
        widget.justRegistered ? tr('خطوة أخيرة!') : tr('حسابك غير مفعّل بعد'),
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 10),
      Text.rich(
        TextSpan(
          children: [
            TextSpan(text: tr('أرسلنا رابط التفعيل إلى\n')),
            TextSpan(
              text: widget.email,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            TextSpan(text: tr('\n\nافتح الرسالة واضغط «تفعيل حسابي»، ثم ارجع هنا وسجّل دخولك.')),
          ],
        ),
        textAlign: TextAlign.center,
        style: TextStyle(height: 1.6, color: AppColors.muted),
      ),
      const SizedBox(height: 20),
      FormMessage(_msg, success: _ok),
      FilledButton(onPressed: widget.onBack, child: Text(tr('فعّلت حسابي، سجّل الدخول'))),
      const SizedBox(height: 10),
      OutlinedButton(
        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
        onPressed: _busy ? null : _resend,
        child: Text(_busy ? tr('جارٍ الإرسال…') : tr('لم تصلك الرسالة؟ أعد الإرسال')),
      ),
    ],
  );
}

/// زر «الدخول بالبصمة / بصمة الوجه» أعلى نموذج الدخول
class BioLoginButton extends StatelessWidget {
  const BioLoginButton({
    super.key,
    required this.label,
    required this.account,
    required this.busy,
    required this.onTap,
  });

  final String label;
  final String account;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.warnBg,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: const BorderSide(color: Color(0xFFF5C26B)),
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: busy ? null : onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(color: AppColors.orange, shape: BoxShape.circle),
              child: Icon(
                label == tr('بصمة الوجه') ? Icons.face_retouching_natural : Icons.fingerprint,
                color: Colors.white,
                size: 30,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tr('الدخول ب{0}', [label]), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  Text(
                    account,
                    textDirection: TextDirection.ltr,
                    style: TextStyle(color: AppColors.muted, fontSize: 13),
                  ),
                ],
              ),
            ),
            Icon(L.en ? Icons.chevron_right_rounded : Icons.chevron_left_rounded, color: AppColors.muted),
          ],
        ),
      ),
    ),
  );
}
