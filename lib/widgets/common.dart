import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../core/touch_feel.dart';
import 'fill_photo.dart';
import 'trimmed_photo.dart';

/// صورة من المتجر مع حفظها في الجهاز
class NetImage extends StatelessWidget {
  const NetImage(
    this.path, {
    super.key,
    this.fit = BoxFit.contain,
    this.width,
    this.height,
    this.color,
    this.colorBlendMode,
    this.decode,
    this.under,
    this.trim = false,
    this.round = false,
    this.fill = false,
    this.head = 0,
    this.foot = 0,
    this.onHead,
  });

  final String? path;
  final BoxFit fit;
  final double? width;
  final double? height;

  /// لون يُمزج مع بكسلات الصورة نفسها فقط (وليس طبقة فوق الشاشة)
  final Color? color;
  final BlendMode? colorBlendMode;

  /// عرض الصورة في الذاكرة بالبكسل: أماكنها الصغيرة لا تحتاج الملف كامل (1.0.19). بدونه الصورة بحجمها الأصلي.
  /// نفس الصورة بنفس الرقم = نسخة واحدة في الذاكرة، فاستخدم [card] لكل صور المنتجات الصغيرة حتى تظهر فوراً بينها
  final int? decode;
  static const card = 800, logo = 400, thumb = 200;

  /// بحجم الملف الأصلي حتى مع [trim] (البطاقة الكبيرة)
  static const full = 0;

  /// بدل دائرة التحميل: النسخة الأصغر من نفس الصورة (موجودة في الذاكرة) لين تجهز الكاملة
  final int? under;

  /// بدون الفراغ الأبيض الزائد حول المنتج (صور البطاقات)
  final bool trim;

  /// مع [trim]: أكبر حجم تسعه دائرة بدون ما تنقص أطراف المنتج
  final bool round;

  /// كاملة بدون قص، ولون أطرافها يكمل المكان (صور الستوري)
  final bool fill;

  /// مع [fill] فقط: ارتفاع ما يطفو فوق أول الشاشة وآخرها، وهل اللي تحت أولها غامق
  final double head, foot;
  final ValueChanged<bool>? onHead;

  @override
  Widget build(BuildContext context) {
    final url = Api.img(path);
    if (url.isEmpty) {
      return SizedBox(
        width: width,
        height: height,
        child: const Icon(Icons.image_outlined, color: Colors.black26, size: 40),
      );
    }
    final size = decode ?? (trim ? card : null);
    const loading = _ImageLoading();
    // النسخة الأصغر الموجودة في الذاكرة، و[none] إذا ما هي موجودة
    Widget small(Widget none) => Image(
      image: photoOf(url, under),
      fit: fit,
      width: width ?? double.infinity,
      height: height ?? double.infinity,
      color: color,
      colorBlendMode: colorBlendMode,
      frameBuilder: (_, child, frame, sync) => sync || frame != null ? child : none,
      errorBuilder: (_, _, _) => none,
    );
    const broken = Icon(Icons.broken_image_outlined, color: Colors.black26);
    return CachedNetworkImage(
      imageUrl: url,
      memCacheWidth: size == full ? null : size,
      fit: fit,
      width: width,
      height: height,
      color: color,
      colorBlendMode: colorBlendMode,
      // فوق النسخة الأصغر: تبديل مباشر بدون ما تبهت الصورة
      fadeInDuration: Duration(milliseconds: under == null ? 150 : 0),
      fadeOutDuration: Duration(milliseconds: under == null ? 150 : 0), // بدونه تبقى الدائرة ثانية كاملة فوق الصورة
      imageBuilder: fill
          ? (_, image) => FillPhoto(image, head: head, foot: foot, onHead: onHead)
          : (trim ? (_, _) => TrimmedPhoto(photoOf(url, size), round: round) : null),
      // دائرة تحميل صغيرة خفيفة لين تتحمّل الصورة (طلب المالك بدل الشعار الباهت)
      placeholder: (_, _) => under == null ? loading : small(loading),
      // الكاملة ما تحمّلت (بدون إنترنت): تبقى الأصغر بدل أيقونة «صورة مكسورة»
      errorWidget: (_, _, _) => under == null ? broken : small(broken),
    );
  }
}

/// نفس مفتاح NetImage في الذاكرة ([decode] مثل رقمها هناك)
ImageProvider photoOf(String url, [int? decode]) =>
    ResizeImage.resizeIfNeeded(decode == NetImage.full ? null : decode, null, CachedNetworkImageProvider(url));

/// الصورة جاهزة في الذاكرة بهذا الحجم (تظهر فوراً)
bool photoReady(String url, [int? decode]) {
  var ready = false;
  photoOf(url, decode).obtainKey(ImageConfiguration.empty).then((key) {
    final s = PaintingBinding.instance.imageCache.statusForKey(key);
    ready = s.keepAlive || (s.live && !s.pending);
  });
  return ready; // المفتاح يرجع مباشرة بدون انتظار
}

/// حجم صورة صغيرة تظهر فوراً: حجم البطاقات، أو الكاملة إذا هي وحدها الجاهزة (المنتج انفتح من مكان صورته كبيرة)
int smallSize(String? path) {
  final url = Api.img(path);
  return !photoReady(url, NetImage.card) && photoReady(url) ? NetImage.full : NetImage.card;
}

/// تحميل صورة في الخلفية قبل ما تظهر (نفس مفتاح NetImage في الذاكرة، فتطلع فوراً بدون دائرة تحميل) — 0.11.62
void preloadImage(BuildContext context, String? path, {int? decode}) {
  final url = Api.img(path);
  if (url.isEmpty) return;
  precacheImage(photoOf(url, decode), context, onError: (_, _) {}).ignore();
}

/// صور المنتج تتحمل لما يضغط العميل بطاقته (أو يثبت إصبعه عليها)، وليس لما يلمسها وهو يمرر الصفحة (1.0.19)
class PressPreload {
  Timer? _wait;
  Offset? _from;
  VoidCallback? _load;

  void down(PointerDownEvent e, BuildContext context, Product p) {
    cancel();
    _from = e.position;
    _load = () {
      cancel();
      if (context.mounted) preloadProduct(context, p);
    };
    _wait = Timer(const Duration(milliseconds: 90), _load!);
  }

  void move(PointerMoveEvent e) {
    if (_wait != null && (e.position - _from!).distance > CalmTap.slop) cancel();
  }

  /// ضغطة سريعة: يبدأ عند رفع الإصبع
  void up() => _wait == null ? null : _load!();

  void cancel() {
    _wait?.cancel();
    _wait = null;
  }
}

/// أول ما يلمس العميل بطاقة المنتج: صور المنتج تبدأ تتحمل قبل ما تفتح صفحته
void preloadProduct(BuildContext context, Product p) {
  final g = p.images.isNotEmpty ? p.images : [p.image];
  for (final u in g.take(3)) {
    preloadImage(context, u);
  }
}

/// السعر الحالي والسعر قبل الخصم
class PriceView extends StatelessWidget {
  const PriceView({super.key, required this.price, this.old, this.size = 17});

  final double price;
  final double? old;
  final double size;

  @override
  Widget build(BuildContext context) {
    final sale = old != null && old! > price;
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 6,
      children: [
        Text(
          kwd(price),
          style: TextStyle(fontSize: size, fontWeight: FontWeight.w700, color: sale ? AppColors.sale : AppColors.text),
        ),
        if (sale)
          Text(
            kwd(old!),
            style: TextStyle(fontSize: size * 0.72, color: AppColors.muted, decoration: TextDecoration.lineThrough),
          ),
      ],
    );
  }
}

class _ImageLoading extends StatelessWidget {
  const _ImageLoading();

  @override
  Widget build(BuildContext context) => Center(
    child: SizedBox(
      width: 18,
      height: 18,
      child: CircularProgressIndicator(strokeWidth: 1.8, color: AppColors.muted.withValues(alpha: 0.45)),
    ),
  );
}

/// لمعة تحميل: مربعات رمادية تلمع بشكل المحتوى بدل الدائرة
class Shimmer extends StatefulWidget {
  const Shimmer({super.key, required this.child});
  final Widget child;

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = AppColors.dark ? const Color(0xFF2A3038) : const Color(0xFFE6E9EA);
    final light = AppColors.dark ? const Color(0xFF363D47) : const Color(0xFFF6F7F8);
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) => ShaderMask(
        blendMode: BlendMode.srcATop,
        shaderCallback: (r) => LinearGradient(
          colors: [base, light, base],
          stops: const [0.35, 0.5, 0.65],
          begin: Alignment(-2.2 + _c.value * 4.4, -0.3),
          end: Alignment(-1.2 + _c.value * 4.4, 0.3),
        ).createShader(r),
        child: child,
      ),
    );
  }
}

/// مربع رمادي داخل Shimmer
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({super.key, this.width, this.height, this.radius = 8});
  final double? width;
  final double? height;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(color: const Color(0xFFE6E9EA), borderRadius: BorderRadius.circular(radius)),
  );
}

/// شبكة منتجات وهمية أثناء التحميل (نفس شكل بطاقات المنتجات)
class SkeletonGrid extends StatelessWidget {
  const SkeletonGrid({super.key, this.count = 6, this.header = false});
  final int count;
  final bool header;

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final cols = productColumns(w);
    // الكرت أبيض، واللمعة على المربعات الرمادية داخله فقط
    Widget card() => Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(16)),
      child: const Shimmer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: SkeletonBox(radius: 12)),
            SizedBox(height: 10),
            SkeletonBox(height: 12),
            SizedBox(height: 6),
            SkeletonBox(height: 12, width: 90),
            SizedBox(height: 12),
            Row(
              children: [SkeletonBox(height: 18, width: 70), Spacer(), SkeletonBox(height: 36, width: 36, radius: 18)],
            ),
          ],
        ),
      ),
    );
    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(10),
      children: [
        if (header) ...[
          const Shimmer(child: SkeletonBox(height: 150, radius: 14)),
          const SizedBox(height: 14),
          const Shimmer(child: SkeletonBox(height: 16, width: 140)),
          const SizedBox(height: 12),
        ],
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: cols,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 0.66,
          children: [for (var i = 0; i < count; i++) card()],
        ),
      ],
    );
  }
}

/// صفحة فاضية: دائرة بلون المتجر فيها أيقونة، عنوان، شرح، وزر
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
    this.onAction,
    this.color,
    this.inline = false,
  });

  /// بدون توسيط في الشاشة (فوق محتوى آخر، مثل «الأكثر مبيعاً» في السلة الفارغة)
  final bool inline;

  EmptyState compact() => EmptyState(
    icon: icon,
    title: title,
    message: message,
    action: action,
    onAction: onAction,
    color: color,
    inline: true,
  );

  final IconData icon;
  final String title;
  final String? message;
  final String? action;
  final VoidCallback? onAction;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppColors.orange;
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 132,
          height: 132,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [c.withValues(alpha: 0.18), c.withValues(alpha: 0.06)],
            ),
          ),
          child: Center(
            child: Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                color: AppColors.card,
                shape: BoxShape.circle,
                boxShadow: [BoxShadow(color: c.withValues(alpha: 0.18), blurRadius: 18, offset: const Offset(0, 6))],
              ),
              child: Icon(icon, size: 40, color: c),
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
        ),
        if (message != null) ...[
          const SizedBox(height: 6),
          Text(
            message!,
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.muted, height: 1.5),
          ),
        ],
        if (action != null && onAction != null) ...[
          const SizedBox(height: 20),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(190, 48), shape: const StadiumBorder()),
            onPressed: onAction,
            child: Text(action!, style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ],
    );
    if (inline) return Padding(padding: const EdgeInsets.fromLTRB(28, 28, 28, 8), child: content);
    return Center(
      child: SingleChildScrollView(padding: const EdgeInsets.all(28), child: content),
    );
  }
}

/// طلب الرجوع لتبويب الرئيسية (مثل «تسوق الآن» في السلة الفاضية)
final homeTabRequests = ValueNotifier<int>(0);
void openHomeTab(BuildContext context) => homeTabRequests.value++;

class LoadingView extends StatelessWidget {
  const LoadingView({super.key});

  @override
  Widget build(BuildContext context) => Center(child: CircularProgressIndicator(color: AppColors.orange));
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            message == tr('تعذّر الاتصال بالخادم. تحقق من الإنترنت وحاول مرة أخرى.')
                ? Icons.wifi_off_rounded
                : Icons.error_outline_rounded,
            size: 48,
            color: AppColors.muted,
          ),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center, style: const TextStyle(fontSize: 15)),
          const SizedBox(height: 16),
          OutlinedButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: Text(tr('إعادة المحاولة'))),
        ],
      ),
    ),
  );
}

/// عنوان قسم مع زر «عرض الكل»
class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.onMore, this.color, this.moreColor});

  final String title;
  final VoidCallback? onMore;

  /// لون العنوان و«عرض الكل» فوق خلفية قسم ملوّنة (null = المعتاد)
  final Color? color;
  final Color? moreColor;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(14, 16, 14, 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // خط أصفر بجانب العنوان (طلب المالك 0.11.21)
        Container(
          width: 4,
          height: 22,
          decoration: BoxDecoration(color: const Color(0xFFFFC107), borderRadius: BorderRadius.circular(2)),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, height: 1.3, color: color),
          ),
        ),
        // «عرض الكل»: كبسولة برتقالية مع دائرة سهم (تصميم 1، اعتمده المالك)
        if (onMore != null) MoreButton(onTap: onMore!, color: moreColor),
      ],
    ),
  );
}

/// زر «عرض الكل» / «عرض المزيد»: كبسولة بيضاء بظل خفيف، الكلام غامق والسهم برتقالي (تصميم 2، اعتمده المالك)
class MoreButton extends StatelessWidget {
  const MoreButton({super.key, required this.onTap, this.label = 'عرض الكل', this.color});

  final VoidCallback onTap;
  final String label;

  /// كبسولة شفافة بإطار بهذا اللون (فوق خلفية قسم داكنة)
  final Color? color;

  @override
  Widget build(BuildContext context) => Material(
    color: color == null ? AppColors.card : Colors.transparent,
    elevation: color == null ? 2 : 0,
    shadowColor: const Color(0x33000000),
    shape: StadiumBorder(side: color == null ? BorderSide.none : BorderSide(color: color!.withValues(alpha: 0.45))),
    child: InkWell(
      customBorder: const StadiumBorder(),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(14, 7, 10, 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              tr(label),
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: color ?? AppColors.text,
                height: 1.3,
              ),
            ),
            const SizedBox(width: 6),
            // arrow_forward ينعكس تلقائياً: يشير لليسار بالعربي ولليمين بالإنجليزي
            Icon(Icons.arrow_forward_rounded, size: 16, color: color ?? AppColors.orange),
          ],
        ),
      ),
    ),
  );
}

void toast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message), behavior: SnackBarBehavior.floating));
}

/// الحساب داخل من أكثر من 3 جوالات: خرج هذا الجوال تلقائياً
Future<void> showSignedOut(BuildContext context) => showDialog<void>(
  context: context,
  builder: (c) => AlertDialog(
    icon: Icon(Icons.phonelink_lock_rounded, size: 40, color: AppColors.accentDark),
    title: Text(tr('تم تسجيل خروجك من هذا الجوال')),
    content: Text(
      tr('الحساب يعمل على 3 أجهزة كحد أقصى، وتم الدخول من جهاز جديد. تستطيع تسجيل الدخول هنا مرة أخرى.'),
      style: const TextStyle(height: 1.6),
    ),
    actions: [FilledButton(onPressed: () => Navigator.pop(c), child: Text(tr('حسناً')))],
  ),
);

/// رجع الاتصال بعد انقطاع (يزيده AppGate): أي [AsyncLoader] واقف على رسالة خطأ يعيد التحميل بنفسه
final connectionBack = ValueNotifier<int>(0);

/// تحميل بيانات من الخادم مع شاشة انتظار وخطأ وإعادة محاولة
class AsyncLoader<T> extends StatefulWidget {
  const AsyncLoader({super.key, required this.load, required this.builder, this.skeleton = false, this.top = 0});

  final Future<T> Function() load;

  /// مسافة فوق شكل التحميل ورسالة الخطأ (رأس يطفو فوق المحتوى)، و[builder] يحسبها بنفسه
  final double top;
  final bool skeleton; // تحميل بلمعة شكل المنتجات بدل الدائرة
  final Widget Function(BuildContext context, T data, Future<void> Function() reload) builder;

  @override
  State<AsyncLoader<T>> createState() => _AsyncLoaderState<T>();
}

class _AsyncLoaderState<T> extends State<AsyncLoader<T>> {
  T? _data;
  String? _error;

  @override
  void initState() {
    super.initState();
    connectionBack.addListener(_back);
    _fetch();
  }

  @override
  void dispose() {
    connectionBack.removeListener(_back);
    super.dispose();
  }

  void _back() {
    if (_data == null && _error != null) _retry();
  }

  void _retry() {
    setState(() => _error = null);
    _fetch();
  }

  Future<void> _fetch() async {
    final signal = connectionBack.value;
    try {
      final d = await widget.load();
      if (mounted) {
        setState(() {
          _data = d;
          _error = null;
        });
      }
    } catch (e) {
      if (!mounted) return;
      // سحب للتحديث والمحتوى ظاهر: يبقى كما هو، والعميل يعرف أنه ما تحدّث
      if (_data != null) return toast(context, e.toString());
      // الاتصال رجع والطلب ما زال ينتظر: نعيده مرة بدل الوقوف على الخطأ
      if (connectionBack.value != signal) return _fetch();
      setState(() => _error = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_data != null) return widget.builder(context, _data as T, _fetch);
    return Padding(
      padding: EdgeInsets.only(top: widget.top),
      child: _waiting(),
    );
  }

  Widget _waiting() {
    if (_error != null) {
      return ErrorView(message: _error!, onRetry: _retry);
    }
    return widget.skeleton ? const SkeletonGrid(header: true) : const LoadingView();
  }
}

/// يظهر المحتوى بحركة ناعمة من تحت (مرة واحدة أول ما يُبنى)
class Reveal extends StatefulWidget {
  const Reveal({super.key, required this.child, this.delay = 0, this.skip});
  final Widget child;

  /// تأخير بالملّي ثانية (لتتابع الأقسام)
  final int delay;

  /// true وقت الظهور = بدون حركة (أقسام توصلها الشاشة أثناء التمرير: لا تدخل باهتة)
  final bool Function()? skip;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 480));

  @override
  void initState() {
    super.initState();
    if (widget.skip?.call() ?? false) {
      _c.value = 1;
    } else if (widget.delay <= 0) {
      _c.forward();
    } else {
      Future.delayed(Duration(milliseconds: widget.delay), () {
        if (mounted) _c.forward();
      });
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (_, child) {
      final t = Curves.easeOutCubic.transform(_c.value);
      return Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, 22 * (1 - t)), child: child),
      );
    },
    child: widget.child,
  );
}

/// كبسولة اختيار (شريط الأقسام في القوائم + العلامات في التصفية): المختار كحلي (أصفر بالليلي) والعدد شارة صغيرة
class PillChip extends StatelessWidget {
  const PillChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.count,
    this.trailingArrow = false,
    this.check = false,
    this.height = 36,
    this.onNavy = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int? count;
  final bool trailingArrow;

  /// علامة ✓ قبل الاسم عند الاختيار (اختيار متعدد)
  final bool check;
  final double height;

  /// فوق قسم خلفيته كحلية في الوضعين (شكل البطاقات «داكن»): المختار ذهبي بدل الكحلي، نفس الموقع
  final bool onNavy;

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.dark || onNavy;
    final fg = selected ? (dark ? const Color(0xFF131921) : Colors.white) : (onNavy ? Colors.white : AppColors.text);
    final badgeBg = selected
        ? (dark ? const Color(0x26131921) : const Color(0xFFFFC107))
        : (dark ? AppColors.page : AppColors.card);
    final badgeFg = selected ? const Color(0xFF131921) : AppColors.muted;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(height / 2),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            height: height,
            padding: EdgeInsetsDirectional.fromSTEB(14, 0, count == null && !trailingArrow ? 14 : 8, 0),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(height / 2),
              color: selected ? null : (onNavy ? const Color(0xFF2B3848) : AppColors.soft),
              gradient: selected
                  ? LinearGradient(
                      colors: onNavy
                          ? const [Color(0xFFFEBD69), Color(0xFFF3A847)]
                          : dark
                          ? const [Color(0xFFFFE066), Color(0xFFFFC107)]
                          : const [Color(0xFF2A3442), Color(0xFF131921)],
                    )
                  : null,
              border: Border.all(
                color: selected
                    ? Colors.transparent
                    : (onNavy ? const Color(0xFF3B4A5D) : AppColors.border.withValues(alpha: 0.7)),
              ),
              boxShadow: selected
                  ? const [BoxShadow(color: Color(0x26000000), blurRadius: 8, offset: Offset(0, 3))]
                  : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (check)
                  AnimatedSize(
                    duration: const Duration(milliseconds: 180),
                    child: selected
                        ? Padding(
                            padding: const EdgeInsetsDirectional.only(end: 5),
                            child: Icon(Icons.check_rounded, size: 16, color: fg),
                          )
                        : const SizedBox.shrink(),
                  ),
                Text(
                  label,
                  style: TextStyle(fontSize: 13.5, fontWeight: selected ? FontWeight.w800 : FontWeight.w600, color: fg),
                ),
                if (count != null) ...[
                  const SizedBox(width: 6),
                  Container(
                    constraints: const BoxConstraints(minWidth: 20),
                    height: 20,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: badgeBg, borderRadius: BorderRadius.circular(10)),
                    child: Text(
                      '$count',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: badgeFg, height: 1.1),
                    ),
                  ),
                ],
                if (trailingArrow) ...[
                  const SizedBox(width: 4),
                  Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.muted),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// نسخ سريع بضغطة (0.11.41): ينسخ النص للحافظة ويرجع true لمدة ثانيتين (لإظهار ✓ «تم النسخ»)
class Copyable extends StatefulWidget {
  const Copyable({super.key, required this.text, required this.builder});

  final String text;
  final Widget Function(BuildContext context, bool copied) builder;

  @override
  State<Copyable> createState() => _CopyableState();
}

class _CopyableState extends State<Copyable> {
  bool _copied = false;
  int _tick = 0;

  Future<void> _copy() async {
    final t = ++_tick;
    setState(() => _copied = true);
    HapticFeedback.selectionClick();
    try {
      await Clipboard.setData(ClipboardData(text: widget.text));
    } catch (_) {
      if (mounted && t == _tick) setState(() => _copied = false);
      return;
    }
    await Future<void>.delayed(const Duration(seconds: 2));
    if (mounted && t == _tick) setState(() => _copied = false);
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: tr('نسخ'),
    child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: _copy, child: widget.builder(context, _copied)),
  );
}

/// أيقونة نسخ صغيرة بجانب رقم (رقم الطلب…): تتحول لـ ✓ «تم النسخ» أخضر لمدة ثانيتين.
/// [onDark] للرؤوس الداكنة (AppBar)
class CopyButton extends StatelessWidget {
  const CopyButton({super.key, required this.text, this.onDark = false});

  final String text;
  final bool onDark;

  @override
  Widget build(BuildContext context) => Copyable(
    text: text,
    builder: (context, copied) {
      const green = Color(0xFF12A150);
      final ok = onDark ? const Color(0xFF6EE7A8) : green;
      final idle = onDark ? Colors.white.withValues(alpha: 0.85) : AppColors.muted;
      return Padding(
        // مساحة لمس أكبر من الشكل نفسه
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 26,
          padding: EdgeInsets.symmetric(horizontal: copied ? 8 : 0),
          constraints: const BoxConstraints(minWidth: 26),
          decoration: BoxDecoration(
            color: copied
                ? ok.withValues(alpha: onDark ? 0.18 : (AppColors.dark ? 0.2 : 0.12))
                : (onDark ? Colors.white.withValues(alpha: 0.12) : AppColors.soft),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: copied
                  ? ok.withValues(alpha: 0.35)
                  : (onDark ? Colors.white.withValues(alpha: 0.2) : AppColors.border.withValues(alpha: 0.8)),
            ),
          ),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            child: copied
                ? Row(
                    key: const ValueKey(1),
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.check_rounded, size: 15, color: ok),
                      const SizedBox(width: 4),
                      Text(
                        tr('تم النسخ'),
                        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: ok, height: 1.1),
                      ),
                    ],
                  )
                : Icon(Icons.copy_rounded, key: const ValueKey(0), size: 14, color: idle),
          ),
        ),
      );
    },
  );
}

/// زر أمازون الأصفر الذهبي (0.11.46) — «تأكيد الطلب» و«تسجيل الدخول»: أصفر دافئ #FFD814 بتدرّج خفيف من الأعلى،
/// حد ناعم #F2C200، الكلام والأيقونة داكنان جداً #0F1111، بدون توهج (ظل صغير جداً بالفاتح فقط). نفس الشكل بالفاتح والليلي.
/// أثناء التعطيل يبقى أصفر لكن أخفّ، و`loading` يعرض دائرة تحميل داكنة.
class AmazonButton extends StatefulWidget {
  const AmazonButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.trailingIcon,
    this.loading = false,
    this.height = 50,
    this.fit = false,
  });

  final String label;
  final IconData? icon;

  /// الكلام الطويل يصغر حتى يظهر كاملاً بدل ما ينقص (زر فيه مبلغ)
  final bool fit;

  /// أيقونة بعد الكلام (مثل سهم «إتمام الطلب» في السلة، ينعكس تلقائياً بالعربي)
  final IconData? trailingIcon;
  final VoidCallback? onTap;
  final bool loading;
  final double height;

  static const ink = Color(0xFF0F1111);

  @override
  State<AmazonButton> createState() => _AmazonButtonState();
}

class _AmazonButtonState extends State<AmazonButton> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final on = widget.onTap != null && !widget.loading;
    final active = on || widget.loading;
    final top = _down ? const Color(0xFFF7CA00) : const Color(0xFFFFE14D);
    final bottom = _down ? const Color(0xFFF2C200) : const Color(0xFFFFD814);
    Color fade(Color c) => active ? c : c.withValues(alpha: 0.5);
    final fg = active ? AmazonButton.ink : AmazonButton.ink.withValues(alpha: 0.5);
    final label = Text(
      widget.label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.titleMedium
          ?.copyWith(fontSize: 15.5, fontWeight: FontWeight.w800, color: fg, height: 1.2),
    );
    return Semantics(
      button: true,
      enabled: on,
      child: GestureDetector(
        onTapDown: on ? (_) => _set(true) : null,
        onTapUp: on ? (_) => _set(false) : null,
        onTapCancel: on ? () => _set(false) : null,
        onTap: on ? widget.onTap : null,
        child: AnimatedScale(
          scale: _down ? 0.98 : 1,
          duration: const Duration(milliseconds: 110),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            height: widget.height,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.height / 2),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [fade(top), fade(bottom)],
              ),
              border: Border.all(color: fade(const Color(0xFFF2C200))),
              boxShadow: AppColors.dark || !active || _down
                  ? null
                  : const [BoxShadow(color: Color(0x33D5D9D9), blurRadius: 5, offset: Offset(0, 2))],
            ),
            child: widget.loading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.5, color: AmazonButton.ink),
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (widget.icon != null) ...[Icon(widget.icon, size: 20, color: fg), const SizedBox(width: 8)],
                      Flexible(
                        child: widget.fit ? FittedBox(fit: BoxFit.scaleDown, child: label) : label,
                      ),
                      if (widget.trailingIcon != null) ...[
                        const SizedBox(width: 8),
                        Icon(widget.trailingIcon, size: 19, color: fg),
                      ],
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// الآيباد والشاشات الكبيرة (0.11.49): عدد أعمدة شبكة المنتجات حسب العرض — جوال 2، آيباد 11 عمودي 4، آيباد 13 عمودي 5، الأفقي 5–6
int productColumns(double width) => width >= 1250
    ? 6
    : width >= 1000
    ? 5
    : width >= 760
    ? 4
    : width >= 560
    ? 3
    : 2;

/// حشوة جانبية تجعل المحتوى بعرض أقصاه [max] في وسط الشاشة الكبيرة (على الجوال ترجع [min])
double wideSide(BuildContext context, double max, [double min = 0]) {
  final extra = (MediaQuery.sizeOf(context).width - max) / 2;
  return extra > min ? extra : min;
}
