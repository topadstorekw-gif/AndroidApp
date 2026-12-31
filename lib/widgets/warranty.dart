import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import '../core/theme.dart';

/// بطاقات الضمان (تصميم المالك 0.11.17): بطاقة كبيرة في صفحة المنتج تحت السعر،
/// وبطاقة أصغر في تفاصيل الطلب تحت المنتج (ساري/منتهي) من warranty_months / warranty_start / warranty_until.

/// «ضمان سنة كاملة» / «ضمان سنتين» / «ضمان 3 أشهر» / «ضمان 18 شهر»…
String warrantyTitle(int months) {
  switch (months) {
    case 12:
      return tr('ضمان سنة كاملة');
    case 24:
      return tr('ضمان سنتين');
    case 36:
      return tr('ضمان 3 سنوات');
    case 1:
      return tr('ضمان شهر واحد');
    case 2:
      return tr('ضمان شهرين');
  }
  if (months >= 3 && months <= 10) return tr('ضمان {0} أشهر', [months]);
  return tr('ضمان {0} شهر', [months]);
}

const _arMonths = [
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];
const _enMonths = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// "2026-12-14" ← تاريخ (بدون وقت)، أو null
DateTime? _parseDay(String s) {
  final m = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})').firstMatch(s.trim());
  if (m == null) return null;
  return DateTime(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
}

/// «14 ديسمبر 2026» (أسماء الشهور بالعربي والأرقام إنجليزية)
String _fmtDay(DateTime d) => '${d.day} ${(L.en ? _enMonths : _arMonths)[d.month - 1]} ${d.year}';

/// سطر الضمان تحت المنتج في أشكال «حسابي»: «ضمان سنة كاملة، حتى 20 ديسمبر 2027»
String warrantyLine(int months, String until) {
  final to = _parseDay(until);
  if (to == null) return warrantyTitle(months);
  final now = DateTime.now();
  final ended = to.isBefore(DateTime(now.year, now.month, now.day));
  return tr(ended ? '{0}، انتهى في {1}' : '{0}، حتى {1}', [warrantyTitle(months), _fmtDay(to)]);
}

// ألوان البطاقة (فاتح / ليلي)
Color get _border => AppColors.dark ? const Color(0xFF1F5A48) : const Color(0xFFB7E4D3);
Color get _bgFrom => AppColors.dark ? const Color(0xFF0F2A23) : const Color(0xFFEFFAF5);
Color get _okBg => AppColors.dark ? const Color(0xFF134E3F) : const Color(0xFFD8F3E8);
Color get _okFg => AppColors.dark ? const Color(0xFF6EE7B7) : const Color(0xFF067D62);
Color get _subFg => AppColors.dark ? const Color(0xFFA7B3B0) : const Color(0xFF475050);

BoxDecoration _cardDecoration(double radius) => BoxDecoration(
  border: Border.all(color: _border),
  borderRadius: BorderRadius.circular(radius),
  gradient: LinearGradient(
    begin: AlignmentDirectional.centerStart,
    end: AlignmentDirectional.centerEnd,
    colors: [_bgFrom, AppColors.card],
  ),
);

/// شارة صغيرة بزوايا دائرية («مضمون» / «ساري» / «منتهي»)
class _Pill extends StatelessWidget {
  const _Pill(this.text, {required this.bg, required this.fg, this.size = 12});
  final String text;
  final Color bg;
  final Color fg;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(horizontal: size > 11.5 ? 12 : 9, vertical: size > 11.5 ? 5 : 3),
    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
    child: Text(
      text,
      style: TextStyle(fontSize: size, fontWeight: FontWeight.w800, color: fg, height: 1.2),
    ),
  );
}

/// صفحة المنتج: بطاقة بعرض كامل تحت السعر
class WarrantyCard extends StatelessWidget {
  const WarrantyCard({super.key, required this.months});
  final int months;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: _cardDecoration(14),
    child: Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF0A9A78), Color(0xFF05664F)],
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF05664F).withValues(alpha: 0.25),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: const Icon(Icons.verified_user_outlined, color: Colors.white, size: 23),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                warrantyTitle(months),
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.text, height: 1.35),
              ),
              const SizedBox(height: 2),
              Text(
                tr('كفالة من المتجر تبدأ من يوم الشراء'),
                style: TextStyle(fontSize: 12.5, color: _subFg, height: 1.4),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        _Pill(tr('مضمون'), bg: _okBg, fg: _okFg),
      ],
    ),
  );
}

/// تفاصيل الطلب: بطاقة أصغر تحت المنتج (بعد IMEI) — ساري أو منتهي حسب تاريخ النهاية
class OrderWarrantyCard extends StatelessWidget {
  const OrderWarrantyCard({super.key, required this.months, required this.start, required this.until});
  final int months;
  final String start;
  final String until;

  @override
  Widget build(BuildContext context) {
    final from = _parseDay(start), to = _parseDay(until);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final expired = to != null && to.isBefore(today);
    final dates = from != null && to != null
        ? tr('من {0} إلى {1}', [_fmtDay(from), _fmtDay(to)])
        : (to != null ? tr('حتى {0}', [_fmtDay(to)]) : '');
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: _cardDecoration(10),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF067D62)),
            child: const Icon(Icons.verified_user_outlined, color: Colors.white, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      warrantyTitle(months),
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.text, height: 1.35),
                    ),
                    if (to != null)
                      expired
                          ? _Pill(
                              tr('منتهي'),
                              size: 11,
                              bg: AppColors.dark ? const Color(0xFF4A1D17) : const Color(0xFFFDE8E4),
                              fg: AppColors.dark ? const Color(0xFFFCA5A5) : const Color(0xFFB12704),
                            )
                          : _Pill(tr('ساري'), size: 11, bg: _okBg, fg: _okFg),
                  ],
                ),
                if (dates.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(dates, style: TextStyle(fontSize: 12, color: AppColors.muted, height: 1.4)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
