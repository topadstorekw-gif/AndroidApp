import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/account_data.dart';
import '../core/api.dart';
import '../core/auth.dart';
import '../core/config.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../screens/auth_screen.dart';
import 'common.dart';

/// ألوان القسم كما اعتمدها المالك: رد المتجر أصفر بسهم على السؤال
class _Q {
  _Q._();
  static Color _p(int light, int night) => Color(AppColors.dark ? night : light);

  static Color get line => _p(0xFFDFE3E3, 0xFF2D3540);
  static Color get reply => _p(0xFFFFE981, 0xFF4C4114);
  static Color get replyLine => _p(0xFFF2CD2C, 0xFFA58C28);
  static Color get label => _p(0xFF007600, 0xFF5ED383);
  static Color get person => _p(0xFFB4BCC2, 0xFF4A5560);
  static Color get tick => _p(0xFF1D8FE0, 0xFF3EA0EA);
}

/// اليوم، أمس، قبل يومين… لآخر شهر، وبعده التاريخ (مثل js/product-questions.js في المتجر)
String questionDay(DateTime at, DateTime now) {
  final d = DateTime.utc(now.year, now.month, now.day).difference(DateTime.utc(at.year, at.month, at.day)).inDays;
  if (d < 1) return tr('اليوم');
  if (d == 1) return tr('أمس');
  if (d == 2) return tr('قبل يومين');
  if (d < 7) return tr('قبل {0} أيام', [d]);
  if (d < 14) return tr('قبل أسبوع');
  if (d < 21) return tr('قبل أسبوعين');
  if (d < 30) return tr('قبل {0} أسابيع', [d ~/ 7]);
  return '${at.year}/${at.month}/${at.day}';
}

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

  /// أول 3 أسئلة، والباقي بعد «عرض كل الأسئلة»
  static const _first = 3;
  bool _all = false;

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
    final shown = _all ? _list : _list.take(_first).toList();
    final more = _all ? _page < _pages : _list.length > _first || _page < _pages;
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
          if (!widget.embedded)
            Text(
              _total > 0 ? tr('أسئلة عن المنتج ({0})', [_total]) : tr('أسئلة عن المنتج'),
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.text),
            ),
          if (shown.isNotEmpty || _mine.isNotEmpty) ...[
            SizedBox(height: widget.embedded ? 4 : 10),
            Divider(height: 1, thickness: 1, color: _Q.line),
          ],
          for (final q in _mine) _QuestionTile(q: q, pending: true),
          for (final q in shown) _QuestionTile(q: q),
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
          if (more)
            _MoreRow(
              text: _all
                  ? tr('عرض المزيد')
                  : tr('عرض كل الأسئلة ({0})', [_total > _list.length ? _total : _list.length]),
              onTap: _loadingMore
                  ? null
                  : () {
                      if (!_all) return setState(() => _all = true);
                      setState(() => _loadingMore = true);
                      _load(more: true);
                    },
            ),
          const SizedBox(height: 14),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: ConstrainedBox(
              // بعرض الجوال، وبالآيباد ما يتمدد على كل الصفحة
              constraints: const BoxConstraints(maxWidth: 420),
              child: _AskButton(onTap: _ask),
            ),
          ),
        ],
      ),
    );
  }
}

/// اسم العميل وسؤاله، وتحته رد المتجر بسهم يشير إليه
class _QuestionTile extends StatelessWidget {
  const _QuestionTile({required this.q, this.pending = false});

  final Map<String, dynamic> q;
  final bool pending;

  @override
  Widget build(BuildContext context) {
    final at = DateTime.tryParse(toS(q['created_at']))?.toLocal();
    final answer = toS(q['answer']);
    return Container(
      padding: const EdgeInsets.only(top: 13, bottom: 14),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: _Q.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ExcludeSemantics(
                child: Container(
                  width: 30,
                  height: 30,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: _Q.person),
                  child: const CustomPaint(painter: _PersonPainter()),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  pending ? tr('أنت') : toS(q['name']),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 14, height: 1.5, color: AppColors.text),
                ),
              ),
              if (at != null) ...[
                const SizedBox(width: 8),
                Text(
                  questionDay(at, DateTime.now()),
                  style: TextStyle(fontSize: 13, height: 1.5, color: AppColors.muted),
                ),
              ],
            ],
          ),
          const SizedBox(height: 5),
          _Words(
            toS(q['question']),
            TextStyle(fontSize: 16, height: 1.5, fontWeight: FontWeight.w600, color: AppColors.link),
          ),
          if (answer.isNotEmpty)
            _Reply(answer)
          else if (pending)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(tr('بانتظار رد المتجر'), style: TextStyle(fontSize: 13, height: 1.5, color: AppColors.muted)),
            ),
        ],
      ),
    );
  }
}

/// كلام العميل أو المتجر باتجاه لغته هو (حتى «؟» تبقى بمكانها والتطبيق إنجليزي)، ومكانه مع بداية السطر
class _Words extends StatelessWidget {
  const _Words(this.text, this.style);

  final String text;
  final TextStyle style;

  static final _letter = RegExp(r'[A-Za-z\u0600-\u06FF]');

  @override
  Widget build(BuildContext context) {
    final c = _letter.stringMatch(text);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Text(
      text,
      style: style,
      textDirection: c == null ? null : (c.codeUnitAt(0) > 0x5FF ? TextDirection.rtl : TextDirection.ltr),
      textAlign: rtl ? TextAlign.right : TextAlign.left,
    );
  }
}

class _Reply extends StatelessWidget {
  const _Reply(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 15),
    child: CustomPaint(
      painter: _BubblePainter(_Q.reply, _Q.replyLine, Directionality.of(context) == TextDirection.rtl),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 11),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ExcludeSemantics(
                  child: Container(
                    width: 26,
                    height: 26,
                    clipBehavior: Clip.antiAlias, // خلفية الشعار مربعة بيضاء
                    decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
                    child: Image.asset('assets/logo.png', fit: BoxFit.contain, cacheWidth: 78),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    tr(AppConfig.appName),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 14, height: 1.5, fontWeight: FontWeight.w600, color: AppColors.text),
                  ),
                ),
                const SizedBox(width: 4),
                // علامة الصح مفرّغة في الأيقونة: أبيض خلفها
                Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
                    ),
                    Icon(Icons.verified, size: 15, color: _Q.tick),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr('الرد:'),
                  style: TextStyle(fontSize: 15, height: 1.55, fontWeight: FontWeight.w700, color: _Q.label),
                ),
                const SizedBox(width: 6),
                Expanded(child: _Words(text, TextStyle(fontSize: 15, height: 1.55, color: AppColors.text))),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

/// مربع مدوّر فوقه سهم صغير عند بداية السطر
class _BubblePainter extends CustomPainter {
  const _BubblePainter(this.fill, this.line, this.rtl);

  final Color fill, line;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Path()..addRRect(RRect.fromRectAndRadius((Offset.zero & size).deflate(0.5), const Radius.circular(10)));
    final x = rtl ? size.width - 26 : 26.0;
    final arrow = Path()
      ..moveTo(x - 9, 1)
      ..lineTo(x, -8)
      ..lineTo(x + 9, 1)
      ..close();
    final path = Path.combine(PathOperation.union, box, arrow);
    canvas
      ..drawPath(path, Paint()..color = fill)
      ..drawPath(
        path,
        Paint()
          ..color = line
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round,
      );
  }

  @override
  bool shouldRepaint(_BubblePainter old) => old.fill != fill || old.line != line || old.rtl != rtl;
}

/// شكل شخص أبيض ينزل لآخر الدائرة
class _PersonPainter extends CustomPainter {
  const _PersonPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 30, p = Paint()..color = Colors.white;
    canvas
      ..drawCircle(Offset(15 * k, 14.5 * k), 4.3 * k, p)
      ..drawOval(Rect.fromLTWH(7 * k, 20 * k, 16 * k, 14 * k), p);
  }

  @override
  bool shouldRepaint(_PersonPainter old) => false;
}

/// «عرض كل الأسئلة»: سطر بسهم مثل المعاينة
class _MoreRow extends StatelessWidget {
  const _MoreRow({required this.text, this.onTap});

  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 46),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: _Q.line)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                text,
                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500, color: AppColors.link),
              ),
            ),
            Icon(Icons.chevron_right, size: 22, color: AppColors.muted),
          ],
        ),
      ),
    ),
  );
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

/// «اسأل سؤالاً»: زر المتجر الأصفر تحت الأسئلة
class _AskButton extends StatelessWidget {
  const _AskButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: Material(
      color: const Color(0xFFFFD814),
      shape: const StadiumBorder(side: BorderSide(color: Color(0xFFFCD200))),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          width: double.infinity,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Text(
            tr('اسأل سؤالاً'),
            style: TextStyle(color: AppColors.onAccent, fontWeight: FontWeight.w600, fontSize: 15),
          ),
        ),
      ),
    ),
  );
}
