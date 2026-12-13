import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/theme.dart';

/// صورة من المتجر مع حفظها في الجهاز
class NetImage extends StatelessWidget {
  const NetImage(this.path, {super.key, this.fit = BoxFit.contain, this.width, this.height});

  final String? path;
  final BoxFit fit;
  final double? width;
  final double? height;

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
    return CachedNetworkImage(
      imageUrl: url,
      fit: fit,
      width: width,
      height: height,
      fadeInDuration: const Duration(milliseconds: 150),
      placeholder: (_, _) => ColoredBox(color: AppColors.soft),
      errorWidget: (_, _, _) => const Icon(Icons.broken_image_outlined, color: Colors.black26),
    );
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

/// عنوان قسم بأسلوب أمازون: عنوان عريض بدون زخارف، ورابط «عرض الكل» بلون الرابط
class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.onMore});

  final String title;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 14, 12, 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, height: 1.3, color: AppColors.text),
          ),
        ),
        if (onMore != null) MoreButton(onTap: onMore!),
      ],
    ),
  );
}

/// «عرض الكل» / «عرض المزيد»: رابط أمازون (أزرق مخضر) مع سهم صغير
class MoreButton extends StatelessWidget {
  const MoreButton({super.key, required this.onTap, this.label = 'عرض الكل'});

  final VoidCallback onTap;
  final String label;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(6),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            tr(label),
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppColors.link, height: 1.3),
          ),
          Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.link),
        ],
      ),
    ),
  );
}

void toast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message), behavior: SnackBarBehavior.floating));
}

/// تحميل بيانات من الخادم مع شاشة انتظار وخطأ وإعادة محاولة
class AsyncLoader<T> extends StatefulWidget {
  const AsyncLoader({super.key, required this.load, required this.builder});

  final Future<T> Function() load;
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
    _fetch();
  }

  Future<void> _fetch() async {
    try {
      final d = await widget.load();
      if (mounted) {
        setState(() {
          _data = d;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_data != null) return widget.builder(context, _data as T, _fetch);
    if (_error != null) {
      return ErrorView(
        message: _error!,
        onRetry: () {
          setState(() => _error = null);
          _fetch();
        },
      );
    }
    return const LoadingView();
  }
}
