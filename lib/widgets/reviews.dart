import 'package:material_ui/material_ui.dart';

import '../core/account_data.dart';
import '../core/api.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../screens/auth_screen.dart';
import 'common.dart';
import 'keyboard.dart';

/// تقييمات المنتج (مثل الموقع): يقيّم فقط من اشترى المنتج واستلمه، وتُنشر بعد موافقة المتجر

const _starColor = Color(0xFFFFA41C);
Map<int, String> get _labels => {1: tr('سيئ'), 2: tr('مقبول'), 3: tr('جيد'), 4: tr('جيد جداً'), 5: tr('ممتاز')};
List<String> get _months => [
  tr('يناير'), tr('فبراير'), tr('مارس'), tr('أبريل'), tr('مايو'), tr('يونيو'), //
  tr('يوليو'), tr('أغسطس'), tr('سبتمبر'), tr('أكتوبر'), tr('نوفمبر'), tr('ديسمبر'),
];

String ratingNum(num v) => v.toStringAsFixed(1);

String reviewsWord(int n) => n == 1
    ? tr('تقييم واحد')
    : n == 2
    ? tr('تقييمان')
    : n >= 3 && n <= 10
    ? tr('{0} تقييمات', [n])
    : tr('{0} تقييم', [n]);

String _date(String iso) {
  final d = DateTime.tryParse(iso)?.toLocal();
  return d == null ? '' : '${d.day} ${_months[d.month - 1]} ${d.year}';
}

/// نجوم بنسبة دقيقة (4.3 = أربع نجوم وثلث)
class Stars extends StatelessWidget {
  const Stars(this.value, {super.key, this.size = 16});

  final double value;
  final double size;

  @override
  Widget build(BuildContext context) {
    final v = value.clamp(0, 5).toDouble();
    return Semantics(
      label: tr('{0} من 5 نجوم', [ratingNum(v)]),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        textDirection: TextDirection.ltr,
        children: [
          for (var i = 0; i < 5; i++)
            Stack(
              children: [
                Icon(
                  Icons.star_rounded,
                  size: size,
                  color: AppColors.dark ? const Color(0xFF3A434F) : const Color(0xFFDDDDDD),
                ),
                ClipRect(
                  clipper: _Part((v - i).clamp(0, 1).toDouble()),
                  child: Icon(Icons.star_rounded, size: size, color: _starColor),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _Part extends CustomClipper<Rect> {
  _Part(this.f);
  final double f;
  @override
  Rect getClip(Size s) => Rect.fromLTWH(0, 0, s.width * f, s.height);
  @override
  bool shouldReclip(_Part o) => o.f != f;
}

/// النجوم والمتوسط بجانب اسم المنتج
class RatingLine extends StatelessWidget {
  const RatingLine({super.key, required this.average, required this.count, this.onTap});

  final double average;
  final int count;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(6),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stars(count > 0 ? average : 0),
          const SizedBox(width: 6),
          if (count > 0) ...[
            Text(ratingNum(average), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
            const SizedBox(width: 4),
            Text('(${reviewsWord(count)})', style: TextStyle(color: AppColors.link, fontSize: 13)),
          ] else
            Text(tr('لا توجد تقييمات بعد'), style: TextStyle(color: AppColors.muted, fontSize: 13)),
        ],
      ),
    ),
  );
}

/// قسم التقييمات في صفحة المنتج
class ReviewsSection extends StatefulWidget {
  const ReviewsSection({
    super.key,
    required this.productId,
    this.openForm = false,
    this.onSummary,
    this.embedded = false,
  });

  final int productId;

  /// قادم من «قيّم المنتج» في طلباتي: يفتح نموذج التقييم مباشرة
  final bool openForm;
  final void Function(double average, int count)? onSummary;

  /// داخل قسم أو تبويب له عنوانه (أشكال صفحة المنتج 1–3): بدون عنوان وحشوة
  final bool embedded;

  @override
  State<ReviewsSection> createState() => _ReviewsSectionState();
}

class _ReviewsSectionState extends State<ReviewsSection> {
  bool _enabled = true;
  bool _loading = true;
  bool _more = false;
  String? _error;
  String _sort = 'new';
  int _page = 1;
  int _pages = 1;
  int _total = 0;
  Map<String, dynamic> _summary = const {};
  Map<String, dynamic> _me = const {};
  final List<Map<String, dynamic>> _reviews = [];
  bool _formOpened = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool append = false}) async {
    setState(() => append ? _more = true : _loading = true);
    try {
      final page = append ? _page + 1 : 1;
      final r = await Api.instance.get('products/${widget.productId}/reviews', query: {'sort': _sort, 'page': page});
      if (!mounted) return;
      if (r['enabled'] != true) {
        setState(() => _enabled = false);
        return;
      }
      setState(() {
        _error = null;
        _page = page;
        _pages = toI(r['pages']).clamp(1, 9999);
        _total = toI(r['total']);
        _summary = r['summary'] is Map ? Map<String, dynamic>.from(r['summary'] as Map) : const {};
        _me = r['me'] is Map ? Map<String, dynamic>.from(r['me'] as Map) : const {};
        if (!append) _reviews.clear();
        _reviews.addAll(toList(r['reviews']));
      });
      widget.onSummary?.call(toD(_summary['average']), toI(_summary['count']));
      if (widget.openForm && !_formOpened) {
        _formOpened = true;
        final mine = _me['review'] is Map ? Map<String, dynamic>.from(_me['review'] as Map) : null;
        if (_me['can_review'] == true || mine != null) _write(mine);
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _more = false;
        });
      }
    }
  }

  Future<void> _write(Map<String, dynamic>? existing) async {
    final saved = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppColors.card,
      builder: (_) => TapToHideKeyboard(
        child: _ReviewForm(productId: widget.productId, existing: existing),
      ),
    );
    if (saved != null && mounted) {
      toast(context, saved);
      _load();
    }
  }

  Future<void> _delete(Map<String, dynamic> r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('حذف تقييمك؟')),
        content: Text(tr('سيُحذف تقييمك لهذا المنتج نهائياً.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('إلغاء'))),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('حذف'), style: TextStyle(color: AppColors.sale)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      final res = await Api.instance.send('DELETE', 'reviews/${toI(r['id'])}');
      AccountData.instance.forget('reviews');
      if (!mounted) return;
      toast(context, toS(res['message']).isEmpty ? tr('تم حذف تقييمك.') : toS(res['message']));
      _load();
    } catch (e) {
      if (mounted) toast(context, e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_enabled) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: widget.embedded ? 0 : 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!widget.embedded) ...[
            Text(tr('تقييمات العملاء'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
          ],
          if (_loading && _reviews.isEmpty && _summary.isEmpty)
            Padding(
              padding: EdgeInsets.all(20),
              child: Center(child: CircularProgressIndicator(color: AppColors.orange)),
            )
          else if (_error != null && _summary.isEmpty)
            Text(_error!, style: TextStyle(color: AppColors.sale))
          else ...[
            _summaryView(),
            const SizedBox(height: 12),
            _meBox(),
            const SizedBox(height: 12),
            if (_total > 1) _sortBar(),
            for (final r in _reviews) _item(r),
            if (_page < _pages)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: OutlinedButton(
                  onPressed: _more ? null : () => _load(append: true),
                  child: _more
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : Text(tr('عرض المزيد من التقييمات')),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _summaryView() {
    final count = toI(_summary['count']);
    final avg = toD(_summary['average']);
    final dist = _summary['distribution'] is Map ? Map<String, dynamic>.from(_summary['distribution'] as Map) : {};
    final empty = count == 0;
    final track = AppColors.dark ? AppColors.border : const Color(0xFFEDEFF1);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.8)),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // المتوسط: صندوق هادئ بالرقم والنجوم (أو حالة فارغة واحدة واضحة)
            Container(
              width: 112,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
              decoration: BoxDecoration(
                color: empty ? AppColors.soft : _starColor.withValues(alpha: AppColors.dark ? 0.12 : 0.08),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (empty)
                    Icon(Icons.star_outline_rounded, size: 34, color: AppColors.muted.withValues(alpha: 0.6))
                  else
                    Text(
                      ratingNum(avg),
                      style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, height: 1.1, color: AppColors.text),
                    ),
                  const SizedBox(height: 6),
                  Stars(empty ? 0 : avg, size: 16),
                  const SizedBox(height: 8),
                  Text(
                    empty ? tr('لا توجد تقييمات بعد') : reviewsWord(count),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.muted, fontSize: 12, height: 1.3, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final n in [5, 4, 3, 2, 1])
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 30,
                            child: Row(
                              children: [
                                Text(
                                  '$n',
                                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.text),
                                ),
                                const SizedBox(width: 2),
                                const Icon(Icons.star_rounded, size: 14, color: _starColor),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: count > 0 ? toI(dist['$n']) / count : 0,
                                minHeight: 8,
                                color: _starColor,
                                backgroundColor: track,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 40,
                            child: Text(
                              '${count > 0 ? (toI(dist['$n']) / count * 100).round() : 0}%',
                              textAlign: TextAlign.end,
                              style: TextStyle(fontSize: 12, color: AppColors.muted, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// حالة العميل: يكتب تقييماً، يسجّل دخوله، أو تقييمه الحالي
  Widget _meBox() {
    final mine = _me['review'] is Map ? Map<String, dynamic>.from(_me['review'] as Map) : null;
    if (mine != null) return _mine(mine);
    final reason = toS(_me['reason']).isEmpty ? 'login' : toS(_me['reason']);
    final (title, text) = switch (_me['can_review'] == true ? 'can' : reason) {
      'can' => (tr('شاركنا رأيك'), tr('اشتريت هذا المنتج؟ ساعد غيرك من العملاء بتقييمك.')),
      'not_delivered' => (tr('طلبك في الطريق'), tr('تستطيع تقييم المنتج بعد استلام طلبك.')),
      'not_purchased' => (tr('قيّم هذا المنتج'), tr('التقييم متاح فقط للعملاء الذين اشتروا هذا المنتج من متجرنا.')),
      _ => (tr('قيّم هذا المنتج'), tr('هل اشتريت هذا المنتج؟ سجّل دخولك لتكتب تقييمك.')),
    };
    final icon = switch (_me['can_review'] == true ? 'can' : reason) {
      'can' => Icons.rate_review_outlined,
      'not_delivered' => Icons.local_shipping_outlined,
      'not_purchased' => Icons.verified_user_outlined,
      _ => Icons.login_rounded,
    };
    return _box(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: _starColor.withValues(alpha: AppColors.dark ? 0.18 : 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 21, color: AppColors.dark ? _starColor : const Color(0xFFB26B00)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppColors.text),
                    ),
                    const SizedBox(height: 3),
                    Text(text, style: TextStyle(color: AppColors.muted, height: 1.5, fontSize: 13)),
                  ],
                ),
              ),
            ],
          ),
          if (_me['can_review'] == true) ...[
            const SizedBox(height: 10),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFFFD814),
                foregroundColor: AppColors.onAccent,
              ),
              onPressed: () => _write(null),
              child: Text(tr('اكتب تقييماً')),
            ),
          ] else if (reason == 'login') ...[
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: () async {
                if (await openAuth(context) && mounted) _load();
              },
              child: Text(tr('تسجيل الدخول')),
            ),
          ],
        ],
      ),
    );
  }

  Widget _mine(Map<String, dynamic> r) {
    final status = toS(r['status']);
    final (label, color) = switch (status) {
      'approved' => (tr('✓ منشور'), AppColors.green),
      'rejected' => (tr('لم يُنشر'), AppColors.sale),
      _ => (tr('⏳ قيد المراجعة'), const Color(0xFF8A6D00)),
    };
    return _box(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr('تقييمك'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          const SizedBox(height: 6),
          Row(
            children: [
              Stars(toD(r['rating'])),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(20)),
                child: Text(
                  label,
                  style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          if (toS(r['title']).isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(toS(r['title']), style: const TextStyle(fontWeight: FontWeight.w700)),
          ],
          const SizedBox(height: 4),
          Text(toS(r['body']), style: const TextStyle(height: 1.5)),
          if (status == 'pending')
            Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text(
                tr('سيظهر للعملاء بعد مراجعته من المتجر.'),
                style: TextStyle(color: AppColors.muted, fontSize: 12.5),
              ),
            ),
          if (status == 'rejected')
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                tr('لم يُنشر تقييمك{0}. تستطيع تعديله وإرساله مرة أخرى.', [
                  toS(r['reject_reason']).isNotEmpty ? ': ${toS(r['reject_reason'])}' : '',
                ]),
                style: TextStyle(color: AppColors.sale, fontSize: 12.5, height: 1.5),
              ),
            ),
          if (toS(r['reply']).isNotEmpty) _reply(r),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(onPressed: () => _write(r), child: Text(tr('تعديل'))),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(foregroundColor: AppColors.sale),
                  onPressed: () => _delete(r),
                  child: Text(tr('حذف')),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _box(Widget child) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppColors.soft,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
    ),
    child: child,
  );

  Widget _sortBar() => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Wrap(
      spacing: 8,
      children: [
        for (final s in [('new', tr('الأحدث')), ('top', tr('الأعلى تقييماً')), ('low', tr('الأقل تقييماً'))])
          ChoiceChip(
            label: Text(s.$2),
            selected: _sort == s.$1,
            showCheckmark: false,
            selectedColor: AppColors.warnBgStrong,
            onSelected: (_) {
              if (_sort == s.$1) return;
              setState(() => _sort = s.$1);
              _load();
            },
          ),
      ],
    ),
  );

  Widget _item(Map<String, dynamic> r) {
    final author = toS(r['author']).trim();
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 15,
                backgroundColor: AppColors.border,
                child: Text(
                  author.isEmpty ? tr('؟') : String.fromCharCode(author.runes.first),
                  style: TextStyle(color: AppColors.text, fontWeight: FontWeight.w700, fontSize: 13),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(author, style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Stars(toD(r['rating'])),
              if (toS(r['title']).isNotEmpty) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: Text(toS(r['title']), style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
              ],
            ],
          ),
          const SizedBox(height: 3),
          Text(
            tr('تمت المراجعة في {0}{1}', [_date(toS(r['date'])), r['edited'] == true ? ' · معدّل' : '']),
            style: TextStyle(color: AppColors.muted, fontSize: 12),
          ),
          if (r['verified'] == true)
            Padding(
              padding: EdgeInsets.only(top: 3),
              child: Row(
                children: [
                  Icon(Icons.verified_user_outlined, size: 14, color: Color(0xFFC45500)),
                  SizedBox(width: 4),
                  Text(
                    tr('شراء موثّق'),
                    style: TextStyle(color: Color(0xFFC45500), fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 6),
          Text(toS(r['body']), style: const TextStyle(height: 1.55)),
          if (toS(r['reply']).isNotEmpty) _reply(r),
        ],
      ),
    );
  }

  Widget _reply(Map<String, dynamic> r) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(top: 8),
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(8),
      border: BorderDirectional(start: BorderSide(color: AppColors.orange, width: 3)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          tr('رد المتجر{0}', [toS(r['reply_date']).isNotEmpty ? ' · ${_date(toS(r['reply_date']))}' : '']),
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
        ),
        const SizedBox(height: 3),
        Text(toS(r['reply']), style: const TextStyle(height: 1.5)),
      ],
    ),
  );
}

/// نموذج كتابة التقييم أو تعديله
class _ReviewForm extends StatefulWidget {
  const _ReviewForm({required this.productId, this.existing});

  final int productId;
  final Map<String, dynamic>? existing;

  @override
  State<_ReviewForm> createState() => _ReviewFormState();
}

class _ReviewFormState extends State<_ReviewForm> {
  late int _rating = toI(widget.existing?['rating']);
  late final _title = TextEditingController(text: toS(widget.existing?['title']));
  late final _body = TextEditingController(text: toS(widget.existing?['body']));
  bool _busy = false;
  Map<String, String> _errors = {};

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final e = <String, String>{};
    if (_rating < 1) e['rating'] = tr('اختر عدد النجوم.');
    if (_body.text.trim().length < 10) e['body'] = tr('اكتب رأيك بتفصيل أكثر (10 أحرف على الأقل).');
    setState(() => _errors = e);
    if (e.isNotEmpty) return;
    setState(() => _busy = true);
    try {
      final data = {'rating': _rating, 'title': _title.text.trim(), 'body': _body.text.trim()};
      final ex = widget.existing;
      final r = ex == null
          ? await Api.instance.post('products/${widget.productId}/reviews', data)
          : await Api.instance.send('PUT', 'reviews/${toI(ex['id'])}', data);
      AccountData.instance.forget('reviews'); // «تقييماتي» تجيب القائمة الجديدة
      if (mounted) Navigator.pop(context, toS(r['message']).isEmpty ? tr('تم حفظ تقييمك.') : toS(r['message']));
    } on ApiException catch (err) {
      if (!mounted) return;
      setState(() => _errors = err.fields.isEmpty ? {'form': err.message} : Map.of(err.fields));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.existing == null ? tr('اكتب تقييمك') : tr('تعديل تقييمك'),
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 14),
            Text(tr('تقييمك العام'), style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Row(
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  textDirection: TextDirection.ltr,
                  children: [
                    for (var i = 1; i <= 5; i++)
                      IconButton(
                        tooltip: tr('{0} من 5', [i]),
                        padding: EdgeInsets.zero,
                        visualDensity: VisualDensity.compact,
                        onPressed: () => setState(() {
                          _rating = i;
                          _errors.remove('rating');
                        }),
                        icon: Icon(
                          i <= _rating ? Icons.star_rounded : Icons.star_outline_rounded,
                          size: 34,
                          color: i <= _rating ? _starColor : const Color(0xFFBBBBBB),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 8),
                Text(_labels[_rating] ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
              ],
            ),
            if (_errors['rating'] != null)
              Text(_errors['rating']!, style: TextStyle(color: AppColors.sale, fontSize: 12.5)),
            const SizedBox(height: 12),
            TextField(
              controller: _title,
              selectionControls: pageDragControls(_title),
              maxLength: 100,
              decoration: InputDecoration(labelText: tr('عنوان التقييم (اختياري)'), errorText: _errors['title']),
            ),
            const SizedBox(height: 4),
            TextField(
              controller: _body,
              selectionControls: pageDragControls(_body),
              maxLength: 2000,
              minLines: 4,
              maxLines: 8,
              decoration: InputDecoration(
                labelText: tr('رأيك في المنتج'),
                hintText: tr('ما الذي أعجبك أو لم يعجبك؟ كيف كان استخدامك للمنتج؟'),
                alignLabelWithHint: true,
                errorText: _errors['body'],
              ),
            ),
            if (_errors['form'] != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(_errors['form']!, style: TextStyle(color: AppColors.sale, height: 1.5)),
              ),
            Text(
              tr('يظهر تقييمك باسمك المختصر بعد مراجعته من المتجر.'),
              style: TextStyle(color: AppColors.muted, fontSize: 12.5),
            ),
            const SizedBox(height: 12),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFFFD814),
                foregroundColor: AppColors.onAccent,
              ),
              onPressed: _busy ? null : _save,
              child: _busy
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(widget.existing == null ? tr('إرسال التقييم') : tr('حفظ التعديل')),
            ),
          ],
        ),
      ),
    );
  }
}
