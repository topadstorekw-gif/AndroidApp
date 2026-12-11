import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import '../core/theme.dart';
import 'common.dart';

/// شريط الإشعار أعلى الشاشة عندما يصل إشعار والتطبيق مفتوح (أندرويد):
/// يختفي بعد 6 ثوانٍ، والسحب يغلقه، والضغط يفتح رابط الإشعار
class PushBanner {
  static OverlayEntry? _entry;

  static void show(
    OverlayState overlay, {
    required String title,
    required String body,
    String? image,
    VoidCallback? onTap,
  }) {
    _entry?.remove();
    _entry = null;
    late OverlayEntry entry;
    final key = UniqueKey();
    void close() {
      if (_entry == entry) _entry = null;
      if (entry.mounted) entry.remove();
    }

    entry = OverlayEntry(
      builder: (_) => _BannerView(key: key, title: title, body: body, image: image, onTap: onTap, onClosed: close),
    );
    _entry = entry;
    overlay.insert(entry);
  }
}

class _BannerView extends StatefulWidget {
  const _BannerView({
    super.key,
    required this.title,
    required this.body,
    this.image,
    this.onTap,
    required this.onClosed,
  });

  final String title;
  final String body;
  final String? image;
  final VoidCallback? onTap;
  final VoidCallback onClosed;

  @override
  State<_BannerView> createState() => _BannerViewState();
}

class _BannerViewState extends State<_BannerView> with SingleTickerProviderStateMixin {
  late final _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 300));
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _anim.forward();
    Future<void>.delayed(const Duration(seconds: 6), _close);
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  Future<void> _close() async {
    if (_closing || !mounted) return;
    _closing = true;
    await _anim.reverse();
    widget.onClosed();
  }

  @override
  Widget build(BuildContext context) {
    final curve = CurvedAnimation(parent: _anim, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
    final img = (widget.image ?? '').trim();
    return Positioned(
      top: MediaQuery.paddingOf(context).top + 8,
      left: 12,
      right: 12,
      child: Directionality(
        textDirection: L.en ? TextDirection.ltr : TextDirection.rtl,
        child: SlideTransition(
          position: Tween(begin: const Offset(0, -1.4), end: Offset.zero).animate(curve),
          child: Dismissible(
            key: const ValueKey('push-banner'),
            direction: DismissDirection.up,
            onDismissed: (_) {
              _closing = true;
              widget.onClosed();
            },
            child: Material(
              color: AppColors.card,
              elevation: 12,
              shadowColor: const Color(0x55000000),
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () {
                  _close();
                  widget.onTap?.call();
                },
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.asset('assets/logo.png', width: 40, height: 40),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (widget.title.isNotEmpty)
                              Text(
                                widget.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5, height: 1.3),
                              ),
                            if (widget.body.isNotEmpty)
                              Text(
                                widget.body,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: AppColors.muted, fontSize: 13, height: 1.35),
                              ),
                          ],
                        ),
                      ),
                      if (img.isNotEmpty) ...[
                        const SizedBox(width: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: SizedBox(width: 56, height: 40, child: NetImage(img, fit: BoxFit.cover)),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
