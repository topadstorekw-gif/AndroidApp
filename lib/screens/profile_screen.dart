import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/auth.dart';
import '../core/biometric.dart';
import '../core/i18n.dart';
import '../core/theme.dart';
import '../widgets/account_designs.dart';
import '../widgets/common.dart';
import '../widgets/forms.dart';
import '../widgets/keyboard.dart';

/// معلوماتي: الاسم والجوال (البريد ثابت)
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, this.embedded = false});

  /// داخل تبويبات صفحة حسابي (الشكل 4): بدون صفحة مستقلة، ولا رجوع بعد الحفظ
  final bool embedded;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _form = GlobalKey<FormState>();
  late final Customer _c = context.read<Auth>().customer!;
  late final _name = TextEditingController(text: _c.name);
  late final _phone = TextEditingController(text: _c.phone);
  late String _country = _c.phoneCountry;
  bool _busy = false;
  String? _error;
  Map<String, String> _fields = {};

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _fields = {});
    if (!checkForm(_form)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final msg = await context.read<Auth>().updateProfile(
        name: _name.text.trim(),
        phoneCountry: _country,
        phone: localPhone(_phone.text),
      );
      if (!mounted) return;
      toast(context, msg);
      if (widget.embedded) {
        hideKeyboard();
        setState(() => _busy = false);
      } else {
        Navigator.pop(context);
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
          _fields = e.fields;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = tr('حدث خطأ. حاول مرة أخرى.');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AccountDesigns.on
      ? (widget.embedded ? _fieldsBox() : AcPage(title: Text(tr('معلوماتي')), children: [_fieldsBox()]))
      : _classic();

  Widget _fieldsBox() => acPad(
    Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppField(
            controller: _name,
            label: tr('الاسم الكامل'),
            serverError: _fields['full_name'],
            validator: (v) => (v ?? '').trim().length < 2 ? tr('اكتب اسمك') : null,
          ),
          FieldLabel(tr('البريد الإلكتروني')),
          Container(
            constraints: const BoxConstraints(minHeight: 50),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            alignment: Alignment.centerLeft,
            decoration: BoxDecoration(
              color: Ac.soft,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Ac.line),
            ),
            child: Text(
              _c.email,
              textDirection: TextDirection.ltr,
              style: TextStyle(fontSize: 16, color: Ac.muted),
            ),
          ),
          Padding(padding: const EdgeInsets.fromLTRB(4, 4, 4, 14), child: txm(tr('لا يمكن تغيير البريد الإلكتروني.'))),
          PhoneInput(
            controller: _phone,
            country: _country,
            onCountry: (v) => setState(() => _country = v),
            serverError: _fields['phone'],
          ),
          FormMessage(_error),
          BusyButton(label: tr('حفظ'), busy: _busy, onPressed: _save),
        ],
      ),
    ),
    top: widget.embedded ? 0 : 4,
  );

  Widget _classic() => Scaffold(
    appBar: AppBar(title: Text(tr('معلوماتي'))),
    body: TapToHideKeyboard(
      child: Form(
        key: _form,
        child: ListView(
          padding: EdgeInsets.symmetric(horizontal: wideSide(context, 560, 16), vertical: 16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppField(
                      controller: _name,
                      label: tr('الاسم الكامل'),
                      serverError: _fields['full_name'],
                      validator: (v) => (v ?? '').trim().length < 2 ? tr('اكتب اسمك') : null,
                    ),
                    PhoneInput(
                      controller: _phone,
                      country: _country,
                      onCountry: (v) => setState(() => _country = v),
                      serverError: _fields['phone'],
                    ),
                    InputDecorator(
                      decoration: InputDecoration(labelText: tr('البريد الإلكتروني'), enabled: false),
                      child: Text(
                        _c.email,
                        textDirection: TextDirection.ltr,
                        style: TextStyle(color: AppColors.muted),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      tr('لا يمكن تغيير البريد الإلكتروني.'),
                      style: TextStyle(color: AppColors.muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            FormMessage(_error),
            BusyButton(label: tr('حفظ'), busy: _busy, onPressed: _save),
          ],
        ),
      ),
    ),
  );
}

/// الأمان: تغيير كلمة المرور، وحذف الحساب
class SecurityScreen extends StatefulWidget {
  const SecurityScreen({super.key, this.embedded = false});

  /// داخل تبويبات صفحة حسابي (الشكل 4)
  final bool embedded;

  @override
  State<SecurityScreen> createState() => _SecurityScreenState();
}

class _SecurityScreenState extends State<SecurityScreen> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _next2 = TextEditingController();
  bool _busy = false;
  String? _msg;
  bool _ok = false;
  Map<String, String> _fields = {};

  /// الدخول بالبصمة: null = الجوال ما فيه بصمة (لا يظهر الخيار)
  bool? _bio;
  String _bioName = '';

  @override
  void initState() {
    super.initState();
    if (AccountDesigns.on) _loadBio();
  }

  Future<void> _loadBio() async {
    final c = context.read<Auth>().customer;
    if (!await Biometric.available()) return;
    final on = c != null && await Biometric.savedFor(email: c.email, phone: c.phone);
    final name = await Biometric.label();
    if (mounted) {
      setState(() {
        _bio = on;
        _bioName = name;
      });
    }
  }

  /// التشغيل يحتاج كلمة المرور (تُحفظ في خزنة الجوال مثل ما بعد الدخول)، والإيقاف يمسحها
  Future<void> _toggleBio() async {
    if (_bio!) {
      await Biometric.clear();
      if (!mounted) return;
      setState(() => _bio = false);
      toast(context, tr('أوقفنا الدخول بالبصمة'));
      return;
    }
    // الجلسة قد تنتهي والنافذة مفتوحة
    final email = context.read<Auth>().customer?.email;
    if (email == null) return;
    final ok = await acSheet<bool>(
      context,
      (_) => _PasswordSheet(
        title: tr('الدخول عن طريق {0}', [_bioName]),
        text: tr('اكتب كلمة المرور مرة وحدة عشان نفعّلها.'),
        button: tr('تفعيل'),
        run: (sheet, password) async {
          await sheet.read<Auth>().login(email: email, password: password);
          if (!await Biometric.save(email: email, password: password)) {
            throw ApiException(tr('حدث خطأ. حاول مرة أخرى.'));
          }
          return '';
        },
      ),
      drag: false,
    );
    if (ok != true || !mounted) return;
    setState(() => _bio = true);
    toast(context, tr('فعّلنا الدخول عن طريق {0}', [_bioName]));
  }

  Future<void> _deleteDesigned() async {
    final auth = context.read<Auth>();
    var message = '';
    final ok = await acSheet<bool>(
      context,
      (_) => _PasswordSheet(
        title: tr('حذف الحساب نهائياً'),
        text: tr('سيُحذف حسابك وعناوينك المحفوظة، ولا يمكن التراجع. طلباتك السابقة تبقى في سجلات المتجر.'),
        label: tr('كلمة المرور للتأكيد'),
        button: tr('حذف حسابي'),
        danger: true,
        run: (_, password) async => message = await auth.deleteAccount(password),
      ),
      drag: false,
    );
    if (ok != true || !mounted) return;
    toast(context, message);
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _next2.dispose();
    super.dispose();
  }

  Future<void> _change() async {
    setState(() => _fields = {});
    if (!checkForm(_form)) return;
    setState(() {
      _busy = true;
      _msg = null;
    });
    try {
      final m = await context.read<Auth>().changePassword(_current.text, _next.text);
      if (!mounted) return;
      _current.clear();
      _next.clear();
      _next2.clear();
      setState(() {
        _busy = false;
        _msg = tr('{0} سُجّل خروجك من الأجهزة الأخرى.', [m]);
        _ok = true;
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _msg = e.message;
          _ok = false;
          _fields = e.fields;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _msg = tr('حدث خطأ. حاول مرة أخرى.');
          _ok = false;
        });
      }
    }
  }

  Future<void> _delete() async {
    hideKeyboard();
    final auth = context.read<Auth>();
    final m = await showDialog<String>(
      context: context,
      builder: (_) => _DeleteDialog(run: auth.deleteAccount),
    );
    if (m == null || !mounted) return;
    toast(context, m);
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) => AccountDesigns.on
      ? (widget.embedded
            ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _designed())
            : AcPage(title: Text(tr('الأمان')), children: _designed()))
      : _classic();

  List<Widget> _designed() => [
    if (_bio case final on?)
      AcBox(
        children: [
          Semantics(
            toggled: on,
            child: AcRow(
              icon: 'face',
              label: tr('الدخول عن طريق {0}', [_bioName]),
              trailing: AcToggle(on),
              onTap: _toggleBio,
            ),
          ),
        ],
      ),
    if (_bio == null)
      acPad(
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
          child: tx(tr('تغيير كلمة المرور'), w: w6),
        ),
      )
    else
      acSec(tr('تغيير كلمة المرور')),
    acPad(
      Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PasswordField(
              controller: _current,
              label: tr('كلمة المرور الحالية'),
              serverError: _fields['current_password'],
              validator: (v) => (v ?? '').isEmpty ? tr('اكتب كلمة المرور الحالية') : null,
            ),
            PasswordField(
              controller: _next,
              label: tr('كلمة المرور الجديدة'),
              isNew: true,
              serverError: _fields['password'],
              validator: passwordRule,
            ),
            PasswordField(
              controller: _next2,
              label: tr('تأكيد كلمة المرور الجديدة'),
              isNew: true,
              validator: (v) => v == _next.text ? null : tr('كلمتا المرور غير متطابقتين'),
            ),
            FormMessage(_msg, success: _ok),
            BusyButton(label: tr('تغيير كلمة المرور'), busy: _busy, onPressed: _change),
          ],
        ),
      ),
    ),
    AcBox(
      top: 18,
      children: [AcRow(icon: 'bin', label: tr('حذف الحساب نهائياً'), danger: true, onTap: _deleteDesigned)],
    ),
  ];

  Widget _classic() => Scaffold(
    appBar: AppBar(title: Text(tr('الأمان'))),
    body: TapToHideKeyboard(
      child: ListView(
        padding: EdgeInsets.symmetric(horizontal: wideSide(context, 560, 16), vertical: 16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(tr('تغيير كلمة المرور'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 14),
                    PasswordField(
                      controller: _current,
                      label: tr('كلمة المرور الحالية'),
                      serverError: _fields['current_password'],
                      validator: (v) => (v ?? '').isEmpty ? tr('اكتب كلمة المرور الحالية') : null,
                    ),
                    PasswordField(
                      controller: _next,
                      label: tr('كلمة المرور الجديدة'),
                      isNew: true,
                      serverError: _fields['password'],
                      validator: passwordRule,
                    ),
                    PasswordField(
                      controller: _next2,
                      label: tr('تأكيد كلمة المرور الجديدة'),
                      isNew: true,
                      validator: (v) => v == _next.text ? null : tr('كلمتا المرور غير متطابقتين'),
                    ),
                    FormMessage(_msg, success: _ok),
                    BusyButton(label: tr('تغيير كلمة المرور'), busy: _busy, onPressed: _change),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              leading: Icon(Icons.delete_forever_outlined, color: AppColors.sale),
              title: Text(
                tr('حذف الحساب'),
                style: TextStyle(color: AppColors.sale, fontWeight: FontWeight.w600),
              ),
              subtitle: Text(tr('حذف حسابك وبياناتك نهائياً')),
              onTap: _delete,
            ),
          ),
        ],
      ),
    ),
  );
}

/// تأكيد حذف الحساب (الشكل الحالي): تبقى مفتوحة وتعرض الانتظار حتى يرد المتجر، والخطأ يظهر تحت الخانة
class _DeleteDialog extends StatefulWidget {
  const _DeleteDialog({required this.run});
  final Future<String> Function(String password) run;

  @override
  State<_DeleteDialog> createState() => _DeleteDialogState();
}

class _DeleteDialogState extends State<_DeleteDialog> {
  final _pass = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _pass.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_busy) return;
    if (_pass.text.isEmpty) return setState(() => _error = tr('اكتب كلمة المرور'));
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final m = await widget.run(_pass.text);
      if (mounted) Navigator.pop(context, m);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e is ApiException ? e.message : tr('حدث خطأ. حاول مرة أخرى.');
      });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: AlertDialog(
      icon: Icon(Icons.warning_amber_rounded, color: AppColors.sale, size: 40),
      title: Text(tr('حذف الحساب نهائياً')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            tr('سيُحذف حسابك وعناوينك المحفوظة، ولا يمكن التراجع. طلباتك السابقة تبقى في سجلات المتجر.'),
            style: TextStyle(height: 1.5),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _pass,
            obscureText: true,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(labelText: tr('كلمة المرور للتأكيد'), errorText: _error, errorMaxLines: 3),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: Text(tr('إلغاء'))),
        TextButton(
          onPressed: _busy ? null : _send,
          child: _busy
              ? SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2.2, color: AppColors.sale),
                )
              : Text(
                  tr('حذف حسابي'),
                  style: TextStyle(color: AppColors.sale, fontWeight: FontWeight.w700),
                ),
        ),
      ],
    ),
  );
}

/// نافذة تطلب كلمة المرور (تفعيل البصمة، حذف الحساب). تغلق بعد نجاح [run]، والخطأ يظهر داخلها
class _PasswordSheet extends StatefulWidget {
  const _PasswordSheet({
    required this.title,
    required this.text,
    required this.button,
    required this.run,
    this.label,
    this.danger = false,
  });
  final String title, text, button;
  final String? label;
  final bool danger;
  final Future<String> Function(BuildContext context, String password) run;

  @override
  State<_PasswordSheet> createState() => _PasswordSheetState();
}

class _PasswordSheetState extends State<_PasswordSheet> {
  final _pass = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _pass.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_busy) return;
    if (_pass.text.isEmpty) {
      setState(() => _error = tr('اكتب كلمة المرور الحالية'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.run(context, _pass.text);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e is ApiException ? (e.fields.values.firstOrNull ?? e.message) : e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: AcSheetBody(
      children: [
        tx(widget.title, size: 18, w: w7),
        const SizedBox(height: 3),
        tx(widget.text),
        const SizedBox(height: 14),
        PasswordField(controller: _pass, label: widget.label ?? tr('كلمة المرور'), serverError: _error),
        AcTwo(
          AcButton(tr('رجوع'), kind: AcKind.alt, onTap: () => _busy ? null : Navigator.pop(context)),
          AcButton(
            widget.button,
            kind: widget.danger ? AcKind.alt : AcKind.go,
            danger: widget.danger,
            busy: _busy,
            onTap: _send,
          ),
        ),
      ],
    ),
  );
}
