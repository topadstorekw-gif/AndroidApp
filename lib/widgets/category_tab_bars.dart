import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import 'common.dart';

/// أشكال شريط أسماء الأقسام في «تبويبات الأقسام» من لوحة التحكم (bar)، نفس الموقع: TAB_BARS و css ‏.ctb-photos/line/folder
/// غير الموجود هنا (pills أو خادم قديم أو شكل جديد) = الكبسولات في category_tabs.dart
const categoryTabBars = {'photos', 'line', 'folder'};

const _on = Color(0xFFFF9900);

/// تبويب واحد بأحد الأشكال الثلاثة
class CategoryTabItem extends StatelessWidget {
  const CategoryTabItem({
    super.key,
    required this.bar,
    required this.name,
    required this.image,
    required this.count,
    required this.selected,
    required this.navy,
    required this.onTap,
  });

  final String bar;
  final String name;
  final String image;

  /// المنتجات المعروضة في التبويب (شكل line)
  final int count;
  final bool selected;

  /// القسم كله كحلي (شكل البطاقات «داكن»)
  final bool navy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final motion = still ? Duration.zero : const Duration(milliseconds: 200);
    return Semantics(
      button: true,
      selected: selected,
      label: name,
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: switch (bar) {
            'photos' => _photo(motion),
            'line' => _line(motion),
            _ => _folder(),
          },
        ),
      ),
    );
  }

  Color get _text => navy ? Colors.white : AppColors.text;
  Color get _muted => navy ? const Color(0xFFB9C2CD) : AppColors.muted;

  /// صورة القسم على خلفية فاتحة في الوضعين (بياض الصورة يذوب فيها)، وبدون صورة = أول حرف
  Widget _picture(Color bg) {
    if (image.isNotEmpty) {
      return NetImage(
        image,
        width: double.infinity,
        height: double.infinity,
        color: bg,
        colorBlendMode: BlendMode.multiply,
      );
    }
    final n = name.trim();
    return Center(
      child: Text(
        n.isEmpty ? '' : n.characters.first,
        textScaler: TextScaler.noScaling,
        style: const TextStyle(fontSize: 22, height: 1, fontWeight: FontWeight.w700, color: Color(0xFF7A828A)),
      ),
    );
  }

  Widget _photo(Duration motion) {
    final bg = selected
        ? (AppColors.dark ? const Color(0xFFFFE6BD) : const Color(0xFFFFF3DC))
        : (AppColors.dark ? const Color(0xFFD5D9DE) : (navy ? Colors.white : const Color(0xFFF3F4F6)));
    return SizedBox(
      width: 84,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: motion,
            width: 78,
            height: 78,
            padding: const EdgeInsets.all(2.5),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: selected ? _on : _on.withValues(alpha: 0), width: 2.5),
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: bg,
                border: selected || navy || AppColors.dark ? null : Border.all(color: const Color(0xFFE4E7EA)),
              ),
              child: ClipOval(
                child: Padding(padding: const EdgeInsets.all(10), child: _picture(bg)),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.35,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              color: selected ? _text : _muted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _line(Duration motion) {
    final night = navy || AppColors.dark;
    return SizedBox(
      height: 50,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: selected ? 17 : 15,
                    height: 1.3,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    color: selected ? _text : _muted,
                  ),
                ),
                const SizedBox(width: 7),
                Container(
                  constraints: const BoxConstraints(minWidth: 21),
                  height: 21,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(11),
                    color: selected
                        ? (navy ? AppColors.accent : (night ? const Color(0xFF4A3512) : const Color(0xFFFFE9C4)))
                        : (navy
                              ? const Color(0xFF2B3848)
                              : (night ? const Color(0xFF252C35) : const Color(0xFFF1F3F5))),
                  ),
                  child: Text(
                    '$count',
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.1,
                      fontWeight: FontWeight.w700,
                      color: selected
                          ? (navy
                                ? const Color(0xFF131921)
                                : (night ? const Color(0xFFFFC46B) : const Color(0xFF8A4B00)))
                          : _muted,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            left: 10,
            right: 10,
            bottom: 0,
            child: AnimatedContainer(
              duration: motion,
              height: 4,
              decoration: BoxDecoration(
                color: selected ? _on : _on.withValues(alpha: 0),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _folder() {
    final row = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (selected && image.isNotEmpty) ...[
          Container(
            width: 34,
            height: 34,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(color: _tile, borderRadius: BorderRadius.circular(8)),
            child: _picture(_tile),
          ),
          const SizedBox(width: 8),
        ],
        Text(
          name,
          maxLines: 1,
          style: TextStyle(
            fontSize: selected ? 15.5 : 14.5,
            height: 1.3,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            color: selected ? _text : const Color(0xFFC9D0D8),
          ),
        ),
      ],
    );
    return selected
        ? CustomPaint(
            painter: _FolderTab(CategoryTabsPanel.folderTab(navy)),
            child: Container(height: 50, padding: const EdgeInsets.symmetric(horizontal: 16), child: row),
          )
        : Container(height: 44, padding: const EdgeInsets.symmetric(horizontal: 14), child: row);
  }

  Color get _tile => AppColors.dark ? const Color(0xFFD5D9DE) : Colors.white;
}

/// ألوان شريط «تبويب متصل»
abstract final class CategoryTabsPanel {
  /// التبويب المختار بلون القسم نفسه حتى يتصل بالمنتجات
  static Color folderTab(bool navy) => navy ? const Color(0xFF222D3B) : AppColors.card;

  static List<Color> folderBar(bool navy) => navy
      ? (AppColors.dark ? const [Color(0xFF0B1016), Color(0xFF0B1016)] : const [Color(0xFF0E141C), Color(0xFF0E141C)])
      : (AppColors.dark ? const [Color(0xFF2B3746), Color(0xFF232D3A)] : const [Color(0xFF2A3645), Color(0xFF1B2430)]);

  /// القسم الكحلي مع هذا الشكل: أعلاه لون واحد (لون التبويب) ثم يغمق
  static const folderNavy = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF222D3B), Color(0xFF222D3B), Color(0xFF131921)],
    stops: [0, 0.4, 1],
  );
}

/// يقص الشريط من الجوانب فقط، ويترك نقطة تحته للتبويب المختار
class FolderClip extends CustomClipper<Rect> {
  const FolderClip();

  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, size.width, size.height + 1);

  @override
  bool shouldReclip(FolderClip oldClipper) => false;
}

/// تبويب بزوايا علوية دائرية وأطراف سفلية تنحني للخارج
class _FolderTab extends CustomPainter {
  const _FolderTab(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const r = Radius.circular(14);
    final w = size.width, h = size.height;
    canvas.drawPath(
      Path()
        ..moveTo(-14, h)
        ..arcToPoint(Offset(0, h - 14), radius: r, clockwise: false)
        ..lineTo(0, 14)
        ..arcToPoint(const Offset(14, 0), radius: r)
        ..lineTo(w - 14, 0)
        ..arcToPoint(Offset(w, 14), radius: r)
        ..lineTo(w, h - 14)
        ..arcToPoint(Offset(w + 14, h), radius: r, clockwise: false)
        ..lineTo(w + 14, h + 1) // نقطة زيادة فوق حافة الشريط: لا يظهر خط رفيع بين التبويب والمنتجات
        ..lineTo(-14, h + 1)
        ..close(),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_FolderTab old) => old.color != color;
}
