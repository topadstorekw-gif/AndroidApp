import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/theme.dart';
import 'account_designs.dart';
import 'common.dart';
import 'keyboard.dart';

/// «كيف كانت تجربة التوصيل؟» في تفاصيل الطلب المكتمل: ثلاثة وجوه 😊 😐 😞 مرة واحدة.
/// 😊 تُرسل مباشرة، و😐/😞 تفتح خانة ملاحظة اختيارية ثم «إرسال». النتيجة في لوحة التحكم (صفحة الطلب وقائمة الطلبات).
/// POST orders/delivery-feedback {n, k, rating: 1|2|3, note?} ← order (فيه delivery_feedback الجديد).
class DeliveryFeedbackCard extends StatefulWidget {
  const DeliveryFeedbackCard({super.key, required this.data, required this.n, required this.k, required this.onSaved});

  final Map<String, dynamic> data;
  final String n;
  final String k;
  final ValueChanged<Map<String, dynamic>> onSaved;

  /// تظهر إذا يقدر يقيّم، أو قيّم من قبل (سطر شكر صغير)
  static bool wanted(Map d, String status) => (d['can'] == true && status == 'completed') || d['rating'] != null;

  @override
  State<DeliveryFeedbackCard> createState() => _DeliveryFeedbackCardState();
}

class _DeliveryFeedbackCardState extends State<DeliveryFeedbackCard> {
  final _note = TextEditingController();
  int? _pick;
  bool _sending = false;
  String? _error;

  static const _emoji = {3: '😊', 2: '😐', 1: '😞'};
  static Map<int, String> get _labels => {3: tr('ممتازة'), 2: tr('عادية'), 1: tr('سيئة')};
  static const _colors = {3: Color(0xFF12A150), 2: Color(0xFFE0A100), 1: Color(0xFFCC0C39)};

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _send(int rating) async {
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final r = await Api.instance.post('orders/delivery-feedback', {
        'n': widget.n,
        'k': widget.k,
        'rating': rating,
        if (_note.text.trim().isNotEmpty) 'note': _note.text.trim(),
      });
      if (!mounted) return;
      HapticFeedback.lightImpact();
      toast(context, tr('شكراً لك! وصلنا تقييمك.'));
      widget.onSaved(Map<String, dynamic>.from(r['order'] as Map));
    } catch (e) {
      if (mounted) {
        setState(() {
          _sending = false;
          _error = e.toString();
        });
      }
    }
  }

  void _choose(int r) {
    if (_sending) return;
    HapticFeedback.selectionClick();
    if (r == 3) {
      setState(() => _pick = 3);
      _send(3);
      return;
    }
    setState(() => _pick = r);
  }

  Widget _designed() {
    final rated = widget.data['rating'];
    if (rated != null) {
      return AcNote(text: tr('قيّمت تجربة التوصيل: {0}، شكراً لك!', [_labels[toI(rated)] ?? '']));
    }
    return AcNote(
      title: tr('كيف كانت تجربة التوصيل؟'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 7),
          Row(
            children: [
              for (final r in const [3, 2, 1]) ...[
                if (r != 3) const SizedBox(width: 6),
                Expanded(
                  child: AcButton(
                    _labels[r]!,
                    kind: _pick == r ? AcKind.go : AcKind.alt,
                    height: 40,
                    busy: _sending && _pick == r,
                    onTap: () => _choose(r),
                  ),
                ),
              ],
            ],
          ),
          if (_pick == 1 || _pick == 2) ...[
            const SizedBox(height: 10),
            TextField(
              controller: _note,
              selectionControls: pageDragControls(_note),
              maxLength: 300,
              minLines: 2,
              maxLines: 4,
              style: TextStyle(color: Ac.text, fontSize: 16),
              decoration: InputDecoration(hintText: tr('وش اللي ما عجبك؟ (اختياري)'), counterText: ''),
            ),
            const SizedBox(height: 9),
            AcButton(tr('إرسال التقييم'), busy: _sending, onTap: () => _send(_pick!)),
          ],
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: tx(_error!, size: 14, c: Ac.bad),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (AcScope.on(context)) return _designed();
    final rated = widget.data['rating'];
    if (rated != null) {
      final r = toI(rated);
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Text(_emoji[r] ?? '', style: const TextStyle(fontSize: 24)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                tr('قيّمت تجربة التوصيل: {0} — شكراً لك!', [_labels[r] ?? '']),
                style: TextStyle(color: AppColors.text, fontSize: 13.5, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      );
    }
    return Material(
      color: AppColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.local_shipping_outlined, size: 22, color: AppColors.link),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    tr('كيف كانت تجربة التوصيل؟'),
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.text),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                for (final r in const [3, 2, 1]) ...[
                  if (r != 3) const SizedBox(width: 10),
                  Expanded(
                    child: _Face(
                      emoji: _emoji[r]!,
                      label: _labels[r]!,
                      color: _colors[r]!,
                      selected: _pick == r,
                      dimmed: _pick != null && _pick != r,
                      loading: _sending && _pick == r,
                      onTap: () => _choose(r),
                    ),
                  ),
                ],
              ],
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut,
              alignment: Alignment.topCenter,
              child: _pick == 1 || _pick == 2
                  ? Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextField(
                            controller: _note,
                            selectionControls: pageDragControls(_note),
                            maxLength: 300,
                            minLines: 2,
                            maxLines: 4,
                            style: TextStyle(color: AppColors.text, fontSize: 14),
                            decoration: InputDecoration(
                              hintText: tr('وش اللي ما عجبك؟ (اختياري)'),
                              hintStyle: TextStyle(color: AppColors.muted, fontSize: 13.5),
                              filled: true,
                              fillColor: AppColors.soft,
                              counterText: '',
                              contentPadding: const EdgeInsets.all(12),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(color: AppColors.border),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(color: AppColors.border),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(color: AppColors.orange, width: 1.4),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          AmazonButton(
                            label: tr('إرسال التقييم'),
                            icon: Icons.send_rounded,
                            height: 46,
                            loading: _sending,
                            onTap: _sending ? null : () => _send(_pick!),
                          ),
                        ],
                      ),
                    )
                  : const SizedBox(width: double.infinity),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_error!, style: const TextStyle(color: Color(0xFFCC0C39), fontSize: 12.5)),
              ),
          ],
        ),
      ),
    );
  }
}

class _Face extends StatelessWidget {
  const _Face({
    required this.emoji,
    required this.label,
    required this.color,
    required this.selected,
    required this.dimmed,
    required this.loading,
    required this.onTap,
  });

  final String emoji;
  final String label;
  final Color color;
  final bool selected;
  final bool dimmed;
  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 180),
      opacity: dimmed ? 0.45 : 1,
      child: AnimatedScale(
        duration: const Duration(milliseconds: 180),
        scale: selected ? 1.04 : 1,
        child: Material(
          color: selected ? color.withValues(alpha: AppColors.dark ? 0.18 : 0.10) : AppColors.soft,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: selected ? color : AppColors.border, width: selected ? 1.6 : 1),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Column(
                children: [
                  SizedBox(
                    height: 34,
                    child: Center(
                      child: loading
                          ? SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2, color: color),
                            )
                          : Text(emoji, style: const TextStyle(fontSize: 30)),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: selected ? color : AppColors.text,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
