import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/account_data.dart';
import '../core/api.dart';
import '../core/auth.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../screens/auth_screen.dart';
import 'common.dart';

/// أسئلة وأجوبة المنتج: يظهر السؤال مع جواب المتجر، والعميل المسجّل يسأل (يصله إشعار بالرد)
class QuestionsSection extends StatefulWidget {
  const QuestionsSection({super.key, required this.productId, this.embedded = false, this.onInfo});

  final int productId;

  /// داخل قسم أو تبويب له عنوانه (أشكال صفحة المنتج 1–3): بدون فاصل وعنوان وحشوة
  final bool embedded;

  /// بعد التحميل: هل القسم مفعّل وكم سؤال
  final void Function(bool enabled, int total)? onInfo;

  @override
  State<QuestionsSection> createState() => _QuestionsSectionState();
}

class _QuestionsSectionState extends State<QuestionsSection> {
  bool _enabled = false;
  int _total = 0, _page = 1, _pages = 1;
  final List<Map<String, dynamic>> _list = [];
  List<Map<String, dynamic>> _mine = [];
  bool _loadingMore = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool more = false}) async {
    try {
      final r = await Api.instance.get('products/${widget.productId}/questions', query: {'page': more ? _page + 1 : 1});
      if (!mounted) return;
      setState(() {
        _enabled = r['enabled'] == true;
        _total = toI(r['total']);
        _page = toI(r['page']) == 0 ? 1 : toI(r['page']);
        _pages = toI(r['pages']) == 0 ? 1 : toI(r['pages']);
        if (!more) {
          _list.clear();
          _mine = toList(r['mine']);
        }
        _list.addAll(toList(r['questions']));
        _loadingMore = false;
      });
      widget.onInfo?.call(_enabled, _total);
    } catch (_) {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _ask() async {
    if (context.read<Auth>().customer == null) {
      if (!await openAuth(context) || !mounted) return;
    }
    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: AppColors.card,
      builder: (_) => _AskSheet(productId: widget.productId),
    );
    if (sent == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    if (!_enabled) return const SizedBox.shrink();
    return Container(
      color: widget.embedded ? null : AppColors.card,
      padding: widget.embedded ? EdgeInsets.zero : const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // فاصل رمادي مثل باقي أقسام صفحة المنتج (بدل مسافة فاضية كبيرة)
          if (!widget.embedded)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Divider(thickness: 6, color: AppColors.page),
            ),
          if (widget.embedded)
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: _AskButton(onTap: _ask),
              ),
            )
          else
            Row(
              children: [
                Expanded(
                  child: Text(
                    _total > 0 ? tr('أسئلة عن المنتج ({0})', [_total]) : tr('أسئلة عن المنتج'),
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.text),
                  ),
                ),
                _AskButton(onTap: _ask),
              ],
            ),
          for (final q in _mine) _QuestionTile(q: q, pending: true),
          for (final q in _list) _QuestionTile(q: q),
          if (_list.isEmpty && _mine.isEmpty)
            Container(
              margin: const EdgeInsets.only(top: 12),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              decoration: BoxDecoration(
                color: AppColors.soft,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
              ),
              child: Row(
                children: [
                  Icon(Icons.forum_outlined, size: 22, color: AppColors.muted),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      tr('لا توجد أسئلة بعد. كن أول من يسأل!'),
                      style: TextStyle(color: AppColors.muted, height: 1.5, fontSize: 13.5),
                    ),
                  ),
                ],
              ),
            ),
          if (_page < _pages)
            TextButton(
              onPressed: _loadingMore
                  ? null
                  : () {
                      setState(() => _loadingMore = true);
                      _load(more: true);
                    },
              child: Text(tr('عرض المزيد')),
            ),
        ],
      ),
    );
  }
}

class _QuestionTile extends StatelessWidget {
  const _QuestionTile({required this.q, this.pending = false});

  final Map<String, dynamic> q;
  final bool pending;

  @override
  Widget build(BuildContext context) {
    final d = DateTime.tryParse(toS(q['created_at']))?.toLocal();
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.border.withValues(alpha: 0.8)),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr('س: {0}', [toS(q['question'])]), style: const TextStyle(fontWeight: FontWeight.w700, height: 1.5)),
          if (toS(q['answer']).isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsetsDirectional.only(start: 10),
              decoration: BoxDecoration(
                border: BorderDirectional(start: BorderSide(color: AppColors.accentDark, width: 3)),
              ),
              child: Text(tr('ج: {0}', [toS(q['answer'])]), style: TextStyle(color: AppColors.text, height: 1.5)),
            ),
          const SizedBox(height: 6),
          Text(
            [
              toS(q['name']),
              if (d != null) '${d.year}/${d.month}/${d.day}',
              if (pending) tr('بانتظار رد المتجر'),
            ].join(' · '),
            style: TextStyle(color: AppColors.muted, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _AskSheet extends StatefulWidget {
  const _AskSheet({required this.productId});
  final int productId;

  @override
  State<_AskSheet> createState() => _AskSheetState();
}

class _AskSheetState extends State<_AskSheet> {
  final _c = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final q = _c.text.trim();
    if (q.length < 5) return setState(() => _error = tr('اكتب سؤالك (5 أحرف على الأقل).'));
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await Api.instance.post('products/${widget.productId}/questions', {'question': q});
      AccountData.instance.forget('questions'); // «أسئلتي» تجيب القائمة الجديدة
      if (!mounted) return;
      toast(context, toS(r['message']));
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e is ApiException && e.field('question') != null ? e.field('question') : e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(tr('اسأل عن المنتج'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(tr('نجيبك هنا ويصلك إشعار بالرد.'), style: TextStyle(color: AppColors.muted)),
        const SizedBox(height: 12),
        TextField(
          controller: _c,
          autofocus: true,
          maxLines: 3,
          maxLength: 500,
          decoration: InputDecoration(hintText: tr('اكتب سؤالك عن المنتج')),
        ),
        if (_error != null) Text(_error!, style: TextStyle(color: AppColors.sale)),
        const SizedBox(height: 8),
        FilledButton(onPressed: _busy ? null : _send, child: Text(_busy ? tr('جارٍ الإرسال…') : tr('إرسال السؤال'))),
      ],
    ),
  );
}

/// «اسأل سؤالاً»: كبسولة خفيفة بلون الروابط وأيقونة واضحة
class _AskButton extends StatelessWidget {
  const _AskButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.link;
    return Material(
      color: c.withValues(alpha: AppColors.dark ? 0.14 : 0.08),
      shape: StadiumBorder(side: BorderSide(color: c.withValues(alpha: 0.35))),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 14, 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.add_comment_outlined, size: 18, color: c),
              const SizedBox(width: 6),
              Text(
                tr('اسأل سؤالاً'),
                style: TextStyle(color: c, fontWeight: FontWeight.w800, fontSize: 13.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
