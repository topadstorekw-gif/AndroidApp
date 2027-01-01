part of 'account_screen.dart';

/// صفحة «حسابي» بالأشكال 1–6 (1.0.29). الشكل 0 في account_screen.dart كما هو.
class _AcHome extends StatefulWidget {
  const _AcHome({required this.customer, required this.ready});
  final Customer? customer;
  final bool ready;

  @override
  State<_AcHome> createState() => _AcHomeState();
}

class _AcHomeState extends State<_AcHome> with WidgetsBindingObserver {
  final _scroll = ScrollController();
  final _data = AccountData.instance;

  /// الشكل 2: لون الشريط خلف الساعة (1 أصفر، 0 لون الصفحة)
  final _sun = ValueNotifier<double>(1);
  double _sunEnd = 0;
  int _tab = 0;
  String _bio = '';

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    AccountDesigns.style.addListener(_reload);
    shellTab.addListener(_onShellTab);
    addressesChanged.addListener(_onAddresses);
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void didUpdateWidget(_AcHome old) {
    super.didUpdateWidget(old);
    if (old.customer?.id != widget.customer?.id) {
      _tab = 0;
      if (widget.customer == null) {
        _data.clear();
        // بعد الخروج يبان الترحيب وزر الدخول من فوق
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _scroll.hasClients) _scroll.jumpTo(0);
        });
      } else {
        _load();
      }
    }
  }

  @override
  void dispose() {
    AccountDesigns.style.removeListener(_reload);
    shellTab.removeListener(_onShellTab);
    addressesChanged.removeListener(_onAddresses);
    WidgetsBinding.instance.removeObserver(this);
    _scroll.dispose();
    _sun.dispose();
    super.dispose();
  }

  /// الرجوع للتطبيق: حالة الطلب قد تغيّرت وهو مغلق
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && shellTab.value == 4) _load();
  }

  void _reload() => _load();
  void _onShellTab() {
    if (shellTab.value == 4) _load();
  }

  void _onAddresses() => _load(force: true);

  void _onScroll() {
    if (_sunEnd > 0) _sun.value = (1 - (_scroll.offset - _sunEnd) / 16).clamp(0.0, 1.0);
  }

  Future<void> _load({bool force = false}) async {
    final c = widget.customer;
    if (c == null) return;
    unawaited(_readBio());
    await _data.load(c.id, Ac.d, force: force);
  }

  Future<void> _readBio() async {
    final c = widget.customer;
    final on = c != null && await Biometric.savedFor(email: c.email, phone: c.phone);
    final label = on ? await Biometric.label() : '';
    if (mounted && label != _bio) setState(() => _bio = label);
  }

  Future<void> _refresh() async {
    final auth = context.read<Auth>();
    if (Ac.d == 4 && _tab == 1) accountPulled.value++;
    refreshStoreLook(); // شكل جديد من لوحة التحكم
    unawaited(SiteInfo.load());
    await Future.wait([auth.refresh(), _load(force: true), Inbox.instance.load()]);
  }

  /// فتح صفحة، وبعد الرجوع تتحدث الأرقام
  Future<void> _go(Widget page) async {
    if (page is MyQuestionsScreen) {
      // «جواب جديد» انشاف
      for (final i in Inbox.instance.items.where((i) => i.kind == 'question' && !i.read).toList()) {
        unawaited(Inbox.instance.read(i.id));
      }
    }
    if (!mounted) return;
    hideKeyboard();
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    if (mounted) await _load();
  }

  Future<void> _order(String number) async {
    // بعد الرجوع: اللي تغيّر من صفحة الطلب (تقييم) يتحدث هنا
    unawaited(
      openAccountOrder(context, number).then((_) {
        if (mounted) _load();
      }),
    );
  }

  @override
  Widget build(BuildContext context) => AcScope(
    child: Theme(
      data: acTheme(context),
      child: Builder(
        builder: (context) => Scaffold(
          backgroundColor: Ac.bg,
          body: TapToHideKeyboard(
            child: ListenableBuilder(
              listenable: Listenable.merge([_data, Inbox.instance]),
              builder: (context, _) => _body(context),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _body(BuildContext context) {
    final c = widget.customer;
    final top = MediaQuery.paddingOf(context).top;
    final sunny = Ac.d == 2 && widget.ready;
    final pad = acInsets(context, top: 0);
    final slivers = <Widget>[
      if (!widget.ready)
        const SliverToBoxAdapter(
          child: Padding(padding: EdgeInsets.all(60), child: LoadingView()),
        )
      else if (sunny)
        SliverToBoxAdapter(child: _sunHeader(c, pad, top))
      else if (c == null)
        _part(pad, [_guest()])
      else if (Ac.d == 4) ...[
        SliverPadding(
          padding: EdgeInsets.only(left: pad.left, right: pad.right),
          sliver: SliverToBoxAdapter(
            child: _SizeSpy(onSize: (s) => _whoHeight = s.height, child: _who(c)),
          ),
        ),
        SliverPersistentHeader(pinned: true, delegate: _StickyTabs(_tabs(pad), Ac.bg, _tab)),
        _part(pad, _tabBody()),
      ] else if (Ac.d == 6)
        ..._receipts(c, pad)
      else
        _part(pad, switch (Ac.d) {
          3 => _clean(c),
          5 => _time(c),
          _ => _first(c),
        }),
      if (widget.ready)
        _part(pad, [
          SizedBox(height: Ac.d == 4 || Ac.d == 3 ? 22 : 12),
          if (c == null || (Ac.d != 5 && Ac.d != 6)) AcBox(children: _more(c)),
          ..._rest(c),
        ]),
      SliverPadding(padding: EdgeInsets.only(bottom: pad.bottom)),
    ];
    final list = RefreshIndicator(
      color: Ac.ink,
      backgroundColor: Ac.yellow,
      edgeOffset: sunny ? top : 0,
      onRefresh: _refresh,
      child: CustomScrollView(controller: _scroll, physics: const AlwaysScrollableScrollPhysics(), slivers: slivers),
    );
    if (!sunny) {
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: Ac.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        child: Padding(
          padding: EdgeInsets.only(top: top),
          child: MediaQuery.removePadding(context: context, removeTop: true, child: list),
        ),
      );
    }
    // الشكل 2: الأصفر يطلع خلف الساعة، وبعد النزول يصير لون الصفحة بالتدريج
    return ValueListenableBuilder<double>(
      valueListenable: _sun,
      child: list,
      builder: (context, v, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: v > .5 || !Ac.dark ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light,
        child: Stack(
          children: [
            Positioned.fill(child: child!),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: top,
              child: IgnorePointer(child: ColoredBox(color: Color.lerp(Ac.bg, Ac.sun, v)!)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _part(EdgeInsets pad, List<Widget> children) => SliverPadding(
    padding: EdgeInsets.only(left: pad.left, right: pad.right),
    sliver: SliverToBoxAdapter(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    ),
  );

  // ===== قطع مشتركة =====

  List<(String, String, Widget)> get _four => [
    ('box', tr('طلباتي'), const AccountOrdersScreen()),
    ('pin', tr('عناويني'), const AddressesScreen()),
    ('user', tr('معلوماتي'), const ProfileScreen()),
    ('lock', tr('الأمان'), const SecurityScreen()),
  ];

  List<(String, String, Widget)> get _all => [
    ..._four,
    ('heart', tr('المفضلة'), const FavoritesScreen()),
    ('star', tr('تقييماتي'), const MyReviewsScreen()),
    ('ask', tr('أسئلتي'), const MyQuestionsScreen()),
    ('truck', tr('تتبع طلبك'), const TrackOrderScreen()),
  ];

  Widget _who(Customer c) => acPad(
    top: 4,
    bottom: 10,
    Row(
      children: [
        Expanded(
          child: Semantics(
            button: true,
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => _go(const ProfileScreen()),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 5),
                child: Row(
                  children: [
                    AcAvatar(c.name),
                    const SizedBox(width: 12),
                    Expanded(child: _nameMail(c, 19)),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        const AcBell(),
      ],
    ),
  );

  Widget _nameMail(Customer c, double size, {String? name, Color? color, Color? sub}) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      tx(name ?? c.name, size: size, w: w7, c: color, h: 1.35, lines: 1),
      txm(ltr(c.email), c: sub, lines: 1),
    ],
  );

  Widget _square((String, String, Widget) x) => AcSurface(
    onTap: () => _go(x.$3),
    padding: const EdgeInsets.fromLTRB(4, 13, 4, 11),
    child: Column(
      children: [
        AcIcon(x.$1),
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: tx(x.$2, w: w5),
        ),
      ],
    ),
  );

  /// زائر: ترحيب وزرّان
  Widget _guest({bool sun = false}) {
    final start = Ac.d == 3;
    final body = Column(
      crossAxisAlignment: start ? CrossAxisAlignment.start : CrossAxisAlignment.center,
      children: [
        Container(
          width: 66,
          height: 66,
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
          child: Image.asset('assets/logo.png', fit: BoxFit.contain, cacheWidth: 200),
        ),
        const SizedBox(height: 8),
        tx(tr('أهلاً بك'), size: 21, w: w7, c: sun ? Ac.ink : null),
        tx(
          tr('سجّل دخولك وتابع طلباتك واحفظ عناوينك.'),
          c: sun ? Ac.onYellowSub : Ac.muted,
          a: start ? TextAlign.start : TextAlign.center,
        ),
        const SizedBox(height: 16),
        AcButton(tr('تسجيل الدخول'), kind: sun ? AcKind.dark : AcKind.go, onTap: () => openAuth(context)),
        const SizedBox(height: 9),
        sun
            ? _WhiteButton(tr('افتح حساب جديد'), () => openAuth(context, register: true))
            : AcButton(tr('افتح حساب جديد'), kind: AcKind.alt, onTap: () => openAuth(context, register: true)),
      ],
    );
    if (sun) return Padding(padding: const EdgeInsets.fromLTRB(18, 20, 18, 22), child: body);
    if (start) return Padding(padding: const EdgeInsets.fromLTRB(20, 22, 20, 4), child: body);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
          child: tx(tr('حسابي'), size: 20, w: w7),
        ),
        acPad(AcSurface(line: Ac.d != 6, padding: const EdgeInsets.fromLTRB(16, 22, 16, 18), child: body)),
      ],
    );
  }

  int get _favorites => context.watch<Library>().favorites.length;

  String get _reviewsText => switch (_data.reviews?.length ?? 0) {
    0 => '',
    final n => acCount(n, 'تقييم واحد', 'تقييمان', '{0} تقييمات', '{0} تقييم'),
  };

  /// «جواب جديد» إذا فيه إشعار جواب ما انقرأ
  String get _questionsText {
    if (Inbox.instance.items.any((i) => i.kind == 'question' && !i.read)) return tr('جواب جديد');
    final n = _data.questions?.length ?? 0;
    return n == 0 ? '' : acCount(n, 'سؤال واحد', 'سؤالان', '{0} أسئلة', '{0} سؤال');
  }

  List<Widget> _more(Customer? c) {
    final v = Ac.d == 3; // الشكل 3 يكتب المعلومة جنب الاسم
    final fav = AcRow(
      icon: 'heart',
      label: tr('المفضلة'),
      value: v && _favorites > 0 ? productsCount(_favorites) : '',
      onTap: () => _go(const FavoritesScreen()),
    );
    final track = AcRow(icon: 'truck', label: tr('تتبع طلبك'), onTap: () => _go(const TrackOrderScreen()));
    if (c == null) {
      return [
        AcRow(icon: 'bell', label: tr('الإشعارات'), onTap: () => _go(const NotificationsScreen())),
        fav,
        AcRow(icon: 'box', label: tr('طلباتي على هذا الجهاز'), onTap: () => _go(const MyOrdersScreen())),
        track,
      ];
    }
    return [
      fav,
      AcRow(
        icon: 'star',
        label: tr('تقييماتي'),
        value: v ? _reviewsText : '',
        onTap: () => _go(const MyReviewsScreen()),
      ),
      AcRow(
        icon: 'ask',
        label: tr('أسئلتي'),
        value: v ? _questionsText : '',
        onTap: () => _go(const MyQuestionsScreen()),
      ),
      track,
    ];
  }

  List<Widget> _rest(Customer? c) {
    final p = AppPrefs.instance;
    final leaving = context.watch<Auth>().loggingOut;
    final modes = {ThemeMode.system: tr('حسب إعدادات الجوال'), ThemeMode.light: tr('فاتح'), ThemeMode.dark: tr('داكن')};
    return [
      acSec(tr('المظهر واللغة')),
      AcBox(
        children: [
          AcRow(
            icon: 'moon',
            label: tr('الوضع الليلي'),
            value: modes[p.themeMode]!,
            onTap: () async {
              final v = await acChoose(context, tr('الوضع الليلي'), p.themeMode, modes);
              if (v != null && v != p.themeMode) await p.setTheme(v);
            },
          ),
          AcRow(
            icon: 'globe',
            label: tr('اللغة'),
            value: p.isEnglish ? 'English' : tr('العربية'),
            onTap: () async {
              final v = await acChoose(context, tr('اللغة'), p.lang, {'ar': 'العربية', 'en': 'English'});
              if (v == null || v == p.lang) return;
              await p.setLang(v);
              await _readBio(); // «بصمة الوجه» باللغة الجديدة
            },
          ),
        ],
      ),
      const _AcSupport(),
      if (c != null) ...[
        const SizedBox(height: 14),
        AcBox(
          children: [
            AcRow(
              icon: 'out',
              label: tr('تسجيل الخروج'),
              danger: true,
              onTap: leaving ? null : _logout,
              trailing: leaving
                  ? SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.2, color: Ac.bad))
                  : null,
            ),
          ],
        ),
      ],
      const SizedBox(height: 16),
      txm(
        tr('{0} · الإصدار {1}', [L.en ? 'King Future' : AppConfig.appName, Push.version]),
        size: 13,
        a: TextAlign.center,
      ),
    ];
  }

  Future<void> _logout() async {
    final auth = context.read<Auth>();
    if (!await acConfirm(context, tr('تريد تسجيل الخروج من حسابك؟'), tr('تسجيل الخروج'))) return;
    if (auth.loggingOut) return;
    await auth.logout();
    if (mounted) toast(context, tr('تم تسجيل الخروج'));
  }

  /// قبل وصول الطلبات أو إذا ما فيه طلبات
  Widget _noOrders() {
    final Widget body;
    if (_data.ordersFailed) {
      body = Column(
        children: [
          tx(tr('تعذّر تحميل طلباتك'), w: w6),
          const SizedBox(height: 12),
          AcButton(tr('إعادة المحاولة'), kind: AcKind.alt, run: () => _load(force: true)),
        ],
      );
    } else if (_data.orders == null) {
      body = const SizedBox(
        height: 120,
        child: Center(child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.4))),
      );
    } else {
      body = Column(
        children: [
          tx(tr('لا توجد طلبات في حسابك بعد.'), w: w6, a: TextAlign.center),
          const SizedBox(height: 12),
          AcButton(tr('تسوق الآن'), onTap: () => openHomeTab(context)),
        ],
      );
    }
    return acPad(AcSurface(line: Ac.d != 6, padding: const EdgeInsets.all(14), child: body));
  }

  // ===== 1: الطلب أولاً =====

  List<Widget> _first(Customer c) {
    final orders = _data.orders ?? const [];
    return [
      _who(c),
      if (orders.isEmpty) _noOrders() else _live(AcOrder(orders.first)),
      const SizedBox(height: 12),
      acPad(
        Row(
          children: [
            for (final (i, x) in _four.skip(1).indexed) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(child: _square(x)),
            ],
          ],
        ),
      ),
    ];
  }

  Widget _live(AcOrder o) {
    final others = o.lines.length - 1;
    final name = o.lines.isEmpty ? '' : toS(o.lines.first['name']);
    return acPad(
      AcSurface(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AcEnds(o.dot(), txm(orderNo(o.number), lines: 1)),
            const SizedBox(height: 11),
            Row(
              children: [
                if (o.images.isNotEmpty) ...[AcPic(o.images.first), const SizedBox(width: 12)],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (name.isNotEmpty) tx(name, w: w6, lines: 2),
                      txm(
                        [
                          if (others == 1)
                            tr('ومعه منتج ثاني')
                          else if (others > 1)
                            tr('ومعه {0} منتجات ثانية', [others])
                          else if (name.isEmpty && o.count > 0)
                            productsCount(o.count),
                          kwd(o.total),
                        ].join(' · '),
                      ),
                      AcPay(o),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 13),
            if (o.off) txm(acFull(o.created)) else AcSteps(o.step, pickup: o.pickup),
            const SizedBox(height: 14),
            AcTwo(
              AcButton(tr('تفاصيل الطلب'), run: () => _order(o.number)),
              AcButton(tr('كل طلباتي'), kind: AcKind.alt, onTap: () => _go(const AccountOrdersScreen())),
            ),
          ],
        ),
      ),
    );
  }

  // ===== 2: رأس أصفر =====

  Widget _sunHeader(Customer? c, EdgeInsets pad, double top) {
    final side = EdgeInsets.only(left: pad.left, right: pad.right);
    // الأصفر يمتد فوق أيضاً، فلا يبان فراغ عند سحب الصفحة لتحت
    Widget yellow(Widget child, double under) => Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          top: -900,
          left: 0,
          right: 0,
          bottom: under,
          child: ColoredBox(color: Ac.sun),
        ),
        child,
      ],
    );
    if (c == null) {
      return _SizeSpy(
        onSize: (s) => _sunEnd = s.height - top,
        child: yellow(
          Padding(
            padding: side + EdgeInsets.only(top: top),
            child: _guest(sun: true),
          ),
          0,
        ),
      );
    }
    return _SizeSpy(
      onSize: (s) => _sunEnd = s.height - 46 - top,
      child: yellow(
        Padding(
          padding: side + EdgeInsets.only(top: top),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
                child: Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        button: true,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => _go(const ProfileScreen()),
                          child: Row(
                            children: [
                              AcAvatar(c.name, size: 52, color: Colors.white),
                              const SizedBox(width: 13),
                              Expanded(
                                child: _nameMail(
                                  c,
                                  21,
                                  name: tr('أهلاً، {0}', [c.firstName]),
                                  color: Ac.ink,
                                  sub: Ac.onYellowSub,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const AcBell(onSun: true),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: AcSurface(
                  radius: 20,
                  padding: const EdgeInsets.all(6),
                  child: Row(
                    children: [
                      for (final x in _four)
                        Expanded(
                          child: Semantics(
                            button: true,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () => _go(x.$3),
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(2, 13, 2, 11),
                                child: Column(
                                  children: [
                                    AcIcon(x.$1, size: 25),
                                    const SizedBox(height: 6),
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: tx(x.$2, size: 14.5, w: w5),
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
            ],
          ),
        ),
        46,
      ),
    );
  }

  // ===== 3: قائمة نظيفة =====

  String get _ordersText {
    final list = _data.orders ?? const [];
    final shipped = list.map(AcOrder.new).where((o) => o.status == 'shipped');
    if (shipped.any((o) => !o.pickup)) return tr('طلب في الطريق');
    if (shipped.isNotEmpty) return tr('جاهز للاستلام');
    if (list.any((o) => toS(o['status']) == 'processing')) return tr('طلب قيد التجهيز');
    return list.isEmpty ? '' : _ordersCount(list.length);
  }

  String _ordersCount(int n) => acCount(n, 'طلب واحد', 'طلبان', '{0} طلبات', '{0} طلب');

  String get _homeAddress {
    final a = (_data.addresses ?? const []).where((a) => a['is_default'] == true).firstOrNull;
    if (a == null) return '';
    return toS(a['label']).isEmpty ? toS(a['area']) : toS(a['label']);
  }

  List<Widget> _clean(Customer c) {
    final values = [
      _ordersText,
      _homeAddress,
      '',
      _bio.isEmpty ? '' : tr('{0} مفعّلة', [_bio]),
    ];
    return [
      acPad(
        top: 10,
        bottom: 18,
        Row(
          children: [
            Expanded(child: _nameMail(c, 28)),
            const SizedBox(width: 8),
            const AcBell(),
          ],
        ),
      ),
      AcBox(
        children: [
          for (final (i, x) in _four.indexed) AcRow(icon: x.$1, label: x.$2, value: values[i], onTap: () => _go(x.$3)),
        ],
      ),
    ];
  }

  // ===== 4: كل شي بصفحة =====

  Widget _tabs(EdgeInsets pad) => Padding(
    padding: EdgeInsets.only(left: pad.left + 14, right: pad.right + 14, bottom: 14),
    child: AcTabs(labels: [for (final x in _four) x.$2], index: _tab, onTap: _pickTab),
  );

  void _pickTab(int i) {
    if (i == _tab) return;
    hideKeyboard();
    setState(() => _tab = i);
    // إذا كانت التبويبات ملتصقة فوق: المحتوى الجديد يبدأ من أوله
    final pinned = _whoHeight;
    if (_scroll.hasClients && _scroll.offset > pinned) _scroll.jumpTo(pinned);
  }

  /// ارتفاع الاسم فوق التبويبات
  double _whoHeight = 0;

  List<Widget> _tabBody() {
    final orders = _data.orders ?? const [];
    final c = widget.customer;
    return switch (_tab) {
      1 => const [AddressesScreen(key: ValueKey('t1'), embedded: true)],
      2 => [
        // المفتاح من البيانات: إذا تغيّرت من مكان ثاني يبدأ النموذج من الجديدة
        ProfileScreen(key: ValueKey('t2|${c?.name}|${c?.phone}|${c?.phoneCountry}'), embedded: true),
      ],
      3 => const [SecurityScreen(key: ValueKey('t3'), embedded: true)],
      _ => [
        if (orders.isEmpty) _noOrders(),
        for (final o in orders.take(2).map(AcOrder.new))
          AcOrderCard(key: ValueKey(o.number), order: o, open: () => _order(o.number)),
        if (orders.length > 2)
          acPad(
            AcButton(
              tr('كل الطلبات ({0})', [orders.length]),
              kind: AcKind.alt,
              onTap: () => _go(const AccountOrdersScreen()),
            ),
          ),
      ],
    };
  }

  // ===== 5: خط الزمن =====

  List<Widget> _time(Customer c) {
    final now = DateTime.now();
    final events = _events().take(12).toList();
    final days = <String, List<_Event>>{};
    for (final e in events) {
      final day = inboxDay(e.at, now);
      final name = day != 'أقدم' ? day : (e.at.year == now.year && e.at.month == now.month ? 'هذا الشهر' : 'أقدم');
      (days[name] ??= []).add(e);
    }
    final total = _data.orders?.length ?? 0;
    return [
      _who(c),
      SizedBox(
        height: 48,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          itemCount: _all.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (_, i) => AcSurface(
            radius: 22,
            onTap: () => _go(_all[i].$3),
            padding: const EdgeInsets.symmetric(horizontal: 15),
            child: Row(
              children: [
                AcIcon(_all[i].$1, size: 20),
                const SizedBox(width: 7),
                MediaQuery.withClampedTextScaling(maxScaleFactor: 1.3, child: tx(_all[i].$2, w: w5, h: 1.3)),
              ],
            ),
          ),
        ),
      ),
      if (events.isEmpty || _data.orders == null) Padding(padding: const EdgeInsets.only(top: 14), child: _noOrders()),
      for (final MapEntry(key: day, value: list) in days.entries) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 16, 14, 10),
          child: tx(tr(day), size: 18, w: w7),
        ),
        for (final (i, e) in list.indexed)
          acPad(
            _EventRow(
              e,
              last: i == list.length - 1,
              time: day == 'اليوم' || day == 'أمس'
                  ? acClock(e.at)
                  : tr('{0}، {1}', [e.at.year == now.year ? acDay(e.at) : acDayYear(e.at), acClock(e.at)]),
            ),
          ),
      ],
      if (total > 0)
        acPad(
          AcButton(tr('كل طلباتي ({0})', [total]), kind: AcKind.alt, onTap: () => _go(const AccountOrdersScreen())),
        ),
    ];
  }

  /// كل ما صار في الحساب، الأحدث أولاً: الطلبات ومراحلها، الأجوبة، التقييمات
  List<_Event> _events() {
    final out = <_Event>[];
    for (final o in (_data.orders ?? const []).map(AcOrder.new)) {
      final name = o.lines.isEmpty ? orderNo(o.number) : toS(o.lines.first['name']);
      Future<void> open() => _order(o.number);
      if (acTime(o.created) case final at?) {
        out.add(
          _Event(
            at,
            Ac.yellow,
            tr('طلبت {0}', [name]),
            [orderNo(o.number), kwd(o.total)].join(' · '),
            open: open,
            extra: o.step == 0 && o.images.length > 1
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AcPay(o),
                      Padding(padding: const EdgeInsets.only(top: 9), child: AcPics(o.images)),
                    ],
                  )
                : AcPay(o),
          ),
        );
      }
      for (final (i, h) in o.history.indexed) {
        final st = toS(h['status']);
        final at = acTime(toS(h['at']));
        // «جاري التجهيز» تظهر إذا كانت الحالة الحالية فقط
        if (at == null || st == 'new' || (st == 'processing' && i < o.history.length - 1)) continue;
        final failed = st == 'on_hold' && o.payFailed;
        out.add(
          _Event(
            at,
            st == 'completed' ? Ac.ok : (st == 'shipped' || st == 'processing' ? Ac.yellow : null),
            switch (st) {
              'shipped' => o.pickup ? tr('جاهز للاستلام') : tr('طلبك تم شحنه'),
              'completed' => tr('وصلك {0}', [name]),
              'processing' => tr('طلبك جاري تجهيزه'),
              _ => failed ? tr('الدفع ما اكتمل') : tr('حالة طلبك: {0}', [tr(toS(h['status_ar']))]),
            },
            [
              orderNo(o.number),
              if (st == 'shipped' && o.tracking.isNotEmpty) tr('رقم التتبع {0}', [ltr(o.tracking)]),
              if (failed) tr(toS(h['status_ar'])),
            ].join(' · '),
            open: open,
            extra: st == 'shipped' && o.step == 2 && o.images.isNotEmpty
                ? Padding(padding: const EdgeInsets.only(top: 9), child: AcPics(o.images))
                : null,
          ),
        );
      }
    }
    for (final q in _data.questions ?? const <Map<String, dynamic>>[]) {
      if (toS(q['answer']).isEmpty) continue;
      if (acTime(toS(q['answered_at'])) case final at?) {
        out.add(
          _Event(
            at,
            null,
            tr('المتجر جاوب على سؤالك'),
            toS(q['question']),
            open: () async => unawaited(_go(const MyQuestionsScreen())),
          ),
        );
      }
    }
    for (final r in _data.reviews ?? const <Map<String, dynamic>>[]) {
      if (acTime(toS(r['created_at'])) case final at?) {
        out.add(
          _Event(
            at,
            null,
            tr('قيّمت {0}', [acName(toMap(r['product']))]),
            reviewStatus(toS(r['status'])),
            open: () async => unawaited(_go(const MyReviewsScreen())),
          ),
        );
      }
    }
    return out..sort((a, b) => b.at.compareTo(a.at));
  }

  // ===== 6: فاتورة =====

  /// على الآيباد فاتورتان كاملتان بعرض العمود، والباقي يمتد لطرف الشاشة (بدون خط قص عند طرف العمود)
  List<Widget> _receipts(Customer c, EdgeInsets pad) {
    final orders = (_data.orders ?? const []).take(4).map(AcOrder.new).toList();
    final width = MediaQuery.sizeOf(context).width - pad.left - pad.right;
    final paper = orders.length < 2
        ? width - 28
        : (width >= 640 ? (width - 40) / 2 : (width * .86 - 4).clamp(0.0, 380.0));
    final subs = [
      _data.orders == null ? '' : _ordersCount0(_data.orders!.length),
      switch (_data.addresses?.length) {
        null => '',
        0 => tr('أضف عنوانك'),
        final n => acCount(n, 'عنوان محفوظ', 'عنوانان محفوظان', '{0} عناوين محفوظة', '{0} عنوان محفوظ'),
      },
      tr('الاسم والجوال'),
      _bio.isEmpty ? tr('كلمة المرور') : tr('بصمة وكلمة مرور'),
      _favorites == 0 ? tr('ما حفظت شيء بعد') : productsCount(_favorites),
      _reviewsText.isEmpty ? tr('رأيك في مشترياتك') : _reviewsText,
      _questionsText.isEmpty ? tr('اسأل المتجر') : _questionsText,
      tr('برقم الطلب'),
    ];
    final cols = width >= 640 ? 4 : 2;
    return [
      _part(pad, [
        acPad(
          top: 8,
          bottom: 12,
          Row(
            children: [
              Expanded(child: _nameMail(c, 21)),
              const SizedBox(width: 8),
              const AcBell(),
            ],
          ),
        ),
        if (orders.isEmpty) _noOrders(),
      ]),
      if (orders.isNotEmpty)
        SliverToBoxAdapter(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: CardSnapPhysics(itemExtent: paper + 12),
            padding: EdgeInsets.only(left: pad.left + 14, right: pad.right + 14),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, o) in orders.indexed)
                    Padding(
                      padding: EdgeInsetsDirectional.only(end: i == orders.length - 1 ? 0 : 12),
                      child: SizedBox(width: paper, child: _receipt(o)),
                    ),
                ],
              ),
            ),
          ),
        ),
      _part(pad, [
        const SizedBox(height: 16),
        acPad(
          AcSurface(
            radius: 14,
            line: false,
            child: Column(
              children: [
                for (var r = 0; r < 8 ~/ cols; r++) ...[
                  if (r > 0) const AcDash(),
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = r * cols; i < r * cols + cols; i++) ...[
                          if (i > r * cols) VerticalDivider(width: 1, thickness: 1, color: Ac.line),
                          Expanded(
                            child: Semantics(
                              button: true,
                              child: InkWell(
                                onTap: () => _go(_all[i].$3),
                                child: Container(
                                  constraints: const BoxConstraints(minHeight: 62),
                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                                  alignment: AlignmentDirectional.centerStart,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      tx(_all[i].$2, w: w6),
                                      if (subs[i].isNotEmpty) txm(subs[i], size: 13.5),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ]),
    ];
  }

  String _ordersCount0(int n) => n == 0 ? tr('ما فيه طلبات') : _ordersCount(n);

  Widget _receipt(AcOrder o) => AcPaper(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AcEnds(tx(orderNo(o.number), w: w6, lines: 1), o.stamp()),
        txm(acFull(o.created)),
        const AcDash(gap: 12),
        for (final l in o.lines.take(3))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      tx(toS(l['name']), w: w6, lines: 2),
                      txm(
                        [if (toS(l['variant']).isNotEmpty) toS(l['variant']), '× ${toI(l['qty'])}'].join(' '),
                        size: 13.5,
                        lines: 1,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                tx(kwd(toD(l['total']))),
              ],
            ),
          ),
        if (o.lines.length > 3) txm(tr('ومعه {0} منتجات ثانية', [o.lines.length - 3]), size: 13.5),
        if (o.lines.isEmpty && o.count > 0) tx(productsCount(o.count)),
        const Spacer(),
        const AcDash(gap: 12),
        AcKvs(tight: true, [
          if (o.payment.isNotEmpty) AcKv(o.payment, o.paid, bad: o.payFailed),
          AcKv(tr('الإجمالي'), kwd(o.total), total: true),
        ]),
        const SizedBox(height: 12),
        AcButton(tr('التفاصيل كاملة'), run: () => _order(o.number)),
      ],
    ),
  );
}

/// زر أبيض فوق الأصفر
class _WhiteButton extends StatelessWidget {
  const _WhiteButton(this.label, this.onTap);
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TextButton(
    style: TextButton.styleFrom(
      backgroundColor: Colors.white,
      foregroundColor: Ac.ink,
      minimumSize: const Size.fromHeight(46),
      shape: const StadiumBorder(),
    ),
    onPressed: onTap,
    child: tx(label, w: w6, c: Ac.ink, h: 1.3),
  );
}

class _Event {
  const _Event(this.at, this.color, this.title, this.text, {required this.open, this.extra});
  final DateTime at;

  /// لون النقطة: أصفر للطلب، أخضر وصل، وبدون لون لغيرها
  final Color? color;
  final String title, text;
  final Future<void> Function() open;
  final Widget? extra;
}

class _EventRow extends StatefulWidget {
  const _EventRow(this.e, {required this.last, required this.time});
  final _Event e;
  final bool last;
  final String time;

  @override
  State<_EventRow> createState() => _EventRowState();
}

class _EventRowState extends State<_EventRow> {
  bool _busy = false;

  Future<void> _open() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.e.open();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: AcStep(
      big: true,
      last: widget.last,
      bottom: 20,
      fill: widget.e.color,
      onTap: _open,
      child: Opacity(
        opacity: _busy ? .45 : 1,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            txm(widget.time, size: 13.5),
            tx(widget.e.title, size: 16, w: w6),
            if (widget.e.text.isNotEmpty) txm(widget.e.text),
            ?widget.e.extra,
          ],
        ),
      ),
    ),
  );
}

/// تبويبات الشكل 4 تلتصق فوق عند النزول
class _StickyTabs extends SliverPersistentHeaderDelegate {
  const _StickyTabs(this.child, this.bg, this.tab);
  final Widget child;
  final Color bg;
  final int tab;

  @override
  double get minExtent => AcTabs.height + 14;
  @override
  double get maxExtent => AcTabs.height + 14;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => SizedBox.expand(
    child: ColoredBox(color: bg, child: child),
  );

  @override
  bool shouldRebuild(_StickyTabs old) => true;
}

/// يخبر بحجم ما بداخله بعد الرسم
class _SizeSpy extends SingleChildRenderObjectWidget {
  const _SizeSpy({required this.onSize, required super.child});
  final ValueChanged<Size> onSize;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderSpy(onSize);
  @override
  void updateRenderObject(BuildContext context, _RenderSpy r) => r.onSize = onSize;
}

class _RenderSpy extends RenderProxyBox {
  _RenderSpy(this.onSize);
  ValueChanged<Size> onSize;

  @override
  void performLayout() {
    super.performLayout();
    onSize(size);
  }
}

/// التواصل والصفحات بشكل «حسابي»: نفس بيانات _Support
class _AcSupport extends StatelessWidget {
  const _AcSupport();

  static const _icons = {'whatsapp': 'chat', 'instagram': 'cam', 'snapchat': 'cam', 'tiktok': 'note'};

  @override
  Widget build(BuildContext context) => SiteInfo(
    builder: (context, s) {
      final x = _SiteLinks(s);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (x.phone.isNotEmpty || x.email.isNotEmpty || x.social.isNotEmpty) ...[
            acSec(tr('تواصل معنا')),
            AcBox(
              children: [
                if (x.phone.isNotEmpty)
                  AcRow(
                    icon: 'tel',
                    label: tr('اتصل بنا'),
                    value: ltr(x.phone),
                    onTap: () => openExternal('tel:${x.phone}'),
                  ),
                for (final l in x.social)
                  AcRow(
                    icon: _icons[toS(l['type'])] ?? 'globe',
                    label: toS(l['label']),
                    onTap: () => openExternal(toS(l['url'])),
                  ),
                if (x.email.isNotEmpty)
                  AcRow(icon: 'mail', label: tr('البريد الإلكتروني'), onTap: () => openExternal('mailto:${x.email}')),
              ],
            ),
          ],
          if (x.pages.isNotEmpty) ...[
            acSec(tr('معلومات')),
            AcBox(
              children: [
                for (final p in x.pages)
                  AcRow(
                    icon: 'doc',
                    label: toS(p['label']),
                    onTap: () => openInfoPage(context, toS(p['url']), title: toS(p['label'])),
                  ),
              ],
            ),
          ],
        ],
      );
    },
  );
}

/// «طلباتي» بالشكل المختار
class _AcOrders extends StatefulWidget {
  const _AcOrders();

  @override
  State<_AcOrders> createState() => _AcOrdersState();
}

class _AcOrdersState extends State<_AcOrders> {
  final _data = AccountData.instance;

  int? _who;

  /// الصفحة قد تنفتح من إشعار قبل ما يخلص فحص الدخول: التحميل يبدأ لما يُعرف العميل
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final id = context.watch<Auth>().customer?.id;
    if (id == null || id == _who) return;
    _who = id;
    _load();
  }

  Future<void> _load({bool force = false}) async {
    final c = context.read<Auth>().customer;
    if (c != null) await _data.loadOrders(c.id, force: force);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<Auth>();
    return ListenableBuilder(
      listenable: _data,
      builder: (context, _) {
        final list = _data.orders ?? const [];
        return AcPage(
          title: Text(tr('طلباتي')),
          onRefresh: () => _load(force: true),
          count: list.isEmpty ? 1 : list.length,
          item: (context, i) {
            if (auth.ready && auth.customer == null) {
              return AcEmpty(
                icon: 'box',
                title: tr('سجّل دخولك وتابع طلباتك واحفظ عناوينك.'),
                action: tr('تسجيل الدخول'),
                onAction: () async {
                  await openAuth(context);
                  if (mounted) await _load();
                },
              );
            }
            if (_data.orders == null) {
              return AcLoad(
                error: _data.ordersFailed ? tr('تعذّر تحميل طلباتك') : null,
                onRetry: () => _load(force: true),
              );
            }
            if (list.isEmpty) {
              return AcEmpty(
                icon: 'box',
                title: tr('لا توجد طلبات في حسابك بعد.'),
                action: tr('تسوق الآن'),
                onAction: () {
                  Navigator.of(context).popUntil((r) => r.isFirst);
                  openHomeTab(context);
                },
              );
            }
            final o = AcOrder(list[i]);
            return AcOrderCard(
              key: ValueKey(o.number),
              order: o,
              open: () async => unawaited(openAccountOrder(context, o.number)),
              last: i == list.length - 1,
            );
          },
        );
      },
    );
  }
}
