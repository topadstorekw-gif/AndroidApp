import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/auth.dart';
import '../core/biometric.dart';
import '../core/countries.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/store_settings.dart';
import '../core/theme.dart';
import '../widgets/auth_designs.dart';
import '../widgets/common.dart';
import '../widgets/forgot_sheet.dart';
import '../widgets/app_gate.dart' show applyStoreLook;
import '../widgets/forms.dart';
import '../widgets/keyboard.dart';
import '../widgets/whatsapp_login.dart';
import 'info_page_screen.dart';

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

  /// الشكل من لوحة التحكم، ويثبت طول ما الصفحة مفتوحة (0 = الحالي)
  final _design = AuthDesigns.style.value;

  /// الشكل 4: رقم السؤال. الشكل 7: 0 اختيار الطريقة، 1 الخانات
  int _step = 0;

  void _switch(bool register) {
    if (_busy) return;
    setState(() {
      _register = register;
      _step = 0;
    });
  }

  /// طلب الدخول أو إنشاء الحساب شغال: التبويبات وأزرار التبديل مقفلة حتى يصل الرد
  bool _busy = false;

  void _setBusy(bool v) {
    if (mounted && v != _busy) setState(() => _busy = v);
  }

  /// دخل العميل: الصفحة نفسها تتسكر ولو تغيّر النموذج داخلها، أو كانت قائمة الدول مفتوحة فوقها
  void _done(String message) {
    if (!mounted) return;
    final route = ModalRoute.of(context);
    if (route == null || !route.isActive) return; // أغلقها العميل قبل وصول الرد
    toast(context, message);
    Navigator.of(context)
      ..popUntil((r) => identical(r, route))
      ..pop(true);
  }

  void _verify(String email, {required bool justRegistered}) {
    if (!mounted) return;
    final route = ModalRoute.of(context);
    if (route != null && route.isActive) Navigator.of(context).popUntil((r) => identical(r, route));
    setState(() {
      _busy = false;
      _verifyEmail = email;
      _justRegistered = justRegistered;
    });
  }

  void _goStep(int v) => setState(() => _step = v);

  Widget _formOf() => _register
      ? _RegisterForm(
          key: ValueKey('reg${_waRegister?.phone ?? ''}'),
          design: _design,
          step: _step,
          onStep: _goStep,
          onSwitch: _switch,
          prefill: _waRegister,
          onBusy: _setBusy,
          onDone: _done,
          onVerify: (email) => _verify(email, justRegistered: true),
        )
      : _LoginForm(
          key: const ValueKey('login'),
          design: _design,
          step: _step,
          onStep: _goStep,
          onSwitch: _switch,
          email: _loginEmail,
          onBusy: _setBusy,
          onDone: _done,
          onUnverified: (email) => _verify(email, justRegistered: false),
          onRegister: (phone, country, message) => setState(() {
            _waRegister = (phone: phone, country: country, message: message);
            _register = true;
            _step = 0;
          }),
        );

  /// الأشكال 1 و2 و4 و6 و7 و12 و15 و16 (تفعيل الحساب بالشكل الحالي دائماً)
  Widget _designed() {
    void back() => _step > 0 ? _goStep(_step - 1) : Navigator.pop(context, false);
    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (done, _) {
        if (!done) back();
      },
      child: Scaffold(
        body: AuthShell(
          design: _design,
          register: _register,
          step: _step,
          steps: _register ? 5 : 2,
          onClose: back,
          onSwitch: _switch,
          busy: _busy,
          child: _formOf(),
        ),
      ),
    );
  }

  /// بعد إنشاء حساب يحتاج تفعيل، أو محاولة دخول بحساب غير مفعّل
  String? _verifyEmail;
  bool _justRegistered = false;

  /// بعد تفعيل الحساب: البريد معبّأ في نموذج الدخول
  String _loginEmail = '';

  /// رقم تحقق بواتساب وليس له حساب ← صفحة فتح حساب بالرقم معبّأ
  ({String phone, String country, String message})? _waRegister;

  @override
  Widget build(BuildContext context) {
    if (_design != 0 && _verifyEmail == null) return _designed();
    return Scaffold(
      backgroundColor: AppColors.card,
      appBar: AppBar(
        leading: IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context, false)),
        title: Text(_verifyEmail != null ? tr('تفعيل الحساب') : (_register ? tr('إنشاء حساب') : tr('تسجيل الدخول'))),
      ),
      body: SafeArea(
        child: TapToHideKeyboard(
          child: ListView(
            padding: EdgeInsets.fromLTRB(wideSide(context, 560, 20), 20, wideSide(context, 560, 20), 32),
            children: [
              Center(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image.asset('assets/logo.png', width: 72, height: 72),
                ),
              ),
              const SizedBox(height: 20),
              if (_verifyEmail != null)
                _VerifyPanel(
                  email: _verifyEmail!,
                  justRegistered: _justRegistered,
                  onBack: () => setState(() {
                    _loginEmail = _verifyEmail!;
                    _verifyEmail = null;
                    _register = false;
                    _step = 0;
                  }),
                )
              else ...[
                _Toggle(register: _register, onChanged: _busy ? null : _switch),
                const SizedBox(height: 20),
                AnimatedSwitcher(duration: const Duration(milliseconds: 200), child: _formOf()),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Toggle extends StatelessWidget {
  const _Toggle({required this.register, required this.onChanged});

  final bool register;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    Widget tab(String label, bool value) {
      final selected = register == value;
      return Expanded(
        child: GestureDetector(
          onTap: onChanged == null ? null : () => onChanged!(value),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(vertical: 11),
            decoration: BoxDecoration(
              color: selected ? AppColors.card : Colors.transparent,
              borderRadius: BorderRadius.circular(9),
              boxShadow: selected
                  ? const [BoxShadow(color: Color(0x22000000), blurRadius: 4, offset: Offset(0, 1))]
                  : null,
            ),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? AppColors.text : AppColors.muted,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(12)),
      child: Row(children: [tab(tr('تسجيل الدخول'), false), tab(tr('حساب جديد'), true)]),
    );
  }
}

class _LoginForm extends StatefulWidget {
  const _LoginForm({
    super.key,
    required this.onUnverified,
    required this.onRegister,
    required this.design,
    required this.step,
    required this.onStep,
    required this.onSwitch,
    required this.onBusy,
    required this.onDone,
    this.email = '',
  });

  /// البريد معروف من تفعيل الحساب
  final String email;
  final ValueChanged<bool> onBusy;

  /// دخل العميل (الرسالة للعرض): الصفحة تتولى الإغلاق، ولو راح النموذج
  final ValueChanged<String> onDone;

  final int design;
  final int step;
  final ValueChanged<int> onStep;
  final ValueChanged<bool> onSwitch;

  final ValueChanged<String> onUnverified;
  final void Function(String phone, String country, String message) onRegister;

  @override
  State<_LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends State<_LoginForm> {
  final _form = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.email);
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

  /// الدخول عن طريق واتساب (settings/public.login_whatsapp)
  bool _wa = false;

  @override
  void initState() {
    super.initState();
    _loadBio();
    StoreSettings.get()
        .then((s) {
          // شكل جديد من لوحة التحكم: يُحفظ الآن ويظهر أول ما تنفتح الصفحة مرة ثانية (المفتوحة ما تتغير)
          applyStoreLook(s);
          if (mounted && s['login_whatsapp'] == true) setState(() => _wa = true);
        })
        .catchError((_) {});
  }

  Future<void> _whatsApp() async {
    hideKeyboard(); // حتى ما ترجع تنفتح بعد النافذة
    final r = await showWhatsAppLogin(context, phone: _byPhone ? localPhone(_phone.text) : '', country: _country);
    if (r == null || !mounted) return;
    switch (r.kind) {
      case 'login':
        widget.onDone(r.message.isEmpty ? tr('أهلاً بعودتك!') : r.message);
      case 'register':
        widget.onRegister(r.phone, r.country, r.message);
      case 'unverified':
        widget.onUnverified(r.email);
    }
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
    if (c == null || !mounted || _busy) return;
    await _login(
      email: toS(c['email']).isEmpty ? null : toS(c['email']),
      phone: toS(c['phone']).isEmpty ? null : toS(c['phone']),
      country: toS(c['country']).isEmpty ? null : toS(c['country']),
      password: toS(c['password']),
      fromBio: true,
    );
  }

  /// الرجوع خطوة يمسح رسالة الخطوة اللي بعدها
  @override
  void didUpdateWidget(_LoginForm old) {
    super.didUpdateWidget(old);
    if (widget.step < old.step) _error = null;
  }

  @override
  void dispose() {
    _email.dispose();
    _phone.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return; // زر «تم» في لوحة المفاتيح والطلب شغال
    if (!checkForm(_form)) return;
    // «خطوة بخطوة»: البريد أو الرقم أول، ثم كلمة المرور
    if (widget.design == 4 && widget.step == 0) {
      setState(() => _error = _notice = null);
      return widget.onStep(1);
    }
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
    final page = widget; // الرد يوصل للصفحة ولو راح النموذج
    page.onBusy(true);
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
      if (mounted && !fromBio && _bioDevice) {
        final same = _bio != null && (_bio!['email'] == email && _bio!['phone'] == phone);
        // نفس الحساب: نحدّث كلمة المرور المحفوظة بهدوء. حساب آخر أو لا شيء محفوظ: نسأل
        if (same || await _askBio()) {
          await Biometric.save(email: email, phone: phone, country: country, password: password);
        }
      }
      page.onDone(msg.isEmpty ? tr('أهلاً بعودتك!') : msg);
    } on ApiException catch (e) {
      if (e.code == 'unverified') return page.onUnverified(e.email ?? email ?? '');
      page.onBusy(false);
      if (!mounted) return;
      if (fromBio && (e.status == 401 || e.status == 422)) {
        // تغيّرت كلمة المرور: نوقف الدخول بالبصمة حتى يدخل بكلمة المرور الجديدة
        await Biometric.clear();
        if (!mounted) return;
        setState(() {
          _bio = null;
          _byPhone = phone != null;
          if (email != null) _email.text = email;
          if (phone != null) _phone.text = phone;
          if (country != null) _country = country;
        });
        // الحساب معبّأ: مباشرة على كلمة المرور
        if (widget.design == 4 || widget.design == 7) widget.onStep(1);
      }
      setState(() {
        _busy = false;
        _error = fromBio && (e.status == 401 || e.status == 422)
            ? tr('تغيّرت كلمة المرور. ادخل بكلمة المرور الجديدة ثم فعّل {0} من جديد.', [_bioLabel])
            : e.message;
      });
    } catch (_) {
      page.onBusy(false);
      if (mounted) {
        setState(() {
          _busy = false;
          _error = tr('حدث خطأ. حاول مرة أخرى.');
        });
      }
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
  final _noticeKey = GlobalKey();

  Future<void> _forgot() async {
    hideKeyboard(); // حتى ما ترجع تنفتح وتغطي رسالة «افتح الرابط من بريدك»
    final r = await showForgotSheet(
      context,
      email: _byPhone ? '' : _email.text.trim(),
      phone: localPhone(_phone.text),
      country: _country,
      byPhone: _byPhone,
    );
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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = _noticeKey.currentContext;
      if (c != null) showInPage(c);
    });
  }

  /// نموذج الدخول بأشكال لوحة التحكم (AuthDesigns): نفس الخانات والأزرار والفحص، والشكل فقط يختلف
  Widget _designed(BuildContext context) {
    final d = widget.design, p = AuthPal(d);
    if (d == 7 && widget.step == 0) return _chooser(p);
    final steps = d == 4, first = widget.step == 0;
    final numbered = d == 12;
    final id = _byPhone
        ? AuthField(
            key: const ValueKey('tel'),
            pal: p,
            controller: _phone,
            label: numbered ? tr('اكتب رقم جوالك') : tr('رقم الجوال'),
            hint: countryOf(_country).hint,
            icon: Icons.smartphone_rounded,
            keyboard: TextInputType.phone,
            autofill: const [AutofillHints.telephoneNumberNational],
            validator: phoneRule(_country),
            country: _country,
            onCountry: (v) => setState(() => _country = v),
            number: numbered ? 1 : null,
            showLabel: !steps,
            onSubmit: steps ? _submit : null,
          )
        : AuthField(
            key: const ValueKey('mail'),
            pal: p,
            controller: _email,
            label: numbered ? tr('اكتب بريدك') : tr('البريد الإلكتروني'),
            hint: 'name@example.com',
            icon: Icons.mail_rounded,
            keyboard: TextInputType.emailAddress,
            autofill: const [AutofillHints.email],
            validator: (v) => validEmail(v ?? '') ? null : tr('اكتب بريداً إلكترونياً صحيحاً'),
            number: numbered ? 1 : null,
            showLabel: !steps,
            onSubmit: steps ? _submit : null,
          );
    final pass = AuthField(
      key: const ValueKey('pass'),
      pal: p,
      controller: _password,
      label: numbered ? tr('اكتب كلمة المرور') : tr('كلمة المرور'),
      hint: tr('كلمة المرور'),
      icon: Icons.lock_rounded,
      secret: true,
      autofill: const [AutofillHints.password],
      validator: (v) => (v ?? '').isEmpty ? tr('اكتب كلمة المرور') : null,
      number: numbered ? 2 : null,
      showLabel: !steps,
      focus: steps,
      onSubmit: _submit,
    );
    Widget small(String label, VoidCallback tap) => AuthButton(
      label: label,
      height: 42,
      size: 14,
      bg: p.chip,
      fg: p.text,
      line: p.plainLine,
      onPressed: _busy ? null : tap,
    );
    final way = small(_byPhone ? tr('الدخول بالبريد') : tr('الدخول برقم الجوال'), () {
      setState(() => _byPhone = !_byPhone);
    });
    final forgot = small(tr('نسيت كلمة المرور؟'), _forgot);
    final go = AuthButton(
      label: steps && first ? tr('التالي') : tr('تسجيل الدخول'),
      bg: p.go,
      fg: p.onGo,
      busy: _busy,
      leading: numbered ? const AuthNumber(3, onButton: true) : null,
      onPressed: _submit,
    );
    final pair = d == 12 || d == 15 || d == 16; // واتساب والبصمة جنب بعض
    final others = !steps || first;
    return AutofillGroup(
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (steps)
              AuthQuestion(
                pal: p,
                title: first ? (_byPhone ? tr('وش رقم جوالك؟') : tr('وش بريدك؟')) : tr('كلمة المرور'),
                sub: first ? tr('عشان ندخلك حسابك') : null,
                who: first
                    ? null
                    : (_byPhone ? '+${countryOf(_country).dial} ${localPhone(_phone.text)}' : _email.text.trim()),
                onWho: _busy ? null : () => widget.onStep(0),
              ),
            if (others) id,
            if (!steps || !first) pass,
            const SizedBox(height: 8),
            if (steps)
              first ? way : forgot
            else
              Row(
                children: [
                  Expanded(child: way),
                  const SizedBox(width: 8),
                  Expanded(child: forgot),
                ],
              ),
            AuthNote(_notice, key: _noticeKey, pal: p, success: true),
            AuthNote(_error, pal: p),
            const SizedBox(height: 10),
            if (_bio != null && !pair && others)
              Row(
                children: [
                  Expanded(child: go),
                  const SizedBox(width: 10),
                  IconButton.filled(
                    tooltip: tr('الدخول ب{0}', [_bioLabel]),
                    style: IconButton.styleFrom(
                      fixedSize: const Size(50, 50),
                      backgroundColor: p.plain,
                      foregroundColor: p.dark ? p.icon : p.text,
                      side: BorderSide(color: p.plainLine),
                    ),
                    icon: Icon(_bioIcon, size: 26),
                    onPressed: _busy ? null : _bioLogin,
                  ),
                ],
              )
            else
              go,
            // 6 عنده تبويب فوق، و15 عنده القسم الأصفر تحت
            if (others && d != 6 && d != 15) ...[const SizedBox(height: 10), _newAccount(p)],
            if (others && (_wa || pair && _bio != null)) ...[
              AuthOr(pal: p, text: pair ? tr('أو ادخل بـ') : tr('أو')),
              Row(
                children: [
                  if (_wa)
                    Expanded(
                      child: AuthWhatsApp(pal: p, short: pair && _bio != null, onPressed: _busy ? null : _whatsApp),
                    ),
                  if (_wa && pair && _bio != null) const SizedBox(width: 9),
                  if (pair && _bio != null) Expanded(child: _bioButton(p)),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  IconData get _bioIcon => _bioLabel == tr('بصمة الوجه') ? Icons.face_rounded : Icons.fingerprint;

  Widget _bioButton(AuthPal p) => AuthButton(
    label: _bioLabel,
    size: 15,
    bg: p.plain,
    fg: p.text,
    line: p.plainLine,
    leading: Icon(_bioIcon, size: 22, color: p.dark ? p.icon : p.text),
    onPressed: _busy ? null : _bioLogin,
  );

  /// نفس زر تسجيل الدخول بلون ثاني (طلب المالك: أزرار وليس نصاً)
  Widget _newAccount(AuthPal p) => AuthButton(
    label: tr('افتح حساب جديد'),
    bg: p.alt,
    fg: p.onAlt,
    onPressed: _busy ? null : () => widget.onSwitch(true),
  );

  /// الشكل 7: يختار طريقة الدخول أول
  Widget _chooser(AuthPal p) {
    void open(bool phone) {
      setState(() => _byPhone = phone);
      widget.onStep(1);
    }

    final phone = AuthButton(
      label: tr('رقم الجوال'),
      size: 15,
      bg: p.plain,
      fg: p.text,
      line: p.plainLine,
      leading: Icon(Icons.smartphone_rounded, size: 21, color: p.icon),
      onPressed: _busy ? null : () => open(true),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AuthNote(_error, pal: p),
        const SizedBox(height: 12),
        AuthButton(
          label: tr('الدخول بالبريد'),
          bg: p.go,
          fg: p.onGo,
          busy: _busy,
          leading: Icon(Icons.mail_rounded, size: 21, color: p.onGo),
          onPressed: () => open(false),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: phone),
            if (_wa) ...[
              const SizedBox(width: 10),
              Expanded(
                child: AuthWhatsApp(pal: p, short: true, onPressed: _busy ? null : _whatsApp),
              ),
            ],
          ],
        ),
        if (_bio != null) ...[const SizedBox(height: 10), _bioButton(p)],
        const SizedBox(height: 10),
        _newAccount(p),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.design != 0) return _designed(context);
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
              // «التالي» في لوحة المفاتيح يروح لكلمة المرور، مو لهذا الزر
              child: ExcludeFocus(
                child: TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: AppColors.link, padding: EdgeInsets.zero),
                  onPressed: _busy ? null : () => setState(() => _byPhone = !_byPhone),
                  icon: Icon(_byPhone ? Icons.alternate_email : Icons.smartphone, size: 18),
                  label: Text(_byPhone ? tr('الدخول بالبريد الإلكتروني') : tr('الدخول برقم الجوال')),
                ),
              ),
            ),
            const SizedBox(height: 4),
            PasswordField(
              controller: _password,
              validator: (v) => (v ?? '').isEmpty ? tr('اكتب كلمة المرور') : null,
              onSubmit: _submit,
            ),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(
                style: TextButton.styleFrom(foregroundColor: AppColors.link),
                onPressed: _busy ? null : _forgot,
                child: Text(tr('نسيت كلمة المرور؟')),
              ),
            ),
            const SizedBox(height: 8),
            FormMessage(_notice, key: _noticeKey, success: true),
            FormMessage(_error),
            BusyButton(label: tr('تسجيل الدخول'), busy: _busy, onPressed: _submit),
            if (_wa) ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Row(
                  children: [
                    const Expanded(child: Divider()),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Text(tr('أو'), style: TextStyle(color: AppColors.muted)),
                    ),
                    const Expanded(child: Divider()),
                  ],
                ),
              ),
              WhatsAppLoginButton(onPressed: _busy ? null : _whatsApp),
            ],
          ],
        ),
      ),
    );
  }
}

class _RegisterForm extends StatefulWidget {
  const _RegisterForm({
    super.key,
    required this.onVerify,
    required this.design,
    required this.step,
    required this.onStep,
    required this.onSwitch,
    required this.onBusy,
    required this.onDone,
    this.prefill,
  });

  final ValueChanged<bool> onBusy;
  final ValueChanged<String> onDone;

  final int design;
  final int step;
  final ValueChanged<int> onStep;
  final ValueChanged<bool> onSwitch;

  final ValueChanged<String> onVerify;

  /// من الدخول بواتساب: الرقم المؤكَّد وليس له حساب
  final ({String phone, String country, String message})? prefill;

  @override
  State<_RegisterForm> createState() => _RegisterFormState();
}

class _RegisterFormState extends State<_RegisterForm> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  late final _phone = TextEditingController(text: widget.prefill?.phone ?? '');
  final _password = TextEditingController();
  final _password2 = TextEditingController();
  late String _country = widget.prefill?.country ?? 'KW';
  bool _terms = false;
  bool _busy = false;
  String? _error;
  Map<String, String> _fields = {};

  /// الرجوع خطوة يمسح رسالة الخطوة اللي بعدها، إلا إذا الخطأ من المتجر هو اللي رجّعنا
  bool _keepError = false;

  @override
  void didUpdateWidget(_RegisterForm old) {
    super.didUpdateWidget(old);
    if (widget.step < old.step && !_keepError) _error = null;
    _keepError = false;
  }

  @override
  void dispose() {
    for (final c in [_name, _email, _phone, _password, _password2]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return; // زر «تم» في لوحة المفاتيح والطلب شغال
    setState(() => _fields = {});
    if (!checkForm(_form)) return;
    // «خطوة بخطوة»: سؤال سؤال حتى آخر خانة
    if (widget.design == 4 && widget.step < 4) {
      setState(() => _error = null);
      return widget.onStep(widget.step + 1);
    }
    if (!_terms) {
      setState(() => _error = tr('يجب الموافقة على الشروط والأحكام.'));
      return;
    }
    final page = widget; // الرد يوصل للصفحة ولو راح النموذج
    page.onBusy(true);
    setState(() {
      _busy = true;
      _error = null;
    });
    final email = _email.text.trim();
    try {
      final r = await context.read<Auth>().register(
        name: _name.text.trim(),
        email: email,
        phoneCountry: _country,
        phone: localPhone(_phone.text),
        password: _password.text,
      );
      if (r == RegisterResult.verifyEmail) {
        page.onVerify(email.toLowerCase());
      } else {
        page.onDone(tr('تم إنشاء حسابك. أهلاً بك!'));
      }
    } on ApiException catch (e) {
      page.onBusy(false);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.message;
        _fields = e.fields;
      });
      // خطأ في خانة سابقة: يرجع لها
      final bad = _order.indexWhere(e.fields.containsKey);
      if (widget.design == 4 && bad >= 0) {
        _keepError = true;
        widget.onStep(bad);
      }
    } catch (_) {
      page.onBusy(false);
      if (mounted) {
        setState(() {
          _busy = false;
          _error = tr('حدث خطأ. حاول مرة أخرى.');
        });
      }
    }
  }

  static const _order = ['full_name', 'email', 'phone', 'password'];

  /// نموذج الحساب الجديد بأشكال لوحة التحكم (AuthDesigns)
  Widget _designed(BuildContext context) {
    final d = widget.design, p = AuthPal(d);
    final steps = d == 4, last = widget.step == 4;
    AuthField field(
      int i,
      TextEditingController c,
      String label,
      String hint,
      IconData icon,
      String? Function(String?) rule, {
      TextInputType? keyboard,
      String? autofill,
      bool phone = false,
    }) => AuthField(
      key: ValueKey('r$i'),
      pal: p,
      controller: c,
      label: label,
      hint: hint,
      icon: icon,
      validator: rule,
      keyboard: keyboard,
      ltr: i > 0,
      secret: i > 2,
      autofill: autofill == null ? null : [autofill],
      serverError: i < 4 ? _fields[_order[i]] : null,
      country: phone ? _country : null,
      onCountry: phone ? (v) => setState(() => _country = v) : null,
      number: d == 12 ? i + 1 : null,
      watch: i == 4 ? _password : null,
      showLabel: !steps,
      focus: steps && i > 0,
      onSubmit: steps || i == 4 ? _submit : null,
    );
    final fields = [
      field(
        0,
        _name,
        tr('الاسم الكامل'),
        tr('اسمك'),
        Icons.person_rounded,
        (v) => (v ?? '').trim().length < 2 ? tr('اكتب اسمك') : null,
        autofill: AutofillHints.name,
      ),
      field(
        1,
        _email,
        tr('البريد الإلكتروني'),
        'name@example.com',
        Icons.mail_rounded,
        (v) => validEmail(v ?? '') ? null : tr('اكتب بريداً إلكترونياً صحيحاً'),
        keyboard: TextInputType.emailAddress,
        autofill: AutofillHints.email,
      ),
      field(
        2,
        _phone,
        tr('رقم الجوال'),
        countryOf(_country).hint,
        Icons.smartphone_rounded,
        phoneRule(_country),
        keyboard: TextInputType.phone,
        autofill: AutofillHints.telephoneNumberNational,
        phone: true,
      ),
      field(
        3,
        _password,
        tr('كلمة المرور'),
        tr('كلمة المرور'),
        Icons.lock_rounded,
        passwordRule,
        autofill: AutofillHints.newPassword,
      ),
      field(
        4,
        _password2,
        tr('تأكيد كلمة المرور'),
        tr('اكتبها مرة ثانية'),
        Icons.lock_rounded,
        (v) => (v ?? '').isNotEmpty && v == _password.text ? null : tr('كلمتا المرور غير متطابقتين'),
        autofill: AutofillHints.newPassword,
      ),
    ];
    final (title, sub) = switch (widget.step) {
      0 => (tr('وش اسمك؟'), tr('نكتبه على طلباتك')),
      1 => (tr('وش بريدك؟'), tr('نرسل عليه فواتيرك')),
      2 => (tr('ورقم جوالك؟'), tr('يتصل عليه المندوب')),
      3 => (tr('اختر كلمة مرور'), tr('8 أحرف على الأقل، وفيها حرف ورقم.')),
      _ => (tr('اكتبها مرة ثانية'), tr('للتأكيد')),
    };
    return AutofillGroup(
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (steps) AuthQuestion(pal: p, title: title, sub: sub),
            if (widget.prefill != null && (!steps || widget.step == 0))
              AuthNote(
                widget.prefill!.message.isEmpty
                    ? tr('لا يوجد حساب بهذا الرقم. افتح حسابك الآن.')
                    : widget.prefill!.message,
                pal: p,
                success: true,
              ),
            if (steps)
              fields[widget.step]
            else
              for (final (i, f) in fields.indexed) ...[
                f,
                if (i == 3)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(top: 5, start: 4),
                    child: Text(
                      tr('8 أحرف على الأقل، وفيها حرف ورقم.'),
                      style: TextStyle(color: p.muted, fontSize: 13),
                    ),
                  ),
              ],
            if (!steps || last) _termsRow(p) else const SizedBox(height: 6),
            AuthNote(_error, pal: p),
            const SizedBox(height: 8),
            AuthButton(
              label: steps && !last ? tr('التالي') : tr('إنشاء الحساب'),
              bg: p.go,
              fg: p.onGo,
              busy: _busy,
              onPressed: _submit,
            ),
            if (d != 6 && d != 15 && (!steps || widget.step == 0)) ...[
              const SizedBox(height: 10),
              AuthButton(
                label: tr('عندي حساب، سجّل دخولي'),
                bg: p.alt,
                fg: p.onAlt,
                onPressed: _busy ? null : () => widget.onSwitch(false),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _termsRow(AuthPal p) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Row(
      children: [
        Checkbox(
          value: _terms,
          onChanged: (v) => setState(() => _terms = v ?? false),
          activeColor: p.dark ? p.go : p.text,
          checkColor: p.dark ? p.onGo : Colors.white,
          side: BorderSide(color: p.dark || p.sun ? p.muted : const Color(0xFF8A9198), width: 1.6),
        ),
        Expanded(
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _terms = !_terms),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(tr('أوافق على '), style: TextStyle(color: p.text, fontSize: 14.5)),
                ),
              ),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => openInfoPage(context, '/page/terms', title: tr('الشروط والأحكام')),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    tr('الشروط والأحكام'),
                    style: TextStyle(
                      color: p.link,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      decoration: TextDecoration.underline,
                      decorationColor: p.link,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (widget.design != 0) return _designed(context);
    return AutofillGroup(
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.prefill != null)
              FormMessage(
                widget.prefill!.message.isEmpty
                    ? tr('لا يوجد حساب بهذا الرقم. افتح حسابك الآن.')
                    : widget.prefill!.message,
                success: true,
              ),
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
            Text(tr('8 أحرف على الأقل، وفيها حرف ورقم.'), style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
            const SizedBox(height: 10),
            InkWell(
              onTap: () => setState(() => _terms = !_terms),
              child: Row(
                children: [
                  Checkbox(value: _terms, onChanged: (v) => setState(() => _terms = v ?? false)),
                  Text(tr('أوافق على ')),
                  GestureDetector(
                    onTap: () => openInfoPage(context, '/page/terms', title: tr('الشروط والأحكام')),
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
