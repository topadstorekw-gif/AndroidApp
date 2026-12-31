import 'dart:async';
import 'dart:math' as math;

// نفس الصنف اللي يستخدمه حقل الآيفون الافتراضي (قائمة النسخ من contextMenuBuilder)
// ignore: deprecated_member_use
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoTextSelectionHandleControls;
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// لوحة المفاتيح في صفحات الدخول و«حسابي» (1.0.30): تتسكر بالضغط على مكان فاضي، ولا ترجع تنفتح بروحها،
/// والخطأ البعيد تنزل له الصفحة، والسحب من فوق المؤشر يحرك الصفحة.

/// يسكّر لوحة المفاتيح وينسى الخانة: FocusScope.unfocus يخليها محفوظة فترجع لوحة المفاتيح بعد الرجوع من صفحة أو نافذة
void hideKeyboard() {
  final f = FocusManager.instance.primaryFocus;
  if (f != null && f is! FocusScopeNode) f.unfocus();
}

/// الضغط على مكان فاضي يسكّر لوحة المفاتيح (لوحة أرقام الآيفون ما فيها زر «تم»).
/// السحب ما يسكّرها: كان يمنع النزول ويهز الصفحة (بلاغ المالك).
class TapToHideKeyboard extends StatefulWidget {
  const TapToHideKeyboard({super.key, required this.child});
  final Widget child;

  @override
  State<TapToHideKeyboard> createState() => _TapToHideKeyboardState();
}

class _TapToHideKeyboardState extends State<TapToHideKeyboard> {
  /// الصفحة تمشي بعد السحب: لمستها توقفها فقط ولا توصل للخانة، فما نسكّر لوحة المفاتيح
  bool _moving = false;
  bool _skip = false;

  bool _onScroll(ScrollNotification n) {
    if (n.metrics.axis != Axis.vertical) return false;
    if (n is ScrollStartNotification) _moving = true;
    // اللمسة نفسها توقف الصفحة قبل ما توصلنا، فننتظر لين تخلص
    if (n is ScrollEndNotification) scheduleMicrotask(() => _moving = false);
    return false;
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: (_) => _skip = _moving,
    child: GestureDetector(
      behavior: HitTestBehavior.translucent,
      excludeFromSemantics: true,
      onTap: () {
        if (!_skip) hideKeyboard();
      },
      child: NotificationListener<ScrollNotification>(onNotification: _onScroll, child: widget.child),
    ),
  );
}

/// فحص النموذج: إذا أول خانة فيها خطأ بعيدة عن الشاشة تنزل لها الصفحة (كان الزر يبدو كأنه ما يشتغل)
bool checkForm(GlobalKey<FormState> form) {
  final bad = form.currentState?.validateGranularly();
  if (bad == null) return false;
  if (bad.isEmpty) return true;
  // بعد ما ينرسم سطر الخطأ. الأعلى في الصفحة هو الأول
  WidgetsBinding.instance.addPostFrameCallback((_) {
    BuildContext? first;
    var y = double.infinity;
    for (final f in bad) {
      if (!f.mounted) continue;
      final box = f.context.findRenderObject();
      if (box is! RenderBox || !box.attached) continue;
      final top = box.localToGlobal(Offset.zero).dy;
      if (top < y) {
        y = top;
        first = f.context;
      }
    }
    if (first != null) showInPage(first);
  });
  return false;
}

/// ينزل أو يصعد لين يبان [context]، وما يحرك الصفحة إذا كان باين
void showInPage(BuildContext context) {
  final box = context.findRenderObject();
  final page = Scrollable.maybeOf(context)?.context.findRenderObject();
  if (box is! RenderBox || page is! RenderBox) return;
  final top = box.localToGlobal(Offset.zero).dy;
  final from = page.localToGlobal(Offset.zero).dy;
  final view = View.of(context);
  final keyboard = (view.physicalSize.height - view.viewInsets.bottom) / view.devicePixelRatio;
  final to = (from + page.size.height).clamp(0.0, keyboard);
  // فوق: شريط الساعة وزر الإغلاق في شكلي الدخول 1 و7 يغطون بداية الصفحة
  final free = math.max(from, view.padding.top / view.devicePixelRatio + 58);
  final h = box.size.height;
  if (top >= free && top + h <= to) return;
  final want = free + math.max(0, (to - free - h) * .3), space = page.size.height - h;
  final alignment = space <= 0 ? 0.0 : ((want - from) / space).clamp(0.0, 1.0);
  Scrollable.ensureVisible(
    context,
    alignment: alignment,
    duration: const Duration(milliseconds: 250),
    curve: Curves.easeOut,
  );
}

/// الآيفون: مربع اللمس غير المرئي حول المؤشر كان يمسك السحب فما تتحرك الصفحة.
/// تحديد الكلام والنسخ واللصق وتحريك المؤشر بالضغط المطول كما هي.
TextSelectionControls? pageDragControls(TextEditingController c) =>
    defaultTargetPlatform == TargetPlatform.iOS ? _controls[c] ??= _NoCursorHandle(c) : null;

final _controls = Expando<_NoCursorHandle>();

// ignore: deprecated_member_use
class _NoCursorHandle extends CupertinoTextSelectionHandleControls {
  _NoCursorHandle(this.controller);
  final TextEditingController controller;

  @override
  Size getHandleSize(double textLineHeight) =>
      controller.selection.isCollapsed ? Size.zero : super.getHandleSize(textLineHeight);
}
