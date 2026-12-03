import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/auth.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import '../widgets/forms.dart';

/// معلوماتي: الاسم والجوال (البريد ثابت)
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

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
    if (!(_form.currentState?.validate() ?? false)) return;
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
      Navigator.pop(context);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
          _fields = e.fields;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('معلوماتي')),
    body: Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppField(
                    controller: _name,
                    label: 'الاسم الكامل',
                    serverError: _fields['full_name'],
                    validator: (v) => (v ?? '').trim().length < 2 ? 'اكتب اسمك' : null,
                  ),
                  PhoneInput(
                    controller: _phone,
                    country: _country,
                    onCountry: (v) => setState(() => _country = v),
                    serverError: _fields['phone'],
                  ),
                  InputDecorator(
                    decoration: const InputDecoration(labelText: 'البريد الإلكتروني', enabled: false),
                    child: Text(
                      _c.email,
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(color: AppColors.muted),
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'لا يمكن تغيير البريد الإلكتروني.',
                    style: TextStyle(color: AppColors.muted, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          FormMessage(_error),
          BusyButton(label: 'حفظ', busy: _busy, onPressed: _save),
        ],
      ),
    ),
  );
}

/// الأمان: تغيير كلمة المرور، وحذف الحساب
class SecurityScreen extends StatefulWidget {
  const SecurityScreen({super.key});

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

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _next2.dispose();
    super.dispose();
  }

  Future<void> _change() async {
    setState(() => _fields = {});
    if (!(_form.currentState?.validate() ?? false)) return;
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
        _msg = '$m سُجّل خروجك من الأجهزة الأخرى.';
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
    }
  }

  Future<void> _delete() async {
    final pass = TextEditingController();
    final password = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        icon: const Icon(Icons.warning_amber_rounded, color: AppColors.sale, size: 40),
        title: const Text('حذف الحساب نهائياً'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'سيُحذف حسابك وعناوينك المحفوظة، ولا يمكن التراجع. طلباتك السابقة تبقى في سجلات المتجر.',
              style: TextStyle(height: 1.5),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: pass,
              obscureText: true,
              textDirection: TextDirection.ltr,
              decoration: const InputDecoration(labelText: 'كلمة المرور للتأكيد'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('إلغاء')),
          TextButton(
            onPressed: () => Navigator.pop(d, pass.text),
            child: const Text(
              'حذف حسابي',
              style: TextStyle(color: AppColors.sale, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
    if (password == null || password.isEmpty || !mounted) return;
    try {
      final m = await context.read<Auth>().deleteAccount(password);
      if (!mounted) return;
      toast(context, m);
      Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      if (mounted) toast(context, e.toString());
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('الأمان')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('تغيير كلمة المرور', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 14),
                  PasswordField(
                    controller: _current,
                    label: 'كلمة المرور الحالية',
                    serverError: _fields['current_password'],
                    validator: (v) => (v ?? '').isEmpty ? 'اكتب كلمة المرور الحالية' : null,
                  ),
                  PasswordField(
                    controller: _next,
                    label: 'كلمة المرور الجديدة',
                    isNew: true,
                    serverError: _fields['password'],
                    validator: passwordRule,
                  ),
                  PasswordField(
                    controller: _next2,
                    label: 'تأكيد كلمة المرور الجديدة',
                    isNew: true,
                    validator: (v) => v == _next.text ? null : 'كلمتا المرور غير متطابقتين',
                  ),
                  FormMessage(_msg, success: _ok),
                  BusyButton(label: 'تغيير كلمة المرور', busy: _busy, onPressed: _change),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: ListTile(
            leading: const Icon(Icons.delete_forever_outlined, color: AppColors.sale),
            title: const Text(
              'حذف الحساب',
              style: TextStyle(color: AppColors.sale, fontWeight: FontWeight.w600),
            ),
            subtitle: const Text('حذف حسابك وبياناتك نهائياً'),
            onTap: _delete,
          ),
        ),
      ],
    ),
  );
}
