part of 'product_screen.dart';

/// أشكال صفحة المنتج (1.0.8): 0 = الأساسي (product_screen.dart)، 1 الورقة، 2 النظيف، 3 العصري.
/// يختارها المالك من لوحة التحكم ← التطبيق: تحكم وإحصاءات (settings/public.app.product_style) وتتغير بدون تحديث التطبيق.
class ProductDesigns {
  ProductDesigns._();

  static const count = 4;
  static final style = ValueNotifier<int>(0);
  static const _key = 'product_style_v1';

  static Future<void> load() async {
    try {
      style.value = ((await SharedPreferences.getInstance()).getInt(_key) ?? 0).clamp(0, count - 1);
    } catch (_) {}
  }

  static void set(int v) {
    v = v.clamp(0, count - 1);
    if (v == style.value) return;
    style.value = v;
    SharedPreferences.getInstance().then((p) => p.setInt(_key, v)).catchError((_) => false);
  }

  /// أهم الأرقام (هيرتز، بطارية، رام، مساحة…) من جدول المواصفات: (أيقونة، رقم، وحدة، اسم) — حتى 4
  /// الرقم يُقرأ مع وحدته («16GB»، «8400 مللي أمبير»)، وبدون وحدة فقط إذا كانت القيمة كلها رقماً — حتى لا يطلع رقم غلط للعميل.
  static List<(String, String, String, String)> keyFigures(List<Spec> specs) {
    RegExp r(String p) => RegExp(p, caseSensitive: false);
    String clean(String v) => v
        .replaceAllMapped(RegExp('[٠-٩]'), (m) => '${m[0]!.codeUnitAt(0) - 0x660}')
        .replaceAllMapped(RegExp(r'(\d)[,٬](\d{3})(?!\d)'), (m) => '${m[1]}${m[2]}')
        .trim();

    /// أول مواصفة فيها رقم صحيح: [unit] بعد الرقم، أو القيمة كلها رقم يقبله [bare]
    (num, String)? find(
      String key,
      String digits,
      String unit, {
      String? not,
      bool Function(int)? bare,
      bool max = false,
    }) {
      for (final s in specs) {
        if (!r(key).hasMatch(s.key) || (not != null && r(not).hasMatch(s.key))) continue;
        final v = clean(s.value);
        final all = r('(?<![\\dA-Za-z.])($digits)\\s*($unit)')
            .allMatches(v)
            .map((m) => (num.parse(m[1]!), m[2]!))
            .toList();
        if (all.isNotEmpty) return max ? all.reduce((a, b) => b.$1 > a.$1 ? b : a) : all.first;
        final n = int.tryParse(v);
        if (n != null && bare != null && bare(n)) return (n, '');
      }
      return null;
    }

    final out = <(String, String, String, String)>[];
    final hz = find(
      'تحديث|refresh',
      r'\d{2,3}',
      'hz|هرتز|هيرتز',
      not: 'نظام|لمس|أندرويد|اندرويد|system|touch|android',
      bare: (n) => n >= 60 && n <= 540,
      max: true,
    );
    if (hz != null) out.add(('speedometer', '${hz.$1}', 'Hz', tr('تحديث الشاشة')));
    final bat = find(
      'بطاري|battery',
      r'\d{3,5}',
      'mah|م+لي|مل|ميلي|أمبير|امبير',
      not: 'عمر|مدة|وقت|ساعات|life|time',
      bare: (n) => n >= 1000 && n <= 50000,
    );
    if (bat != null) out.add(('battery-full', '${bat.$1}', 'mAh', tr('البطارية')));
    const gb = r'gb|جيجا|جيقا|قيقا|غيغا';
    final ram = find(
      r'(^|[\s(])(ال)?رام($|[\s)])|\bram\b|الذاكرة العشوائية',
      r'\d{1,2}',
      '$gb|رام|ram',
      bare: (n) => n >= 2 && n <= 64,
    );
    if (ram != null) out.add(('memory', '${ram.$1}', 'GB', tr('الرام')));
    final st = find(
      'تخزين|مساحة|storage',
      r'\d{1,4}(?:\.\d)?',
      'tb|تيرا|$gb',
      bare: (n) => const {16, 32, 64, 128, 256, 512, 1024}.contains(n),
    );
    if (st != null) out.add(('hard-drives', '${st.$1}', r('tb|تيرا').hasMatch(st.$2) ? 'TB' : 'GB', tr('المساحة')));
    if (out.length < 4) {
      final w = find('شحن|charg', r'\d{1,3}', r'واط|وات|w(?![a-z])');
      if (w != null) out.add(('battery-charging', '${w.$1}', 'W', tr('الشحن')));
    }
    if (out.length < 4) {
      final mp = find('كاميرا|camera', r'\d{1,3}', 'ميجا|mp');
      if (mp != null) out.add(('camera', '${mp.$1}', 'MP', tr('الكاميرا')));
    }
    return out.length < 2 ? const [] : out.take(4).toList();
  }
}

/// ألوان الأشكال الثلاثة (فاتح / ليلي): حدود خفيفة وبدون ظلال
class _Pd {
  _Pd._();
  static Color _p(int light, int night) => Color(AppColors.dark ? night : light);

  static Color get ink => _p(0xFF12161C, 0xFFF4F6F9);
  static Color get text => _p(0xFF2A323D, 0xFFD9DFE8);
  static Color get muted => _p(0xFF636D7A, 0xFF9AA4B2);
  static Color get line => _p(0xFFE3E7EC, 0xFF2B333F);
  static Color get soft => _p(0xFFF5F6F8, 0xFF1F2631);
  static Color get icon => _p(0xFF77818E, 0xFFA3ADBA);
  static Color get tile => _p(0xFFFFFFFF, 0xFF28303C);
  static Color get card => _p(0xFFFFFFFF, 0xFF161C25);
  static Color get page => _p(0xFFF1F3F5, 0xFF0B0E13);

  /// خلفية الصور رمادية فاتحة حتى في الليلي (الصور نفسها على أبيض)
  static Color get stage => _p(0xFFEEF1F4, 0xFFE9EDF1);
  static Color get ok => _p(0xFF0A7D4B, 0xFF4FDC9D);
  static const navy = Color(0xFF131921);
  static const black = Color(0xFF12161C);
  static const yellow = Color(0xFFFFD814);
  static const orange = Color(0xFFFFA41C);
}

/// حجم المصغّرات في الشكل 3
const _thumb3 = 52.0;

/// الآيباد (11 و13 إنش) والشاشات العريضة: الصورة بجانب المعلومات
bool _pdWide(BuildContext context) => MediaQuery.sizeOf(context).width >= 700;

/// هامش الجانبين: المحتوى بحد أقصى 1120، وبعيد عن نوتش الآيفون لما ينلف بالعرض
double _pdSide(BuildContext context, double min, [double max = 1120]) {
  final safe = MediaQuery.viewPaddingOf(context);
  return math.max(wideSide(context, max, _pdWide(context) ? 20 : min), math.max(safe.left, safe.right) + min);
}

extension _PdPage on _ProductScreenState {
  // ===== الهيكل =====

  Widget _pdScaffold(BuildContext context, int v) {
    final p = _p;
    final wide = _pdWide(context);
    final stage = p != null || (widget.preview != null && _error == null); // الصورة ظاهرة (وليس تحميل أو خطأ)
    final over = v == 1 && !wide && stage; // الشكل 1 على الجوال: الصورة تصل لأعلى الشاشة والأزرار فوقها
    if (v == 3 && p != null) WidgetsBinding.instance.addPostFrameCallback((_) => _checkInline());
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.35,
      child: Scaffold(
        backgroundColor: v == 3 ? _Pd.page : _Pd.card,
        extendBody: true,
        extendBodyBehindAppBar: over,
        appBar: _PdBar(
          style: v,
          over: over,
          compact: _compactOn,
          product: p,
          cartKey: _cartKey,
          title: v == 2 ? _pdCategory(p) : tr('تفاصيل المنتج'),
        ),
        body: p == null && _error != null
            ? ErrorView(message: _error!, onRetry: _retry)
            : p == null && widget.preview == null
            ? const LoadingView()
            : p == null
            ? _pdLoading(context, v, widget.preview!)
            : NotificationListener<Notification>(
                onNotification: (n) {
                  if (n is ScrollNotification) {
                    NavAutoHide.onScroll(n);
                    if (n.depth == 0) _onMetrics(n.metrics, v);
                  } else if (n is ScrollMetricsNotification && n.depth == 0) {
                    _onMetrics(n.metrics, v); // لف الجهاز بدون تمرير
                  }
                  return false;
                },
                child: RefreshIndicator(
                  color: AppColors.orange,
                  edgeOffset: over ? MediaQuery.paddingOf(context).top + _PdBar.height : 0,
                  onRefresh: _load,
                  child: _pdContent(context, p, v, over),
                ),
              ),
        bottomNavigationBar: _pdDock(context, p, v),
      ),
    );
  }

  /// الشريط العلوي المختصر بعد ما تختفي الصورة، وأزرار الشكل 3
  void _onMetrics(ScrollMetrics m, int v) {
    if (!mounted || m.axis != Axis.vertical) return;
    final c = m.pixels > _pdStageHeight(context, v) * 0.85;
    _compact = c; // الشريط العلوي وحده يسمعه
    if (v == 3) _checkInline();
  }

  /// اسم القسم في الشريط العلوي (بالإنجليزي إذا كان له اسم إنجليزي)
  String _pdCategory(ProductDetail? p) {
    final c = p == null || p.categories.isEmpty ? const <String, dynamic>{} : p.categories.last;
    final n = pickName(toS(c['name']).trim(), toS(c['name_en']).trim());
    return n.isEmpty || (L.en && RegExp(r'[\u0600-\u06FF]').hasMatch(n)) ? tr('تفاصيل المنتج') : n;
  }

  /// الشكل 3: أزرار الشراء داخل البطاقة، والشريط السفلي يظهر فقط لما تختفي من الشاشة
  void _checkInline() {
    if (!mounted) return;
    final box = _inlineBuy.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return;
    final y = box.localToGlobal(Offset.zero).dy;
    final mq = MediaQuery.of(context);
    final seen =
        y > mq.viewPadding.top + _PdBar.height - box.size.height / 2 &&
        y + box.size.height < mq.size.height - mq.viewPadding.bottom - 72;
    if (seen != _inlineSeen) _update(() => _inlineSeen = seen);
  }

  /// قائمة الصفحة: على الجوال عمود واحد، وعلى الآيباد الصورة بجانب المعلومات
  Widget _pdContent(BuildContext context, ProductDetail p, int v, bool over) {
    final wide = _pdWide(context);
    // خارج Builder: الشريط السفلي ينزل ويطلع أثناء التمرير، فتتغيّر المسافة تحت القائمة بدون ما تنبني الأقسام
    final children = wide ? _pdWideChildren(context, p, v) : _pdPhoneChildren(context, p, v);
    // inner: مسافة الشريط السفلي من داخل الـ body؛ والمقاسات من context الصفحة (الـ body بدون مسافة شريط الحالة)
    final list = Builder(
      builder: (inner) => ListView(
        key: _listKey,
        padding: EdgeInsets.only(bottom: 24 + MediaQuery.paddingOf(inner).bottom),
        scrollCacheExtent: const ScrollCacheExtent.pixels(50000), // حتى يعمل الانتقال للتقييمات
        children: children,
      ),
    );
    // سحب الصفحة لتحت: خلف الصورة نفس لونها (بدون فراغ أبيض فوقها)
    return Stack(
      children: [
        if (over)
          Align(
            alignment: Alignment.topCenter,
            child: Container(height: _pdStageHeight(context, v), color: _Pd.stage),
          ),
        list,
      ],
    );
  }

  List<Widget> _pdPhoneChildren(BuildContext context, ProductDetail p, int v) {
    final images = p.images.isEmpty ? [''] : p.images;
    final product = p.toProduct();
    switch (v) {
      case 1:
        return [
          _pdStage1(context, images, product, over: true),
          // الورقة: تطلع فوق الصورة بزوايا ناعمة
          Container(
            color: _Pd.stage,
            child: Container(
              decoration: BoxDecoration(
                color: _Pd.card,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
              ),
              padding: const EdgeInsets.only(top: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 5,
                      decoration: BoxDecoration(color: _Pd.line, borderRadius: BorderRadius.circular(3)),
                    ),
                  ),
                  const SizedBox(height: 14),
                  ..._pdInfo1(context, p, bleed: 18),
                ],
              ),
            ),
          ),
          Container(
            color: _Pd.card,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ..._pdSuper(p),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final w in _pdPanels(p)) ...[const SizedBox(height: 14), w],
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                ..._pdBlocks(v),
              ],
            ),
          ),
        ];
      case 2:
        return [
          Padding(padding: const EdgeInsets.fromLTRB(14, 6, 14, 0), child: _pdStage2(context, images, product)),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _pdInfo2(context, p)),
          ),
          ..._pdSuper(p),
          const SizedBox(height: 8),
          _pdTabs2(p, 18),
          const SizedBox(height: 14),
          ..._pdBlocks(v),
        ];
      default:
        return [
          const SizedBox(height: 10),
          _pdBox(_pdStage3(context, images, product), pad: 10),
          if (_pdHasCard(p))
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: BrandCard(product: p),
            ),
          for (final w in _pdInfo3(context, p)) _pdBox(w),
          ..._pdSuper(p),
          for (final w in _pdPanels3(p)) _pdBox(w),
          ..._pdBlocks(v),
        ];
    }
  }

  List<Widget> _pdWideChildren(BuildContext context, ProductDetail p, int v) {
    final images = p.images.isEmpty ? [''] : p.images;
    final product = p.toProduct();
    final side = _pdSide(context, 20);
    final content = MediaQuery.sizeOf(context).width - side * 2;
    Widget row(Widget a, Widget b) => Padding(
      padding: EdgeInsets.fromLTRB(side, 14, side, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: a),
          const SizedBox(width: 24),
          Expanded(child: b),
        ],
      ),
    );
    Widget col(List<Widget> c) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: c);
    Widget pad(Widget w, [double top = 14]) => Padding(padding: EdgeInsets.fromLTRB(side, top, side, 0), child: w);
    switch (v) {
      case 1:
        final panels = _pdPanels(p);
        return [
          row(
            ClipRRect(borderRadius: BorderRadius.circular(28), child: _pdStage1(context, images, product, over: false)),
            col(_pdInfo1(context, p, bleed: 0)),
          ),
          ..._pdSuper(p),
          const SizedBox(height: 6),
          if (content >= 900 && _pdHasText(p) && p.specs.isNotEmpty) ...[
            // 13 إنش والوضع العرضي: الوصف بجانب المواصفات
            row(panels[0], panels[1]),
            for (final w in panels.skip(2)) pad(w),
          ] else
            for (final w in panels) pad(w),
          const SizedBox(height: 14),
          ..._pdBlocks(v, side: side),
        ];
      case 2:
        return [
          row(_pdStage2(context, images, product), col(_pdInfo2(context, p))),
          ..._pdSuper(p),
          const SizedBox(height: 14),
          _pdTabs2(p, side),
          const SizedBox(height: 14),
          ..._pdBlocks(v, side: side),
        ];
      default:
        return [
          row(
            _pdBox(_pdStage3(context, images, product), pad: 12, margin: false),
            col([
              if (_pdHasCard(p)) BrandCard(product: p),
              for (final (i, w) in _pdInfo3(context, p).indexed) ...[
                if (i > 0) const SizedBox(height: 12),
                _pdBox(w, margin: false),
              ],
            ]),
          ),
          ..._pdSuper(p),
          for (final w in _pdPanels3(p)) pad(_pdBox(w, margin: false)),
          ..._pdBlocks(v, side: side),
        ];
    }
  }

  // ===== الصور =====

  double _pdImageHeight(BuildContext context) => (MediaQuery.sizeOf(context).height * 0.3).clamp(190.0, 300.0);

  double _pdStageHeight(BuildContext context, int v) {
    final size = MediaQuery.sizeOf(context);
    if (_pdWide(context)) {
      final w = (size.width - _pdSide(context, 20) * 2 - 24) / 2;
      return math.min(w, size.height * 0.6);
    }
    return switch (v) {
      // الشكل 1: من أعلى الشاشة (viewPadding لأن الصورة خلف الشريط العلوي)
      1 => MediaQuery.viewPaddingOf(context).top + _PdBar.height + (size.height * 0.26).clamp(180.0, 280.0) + 34,
      2 => ((size.width - 28) * 0.8).clamp(230.0, math.max(230.0, size.height * 0.42)),
      _ => _pdImageHeight(context),
    };
  }

  Widget _pdPager(List<String> images, EdgeInsets pad, {bool tint = true}) => PageView.builder(
    key: _pagerKey,
    controller: _pages,
    itemCount: images.length,
    onPageChanged: (i) {
      _image = i; // العدّاد والنقاط والمصغّرات فقط تتغيّر (_onImage)
      _showThumb(i);
      _preloadNear(images, i);
    },
    itemBuilder: (_, i) {
      // أبيض الصورة يندمج مع الخلفية الرمادية. اللون داخل رسم الصورة نفسها، وليس ColorFiltered
      // (على الآيفون الحقيقي طبقته بلا حدود وتلوّن الشاشة كلها — 0.11.25)
      Widget img = NetImage(
        images[i],
        under: i == 0 ? NetImage.card : NetImage.thumb,
        color: tint ? _Pd.stage : null,
        colorBlendMode: tint ? BlendMode.multiply : null,
      );
      if (i == 0 && widget.heroTag != null) img = Hero(tag: widget.heroTag!, child: img);
      return GestureDetector(
        onTap: () => _zoom(images, i, gallery: true),
        child: Padding(
          padding: pad,
          child: SizedBox.expand(child: img),
        ),
      );
    },
  );

  /// الجزء اللي يتغيّر مع الصورة الحالية، بدون ما تنبني الصفحة كلها أثناء السحب
  Widget _onImage(int count, Widget Function(int cur) build) =>
      ValueListenableBuilder<int>(valueListenable: _imageAt, builder: (_, i, _) => build(i.clamp(0, count - 1)));

  Widget _pdStage1(BuildContext context, List<String> images, Product product, {required bool over}) {
    final top = over ? MediaQuery.viewPaddingOf(context).top + _PdBar.height : 24.0;
    return Container(
      height: _pdStageHeight(context, 1),
      color: _Pd.stage,
      child: Stack(
        children: [
          Positioned.fill(child: _pdPager(images, EdgeInsets.fromLTRB(28, top, 28, 36))),
          PositionedDirectional(top: over ? top + 4 : 18, start: 18, child: NewBadge(product.id, big: true)),
          if (!over)
            PositionedDirectional(top: 14, end: 14, child: FavoriteButton(product: product, size: 44, flat: true)),
          if (images.length > 1)
            Positioned(
              left: 0,
              right: 0,
              bottom: 16,
              child: _onImage(
                images.length,
                (cur) => Semantics(
                  label: tr('صورة {0}', [cur + 1]),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < images.length; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: i == cur ? 24 : 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: i == cur ? _Pd.black : const Color(0xFFB9C2CC),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _goTo(int i) => _pages.animateToPage(i, duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic);

  Widget _pdThumb(List<String> images, int i, double size, {required bool on, String? more, VoidCallback? onTap}) =>
      Semantics(
        button: true,
        selected: on,
        label: tr('صورة {0}', [i + 1]),
        child: GestureDetector(
          onTap: onTap ?? () => _goTo(i),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: size,
            height: size,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(size * 0.25)),
            foregroundDecoration: BoxDecoration(
              borderRadius: BorderRadius.circular(size * 0.25),
              border: Border.all(color: on ? _Pd.orange : _Pd.line, width: on ? 2 : 1),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Padding(
                  padding: const EdgeInsets.all(5),
                  child: NetImage(images[i], decode: NetImage.thumb),
                ),
                if (more != null)
                  Container(
                    color: const Color(0xB312161C),
                    alignment: Alignment.center,
                    child: Text(
                      more,
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );

  Widget _pdStage2(BuildContext context, List<String> images, Product product) {
    final h = _pdStageHeight(context, 2);
    final n = math.min(images.length, 5);
    final size = ((h - 24 - 4 * 8) / 5).clamp(36.0, 62.0);
    final many = images.length > 1;
    final thumbs = many ? size + 20 : 20.0;
    return Container(
      height: h,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: _Pd.stage, borderRadius: BorderRadius.circular(28)),
      child: Stack(
        children: [
          Positioned.fill(
            child: _pdPager(
              images,
              EdgeInsetsDirectional.fromSTEB(20, 18, thumbs, 18).resolve(Directionality.of(context)),
            ),
          ),
          PositionedDirectional(
            top: 12,
            start: 12,
            child: Row(
              children: [
                FavoriteButton(product: product, size: 42, flat: true),
                const SizedBox(width: 8),
                NewBadge(product.id, big: true),
              ],
            ),
          ),
          if (many)
            PositionedDirectional(
              end: 12,
              top: 0,
              bottom: 0,
              child: _onImage(
                images.length,
                (cur) => Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < n; i++) ...[
                      if (i > 0) const SizedBox(height: 8),
                      i == 4 && images.length > 5
                          ? _pdThumb(
                              images,
                              i,
                              size,
                              on: cur >= 4,
                              more: '+${images.length - 4}',
                              onTap: () => _zoom(images, math.max(cur, 4), gallery: true),
                            )
                          : _pdThumb(images, i, size, on: i == cur),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _pdStage3(BuildContext context, List<String> images, Product product) {
    Widget arrow(String icon, String tip, int to) {
      final on = to >= 0 && to < images.length;
      return Semantics(
        button: true,
        label: tip,
        enabled: on,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: on ? () => _goTo(to) : null,
          child: SizedBox(
            width: 36,
            height: 44,
            child: Center(
              child: Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: _Pd.soft, shape: BoxShape.circle),
                child: PdIcon(icon, size: 12, color: on ? _Pd.ink : _Pd.ink.withValues(alpha: 0.3)),
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          height: _pdStageHeight(context, 3),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
          child: Stack(
            children: [
              Positioned.fill(child: _pdPager(images, const EdgeInsets.all(8), tint: false)),
              PositionedDirectional(top: 12, start: 12, child: NewBadge(product.id, big: true)),
              PositionedDirectional(top: 8, end: 8, child: FavoriteButton(product: product, size: 42, flat: true)),
              if (images.length > 1)
                PositionedDirectional(
                  bottom: 8,
                  end: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF5F6F8),
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(color: const Color(0xFFE3E7EC)),
                    ),
                    child: _onImage(
                      images.length,
                      (cur) => Text(
                        '${cur + 1} / ${images.length}',
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          height: 1.4,
                          color: _Pd.black,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (images.length > 1) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              _onImage(
                images.length,
                (cur) => arrow(L.en ? 'caret-left' : 'caret-right', tr('الصورة السابقة'), cur - 1),
              ),
              Expanded(
                child: SizedBox(
                  height: _thumb3,
                  child: ListView.separated(
                    controller: _thumbs,
                    scrollDirection: Axis.horizontal,
                    itemCount: images.length,
                    separatorBuilder: (_, _) => const SizedBox(width: _ProductScreenState._thumbGap),
                    itemBuilder: (_, i) =>
                        Center(child: _onImage(images.length, (cur) => _pdThumb(images, i, _thumb3, on: i == cur))),
                  ),
                ),
              ),
              _onImage(
                images.length,
                (cur) => arrow(L.en ? 'caret-right' : 'caret-left', tr('الصورة التالية'), cur + 1),
              ),
            ],
          ),
        ],
      ],
    );
  }

  // ===== معلومات المنتج =====

  Widget _pdTitle(String name, double size) => Text(
    name,
    style: TextStyle(fontSize: size, fontWeight: FontWeight.w800, height: 1.5, color: _Pd.ink),
  );

  /// الاسم الإنجليزي والنجوم (إن وُجدت تقييمات) والخصم والحجز المسبق
  List<Widget> _pdUnderTitle(ProductDetail p) => [
    if (p.nameEn.isNotEmpty && !L.en && p.nameEn != p.name) ...[
      const SizedBox(height: 2),
      Text(
        p.nameEn,
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.right,
        style: TextStyle(fontSize: 13, color: _Pd.muted, height: 1.4),
      ),
    ],
    if (p.hasReviews && (_rateCount ?? p.ratingCount) > 0) ...[
      const SizedBox(height: 4),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: RatingLine(average: _rateAvg ?? p.ratingAvg!, count: _rateCount ?? p.ratingCount, onTap: _toReviews),
        ),
      ),
    ],
  ];

  Widget _pdPrice(ProductDetail p, {bool underline = false}) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      FittedBox(
        fit: BoxFit.scaleDown,
        child: _PdPrice(price: p.price, underline: underline),
      ),
      if (p.onSale) ...[
        const SizedBox(height: 7),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(color: AppColors.sale, borderRadius: BorderRadius.circular(7)),
              child: Text(
                '-${p.discountPercent}%',
                textDirection: TextDirection.ltr,
                style: TextStyle(
                  color: AppColors.dark ? _Pd.black : Colors.white,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  height: 1.4,
                ),
              ),
            ),
            Text(
              kwd(p.old!),
              style: TextStyle(
                fontSize: 14,
                color: _Pd.muted,
                decoration: TextDecoration.lineThrough,
                decorationColor: _Pd.muted,
              ),
            ),
          ],
        ),
      ],
    ],
  );

  Widget _pdStock(ProductDetail p) {
    final low = CardDesigns.lowStock.value;
    final (icon, text, color) = p.isPreorder
        ? ('calendar-check.f', tr('متاح للحجز المسبق'), AppColors.warn)
        : !p.inStock
        ? ('warning-circle.f', tr('نفدت الكمية حالياً'), AppColors.sale)
        : low > 0 && p.stock <= low
        ? (
            'warning-circle.f',
            p.stock == 1 ? tr('متبقي قطعة واحدة فقط') : tr('متبقي {0} قطع فقط', [p.stock]),
            AppColors.sale,
          )
        : ('check-circle.f', tr('متوفر'), _Pd.ok);
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(7, 5, 12, 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: AppColors.dark ? 0.14 : 0.09),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: AppColors.dark ? 0.34 : 0.24)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          PdIcon(icon, size: 19, color: color),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              text,
              style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 13.5, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _pdPreorder(ProductDetail p) => [
    if (p.isPreorder) ...[
      const SizedBox(height: 8),
      Text(
        p.preorderNote.isEmpty ? tr('اطلبه الآن ونشحنه لك أول ما يتوفر.') : p.preorderNote,
        style: TextStyle(color: _Pd.muted, fontSize: 13.5, height: 1.5),
      ),
    ],
  ];

  Widget _pdQty(ProductDetail p) =>
      _PdStepper(value: _qty, max: p.isPreorder ? 10 : p.stock.clamp(1, 99), onChanged: (v) => _update(() => _qty = v));

  /// بطاقة العلامة المختارة من اللوحة (1–4) تظهر فوق اسم المنتج بدل الشعار الصغير،
  /// ومع «الحالي» (0) يبقى لكل شكل شعاره الصغير الخاص (1.0.21)
  bool _pdHasCard(ProductDetail p) => BrandDesigns.style.value != 0 && (p.brandName ?? '').isNotEmpty;

  /// العلامة (تفتح منتجاتها) ورمز المنتج (الضغط ينسخه)
  Widget? _pdMeta(ProductDetail p) {
    final brand = (p.brandName ?? '').isNotEmpty && !_pdHasCard(p);
    if (!brand && p.sku.isEmpty) return null;
    return LayoutBuilder(
      builder: (context, c) => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          if (brand)
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: p.sku.isEmpty ? c.maxWidth : c.maxWidth * 0.45),
              child: _PdBrandChip(product: p),
            ),
          if (brand && p.sku.isNotEmpty) const SizedBox(width: 10),
          if (p.sku.isNotEmpty) Flexible(child: _PdCodeChip(sku: p.sku)),
        ],
      ),
    );
  }

  /// نبذة قصيرة وأهم المميزات
  List<Widget> _pdShort(ProductDetail p, {double gap = 16}) => [
    if (p.shortDescription.trim().isNotEmpty) ...[
      SizedBox(height: gap),
      Text(
        p.shortDescription.trim().replaceAll(RegExp(r'\s*\n\s*'), '\n'),
        style: TextStyle(fontSize: 15, height: 1.65, color: _Pd.text),
      ),
    ],
    if (p.highlights.isNotEmpty) ...[
      SizedBox(height: gap - 4),
      for (final h in p.highlights) _PdLine(icon: PdIcon.forText(h), child: _pdText(h)),
    ],
  ];

  Widget _pdText(String s) => Text(s, style: TextStyle(fontSize: 15, height: 1.6, color: _Pd.text));

  List<Widget> _pdInfo1(BuildContext context, ProductDetail p, {required double bleed}) {
    final meta = _pdMeta(p);
    final figures = ProductDesigns.keyFigures(p.specs);
    // الحشوة على كل عنصر لوحده، وصف الأرقام يبقى بعرض الشاشة ويُسحب من الحافة
    Widget? strip;
    final list = [
      if (_pdHasCard(p)) BrandCard(product: p),
      if (meta != null) ...[meta, const SizedBox(height: 12)],
      _pdTitle(p.name, 19.5),
      ..._pdUnderTitle(p),
      const SizedBox(height: 12),
      _PdSplit(start: _pdPrice(p), end: _pdStock(p)),
      ..._pdPreorder(p),
      if (p.options != null) ...[const SizedBox(height: 16), _options(p, bleed: bleed)],
      if (figures.isNotEmpty) ...[
        const SizedBox(height: 16),
        // الجوال: بطاقات الأرقام تنسحب باليد وتمتد لحافة الشاشة. الآيباد: كلها ظاهرة بعرض العمود
        bleed == 0
            ? Row(
                children: [
                  for (final (i, f) in figures.indexed) ...[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(child: _PdFigureCard(f)),
                  ],
                ],
              )
            : strip = SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.symmetric(horizontal: bleed),
                child: Row(
                  children: [
                    for (final (i, f) in figures.indexed) ...[if (i > 0) const SizedBox(width: 8), _PdFigureCard(f)],
                  ],
                ),
              ),
      ],
      if (p.canBuy) ...[
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                tr('الكمية'),
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5, color: _Pd.ink),
              ),
            ),
            _pdQty(p),
          ],
        ),
      ],
      const SizedBox(height: 16),
      Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          border: Border.symmetric(horizontal: BorderSide(color: _Pd.line)),
        ),
        child: _PdPerks(warranty: p.warrantyMonths),
      ),
      ..._pdShort(p),
      if (_whatsapp != null) ...[const SizedBox(height: 16), _PdWhatsApp(number: _whatsapp!, product: p)],
    ];
    if (bleed == 0) return list;
    return [
      for (final w in list)
        identical(w, strip)
            ? w
            : Padding(
                padding: EdgeInsets.symmetric(horizontal: bleed),
                child: w,
              ),
    ];
  }

  List<Widget> _pdInfo2(BuildContext context, ProductDetail p) {
    final figures = ProductDesigns.keyFigures(p.specs);
    final brand = (p.brandName ?? '').isNotEmpty && !_pdHasCard(p);
    return [
      if (_pdHasCard(p)) BrandCard(product: p),
      Row(
        children: [
          Expanded(
            child: Wrap(
              spacing: 9,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (brand) _PdBrandChip(product: p, plain: true),
                if (p.sku.isNotEmpty) _PdCodeChip(sku: p.sku, plain: true),
              ],
            ),
          ),
          const SizedBox(width: 10),
          ConstrainedBox(constraints: const BoxConstraints(maxWidth: 165), child: _pdStock(p)),
        ],
      ),
      const SizedBox(height: 6),
      _pdTitle(p.name, 20),
      ..._pdUnderTitle(p),
      const SizedBox(height: 12),
      _PdSplit(start: _pdPrice(p), end: p.canBuy ? _pdQty(p) : null),
      ..._pdPreorder(p),
      if (p.options != null) ...[const SizedBox(height: 16), _options(p, bleed: _pdWide(context) ? 0 : 18)],
      if (figures.isNotEmpty) ...[
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: _Pd.line)),
          ),
          child: IntrinsicHeight(
            child: Row(
              children: [
                for (final (i, f) in figures.indexed) ...[
                  if (i > 0) VerticalDivider(width: 1, thickness: 1, color: _Pd.line),
                  Expanded(
                    child: Column(
                      children: [
                        PdIcon(f.$1, size: 24, color: _Pd.icon),
                        const SizedBox(height: 4),
                        FittedBox(fit: BoxFit.scaleDown, child: _PdFigure(f.$2, f.$3, size: 16)),
                        Text(
                          f.$4,
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 11.5, color: _Pd.muted, height: 1.4),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ] else
        const SizedBox(height: 14),
      Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          border: Border.symmetric(horizontal: BorderSide(color: _Pd.line)),
        ),
        child: _PdPerks(warranty: p.warrantyMonths),
      ),
      ..._pdShort(p),
      if (_whatsapp != null) ...[const SizedBox(height: 16), _PdWhatsApp(number: _whatsapp!, product: p)],
    ];
  }

  List<Widget> _pdInfo3(BuildContext context, ProductDetail p) {
    final meta = _pdMeta(p);
    final short = _pdShort(p, gap: 4);
    return [
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _pdTitle(p.name, 18.5)),
              if (p.inStock || p.isPreorder) ...[
                const SizedBox(width: 10),
                ConstrainedBox(constraints: const BoxConstraints(maxWidth: 150), child: _pdStock(p)),
              ],
            ],
          ),
          ..._pdUnderTitle(p),
          if (!p.inStock && !p.isPreorder) ...[
            const SizedBox(height: 8),
            Align(alignment: AlignmentDirectional.centerStart, child: _pdStock(p)),
          ],
          const SizedBox(height: 12),
          _PdSplit(start: _pdPrice(p, underline: true), end: p.canBuy ? _pdQty(p) : null),
          ..._pdPreorder(p),
          if (p.options != null) ...[const SizedBox(height: 16), _options(p, bleed: 13)],
          const SizedBox(height: 14),
          KeyedSubtree(key: _inlineBuy, child: _pdBuy(p, 3, inline: true)),
        ],
      ),
      _PdPerks(warranty: p.warrantyMonths),
      if (short.isNotEmpty) Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: short),
      ?meta,
      if (_whatsapp != null) _PdWhatsApp(number: _whatsapp!, product: p, bare: true),
    ];
  }

  // ===== الوصف والمواصفات والتقييمات والأسئلة =====

  List<Widget> _pdSuper(ProductDetail p) => [
    if (p.superContent != null) ...[const SizedBox(height: 16), SuperProductView(data: p.superContent!)],
  ];

  bool _pdHasText(ProductDetail p) => p.description.trim().isNotEmpty;

  Widget _pdDescription(ProductDetail p, _PdDescStyle style) =>
      _PdDescription(html: p.description, style: style, renderHtml: _html);

  Widget _pdReviews(ProductDetail p) => ReviewsSection(
    productId: p.id,
    openForm: widget.writeReview && !_scrolled,
    embedded: true,
    onSummary: (avg, count) {
      if (widget.writeReview && !_scrolled) {
        _scrolled = true;
        WidgetsBinding.instance.addPostFrameCallback((_) => _toReviews());
      }
      if (mounted && (avg != _rateAvg || count != _rateCount)) {
        _update(() {
          _rateAvg = avg;
          _rateCount = count;
        });
      }
    },
  );

  Widget _pdQuestions(ProductDetail p) => QuestionsSection(
    productId: p.id,
    embedded: true,
    onInfo: (enabled, total) {
      if (mounted && (enabled != _asks || total != _askCount)) {
        _update(() {
          _asks = enabled;
          _askCount = total;
        });
      }
    },
  );

  /// الشكل 1: كل قسم يفتح ويتسكر
  List<Widget> _pdPanels(ProductDetail p) {
    final n = _rateCount ?? p.ratingCount;
    Widget panel(String id, String icon, String title, String sub, Widget child, {Key? key}) => _PdPanel(
      key: key ?? ValueKey('pd-$id'),
      icon: icon,
      title: title,
      sub: sub,
      open: _open.contains(id),
      onTap: () => _update(() => _open.contains(id) ? _open.remove(id) : _open.add(id)),
      child: child,
    );
    return [
      if (_pdHasText(p)) panel('desc', 'article', tr('وصف المنتج'), '', _pdDescription(p, _PdDescStyle.lines)),
      if (p.specs.isNotEmpty) panel('specs', 'list-bullets', tr('المواصفات'), '', _PdSpecTiles(specs: p.specs)),
      if (p.hasReviews)
        panel(
          'reviews',
          'star',
          tr('التقييمات'),
          n > 0 ? reviewsWord(n) : tr('كن أول من يقيّم'),
          _pdReviews(p),
          key: _pdAnchor,
        ),
      // قسم الأسئلة يظهر إذا كان مفعّلاً في المتجر
      Visibility(
        key: const ValueKey('pd-q'),
        visible: _asks,
        maintainState: true,
        child: panel(
          'questions',
          'chats-circle',
          tr('الأسئلة'),
          _askCount > 0 ? '($_askCount)' : tr('عندك استفسار؟'),
          _pdQuestions(p),
        ),
      ),
    ];
  }

  /// الشكل 2: تبويبات بخط برتقالي
  Widget _pdTabs2(ProductDetail p, double side) {
    final tabs = <(String, String, Widget)>[
      if (_pdHasText(p)) ('desc', tr('الوصف'), _pdDescription(p, _PdDescStyle.ruled)),
      if (p.specs.isNotEmpty) ('specs', tr('المواصفات'), _PdSpecLines(specs: p.specs)),
      if (p.hasReviews) ('reviews', tr('التقييمات'), _pdReviews(p)),
      ('questions', tr('الأسئلة'), _pdQuestions(p)),
    ];
    final shown = [
      for (final t in tabs)
        if (t.$1 != 'questions' || _asks) t.$1,
    ];
    final cur = shown.contains(_tab) ? _tab : (shown.isEmpty ? '' : shown.first);
    return Column(
      key: _pdAnchor,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (shown.isNotEmpty)
          Container(
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: _Pd.line)),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(horizontal: side - 11),
              child: Row(
                children: [
                  for (final t in tabs)
                    if (shown.contains(t.$1))
                      Semantics(
                        button: true,
                        selected: t.$1 == cur,
                        child: InkWell(
                          onTap: () => _pickTab(t.$1),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 11),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.fromLTRB(0, 12, 0, 10),
                              decoration: BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(
                                    color: t.$1 == cur ? _Pd.orange : _Pd.orange.withValues(alpha: 0),
                                    width: 3,
                                  ),
                                ),
                              ),
                              child: Text(
                                t.$2,
                                style: TextStyle(
                                  fontSize: 15.5,
                                  height: 1.4,
                                  fontWeight: FontWeight.w700,
                                  color: t.$1 == cur ? _Pd.ink : _Pd.muted,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                ],
              ),
            ),
          ),
        for (final t in tabs)
          Visibility(
            key: ValueKey('pd-tab-${t.$1}'),
            visible: t.$1 == cur,
            maintainState: true,
            child: Padding(padding: EdgeInsets.fromLTRB(side, 14, side, 0), child: t.$3),
          ),
      ],
    );
  }

  void _pickTab(String t) {
    if (t == _tab) return;
    HapticFeedback.selectionClick();
    _update(() => _tab = t);
  }

  /// الشكل 3: تبويبات بأيقونات داخل بطاقة، والأسئلة بطاقة لوحدها
  List<Widget> _pdPanels3(ProductDetail p) {
    final tabs = <(String, String, String, String, Widget)>[
      if (_pdHasText(p)) ('desc', 'article', tr('الوصف'), tr('وصف المنتج'), _pdDescription(p, _PdDescStyle.cards)),
      if (p.specs.isNotEmpty)
        ('specs', 'gear-six', tr('المواصفات'), tr('المواصفات الفنية'), _PdSpecGrid(specs: p.specs)),
      if (p.hasReviews) ('reviews', 'star', tr('التقييمات'), tr('تقييمات العملاء'), _pdReviews(p)),
    ];
    final cur = tabs.any((t) => t.$1 == _tab) ? _tab : (tabs.isEmpty ? '' : tabs.first.$1);
    return [
      if (tabs.isNotEmpty)
        Column(
          key: _pdAnchor,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (tabs.length > 1) ...[
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(color: _Pd.soft, borderRadius: BorderRadius.circular(15)),
                child: Row(
                  children: [
                    for (final t in tabs)
                      Expanded(
                        child: Semantics(
                          button: true,
                          selected: t.$1 == cur,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => _pickTab(t.$1),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              constraints: const BoxConstraints(minHeight: 44),
                              padding: const EdgeInsets.symmetric(horizontal: 4),
                              decoration: BoxDecoration(
                                color: t.$1 == cur ? _Pd.card : _Pd.card.withValues(alpha: 0),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: t.$1 == cur ? _Pd.line : _Pd.line.withValues(alpha: 0)),
                              ),
                              alignment: Alignment.center,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Row(
                                  children: [
                                    PdIcon(t.$2, size: 18, color: t.$1 == cur ? _Pd.ink : _Pd.icon),
                                    const SizedBox(width: 6),
                                    Text(
                                      t.$3,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: t.$1 == cur ? _Pd.ink : _Pd.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 15),
            ],
            for (final t in tabs)
              Visibility(
                key: ValueKey('pd-tab-${t.$1}'),
                visible: t.$1 == cur,
                maintainState: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [_PdHeading(t.$4), const SizedBox(height: 11), t.$5],
                ),
              ),
          ],
        ),
      _PdHidden(
        hidden: !_asks,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _PdHeading(_askCount > 0 ? tr('أسئلة عن المنتج ({0})', [_askCount]) : tr('أسئلة عن المنتج')),
            const SizedBox(height: 4),
            _pdQuestions(p),
          ],
        ),
      ),
    ];
  }

  /// بطاقة الشكل 3
  Widget _pdBox(Widget child, {double pad = 14, bool margin = true}) {
    if (child is _PdHidden) {
      return Visibility(
        key: const ValueKey('pd-q'),
        visible: !child.hidden,
        maintainState: true,
        child: _pdBox(child.child, pad: pad, margin: margin),
      );
    }
    return Container(
      margin: margin ? const EdgeInsets.fromLTRB(10, 0, 10, 10) : EdgeInsets.zero,
      padding: EdgeInsets.all(pad),
      decoration: BoxDecoration(
        color: _Pd.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _Pd.line),
      ),
      child: child,
    );
  }

  /// «من نفس القسم» و«الأكثر مبيعاً» و«يشترون أيضاً»: نفس الشكل والعرض المختارين في لوحة التحكم
  List<Widget> _pdBlocks(int v, {double side = 0}) => [
    for (final b in _blocks)
      if (toList(b['products']).isNotEmpty)
        Container(
          decoration: v == 3
              ? BoxDecoration(
                  color: _Pd.card,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _Pd.line),
                )
              : null,
          clipBehavior: v == 3 ? Clip.antiAlias : Clip.none,
          margin: v == 3
              ? EdgeInsets.fromLTRB(side > 0 ? side : 10, side > 0 ? 14 : 0, side > 0 ? side : 10, side > 0 ? 0 : 10)
              : EdgeInsets.fromLTRB(side, 2, side, 0),
          child: Container(
            decoration: psPanel(toS(b['style'])).box,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _BlockTitle(toS(b['title']), color: psPanel(toS(b['style'])).title),
                ProductBlockItems(b),
              ],
            ),
          ),
        ),
  ];

  // ===== الشراء =====

  Widget _pdBuy(ProductDetail p, int v, {bool inline = false}) {
    final height = !inline && _shortScreen(context) ? _slimButton : 50.0;
    if (!p.canBuy && !p.allGone) {
      // لون نافد وغيره متوفر: مثل الموقع، الزر معطّل حتى يختار لوناً متوفراً
      return _PdButton(
        icon: 'warning-circle.f',
        label: tr('غير متوفر'),
        color: _Pd.soft,
        line: _Pd.line,
        fg: _Pd.muted,
        height: height,
        onTap: null,
      );
    }
    if (!p.canBuy) {
      return _PdButton(
        icon: 'bell-ringing.f',
        label: tr('أعلمني عند التوفر'),
        color: AppColors.dark ? const Color(0xFF2A3442) : _Pd.navy,
        fg: Colors.white,
        height: height,
        onTap: () => _notify(p),
      );
    }
    final key = inline ? _addInline : _addKey;
    final joined = v == 2;
    const r = Radius.circular(26);
    final add = AnimatedBuilder(
      animation: _shake,
      builder: (_, child) => Transform.translate(
        offset: Offset(math.sin(_shake.value * math.pi * 6) * 6 * (1 - _shake.value), 0),
        child: child,
      ),
      child: _PdButton(
        icon: p.isPreorder ? 'calendar-check.f' : 'shopping-cart-simple.f',
        label: p.isPreorder ? tr('احجز الآن') : tr('أضف للسلة'),
        color: _Pd.yellow,
        line: const Color(0xFFEFC400),
        radius: joined ? const BorderRadiusDirectional.horizontal(start: r) : null,
        height: height,
        onTap: () => _add(p, buyNow: false, from: key),
      ),
    );
    final now = _PdButton(
      icon: 'lightning.f',
      label: p.isPreorder ? tr('احجز واطلب') : tr('اشترِ الآن'),
      color: _Pd.orange,
      line: const Color(0xFFF08F00),
      radius: joined ? const BorderRadiusDirectional.horizontal(end: r) : null,
      height: height,
      onTap: () => _add(p, buyNow: true),
    );
    return Row(
      children: [
        Expanded(key: key, child: add),
        SizedBox(width: joined ? 0 : 8),
        Expanded(child: now),
      ],
    );
  }

  /// أزرار الشراء والشريط السفلي على خلفية واحدة بخط خفيف فوقها (بدون ظل)
  Widget _pdDock(BuildContext context, ProductDetail? p, int v) {
    final show = p != null && (v != 3 || !_inlineSeen);
    final wide = _pdWide(context);
    final short = _shortScreen(context);
    final Widget buy = !show
        ? const SizedBox(width: double.infinity)
        : Padding(
            padding: EdgeInsets.fromLTRB(
              _pdSide(context, 14, 760),
              short ? 5 : 10,
              _pdSide(context, 14, 760),
              short ? 3 : 6,
            ),
            child: v == 3
                ? Row(
                    children: [
                      ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: wide ? 220 : 110),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: _PdPrice(price: p.price, size: 24, stacked: !wide),
                        ),
                      ),
                      SizedBox(width: wide ? 18 : 10),
                      Expanded(child: _pdBuy(p, 3)),
                    ],
                  )
                : _pdBuy(p, v),
          );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: _Pd.card,
        border: Border(top: BorderSide(color: _Pd.line)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ValueListenableBuilder<bool>(
            valueListenable: NavAutoHide.hidden,
            builder: (context, hidden, child) => AnimatedPadding(
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              padding: EdgeInsets.only(bottom: hidden && show ? MediaQuery.viewPaddingOf(context).bottom + 4 : 0),
              child: child,
            ),
            child: AnimatedSize(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: buy,
            ),
          ),
          const ShellNavBar(collapse: true),
        ],
      ),
    );
  }

  // ===== أثناء التحميل =====

  Widget _pdLoading(BuildContext context, int v, Product pv) {
    final wide = _pdWide(context);
    final images = [pv.image];
    final stage = switch (v) {
      1 =>
        wide
            ? ClipRRect(borderRadius: BorderRadius.circular(28), child: _pdStage1(context, images, pv, over: false))
            : _pdStage1(context, images, pv, over: true),
      2 => _pdStage2(context, images, pv),
      _ => _pdBox(_pdStage3(context, images, pv), pad: 10, margin: false),
    };
    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _pdTitle(pv.name, 19.5),
        const SizedBox(height: 14),
        _PdPrice(price: pv.price),
        const SizedBox(height: 18),
        const Shimmer(child: SkeletonBox(height: 14, width: 180)),
        const SizedBox(height: 8),
        const Shimmer(child: SkeletonBox(height: 14, width: 120)),
      ],
    );
    final side = wide ? _pdSide(context, 20) : (v == 1 ? 0.0 : (v == 2 ? 14.0 : 10.0));
    return ListView(
      padding: EdgeInsets.fromLTRB(side, wide ? 14 : (v == 1 ? 0 : (v == 2 ? 6 : 10)), side, 0),
      physics: const NeverScrollableScrollPhysics(),
      children: [
        if (wide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: stage),
              const SizedBox(width: 24),
              Expanded(child: info),
            ],
          )
        else ...[
          stage,
          Padding(padding: const EdgeInsets.fromLTRB(18, 16, 18, 0), child: info),
        ],
      ],
    );
  }
}

/// علامة لبطاقة مخفية (الأسئلة قبل ما نعرف إنها مفعّلة)
class _PdHidden extends StatelessWidget {
  const _PdHidden({required this.hidden, required this.child});
  final bool hidden;
  final Widget child;
  @override
  Widget build(BuildContext context) => Offstage(offstage: hidden, child: child);
}

// ===== القطع =====

/// الشريط العلوي: أزرار دائرية، وبعد النزول تظهر صورة المنتج واسمه وسعره
class _PdBar extends StatelessWidget implements PreferredSizeWidget {
  const _PdBar({
    required this.style,
    required this.over,
    required this.compact,
    required this.product,
    required this.cartKey,
    required this.title,
  });

  final int style;
  final bool over;

  /// بعد النزول تحت الصورة: الشريط وحده يسمعها ويتبدّل بدون ما تنبني الصفحة
  final ValueListenable<bool> compact;
  final ProductDetail? product;
  final GlobalKey cartKey;
  final String title;

  static const height = 58.0;

  @override
  Size get preferredSize => const Size.fromHeight(height);

  @override
  Widget build(BuildContext context) {
    final count = context.select<Cart, int>((c) => c.count);
    return ValueListenableBuilder<bool>(
      valueListenable: compact,
      builder: (context, compact, _) => _bar(context, compact && product != null, count),
    );
  }

  Widget _bar(BuildContext context, bool compact, int count) {
    final p = product;
    final dark = AppColors.dark;
    final navy = style == 3 && !compact; // الشكل 3 أعلى الصفحة: شريط المتجر الداكن
    final clear = over && !compact; // الشكل 1 أعلى الصفحة: الأزرار فوق الصورة
    final bg = clear ? _Pd.stage.withValues(alpha: 0) : (navy ? _Pd.navy : _Pd.card);
    final fg = clear ? _Pd.black : (navy ? Colors.white : _Pd.ink);
    final btn = clear ? Colors.white : (navy ? const Color(0xFF273142) : _Pd.soft);
    final lightIcons = navy || (dark && !clear);
    final wide = _pdWide(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (lightIcons ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          color: bg,
          border: Border(bottom: BorderSide(color: compact ? _Pd.line : _Pd.line.withValues(alpha: 0))),
        ),
        child: SafeArea(
          bottom: false,
          left: false,
          right: false,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: _pdSide(context, wide ? 20 : 12)),
            child: Row(
              children: [
                _PdRound(
                  icon: L.en ? 'arrow-left' : 'arrow-right',
                  tip: tr('رجوع'),
                  bg: btn,
                  fg: fg,
                  onTap: () => Navigator.maybePop(context),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    child: compact && p != null
                        ? Row(
                            key: const ValueKey('bar'),
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                clipBehavior: Clip.antiAlias,
                                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
                                foregroundDecoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: _Pd.line),
                                ),
                                padding: const EdgeInsets.all(3),
                                child: p.images.isEmpty ? null : NetImage(p.images.first),
                              ),
                              const SizedBox(width: 9),
                              Expanded(
                                child: MediaQuery.withClampedTextScaling(
                                  maxScaleFactor: 1.1,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        p.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          height: 1.4,
                                          color: _Pd.ink,
                                        ),
                                      ),
                                      Text(
                                        kwd(p.price),
                                        maxLines: 1,
                                        style: TextStyle(fontSize: 13, height: 1.4, color: _Pd.muted),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          )
                        : clear
                        ? const SizedBox.shrink()
                        : Align(
                            key: const ValueKey('title'),
                            alignment: style == 3 ? AlignmentDirectional.centerStart : Alignment.center,
                            child: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: fg),
                            ),
                          ),
                  ),
                ),
                const SizedBox(width: 10),
                if (clear && p != null) ...[
                  FavoriteButton(product: p.toProduct(), size: 42, flat: true),
                  const SizedBox(width: 8),
                ],
                if (p != null) ...[
                  Builder(
                    builder: (ctx) => _PdRound(
                      icon: 'share-network.r',
                      tip: tr('مشاركة المنتج'),
                      bg: btn,
                      fg: fg,
                      onTap: () => shareProduct(ctx, p.toProduct()),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                KeyedSubtree(
                  key: cartKey,
                  child: CartBump(
                    child: _PdRound(
                      icon: 'shopping-cart-simple.r',
                      tip: tr('السلة'),
                      bg: btn,
                      fg: fg,
                      badge: count,
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CartScreen())),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PdRound extends StatelessWidget {
  const _PdRound({
    required this.icon,
    required this.tip,
    required this.bg,
    required this.fg,
    required this.onTap,
    this.badge = 0,
  });

  final String icon;
  final String tip;
  final Color bg;
  final Color fg;
  final int badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tip,
    child: Semantics(
      button: true,
      label: badge > 0 ? '$tip $badge' : tip,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Material(
            color: bg,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: SizedBox(
                width: 42,
                height: 42,
                child: Center(child: PdIcon(icon, size: 21, color: fg)),
              ),
            ),
          ),
          if (badge > 0)
            PositionedDirectional(
              top: -4,
              start: -3,
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 19),
                    height: 19,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: AppColors.orange, borderRadius: BorderRadius.circular(10)),
                    child: Text(
                      '$badge',
                      textScaler: TextScaler.noScaling,
                      style: const TextStyle(
                        fontSize: 11.5,
                        height: 1.1,
                        fontWeight: FontWeight.w700,
                        color: _Pd.black,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

/// السعر: الدنانير كبيرة والفلوس صغيرة فوق، والعملة في مربع خفيف
class _PdPrice extends StatelessWidget {
  const _PdPrice({required this.price, this.size = 34, this.underline = false, this.stacked = false});

  final double price;
  final double size;
  final bool underline;

  /// العملة تحت الرقم (الشريط السفلي للشكل 3)
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final t = price.toStringAsFixed(3).split('.');
    final style = TextStyle(fontWeight: FontWeight.w800, color: _Pd.ink, height: 1.05);
    final number = Container(
      padding: EdgeInsets.only(bottom: underline ? 5 : 0),
      decoration: underline
          ? const BoxDecoration(
              border: Border(bottom: BorderSide(color: _Pd.yellow, width: 4)),
            )
          : null,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        textDirection: TextDirection.ltr,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t[0],
            textDirection: TextDirection.ltr,
            style: style.copyWith(fontSize: size, letterSpacing: -0.6),
          ),
          Text(
            '.${t[1]}',
            textDirection: TextDirection.ltr,
            style: style.copyWith(fontSize: size * 0.48),
          ),
        ],
      ),
    );
    final chip = Container(
      padding: EdgeInsets.symmetric(horizontal: size > 28 ? 7 : 6, vertical: size > 28 ? 2 : 1),
      decoration: BoxDecoration(
        color: _Pd.soft,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: _Pd.line),
      ),
      child: Text(
        L.en ? 'KWD' : 'د.ك',
        style: TextStyle(fontSize: size > 28 ? 12.5 : 11, height: 1.35, fontWeight: FontWeight.w700, color: _Pd.muted),
      ),
    );
    return Semantics(
      label: kwd(price),
      excludeSemantics: true,
      child: stacked
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [number, const SizedBox(height: 3), chip],
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [number, const SizedBox(width: 6), chip],
            ),
    );
  }
}

/// السعر جهة البداية والشارة أو الكمية جهة النهاية، وإذا ضاقت الشاشة تنزل لسطر ثاني
class _PdSplit extends StatelessWidget {
  const _PdSplit({required this.start, this.end});
  final Widget start;
  final Widget? end;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 12,
      children: [start, ?end],
    ),
  );
}

class _PdFigureCard extends StatelessWidget {
  const _PdFigureCard(this.figure);
  final (String, String, String, String) figure;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minWidth: 100),
    padding: const EdgeInsets.fromLTRB(12, 11, 8, 10),
    decoration: BoxDecoration(color: _Pd.soft, borderRadius: BorderRadius.circular(18)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PdIcon(figure.$1, size: 24, color: _Pd.icon),
        const SizedBox(height: 6),
        FittedBox(fit: BoxFit.scaleDown, child: _PdFigure(figure.$2, figure.$3, size: 18)),
        Text(
          figure.$4,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 12, color: _Pd.muted, height: 1.4),
        ),
      ],
    ),
  );
}

class _PdFigure extends StatelessWidget {
  const _PdFigure(this.value, this.unit, {required this.size});
  final String value;
  final String unit;
  final double size;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      text: value,
      children: [
        TextSpan(
          text: ' $unit',
          style: TextStyle(fontSize: size * 0.64, color: _Pd.muted),
        ),
      ],
    ),
    textDirection: TextDirection.ltr,
    style: TextStyle(fontSize: size, fontWeight: FontWeight.w800, color: _Pd.ink, height: 1.35),
  );
}

class _PdStepper extends StatelessWidget {
  const _PdStepper({required this.value, required this.max, required this.onChanged});
  final int value;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget btn(String icon, String tip, VoidCallback? onTap) => Semantics(
      button: true,
      enabled: onTap != null,
      label: tip,
      child: Material(
        color: _Pd.soft,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 38,
            height: 38,
            child: Center(
              child: PdIcon(icon, size: 14, color: onTap == null ? _Pd.ink.withValues(alpha: 0.35) : _Pd.ink),
            ),
          ),
        ),
      ),
    );
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: _Pd.card,
        borderRadius: BorderRadius.circular(23),
        border: Border.all(color: _Pd.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          btn('plus', tr('زيادة'), value < max ? () => onChanged(value + 1) : null),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 38),
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: _Pd.ink, height: 1.2),
            ),
          ),
          btn('minus', tr('إنقاص'), value > 1 ? () => onChanged(value - 1) : null),
        ],
      ),
    );
  }
}

class _PdButton extends StatelessWidget {
  const _PdButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.line,
    this.fg = _Pd.black,
    this.radius,
    this.height = 50,
  });

  final String icon;
  final String label;
  final double height;
  final Color color;
  final Color? line;
  final Color fg;
  final BorderRadiusGeometry? radius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: color,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: radius ?? BorderRadius.circular(26),
      side: line == null ? BorderSide.none : BorderSide(color: line!),
    ),
    child: InkWell(
      onTap: onTap,
      child: SizedBox(
        height: height,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PdIcon(icon, size: 20, color: fg),
                  const SizedBox(width: 7),
                  Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: fg, height: 1.3),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _PdBrandChip extends StatelessWidget {
  const _PdBrandChip({required this.product, this.plain = false});
  final ProductDetail product;

  /// بدون إطار (الشكل 2)
  final bool plain;

  @override
  Widget build(BuildContext context) {
    final logo = product.brandLogo ?? '';
    final size = plain ? 24.0 : 27.0;
    final slug = product.brandSlug ?? '';
    return Semantics(
      button: slug.isNotEmpty,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: slug.isEmpty
            ? null
            : () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ListingScreen(kind: ListingKind.brand, slug: slug, title: product.brandName!),
                ),
              ),
        child: Container(
          constraints: BoxConstraints(minHeight: plain ? 32 : 38),
          padding: plain ? EdgeInsets.zero : const EdgeInsetsDirectional.fromSTEB(5, 4, 11, 4),
          decoration: plain
              ? null
              : BoxDecoration(
                  borderRadius: BorderRadius.circular(19),
                  border: Border.all(color: _Pd.line),
                ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (logo.isNotEmpty)
                Container(
                  width: size,
                  height: size,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(plain ? 7 : size / 2),
                  ),
                  foregroundDecoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(plain ? 7 : size / 2),
                    border: Border.all(color: _Pd.line),
                  ),
                  child: NetImage(logo),
                )
              else
                PdIcon('seal-check', size: size - 3, color: _Pd.icon),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  product.brandName!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: _Pd.ink, height: 1.3),
                ),
              ),
              if (!plain) ...[
                const SizedBox(width: 6),
                PdIcon(L.en ? 'caret-right' : 'caret-left', size: 12, color: _Pd.icon),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _PdCodeChip extends StatelessWidget {
  const _PdCodeChip({required this.sku, this.plain = false});
  final String sku;
  final bool plain;

  @override
  Widget build(BuildContext context) => Copyable(
    text: sku,
    builder: (context, copied) {
      final code = Text(
        sku,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textDirection: TextDirection.ltr,
        style: TextStyle(
          fontSize: 13.5,
          fontWeight: plain ? FontWeight.w500 : FontWeight.w700,
          color: plain ? _Pd.muted : _Pd.ink,
          height: 1.3,
        ),
      );
      final icon = PdIcon(copied ? 'check-circle.f' : 'copy', size: 17, color: copied ? _Pd.ok : _Pd.icon);
      if (plain) {
        return SizedBox(
          height: 32,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(child: code),
              const SizedBox(width: 6),
              icon,
            ],
          ),
        );
      }
      final label = Text(
        copied ? tr('تم النسخ') : tr('رمز المنتج'),
        maxLines: 1,
        style: TextStyle(fontSize: 12, color: copied ? _Pd.ok : _Pd.muted, height: 1.3),
      );
      // إذا ضاق المكان تختفي كلمة «رمز المنتج» ويبقى الرمز نفسه كامل
      double width(Text t) {
        final tp = TextPainter(
          text: TextSpan(text: t.data, style: DefaultTextStyle.of(context).style.merge(t.style)),
          textDirection: TextDirection.ltr,
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: 1,
        )..layout();
        final w = tp.width;
        tp.dispose();
        return w;
      }

      return LayoutBuilder(
        builder: (context, c) => Container(
          constraints: const BoxConstraints(minHeight: 38),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(19)),
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(19),
            border: Border.all(color: copied ? _Pd.ok.withValues(alpha: 0.5) : _Pd.line),
          ),
          child: IntrinsicHeight(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(width: 11),
                PdIcon('barcode', size: 18, color: _Pd.icon),
                const SizedBox(width: 6),
                if (width(label) + width(code) + 92 <= c.maxWidth) ...[label, const SizedBox(width: 6)],
                Flexible(child: code),
                const SizedBox(width: 10),
                Container(
                  width: 38,
                  decoration: BoxDecoration(
                    color: _Pd.soft,
                    border: BorderDirectional(start: BorderSide(color: _Pd.line)),
                  ),
                  child: Center(child: icon),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// الضمان والتوصيل والدفع والأصلي بأيقونات رمادية
class _PdPerks extends StatelessWidget {
  const _PdPerks({required this.warranty});
  final int? warranty;

  @override
  Widget build(BuildContext context) {
    final items = [
      if (warranty != null) ('shield-check', warrantyTitle(warranty!)),
      ('truck', tr('توصيل سريع')),
      ('money', tr('الدفع عند الاستلام')),
      ('seal-check', tr('أصلي 100%')),
    ];
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, it) in items.indexed) ...[
            if (i > 0) VerticalDivider(width: 1, thickness: 1, color: _Pd.line),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(
                  children: [
                    PdIcon(it.$1, size: 27, color: _Pd.icon),
                    const SizedBox(height: 5),
                    Text(
                      it.$2,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, height: 1.4, color: _Pd.ink),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PdWhatsApp extends StatelessWidget {
  const _PdWhatsApp({required this.number, required this.product, this.bare = false});
  final String number;
  final ProductDetail product;

  /// داخل بطاقة (الشكل 3): بدون إطار ثاني
  final bool bare;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () {
        HapticFeedback.selectionClick();
        _askOnWhatsApp(number, product);
      },
      child: Container(
        padding: bare ? EdgeInsets.zero : const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: bare
            ? null
            : BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _Pd.line),
              ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: const Color(0xFF1FA855), borderRadius: BorderRadius.circular(12)),
              child: const PdIcon('whatsapp-logo.f', size: 26, color: Colors.white),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr('اسأل عن المنتج على واتساب'),
                    style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: _Pd.ink, height: 1.4),
                  ),
                  Text(
                    tr('فريقنا يرد عليك بأسرع وقت'),
                    style: TextStyle(fontSize: 12.5, color: _Pd.muted, height: 1.4),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            PdIcon(L.en ? 'caret-right' : 'caret-left', size: 14, color: _Pd.icon),
          ],
        ),
      ),
    ),
  );
}

/// أيقونة داخل مربع خفيف
class _PdTile extends StatelessWidget {
  const _PdTile(this.icon, {this.raised = false});
  final String icon;
  final bool raised;

  @override
  Widget build(BuildContext context) => Container(
    width: 38,
    height: 38,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: raised ? _Pd.tile : _Pd.soft,
      borderRadius: BorderRadius.circular(11),
      border: raised ? Border.all(color: _Pd.line) : null,
    ),
    child: PdIcon(icon, size: 22, color: _Pd.icon),
  );
}

class _PdLine extends StatelessWidget {
  const _PdLine({required this.icon, required this.child});
  final String icon;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: PdIcon(icon, size: 20, color: _Pd.icon),
        ),
        const SizedBox(width: 11),
        Expanded(child: child),
      ],
    ),
  );
}

/// عنوان بخط أصفر جنبه (الشكل 3)
class _PdHeading extends StatelessWidget {
  const _PdHeading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 4,
        height: 20,
        decoration: BoxDecoration(color: _Pd.yellow, borderRadius: BorderRadius.circular(2)),
      ),
      const SizedBox(width: 9),
      Expanded(
        child: Text(
          text,
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, height: 1.4, color: _Pd.ink),
        ),
      ),
    ],
  );
}

/// قسم يفتح ويتسكر (الشكل 1) — المحتوى يبقى محفوظاً وهو مسكّر
class _PdPanel extends StatelessWidget {
  const _PdPanel({
    super.key,
    required this.icon,
    required this.title,
    required this.sub,
    required this.open,
    required this.onTap,
    required this.child,
  });

  final String icon;
  final String title;
  final String sub;
  final bool open;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(borderRadius: BorderRadius.circular(20)),
    foregroundDecoration: BoxDecoration(
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: _Pd.line),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          expanded: open,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              child: Row(
                children: [
                  _PdTile(icon),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        text: title,
                        children: [
                          if (sub.isNotEmpty)
                            TextSpan(
                              text: '  $sub',
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w400, color: _Pd.muted),
                            ),
                        ],
                      ),
                      style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, color: _Pd.ink, height: 1.4),
                    ),
                  ),
                  const SizedBox(width: 8),
                  AnimatedRotation(
                    turns: open ? 0.5 : 0,
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    child: PdIcon('caret-down', size: 15, color: _Pd.icon),
                  ),
                ],
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: Visibility(
            visible: open,
            maintainState: true,
            replacement: const SizedBox(width: double.infinity),
            child: Padding(padding: const EdgeInsets.fromLTRB(14, 0, 14, 14), child: child),
          ),
        ),
      ],
    ),
  );
}

// ===== المواصفات =====

/// قيمة فيها أي حرف عربي تُقرأ من اليمين حتى لو بدأت برقم أو كلمة إنجليزية («13MP مع تصوير 4K»)
final _pdArabic = RegExp(r'[\u0600-\u06FF]');
final _pdLatin = RegExp('[A-Za-z]');
TextDirection _pdDir(String s) =>
    _pdLatin.hasMatch(s) && !_pdArabic.hasMatch(s) ? TextDirection.ltr : TextDirection.rtl;

/// الشكل 1: مربعات صغيرة، أول 8 ثم «عرض كل المواصفات»
class _PdSpecTiles extends StatefulWidget {
  const _PdSpecTiles({required this.specs});
  final List<Spec> specs;

  @override
  State<_PdSpecTiles> createState() => _PdSpecTilesState();
}

class _PdSpecTilesState extends State<_PdSpecTiles> {
  bool _all = false;
  static const _first = 8;

  @override
  Widget build(BuildContext context) {
    final total = widget.specs.length;
    // لا داعي للزر إذا الباقي صف واحد
    final cut = !_all && total > _first + 2;
    final list = cut ? widget.specs.take(_first).toList() : widget.specs;
    final align = L.en ? TextAlign.left : TextAlign.right;
    return LayoutBuilder(
      builder: (context, c) {
        final cols = c.maxWidth >= 620 ? 3 : 2;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < list.length; i += cols) ...[
              if (i > 0) const SizedBox(height: 8),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var j = i; j < math.min(i + cols, list.length); j++) ...[
                      if (j > i) const SizedBox(width: 8),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(12, 11, 12, 10),
                          decoration: BoxDecoration(color: _Pd.soft, borderRadius: BorderRadius.circular(14)),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: PdIcon(PdIcon.forSpec(list[j]), color: _Pd.icon),
                              ),
                              const SizedBox(height: 6),
                              if (list[j].key.isNotEmpty)
                                Text(list[j].key, style: TextStyle(fontSize: 12.5, color: _Pd.muted, height: 1.4)),
                              Text(
                                list[j].value,
                                textDirection: _pdDir(list[j].value),
                                textAlign: align,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: _Pd.ink,
                                  height: 1.45,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            if (total > _first + 2) ...[
              const SizedBox(height: 10),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(44),
                  foregroundColor: _Pd.ink,
                  side: BorderSide(color: _Pd.line),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                  textStyle: TextStyle(
                    fontFamily: DefaultTextStyle.of(context).style.fontFamily,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onPressed: () => setState(() => _all = !_all),
                child: Text(cut ? tr('عرض كل المواصفات ({0})', [total]) : tr('عرض أقل')),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// الشكل 2: سطور بخط خفيف بينها (عمودين على الشاشات الكبيرة)
class _PdSpecLines extends StatelessWidget {
  const _PdSpecLines({required this.specs});
  final List<Spec> specs;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      Widget line(Spec s) => Container(
        padding: const EdgeInsets.symmetric(vertical: 11.5),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: _Pd.line)),
        ),
        child: Row(
          children: [
            PdIcon(PdIcon.forSpec(s), color: _Pd.icon),
            const SizedBox(width: 12),
            Expanded(
              flex: 9,
              child: Text(s.key, style: TextStyle(fontSize: 14.5, color: _Pd.muted, height: 1.5)),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 11,
              child: Text(
                s.value,
                textDirection: _pdDir(s.value),
                textAlign: L.en ? TextAlign.right : TextAlign.left,
                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: _Pd.ink, height: 1.5),
              ),
            ),
          ],
        ),
      );
      return Transform.translate(
        offset: const Offset(0, -10),
        child: _PdColumns(wide: c.maxWidth >= 660, gap: 0, children: [for (final s in specs) line(s)]),
      );
    },
  );
}

/// الشكل 3: جدول بإطار، اسم الخاصية على رمادي خفيف
class _PdSpecGrid extends StatelessWidget {
  const _PdSpecGrid({required this.specs});
  final List<Spec> specs;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      Widget table(List<Spec> list) => Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(15)),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: _Pd.line),
        ),
        child: Column(
          children: [
            for (final (i, s) in list.indexed)
              Container(
                decoration: BoxDecoration(
                  border: i == 0 ? null : Border(top: BorderSide(color: _Pd.line)),
                ),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        flex: 46,
                        child: Container(
                          color: _Pd.soft,
                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
                          child: Row(
                            children: [
                              PdIcon(PdIcon.forSpec(s), size: 20, color: _Pd.icon),
                              const SizedBox(width: 9),
                              Expanded(
                                child: Text(s.key, style: TextStyle(fontSize: 14, color: _Pd.text, height: 1.5)),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 54,
                        child: Container(
                          alignment: AlignmentDirectional.centerStart,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          child: Text(
                            s.value,
                            textDirection: _pdDir(s.value),
                            textAlign: L.en ? TextAlign.left : TextAlign.right,
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: _Pd.ink, height: 1.5),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      );
      if (c.maxWidth < 660 || specs.length < 4) return table(specs);
      final half = (specs.length / 2).ceil();
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: table(specs.sublist(0, half))),
          const SizedBox(width: 12),
          Expanded(child: table(specs.sublist(half))),
        ],
      );
    },
  );
}

/// عمود واحد، أو عمودين على الشاشات الكبيرة
class _PdColumns extends StatelessWidget {
  const _PdColumns({required this.wide, required this.gap, required this.children});
  final bool wide;
  final double gap;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    Widget col(Iterable<Widget> list) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, w) in list.indexed) ...[if (i > 0) SizedBox(height: gap), w],
      ],
    );
    if (!wide || children.length < 2) return col(children);
    final half = (children.length / 2).ceil();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: col(children.take(half))),
        const SizedBox(width: 24),
        Expanded(child: col(children.skip(half))),
      ],
    );
  }
}

// ===== الوصف =====

enum _PdDescStyle { lines, ruled, cards }

typedef _RenderHtml = Widget Function(String html, {TextStyle? style, Widget? Function(dom.Element e)? custom});

/// وصف المنتج مقسّم على عناوينه: لكل عنوان ولكل سطر أيقونة رمادية تناسب معناه
class _PdDescription extends StatefulWidget {
  const _PdDescription({required this.html, required this.style, required this.renderHtml});

  final String html;
  final _PdDescStyle style;
  final _RenderHtml renderHtml;

  @override
  State<_PdDescription> createState() => _PdDescriptionState();
}

class _PdDescriptionState extends State<_PdDescription> {
  late String _lead;
  late List<(String, String)> _parts; // (العنوان، HTML تحته)

  static final _emoji = RegExp(
    r'^(?:[\s\u200B-\u200F\uFE0F\u20E3•▪●◆✓✔✅☑️]|[\-–](?!\s*\d)|[\u2190-\u21FF\u2300-\u23FF\u25A0-\u27BF\u2B00-\u2BFF]|[\u{1F000}-\u{1FAFF}])+',
    unicode: true,
  );

  @override
  void initState() {
    super.initState();
    _split();
  }

  @override
  void didUpdateWidget(_PdDescription old) {
    super.didUpdateWidget(old);
    if (old.html != widget.html) _split();
  }

  bool _dark = AppColors.dark;

  /// ألوان منسوخة من مواقع أخرى: الخلفيات تنشال دائماً، ولون الكلام في الليلي (كان أسود على خلفية داكنة)
  static void _cleanColors(dom.Element e, bool dark) {
    final style = e.attributes['style'];
    if (style != null) {
      final keep = style
          .split(';')
          .where((d) {
            final k = d.split(':').first.trim().toLowerCase();
            return !(k == 'background' || k == 'background-color' || (dark && k == 'color'));
          })
          .join(';');
      keep.trim().isEmpty ? e.attributes.remove('style') : e.attributes['style'] = keep;
    }
    e.attributes.remove('bgcolor');
    if (dark && e.localName == 'font') e.attributes.remove('color');
  }

  void _split() {
    _dark = AppColors.dark;
    final root = html_parser.parseFragment(widget.html);
    for (final e in root.querySelectorAll('*')) {
      _cleanColors(e, _dark);
    }
    var nodes = root.nodes.toList();
    // وصف كله داخل div واحد
    while (true) {
      final real = nodes.where((n) => n is dom.Element || (n.text ?? '').trim().isNotEmpty).toList();
      if (real.length != 1 || real.first is! dom.Element) break;
      final e = real.first as dom.Element;
      if (!const {'div', 'section', 'article'}.contains(e.localName)) break;
      nodes = e.nodes.toList();
    }
    final lead = StringBuffer();
    final parts = <(String, StringBuffer)>[];
    String out(dom.Node n) =>
        n is dom.Element ? n.outerHtml : const HtmlEscape(HtmlEscapeMode.element).convert(n.text ?? '');
    for (final n in nodes) {
      final head = n is dom.Element && RegExp(r'^h[1-6]$').hasMatch(n.localName ?? '');
      if (head && n.querySelector('img') == null) {
        final t = n.text.replaceAll('\u00A0', ' ').trim();
        if (t.isEmpty) continue;
        final clean = t.replaceFirst(_emoji, '').trim();
        parts.add((clean.isEmpty ? t : clean, StringBuffer()));
      } else {
        (parts.isEmpty ? lead : parts.last.$2).write(out(n));
      }
    }
    _lead = lead.toString().trim();
    _parts = [for (final (t, b) in parts) (t, b.toString().trim())];
  }

  /// نص بسيط (عريض ومائل فقط)؛ الباقي (روابط، صور…) يرجع null ويُعرض كـ HTML كامل
  static List<InlineSpan>? _inline(List<dom.Node> nodes, {bool first = true}) {
    final out = <InlineSpan>[];
    var start = first;
    for (final n in nodes) {
      if (n is dom.Element) {
        final tag = n.localName;
        if (tag == 'br') {
          out.add(const TextSpan(text: '\n'));
          continue;
        }
        if (!const {'strong', 'b', 'span', 'em', 'i', 'p', 'u', 'font'}.contains(tag)) return null;
        final kids = _inline(n.nodes, first: start);
        if (kids == null) return null;
        final bold = tag == 'strong' || tag == 'b';
        out.add(
          TextSpan(
            children: kids,
            style: bold ? TextStyle(fontWeight: FontWeight.w700, color: _Pd.ink) : null,
          ),
        );
        if (n.text.trim().isNotEmpty) start = false;
      } else {
        var t = (n.text ?? '').replaceAll(RegExp(r'[ \t\r\n\u00A0]+'), ' ');
        if (start) t = t.replaceFirst(_emoji, '');
        if (t.isEmpty) continue;
        out.add(TextSpan(text: t));
        if (t.trim().isNotEmpty) start = false;
      }
    }
    return out;
  }

  Widget? _custom(dom.Element e) {
    if (e.localName != 'ul') return null;
    final items = e.children.where((c) => c.localName == 'li' && (c.text.trim().isNotEmpty || c.children.isNotEmpty));
    if (items.isEmpty) return null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final li in items)
          _PdLine(
            icon: PdIcon.forText(li.text),
            child: switch (_inline(li.nodes)) {
              final spans? => Text.rich(
                TextSpan(children: spans),
                style: TextStyle(fontSize: 15, height: 1.6, color: _Pd.text),
              ),
              _ => _render(li.innerHtml),
            },
          ),
      ],
    );
  }

  Widget _render(String html) => widget.renderHtml(
    html,
    style: TextStyle(fontSize: 15, height: 1.7, color: _Pd.text),
    custom: _custom,
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      if (_dark != AppColors.dark) _split();
      final style = widget.style;
      final wide = c.maxWidth >= 660;
      Widget part((String, String) s, {required bool first}) {
        final (title, html) = s;
        final body = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                _PdTile(PdIcon.forText(title, fallback: 'star'), raised: style == _PdDescStyle.cards),
                const SizedBox(width: 11),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: _Pd.ink, height: 1.45),
                  ),
                ),
              ],
            ),
            if (html.isNotEmpty) ...[
              const SizedBox(height: 5),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: _render(html)),
            ],
          ],
        );
        if (style == _PdDescStyle.cards) {
          return Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: _Pd.soft, borderRadius: BorderRadius.circular(16)),
            child: body,
          );
        }
        return Container(
          padding: EdgeInsets.only(top: first && _lead.isEmpty ? 0 : 14),
          decoration: first && _lead.isEmpty
              ? null
              : BoxDecoration(
                  border: Border(top: BorderSide(color: _Pd.line)),
                ),
          child: body,
        );
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_lead.isNotEmpty) _render(_lead),
          if (_lead.isNotEmpty && _parts.isNotEmpty) const SizedBox(height: 14),
          if (_parts.isNotEmpty)
            _PdColumns(
              wide: wide && style != _PdDescStyle.lines,
              gap: style == _PdDescStyle.cards ? 10 : 12,
              children: [for (final (i, s) in _parts.indexed) part(s, first: i == 0)],
            ),
        ],
      );
    },
  );
}
