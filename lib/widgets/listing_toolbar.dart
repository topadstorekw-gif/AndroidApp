import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/i18n.dart';
import '../core/models.dart';
import '../core/theme.dart';
import 'common.dart';
import 'filter_sheet.dart';

/// شكل شريط البحث والتصفية والترتيب في صفحات الأقسام/العلامات/العروض (0.11.57)، يختاره المالك من
/// لوحة التحكم ← التطبيق: تحكم وإحصاءات (settings/public.app.bar_style)، ويُحفظ في الجهاز حتى يظهر من أول فتح:
/// 0 الأساسي (0.11.56)، 1 الكبسولة الذكية، 2 اللوحة الموحدة، 3 الترتيب السريع
class ToolbarDesigns {
  ToolbarDesigns._();

  static final style = ValueNotifier<int>(0);
  static const _key = 'bar_style_v1';

  static Future<void> load() async {
    try {
      style.value = ((await SharedPreferences.getInstance()).getInt(_key) ?? 0).clamp(0, 3);
    } catch (_) {}
  }

  static void set(int v) {
    v = v.clamp(0, 3);
    if (v == style.value) return;
    style.value = v;
    SharedPreferences.getInstance().then((p) => p.setInt(_key, v)).catchError((_) => false);
  }
}

/// الشريط نفسه: مربع البحث داخل القسم + عدد المنتجات + التصفية + الترتيب + شبكة/قائمة.
/// في صفحة البحث (0.11.59) بدون مربع البحث (`controller: null`) لأن البحث في الأعلى، ونفس الشكل المختار للباقي.
class ListingToolbar extends StatelessWidget {
  const ListingToolbar({
    super.key,
    required this.style,
    this.controller,
    this.hint = '',
    required this.count,
    required this.filter,
    required this.all,
    required this.onChanged,
    required this.listMode,
    required this.onView,
  });

  final int style;
  final TextEditingController? controller;
  final String hint;
  final int count;
  final ProductFilter filter;
  final List<Product> all;
  final VoidCallback onChanged;
  final bool listMode;
  final VoidCallback onView;

  Future<void> _filter(BuildContext context) async {
    if (await showFilterSheet(context, filter, all)) onChanged();
  }

  void _sort(BuildContext context) => showSortSheet(context, filter, all, onChanged);

  bool get _search => controller != null;

  @override
  Widget build(BuildContext context) {
    // الشاشات الأعرض من الجوال: نفس عرض المنتجات تحته وأطرافها (الشبكة بعرض الشاشة، والقائمة 760 في الوسط).
    // وتكبير خط الجوال محدود حتى لا تتزاحم الأزرار
    final wide = productColumns(MediaQuery.sizeOf(context).width) > 2;
    final side = !wide ? 0.0 : (listMode ? wideSide(context, 760, 10) : 10.0);
    final pad = wide ? 0.0 : 12.0;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: side),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.25,
        child: switch (style) {
          1 => _smart(context, pad),
          2 => _panel(context, pad),
          3 => _chips(context, pad),
          _ => _classic(context, pad),
        },
      ),
    );
  }

  // ───────── 0) الأساسي (0.11.56): مربع بحث كبسولة، وتحته العدد + «تصفية» + «ترتيب» + زر العرض
  Widget _classic(BuildContext context, double pad) => Column(
    children: [
      if (_search)
        Padding(
          padding: EdgeInsets.fromLTRB(pad, 10, pad, 0),
          child: Container(
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppColors.dark ? AppColors.border : const Color(0xFFE6E8EB)),
              boxShadow: AppColors.dark
                  ? null
                  : const [BoxShadow(color: Color(0x0F000000), blurRadius: 10, offset: Offset(0, 3))],
            ),
            child: Row(
              children: [
                const SizedBox(width: 14),
                Icon(Icons.search_rounded, size: 21, color: AppColors.muted),
                const SizedBox(width: 8),
                Expanded(child: _field(hint)),
                _clear(),
              ],
            ),
          ),
        ),
      FilterBar(
        count: count,
        filter: filter,
        all: all,
        onChanged: onChanged,
        listMode: listMode,
        onView: onView,
        side: pad,
      ),
    ],
  );

  // ───────── 1) الكبسولة الذكية: زر التصفية الأصفر داخل مربع البحث، وتحته العدد + الترتيب + مفتاح العرض
  Widget _smart(BuildContext context, double pad) => Padding(
    padding: EdgeInsets.fromLTRB(pad, 12, pad, 2),
    child: Column(
      children: [
        if (_search) ...[
          Container(
            height: 52,
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: AppColors.dark ? AppColors.border : const Color(0xFFE6E8EB)),
              boxShadow: AppShadow.soft,
            ),
            child: Row(
              children: [
                const SizedBox(width: 16),
                Icon(Icons.search_rounded, size: 22, color: AppColors.muted),
                const SizedBox(width: 8),
                Expanded(child: _field(hint)),
                _clear(),
                Padding(padding: const EdgeInsetsDirectional.only(end: 6), child: _yellowFilter(context, 40)),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        Row(
          children: [
            const SizedBox(width: 4),
            _countText(),
            const Spacer(),
            _Tap(
              onTap: () => _sort(context),
              child: Container(
                height: 38,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: AppColors.card,
                  borderRadius: BorderRadius.circular(19),
                  border: Border.all(color: AppColors.dark ? AppColors.border : const Color(0xFFE3E6E8)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.swap_vert_rounded, size: 18, color: AppColors.text),
                    const SizedBox(width: 5),
                    Text(
                      sortShort(filter.sortIn(all)),
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(width: 2),
                    Icon(Icons.expand_more_rounded, size: 18, color: AppColors.muted),
                  ],
                ),
              ),
            ),
            if (!_search) ...[const SizedBox(width: 8), _yellowFilter(context, 38)],
            const SizedBox(width: 8),
            _Segmented(list: listMode, onView: onView),
          ],
        ),
      ],
    ),
  );

  /// زر التصفية الأصفر الدائري (بشارة العدد)
  Widget _yellowFilter(BuildContext context, double size) => _Badge(
    n: filter.activeCount,
    child: _Tap(
      onTap: () => _filter(context),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFFE14D), Color(0xFFFFD814)],
          ),
          border: Border.all(color: const Color(0xFFF2C200)),
        ),
        child: const Icon(Icons.tune_rounded, size: 20, color: Color(0xFF0F1111)),
      ),
    ),
  );

  // ───────── 2) اللوحة الموحدة: بطاقة بيضاء فيها البحث، وتحته 3 أزرار متساوية بفواصل
  Widget _panel(BuildContext context, double pad) {
    final n = filter.activeCount;
    final sort = filter.sortIn(all);
    final sep = Container(width: 1, height: 22, color: AppColors.dark ? AppColors.border : const Color(0xFFE8EAED));
    return Padding(
      padding: EdgeInsets.fromLTRB(pad, 12, pad, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.dark ? AppColors.border : const Color(0xFFE9EBEE)),
              boxShadow: AppShadow.soft,
            ),
            child: Column(
              children: [
                if (_search) ...[
                  Container(
                    height: 46,
                    decoration: BoxDecoration(
                      color: AppColors.dark ? AppColors.soft : const Color(0xFFF2F3F5),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        const SizedBox(width: 12),
                        Icon(Icons.search_rounded, size: 21, color: AppColors.muted),
                        const SizedBox(width: 8),
                        Expanded(child: _field(hint)),
                        _clear(),
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                ],
                SizedBox(
                  height: 44,
                  child: Row(
                    children: [
                      Expanded(
                        child: _Seg(
                          icon: Icons.swap_vert_rounded,
                          label: sort == SortBy.featured ? tr('ترتيب') : sortShort(sort),
                          active: sort != SortBy.featured,
                          onTap: () => _sort(context),
                        ),
                      ),
                      sep,
                      Expanded(
                        child: _Seg(
                          icon: Icons.tune_rounded,
                          label: tr('تصفية'),
                          count: n,
                          active: n > 0,
                          onTap: () => _filter(context),
                        ),
                      ),
                      sep,
                      Expanded(
                        child: _Seg(
                          icon: listMode ? Icons.view_agenda_outlined : Icons.grid_view_rounded,
                          label: listMode ? tr('قائمة') : tr('شبكة'),
                          onTap: () {
                            HapticFeedback.selectionClick();
                            onView();
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(6, 10, 6, 0),
            child: Text(
              tr('عرض {0} منتج', ['$count']),
              style: TextStyle(fontSize: 12.5, color: AppColors.muted, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  // ───────── 3) الترتيب السريع: بحث بخلفية هادئة + زر تصفية داكن مربع، وتحته الترتيب كرقائق ظاهرة ومفتاح العرض
  Widget _chips(BuildContext context, double pad) {
    final dark = AppColors.dark;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_search) ...[
            Padding(
              padding: EdgeInsets.symmetric(horizontal: pad),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 48,
                      decoration: BoxDecoration(
                        color: AppColors.card,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: dark ? AppColors.border : const Color(0xFFE3E6E8), width: 1.2),
                      ),
                      child: Row(
                        children: [
                          const SizedBox(width: 12),
                          Icon(Icons.search_rounded, size: 21, color: AppColors.muted),
                          const SizedBox(width: 8),
                          Expanded(child: _field(hint)),
                          _clear(),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _darkFilter(context, 48),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(horizontal: pad),
              children: [
                // صفحة البحث: زر التصفية أول الرقائق (لا يوجد صف بحث)
                if (!_search)
                  Padding(padding: const EdgeInsetsDirectional.only(end: 6), child: _darkFilter(context, 36)),
                for (final s in sortOptions(all))
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 6),
                    child: _SortChip(
                      label: s == SortBy.featured ? tr('الأنسب') : sortShort(s),
                      selected: filter.sortIn(all) == s,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        filter.sort = s;
                        onChanged();
                      },
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsetsDirectional.fromSTEB(pad + 4, 8, pad, 0),
            child: Row(
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(color: Color(0xFFFFC107), shape: BoxShape.circle),
                ),
                const SizedBox(width: 6),
                Text(
                  tr('{0} منتج', ['$count']),
                  style: TextStyle(fontSize: 12.5, color: AppColors.muted, fontWeight: FontWeight.w700),
                ),
                const Spacer(),
                for (final forList in [false, true])
                  Padding(
                    padding: const EdgeInsetsDirectional.only(start: 4),
                    child: _Tap(
                      onTap: () {
                        if (listMode == forList) return;
                        HapticFeedback.selectionClick();
                        onView();
                      },
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: listMode == forList ? AppColors.card : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: listMode == forList
                                ? (dark ? AppColors.border : const Color(0xFFE3E6E8))
                                : Colors.transparent,
                          ),
                        ),
                        child: Icon(
                          forList ? Icons.view_agenda_outlined : Icons.grid_view_rounded,
                          size: 17,
                          color: listMode == forList ? AppColors.text : AppColors.muted,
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
  }

  /// زر التصفية المربع الداكن (الأصفر بالليلي) بشارة العدد
  Widget _darkFilter(BuildContext context, double size) {
    final dark = AppColors.dark;
    return _Badge(
      n: filter.activeCount,
      child: _Tap(
        onTap: () => _filter(context),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(size * 0.29),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: dark
                  ? const [Color(0xFFFFE066), Color(0xFFFFC107)]
                  : const [Color(0xFF2A3442), Color(0xFF131921)],
            ),
          ),
          child: Icon(
            Icons.tune_rounded,
            size: size < 40 ? 18 : 21,
            color: dark ? const Color(0xFF131921) : Colors.white,
          ),
        ),
      ),
    );
  }

  Widget _countText() => Text.rich(
    TextSpan(
      children: [
        TextSpan(
          text: '$count',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.text),
        ),
        TextSpan(
          text: ' ${tr('منتج')}',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.muted),
        ),
      ],
    ),
  );

  Widget _field(String hint) => TextField(
    controller: controller!,
    textInputAction: TextInputAction.search,
    style: TextStyle(fontSize: 14.5, color: AppColors.text),
    decoration: InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(fontSize: 13.5, color: AppColors.muted),
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
      filled: false,
      isDense: true,
      contentPadding: EdgeInsets.zero,
    ),
  );

  Widget _clear() => ValueListenableBuilder<TextEditingValue>(
    valueListenable: controller!,
    builder: (context, v, _) => v.text.isEmpty
        ? const SizedBox(width: 8)
        : IconButton(
            tooltip: tr('مسح'),
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.cancel_rounded, size: 19, color: AppColors.muted),
            onPressed: controller!.clear,
          ),
  );
}

/// أسماء الترتيب المختصرة للأزرار
String sortShort(SortBy s) => switch (s) {
  SortBy.featured => tr('ترتيب'),
  SortBy.newest => tr('الأحدث'),
  SortBy.priceLow => tr('الأقل سعراً'),
  SortBy.priceHigh => tr('الأعلى سعراً'),
};

/// نافذة الترتيب السفلية (بدل القائمة المنبثقة)
Future<void> showSortSheet(
  BuildContext context,
  ProductFilter filter,
  List<Product> all,
  VoidCallback onChanged,
) async {
  final now = filter.sortIn(all);
  final icons = {
    SortBy.featured: Icons.auto_awesome_rounded,
    SortBy.newest: Icons.fiber_new_rounded,
    SortBy.priceLow: Icons.south_rounded,
    SortBy.priceHigh: Icons.north_rounded,
  };
  final v = await showModalBottomSheet<SortBy>(
    context: context,
    showDragHandle: true,
    backgroundColor: AppColors.card,
    builder: (c) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('ترتيب حسب'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            for (final s in sortOptions(all))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Material(
                  color: now == s ? const Color(0x1FFFC107) : AppColors.soft,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: now == s ? const Color(0xFFFFC107) : AppColors.border),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => Navigator.pop(c, s),
                    child: SizedBox(
                      height: 50,
                      child: Row(
                        children: [
                          const SizedBox(width: 14),
                          Icon(icons[s], size: 20, color: AppColors.text),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              sortLabels[s]!,
                              style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                            ),
                          ),
                          if (now == s)
                            const Padding(
                              padding: EdgeInsetsDirectional.only(end: 14),
                              child: Icon(Icons.check_circle_rounded, size: 22, color: Color(0xFFE29E00)),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
  if (v != null && v != now) {
    filter.sort = v;
    onChanged();
  }
}

class _Tap extends StatefulWidget {
  const _Tap({required this.child, required this.onTap});
  final Widget child;
  final VoidCallback onTap;

  @override
  State<_Tap> createState() => _TapState();
}

class _TapState extends State<_Tap> {
  bool _down = false;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTapDown: (_) => setState(() => _down = true),
    onTapCancel: () => setState(() => _down = false),
    onTapUp: (_) => setState(() => _down = false),
    onTap: widget.onTap,
    child: AnimatedScale(scale: _down ? 0.94 : 1, duration: const Duration(milliseconds: 110), child: widget.child),
  );
}

/// شارة عدد التصفيات المفعّلة فوق زر التصفية
class _Badge extends StatelessWidget {
  const _Badge({required this.n, required this.child});
  final int n;
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      child,
      if (n > 0)
        PositionedDirectional(
          top: -3,
          end: -3,
          child: Container(
            constraints: const BoxConstraints(minWidth: 18),
            height: 18,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
              color: const Color(0xFFE77600),
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: AppColors.card, width: 1.5),
            ),
            alignment: Alignment.center,
            child: Text(
              '$n',
              style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800, height: 1.1),
            ),
          ),
        ),
    ],
  );
}

/// مفتاح شبكة/قائمة بخلفية هادئة والمختار دائرة بيضاء تتحرك
class _Segmented extends StatelessWidget {
  const _Segmented({required this.list, required this.onView});
  final bool list;
  final VoidCallback onView;

  @override
  Widget build(BuildContext context) {
    Widget item(bool forList, IconData icon) {
      final on = list == forList;
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: on
            ? null
            : () {
                HapticFeedback.selectionClick();
                onView();
              },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: 34,
          height: 32,
          decoration: BoxDecoration(
            color: on ? AppColors.card : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
            boxShadow: on && !AppColors.dark
                ? const [BoxShadow(color: Color(0x22000000), blurRadius: 6, offset: Offset(0, 2))]
                : null,
          ),
          child: Icon(icon, size: 18, color: on ? AppColors.text : AppColors.muted),
        ),
      );
    }

    return Container(
      height: 38,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.dark ? AppColors.soft : const Color(0xFFE6E8EB),
        borderRadius: BorderRadius.circular(19),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [item(false, Icons.grid_view_rounded), item(true, Icons.view_agenda_outlined)],
      ),
    );
  }
}

/// زر في اللوحة الموحدة: أيقونة + اسم (+ عدد)
class _Seg extends StatelessWidget {
  const _Seg({required this.icon, required this.label, required this.onTap, this.count = 0, this.active = false});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final int count;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final c = active ? const Color(0xFFC77700) : AppColors.text;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 19, color: c),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: c),
            ),
          ),
          if (count > 0) ...[
            const SizedBox(width: 5),
            Container(
              width: 18,
              height: 18,
              decoration: const BoxDecoration(color: Color(0xFFE77600), shape: BoxShape.circle),
              alignment: Alignment.center,
              child: Text(
                '$count',
                style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// رقاقة ترتيب ظاهرة (الشكل 3)
class _SortChip extends StatelessWidget {
  const _SortChip({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.dark;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? null : AppColors.card,
          gradient: selected
              ? LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: dark
                      ? const [Color(0xFFFFE066), Color(0xFFFFC107)]
                      : const [Color(0xFF2A3442), Color(0xFF131921)],
                )
              : null,
          borderRadius: BorderRadius.circular(18),
          border: selected ? null : Border.all(color: dark ? AppColors.border : const Color(0xFFE3E6E8)),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: selected ? (dark ? const Color(0xFF131921) : Colors.white) : AppColors.text,
          ),
        ),
      ),
    );
  }
}
