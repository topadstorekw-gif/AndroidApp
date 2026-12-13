# ملاحظات مشروع تطبيق توباد (للمحادثات الجديدة)

تطبيق متجر توباد لأندرويد وآيفون، مبني بـ **Flutter** (كود واحد للنظامين). يتصل بالمتجر **https://topadstore.com**
(الرابط في `lib/core/config.dart`) ويستخدم نفس الـ API الذي يستخدمه الموقع (مستودع المتجر: `topadstorekw-gif/matjari`).

## ملخص حالة المشروع (12 ديسمبر 2026) — اقرأه أولاً
- **المستودعان:** المتجر `topadstorekw-gif/matjari` (خاص: Laravel + PHP 8.3 + MySQL، الواجهة HTML/JS في public/، لوحة التحكم dashboard)
  والتطبيق `topadstorekw-gif/AndroidApp` (**عام**: Flutter لأندرويد وآيفون، نفس API المتجر). المالك لا يبرمج ويطلب بالعربي.
- **آخر إصدار للتطبيق: 0.11.10+23** (إصلاح لون كتابة الحقول بالليلي). 0.11.9+22 (إرجاع صفحة الأقسام القديمة وخلفية العلامات البيضاء). 0.11.8+21 (صفحة «حسابي» الملوّنة). 0.11.7+20 (صفحة الأقسام، شريط الشراء العائم، «عرض الكل» الأبيض). 0.11.6+19 (حذف «شاهدتها مؤخراً» ودوائر الأقسام، مربع الصورة أبيض). 0.11.5+18 بطاقة المنتج B وزر «عرض الكل» البرتقالي. 0.11.4+17 خط SF على الآيفون. 0.11.3+16 تجميل الرئيسية والبطاقات. قبله 0.11.2+15 (commit a6362c6). IPA 0.11 و0.11.1 بُنيا؛ IPA 0.11.2 بُني (run 48966508513).
  **APK أندرويد لم يُبنَ منذ 0.10** — أول بناء يؤكد Firebase والمكتبات الجديدة (local_auth، image_picker، quick_actions…).
- **ما تم:** أساسيات المتجر والتطبيق حتى 0.10 (9 ميزات)، ثم 0.11 (16 ميزة: تنبيه نزول السعر، فلتر متقدم، وضع ليلي، إنجليزي، اختصارات الأيقونة،
  أسئلة المنتج، الاستلام من المحل، نافذة إعلانية، تحديث إجباري/صيانة، إحصاءات التطبيق، شاشة لا يوجد إنترنت، إلغاء الطلب، الإرجاع، الحجز المسبق،
  الحد الأدنى للطلب، مراقبة الموقع)، ثم 0.11.1 (شريط أمازون والتخفيضات بالوسط، العلامات تحت الأقسام، نسبة صورة المنتج، حركة زر السلة)،
  ثم 0.11.2 (خط Cairo، الشعار يملأ مربعه، زر إضافة أصفر أمازون 44).
- **المتجر:** آخر دفعة 92c394b (migration 2026_12_25_000001_questions_returns_preorder، اختبارات 80/80 ناجحة).
  **على المالك رفع التحديث والضغط «تحديث الآن»** وإلا لا تعمل الأسئلة/الإرجاع/الحجز المسبق.
- **قواعد العمل:** الرد بالعربي ببساطة؛ لا APK/IPA إلا بطلب صريح (commit + push فقط)؛ مع كل تحديث مدخل في أول `resources/changelog.json`
  (type app, version, built:false, ask, commit) ورفع الإصدار في `pubspec.yaml` و`Push.version` وذكره في الـ commit؛ `flutter analyze` نظيف ثم
  `dart format -l 120 lib`؛ أي نص جديد داخل `tr()` مع ترجمته في `i18n_en.dart`؛ لا `const` مع `AppColors` ولا `Colors.white` كخلفية
  (`card/soft/border`، و`onAccent` فوق الأصفر)؛ **المالك يريد صور شاشة للميزات الجديدة**؛ لا تطلب أسراراً في المحادثة.
- **قرارات:** الترجمة بمفتاح عربي؛ رسائل الخادم عربية (يُرسل Accept-Language)؛ المحافظات تُرسل بالعربي؛ تغيير الوضع/اللغة يعيد بناء كل الشاشات؛
  صور المنتجات على خلفية بيضاء حتى في الليلي؛ زر السلة بدون أرقام وبدون أخضر؛ AppGate يعيد الفحص كل 5 دقائق عند الرجوع.
- **معلّق / لم يُطلب بعد:** بناء APK؛ رؤوس `X-App-Version`/`X-Device-Model`/`X-OS-Version` مع POST /api/orders (قسم «مصدر الطلب» أدناه)؛
  ntfy (secret NTFY_TOPIC)؛ تجربة الإشعارات على جهاز؛ حساب Apple Developer ومتطلبات App Store؛ مقترحات 200–266
  (المنصوح بها: 200، 204، 207، 208، 218، 222، 225، 227، 230، 244، 247، 249، 254، 255، 259، 262)؛ في الموقع: وضع ليلي، إنجليزي، نافذة إعلانية، بريد نزول السعر.
- **أدوات:** البناء `gh api -X POST repos/topadstorekw-gif/AndroidApp/actions/workflows/build-ipa.yml/dispatches -f ref=main` (أو build-apk.yml)
  ثم المتابعة وإعطاء المالك رابط صفحة التشغيل (Artifacts: topad-ipa / topad-apk، الآيفون يُثبَّت بـ Sideloadly). الرفع: `git -c push.negotiate=true push -q origin main`.
  اختبارات المتجر: `mariadbd --user=mysql &` ثم `DB_CONNECTION=mysql DB_HOST=127.0.0.1 DB_DATABASE=mj_test DB_USERNAME=mj DB_PASSWORD=mj php vendor/bin/phpunit`.

## طريقة العمل مع صاحب المشروع
- لا يبرمج: الرد بالعربي، بشرح بسيط وخطوات واضحة.
- **لا تبنِ APK ولا IPA إلا إذا طلب ذلك صراحة** («ارسل نسخة الآيفون» / «ابنِ التطبيقات»). التعديلات: commit + push فقط.
- **مع كل تحديث للتطبيق أضف مدخلاً في سجل التحديثات بلوحة تحكم المتجر**: ملف `resources/changelog.json` في مستودع المتجر (type: app, version, built:false, ask)،
  وعند بناء النسخة غيّر built إلى true. المالك يرى السجل في لوحة التحكم ← «سجل التحديثات» ويطلب النسخة منه.
- رقّم الإصدار في `pubspec.yaml` مع كل تحديث (مثل 0.8.0+10) واذكره في رسالة الـ commit.
- بعد كل ميزة: `flutter analyze` بدون أخطاء ثم commit + push على `main`.
- عند طلب نسخة: شغّل الـ workflow يدوياً عبر `gh api -X POST repos/topadstorekw-gif/AndroidApp/actions/workflows/<file>/dispatches -f ref=main`
  وتابع حتى ينتهي، ثم أعطه رابط صفحة التشغيل (الملف في Artifacts). الشبكة في الجلسة لا تسمح بتنزيل الـ Artifact نفسه.

## البناء (GitHub Actions، يدوي فقط)
- `build-apk.yml` ← ملف `topad-apk` (أندرويد، arm64).
- `build-ipa.yml` ← ملف `topad-ipa` غير موقّع، على `macos-15-intel` (أجهزة arm64 كانت مزدحمة وتُلغى). يثبّته على جواله بـ **Sideloadly**
  بحساب Apple ID مجاني (يعمل 7 أيام). لا يوجد حساب Apple Developer بعد.
- المستودع صار **عاماً** (ديسمبر 2026): دقائق Actions مجانية. البناء يبقى يدوياً.
- Firebase (firebase-ios-sdk 13) يحتاج **Xcode 26**: الـ workflow يختار أحدث Xcode مثبّت (خطوة Select newest Xcode). أجهزة macos-15 (arm64) كثيراً «not acquired» — macos-15-intel يعمل.
- **إرسال ملف IPA للمالك داخل المحادثة:** تنزيل الـ Artifact نفسه محجوب في الجلسة (خادم blob.core.windows.net). الحل: `publish-ipa.yml`
  ينقله إلى **إصدار مسودة** (Draft Release، لا يظهر للعامة): `gh api -X POST repos/topadstorekw-gif/AndroidApp/actions/workflows/publish-ipa.yml/dispatches
  -f ref=main -f 'inputs[run_id]=<رقم تشغيل build-ipa>' -f 'inputs[tag]=ipa-<الإصدار>'`، ثم
  `gh api -H "Accept: application/octet-stream" repos/topadstorekw-gif/AndroidApp/releases/assets/<asset_id> > ipa/topad-<الإصدار>.ipa`
  (مجلد `ipa/` مستثنى من git عبر .git/info/exclude — لا ترفع ملفات IPA) ثم أرسله للمالك كملف. أول مرة: 0.11.6 (13 ديسمبر).
- **أول IPA ناجح: الإصدار 0.10 (11 ديسمبر 2026، run 48883078167)**. APK 0.10 لم يُبنَ بعد.

## المعرّفات
- أندرويد: `applicationId = com.topadstore.app` (الـ namespace/الكود Kotlin: `com.topadstore.topad`).
- آيفون: Bundle ID `com.topadstore.topad`، أقل إصدار iOS 15.

## ما تم (حتى الإصدار 0.10)
- الرئيسية، الأقسام، العلامات، العروض، البحث، صفحة المنتج، السلة، إتمام الطلب، حساب العميل (دخول/تسجيل/عناوين/طلبات/حذف الحساب).
- نافذة «تمت الإضافة للسلة» (`widgets/cart_popup.dart`) — أُصلح تكرارها على الآيفون (المفتاح يُنشأ مرة واحدة خارج builder).
- زر السلة في بطاقة المنتج: إشعار الإضافة فقط بدون رقم/لون أخضر (طلب المالك).
- التقييمات مثل الموقع (`widgets/reviews.dart`): نجوم بجانب الاسم، ملخص وتوزيع، ترتيب، عرض المزيد، كتابة/تعديل/حذف للمشتري،
  «قيّم المنتج» في تفاصيل الطلب المكتمل.
- حقول الإدخال بتصميم المتجر (`widgets/forms.dart`): العنوان فوق الحقل، ارتفاع 48، حدود #C4C8C8 بزوايا 10 وظل، تركيز برتقالي #E77600 بهالة،
  خطأ #CC0C39. رقم الجوال: زر الدولة (علم إيموجي + الرمز) داخل الحقل على اليسار وقائمة الدول بأعلامها.
- الإشعارات (Firebase) — `lib/core/push.dart` و `widgets/push_banner.dart`:
  إعدادات Firebase تأتي من المتجر (`GET /api/app/config`) وليست ملفات داخل التطبيق؛ تسجيل الجهاز `POST /api/app/devices`
  (ويُعاد عند الدخول/الخروج)؛ الضغط على الإشعار يفتح الرابط عبر `openLink` (/p /c /b /deals /account/orders)؛
  أندرويد: قناة `topad_default` في `MainActivity.kt`، أيقونة `ic_stat_topad`، شريط داخل التطبيق إذا كان مفتوحاً.
  يُستخدم `getToken`/`onTokenRefresh` (رمز FCM الكلاسيكي الذي تقبله واجهة HTTP v1) مع ignore للتحذير.

- **الإصدار 0.9 (ديسمبر 2026) — نقل تحديثات المتجر للتطبيق:**
  - سلايدر الرئيسية `widgets/home_slider.dart` (`HomeSlider` من `/api/home` → slider): بعرض الشاشة، صورة حسب العرض
    (جوال 2:1 / تابلت / كمبيوتر)، `fit` = صورة احتياطية تُعرض كاملة، تشغيل تلقائي يتوقف عند اللمس، نقاط، الحركات slide/fade/zoom/parallax/cards،
    الضغط يفتح الرابط عبر `openLink`. و`CategoryCardsRow`: بلوكات بطاقات الأقسام المتتالية تُدمج (عمودان على الجوال، 3 تابلت، 4 كبيرة؛ كل بطاقة 2×2).
  - `openLink` صار يفتح روابط المواقع الأخرى في المتصفح كما هي (قبلها كان رابط مثل instagram.com/p/… يُفهم كمنتج)، ويدعم /track و /order?n&k.
  - إعدادات المتجر `core/store_settings.dart` (`StoreSettings.get()` كاش دقيقة لـ settings/public) + `DeliveryNoticeData`.
  - تنبيه خارج أوقات التوصيل (`DeliveryNotice` في `widgets/discount_widgets.dart`) أعلى السلة والدفع: من `settings/public.delivery_notice`
    {enabled, active, flip_in, message, countries, show_cart, show_checkout} (أُضيف في المتجر لأجل التطبيق). يتبدل تلقائياً عند flip_in ويعيد التحميل.
    الدولة: في السلة من آخر عنوان محفوظ (افتراضي KW)، وفي الدفع الدولة المختارة.
  - الكوبونات والعروض `core/discount.dart` (`DiscountState` ← POST cart/discount) + `CouponBox`/`OfferLine`: الكود محفوظ في `Cart.coupon`،
    خانة الكود تختفي إذا coupons_enabled=false (ويُزال الكود المحفوظ)، الدفع يرسل `coupon` فقط إذا قبله الخادم، والإجمالي بعد الخصم
    (والتوصيل 0 عند free_shipping)، وخطأ الطلب code=coupon يزيل الكود. الجوال/البريد يُرسلان للخصم عند اكتمالهما فقط.
  - الطلبات `widgets/order_extras.dart`: `ShipmentBox` (مندوب المتجر أو الشركة + رقم التتبع مع نسخ + زر «تتبع الشحنة»)،
    `InvoicePdfButton` (يحمّل `orders/invoice.pdf` بجلسة التطبيق عبر `Api.download` ثم نافذة المشاركة/الحفظ بـ share_plus)،
    `fetchOrderView` (عند 403 order_link_expired يطلب الجوال/البريد ← track-order/lookup ← يعيد الفتح)، `orderKeys(url)`.
  - «تتبع طلبك» `screens/track_screen.dart` (من حسابي، للزائر والمسجّل): برقم الطلب + الجوال/البريد، أو رمز تحقق (track-order/send ثم verify).
  - «نسيت كلمة المرور» `widgets/forgot_sheet.dart`: البريد (رابط) أو واتساب (رمز 6 أرقام ← كلمة مرور جديدة ← account/reset، بدون دخول تلقائي:
    رسالة «سجّل دخولك» والبريد يُعبّأ). تبويب واتساب يظهر فقط إذا settings/public.reset_whatsapp.
  - تفاصيل الطلب: سطر الخصم باسم الكوبون/العرض، و«طلباتي» في الحساب تعرض الشركة ورقم التتبع.

- **الإصدار 0.10 (ديسمبر 2026) — 9 مميزات جديدة:**
  1. «أعلمني عند التوفر» (`_NotifySheet` في product_screen): إشعار على الجوال (POST app/stock-alert {token, product_id}، فقط إذا عنده رمز إشعارات) أو البريد (products/{id}/notify).
  2. المفضلة ❤️ و 3. «شاهدتها مؤخراً»: `core/library.dart` (`Library` في shared_preferences: favorites_v1، recent_v1 حتى 20)، `widgets/favorite_button.dart`
     (قلب في بطاقة المنتج وصفحة المنتج)، `screens/favorites_screen.dart` (`FavoritesScreen` من حسابي + `RecentStrip` في الرئيسية بعد أول قسم).
  4. تذكير السلة المتروكة: `Push.watchCart` يرسل POST app/cart {token, count, total, names} بعد 4 ثوانٍ من تغيّر السلة؛ الإرسال من المتجر (AppPush::runCartReminders).
  5. مشاركة المنتج (`shareProduct` بـ share_plus، زر في AppBar) + فتح روابط الموقع في التطبيق `core/deep_links.dart` (app_links → openLink).
     أندرويد: intent-filter لـ topadstore.com /p /c /b بدون autoVerify (يسأل المستخدم أول مرة)؛ التحقق التلقائي يحتاج مفتاح توقيع ثابت + assetlinks.json.
     آيفون: Universal Links تحتاج حساب Apple Developer (Associated Domains) — غير مفعّلة.
  6. «اطلب مرة ثانية» `ReorderButton` في order_extras (يجلب كل منتج products/{slug} ويضيف المتوفر للسلة ويعرض غير المتوفر).
  7. الدخول بالبصمة/الوجه `core/biometric.dart` (local_auth + flutter_secure_storage مفتاح bio_login_v1): يُسأل بعد الدخول بكلمة المرور،
     وزر في شاشة الدخول؛ 401/422 يمسح البيانات المحفوظة؛ حذف الحساب يمسحها. أندرويد يحتاج `FlutterFragmentActivity` + ثيم AppCompat (تم).
  8. البحث الصوتي `widgets/voice_search.dart` (speech_to_text، عربي يفضّل ar-KW): ميكروفون في مربع البحث بالرئيسية وشاشة البحث.
     صلاحيات: RECORD_AUDIO + queries RecognitionService (أندرويد)، NSMicrophone/NSSpeechRecognition (آيفون).
  9. زر واتساب في صفحة المنتج (رقم من settings/public.whatsapp → wa.me مع اسم المنتج ورابطه).
  - مكتبات جديدة: app_links, local_auth (+android/darwin), flutter_secure_storage, speech_to_text. **لم يُبنَ بعد** — أول بناء يؤكد التغييرات الأصلية (AppCompat/FragmentActivity).
  - المتجر (commit 1df5441) فيه migration جديدة app_cart_and_stock_alerts — يحتاج رفع + «تحديث الآن».

- **الإصدار 0.11 (ديسمبر 2026) — 16 ميزة:**
  - الوضع الليلي: `AppColors` صارت getters تتغير حسب `AppColors.dark` (لا تستخدم `const` مع ألوانها، ولا `Colors.white` كخلفية: استخدم
    `AppColors.card/soft/border`، والنص فوق الأصفر/البرتقالي `AppColors.onAccent`). `core/prefs.dart` (`AppPrefs`: theme_mode_v1، lang_v1) +
    «المظهر واللغة» في حسابي. عند التغيير يُعاد بناء كل الشاشات (`_TopadAppState._changed`).
  - الإنجليزية: كل نص عربي في الواجهة داخل `tr('نص {0}', [x])` (`core/i18n.dart`)، والترجمة في `core/i18n_en.dart` (المفتاح = النص العربي).
    **أي نص جديد: لفّه بـ tr() وأضف ترجمته**؛ قوائم ثابتة فيها tr تكون getters وليس const. `Product.name` يرجع name_en بالإنجليزية (الأصل `nameAr`)،
    `Country.label` لاسم الدولة. الاتجاه LTR بالإنجليزية. رسائل الخادم تبقى عربية (يُرسل Accept-Language).
  - `widgets/app_gate.dart` (`AppGate` حول التطبيق): من settings/public.app → صيانة / تحديث إجباري (min_version) / تنبيه تحديث (latest_version)،
    شاشة «لا يوجد اتصال» (ApiException بدون status)، والنافذة الإعلانية app_popup (once/daily/always). يُعاد الفحص عند الرجوع للتطبيق كل 5 دقائق.
  - اختصارات الأيقونة (quick_actions) في `_ShellState._initShortcuts`؛ أيقونات أندرويد `res/drawable/ic_sc_*.xml` (+ `res/raw/keep.xml`).
  - فلتر متقدم `widgets/filter_sheet.dart`، أسئلة المنتج `widgets/questions.dart`، الإلغاء/الإرجاع `widgets/order_requests.dart` (image_picker)،
    الاستلام من المحل والحد الأدنى في checkout/cart، الحجز المسبق (preorder في Product/CartItem)، مزامنة المفضلة `Push.watchFavorites` (تنبيه نزول السعر).
  - مكتبات جديدة: image_picker، quick_actions. **IPA 0.11 بُني (12 ديسمبر، run 48961056468)**؛ APK 0.11 لم يُبنَ بعد.
  - مراقبة الموقع: `.github/workflows/uptime.yml` كل 10 دقائق (فشل = بريد من GitHub؛ ntfy اختياري بـ secret NTFY_TOPIC).

- **الإصدار 0.11.1 (ديسمبر 2026) — طلبات المالك:**
  - الخط: كان IBM Plex Sans Arabic، و**في 0.11.2 صار Cairo** (طلب المالك) — `assets/fonts/Cairo-*.ttf` (400/500/600/700، رخصة OFL).
  - الشريط السفلي بأسلوب أمازون (`widgets/bottom_bar.dart`): خلفية بيضاء وخط علوي، التبويب المختار بخط ملوّن أعلاه (AppColors.link)،
    والعدد داخل أيقونة السلة بالبرتقالي. 5 تبويبات: الرئيسية، الأقسام، **التخفيضات (بالوسط، صفحة العروض)**، السلة (`_cartTab = 3`)، حسابي.
  - صفحة الأقسام: «أقسام المتجر» ثم «تسوق حسب العلامة التجارية» (شبكة العلامات) — حُذفت اختصارات العروض/كل العلامات.
  - صفحة المنتج: المعرض يأخذ نسبة الصورة الأولى (0.8–1.8) بدل مربع ثابت، وحشوة أقل (فراغ أبيض أقل قبل صندوق العلامة).
  - زر الإضافة في بطاقة المنتج: حركة (ضغط، أيقونة تطير، حلقة، ✓ بارتداد) بنفس اللون وبدون أرقام.
  - **IPA 0.11.1 بُني (12 ديسمبر، run 48964308670)**؛ APK لم يُبنَ.

- **الإصدار 0.11.2:** خط Cairo؛ شعار العلامة يملأ مربعه بدون حشوة بيضاء (`BrandGridTile` و`_BrandRow`: BoxFit.cover)؛
  زر الإضافة في بطاقة المنتج أكبر (44) بأصفر أمازون #FFD814 بتدرّج وإطار #F7CA00 وظل، وأيقونة سلة مع دائرة «+» (`_CartGlyph`) — نفس الحركة.
  **IPA 0.11.2 بُني (12 ديسمبر، run 48966508513)**؛ APK لم يُبنَ.

- **الإصدار 0.11.3 — تجميل (اعتمده المالك بعد صور المعاينة):**
  - أقسام الرئيسية و«شاهدتها مؤخراً» على خلفية المتجر الرمادية مباشرة (بدون شريط أبيض خلف العنوان).
  - `SectionHeader`: خط برتقالي صغير بجانب العنوان، و«عرض الكل» رابط أزرق (AppColors.link) بدل الكبسولة.
  - بطاقة المنتج أصغر: صورة 1.15:1، اسم 12.5، السعر تحت الاسم مباشرة (بدون Spacer)، زر السلة 38، ظل خفيف بدل الإطار وزوايا 14؛
    الشبكة 0.72 (`ProductGrid` و listing)، والصف الأفقي ارتفاع 236 وعرض البطاقة 148.
  - `widgets/category_circles.dart` (`CategoryCircles`): دوائر الأقسام تحت السلايدر من /api/categories.

- **الإصدار 0.11.4 — خط الآيفون San Francisco (طلب المالك):** `theme.dart`: `fontFamily: _apple ? null : 'Cairo'` — الآيفون يستخدم خط النظام
  (SF Pro + SF Arabic)، وأندرويد يبقى Cairo لأن رخصة Apple تمنع تضمين SF في التطبيق أو استخدامه على أندرويد.
  **IPA 0.11.4 بُني (12 ديسمبر، run 49019195597)** بعد 3 محاولات فاشلة من GitHub (لا يوجد جهاز ماك فاضي «not acquired» مرتين،
  ثم انقطاع DNS أثناء تنزيل حزم Firebase) — في هذه الحالات أعد التشغيل فقط، الكود سليم. APK لم يُبنَ.

- **الإصدار 0.11.5 — تصميم البطاقة B و«عرض الكل» 1 (اختارهما المالك من صور معاينة A/B/C و1/2/3):**
  - `ProductCard`: Material بزوايا 16 وظل خفيف، الصورة داخل مربع فاتح #F5F6F7 بزوايا 12، شارة «خصم {0}%» كبسولة، الاسم بارتفاع ثابت سطرين،
    `_CardPrice` (الرقم 17 عريض والعملة صغيرة + القديم مشطوب)، وزر السلة الأصفر **بجانب السعر جهة اليسار** (طلب المالك، وليس عائماً على الصورة).
    الشبكة 0.66 (ProductGrid و listing)، والصف الأفقي ارتفاع 250 وعرض 152.
  - `MoreButton` (common.dart): كبسولة برتقالية فاتحة + دائرة برتقالية بسهم؛ تُستخدم في `SectionHeader` («عرض الكل») وبطاقات الأقسام («عرض المزيد»).
  **IPA 0.11.5 بُني (12 ديسمبر، run 49028304273، macos-15-intel)**؛ APK لم يُبنَ.

- **الإصدار 0.11.6 (طلب المالك):** مربع صورة المنتج في البطاقة صار أبيض (كان رمادياً #F5F6F7 فظهرت الصور ذات الخلفية البيضاء كمربع أبيض)؛
  **حُذف «شاهدتها مؤخراً»** من الرئيسية (حُذف `RecentStrip`، و`Library` ما زال يسجّل المشاهدات بدون عرض)؛
  **حُذفت دوائر الأقسام** تحت السلايدر بالكامل (حُذف `category_circles.dart`). لا تُرجعهما إلا بطلب المالك.
  **IPA 0.11.6 بُني (run 49038791883)**. قبله رُفض تشغيل بخطأ فوترة GitHub («recent account payments have failed») — المالك أصلحه من Billing؛
  عند تكراره أخبره بنفس الخطوات (github.com/settings/billing ← Payment information و Spending limits).

- **الإصدار 0.11.7 — تصاميم اعتمدها المالك من صور معاينة:**
  - صفحة الأقسام (تصميم 1 مع 4 أقسام في السطر): العناوين على الرمادي بخط برتقالي (`_Title`)، كل قسم بطاقة بيضاء بظل (`_CardBox`)
    فيها الصورة بزوايا 10 والاسم عريض تحتها (4 أعمدة، 6 للعريض)؛ العلامات بطاقات بيضاء 3 أعمدة (`_BrandCard`: الشعار يملأ والاسم تحته).
    الأقسام الفرعية ما زالت تفتح في نافذة سفلية.
  - «عرض الكل»/«عرض المزيد» (`MoreButton`، تصميم 2): كبسولة بيضاء بظل، كلام غامق وسهم برتقالي `arrow_forward` (ينعكس تلقائياً بالعربي —
    لا تستخدم arrow_back/chevron_left حسب اللغة، فكانت تشير للاتجاه الخطأ).
  - صفحة المنتج (تصميم 1): شريط شراء عائم (كبسولة بيضاء بظل، هامش 12)، «أضف للسلة» أصفر بتدرّج و«اشترِ الآن» داكن #131921؛
    الحجز المسبق «احجز الآن/احجز واطلب»، والنفاد «أعلمني عند التوفر» داكن. `_ActionButton` صار بتدرّج (colors + fg).

- **الإصدار 0.11.8 — صفحة «حسابي» (التصميم الملوّن 1، اعتمده المالك):** `_Item` فيه `color`: الأيقونة داخل مربع ملوّن 40 بزوايا 12
  (لون لكل خيار، والتواصل الاجتماعي بلون منصته `_socialColors`)، السهم داخل دائرة صغيرة (chevron_right ينعكس تلقائياً؛ الروابط الخارجية north_west/east)؛
  `_Group`: عنوان بخط برتقالي وبطاقة Material بزوايا 16 وظل؛ `_Grid`: بطاقات بيضاء بأيقونات ملوّنة (1.55)؛ الرأس بطاقة بزوايا 20 وحلقة صفراء حول الصورة.
  **IPA 0.11.8 بُني (13 ديسمبر، run 49105632291، macos-15-intel)**؛ APK لم يُبنَ.

- **الإصدار 0.11.9 (طلب المالك بعد صور مقارنة):** صفحة الأقسام **رجعت للشكل قبل 0.11.7** (`_Section` بطاقة بيضاء كبيرة + `FourGrid`،
  العلامات **4 في السطر**) — لا تغيّرها إلا بطلبه. «تسوق حسب العلامة التجارية» في الرئيسية رجعت على **خلفية بيضاء** (Container card مثل 0.11.2).
  **IPA 0.11.9 بُني (13 ديسمبر، run 49110804089)**؛ APK لم يُبنَ.

- **الإصدار 0.11.10:** إصلاح الوضع الليلي في الحقول (`forms.dart`): `_fieldText` كان متغيراً عاماً `final` يُحسب مرة واحدة بلون الفاتح
  فتبقى الكتابة سوداء بعد التحويل لليلي — صار getter. **لا تخزّن ألوان `AppColors` في متغيرات عامة/static final.** **IPA 0.11.10 بُني (13 ديسمبر، run 49146629231)**؛ APK لم يُبنَ.

## تصاميم محفوظة للاختيار لاحقاً (المالك يقول «تصميم رقم 1» أو «تصميم رقم 2»)
- **تصميم رقم 1 = التصميم الحالي للتطبيق** (0.11.10، أسلوب أمازون: شريط علوي كحلي #131921).
- **تصميم رقم 2 = «نون × أمازون» نهاري** (صور معاينة 13 ديسمبر، أعجب المالك، **لم يُطبَّق** — طبّقه فقط إذا قال «تصميم رقم 2/اعتمد 2»):
  - شريط علوي (AppBar والرئيسية) **أصفر نون #FEEE00** والنص/الأيقونات فوقه داكنة #1A1A1A (عنوان w800)، مربع البحث أبيض.
  - خلفية الصفحات #F2F3F7، الإطارات #E2E5EC؛ بطاقات المنتجات بإطار رمادي #E6E8EE **بدون ظل** (elevation 0).
  - الروابط والأيقونات والتبويب المختار وخط عناوين الأقسام (`SectionHeader`) **أزرق #3866DF**.
  - الأزرار الأساسية (FilledButton/accent) أصفر أمازون #FFD814 بنص داكن؛ «أضف للسلة» أصفر كما هو؛ **«اشترِ الآن» برتقالي أمازون** [#FFB84D→#FFA41C] بنص داكن.
  - رأس صفحة «حسابي» (زائر/مسجّل) **كحلي** [#232F3E→#131921] بدل التدرّج.
  - الوضع الليلي يبقى كما هو. التنفيذ في المعاينة كان عبر getters في AppColors (header/accent/accentDark/page/link/icon/border) + AppBar foreground داكن.
- **تصميم رقم 2 مُنفَّذ في فرع `design-2`** (commit 9505e65، الإصدار 0.12.0+24) — main بقي تصميم رقم 1 (0.11.10). المالك طلب IPA منه للتجربة
  (**IPA بُني: run 49152760967، أُرسل للمالك**). إذا اعتمده: ادمج design-2 في main. إذا عدّلنا main لاحقاً: أعد دمج main في design-2 (أو رفّع الإصدار) قبل بناء جديد منه.
  البناء من الفرع: `-f ref=design-2`.
- تصميم «جيمنج» الداكن البنفسجي **رفضه المالك** («غير مناسب») — لا تقترحه مرة ثانية.

## الخطوات القادمة / المعلّق
- **ديسمبر 2026: بناء الآيفون متوقف بسبب فوترة GitHub** («recent account payments have failed or your spending limit needs to be increased»)
  — دقائق Actions المجانية للمستودع الخاص انتهت. المالك سيصلح الفوترة (Billing and plans ← Spending limits) أو ينتظر بداية الشهر.
  `build-ipa.yml` فيه الآن خيار runner (macos-15-intel افتراضي، أو macos-15/14/latest): `-f 'inputs[runner]=macos-15'`.
- **الإصدار 0.9 لم يُبنَ بعد** (مكتبة جديدة: share_plus لمشاركة فاتورة PDF). أول بناء APK/IPA يؤكد أنه يُبنى.
  الإصلاحات في المتجر لأجل 0.9 (settings/public.delivery_notice و slider.slides[].fit) تحتاج رفع تحديث المتجر؛ بدونها التطبيق يعمل
  لكن بدون تنبيه أوقات التوصيل (والسلايدر يقص الصور الاحتياطية).
- **الإشعارات لم تُجرَّب على جهاز بعد**، ولم يُبنَ التطبيق منذ إضافة Firebase (الإصدار 0.8): أول بناء أندرويد سيؤكد أنه يُبنى.
  المطلوب من المالك: تحديث المتجر («تحديث الآن» للـ migrations)، إنشاء مشروع Firebase، تطبيق أندرويد باسم `com.topadstore.app`،
  رفع google-services.json + ملف حساب الخدمة في لوحة التحكم ← إشعارات التطبيق، ثم طلب نسخة أندرويد والتجربة.
- **الآيفون للنشر والإشعارات** يحتاج حساب Apple Developer (99$/سنة): بعدها توقيع + رفع TestFlight من GitHub Actions،
  تطبيق iOS في Firebase + مفتاح APNs، وإضافة Push Notifications entitlement (aps-environment) عند التوقيع.
- متطلبات App Store: رابط سياسة الخصوصية، صور الشاشات، الوصف (حذف الحساب موجود بالفعل).

## تغيير في المتجر (ديسمبر 2026): رابط الطلب يعمل 24 ساعة + تتبع الطلب
- `GET /api/orders/view?n=&k=` و `orders/invoice.pdf` يعملان 24 ساعة من وقت الطلب فقط. بعدها يرجع 403 بـ
  `{"error":{"code":"order_link_expired","number":"…","message":"…"}}` إلا للعميل المسجّل صاحب الطلب، أو بعد التحقق بالتتبع (إذن في جلسة الكوكي 12 ساعة).
- أثره على التطبيق: عولج في 0.9 (`fetchOrderView`). طلبات العميل المسجّل من account لا تتأثر.
- تتبع بدون رقم طلب: `POST /api/track-order/send {contact}` (رمز 6 أرقام على واتساب أو البريد) ثم `POST /api/track-order/verify {contact, code}`
  ← `{orders:[{number,status,status_ar,total,currency,items,created_at,url}]}`، و url فيه n/k. (الطلبات POST تحتاج X-XSRF-TOKEN مثل باقي الواجهات.)
- الكوبونات والعروض (ديسمبر 2026): الحساب كله في الخادم. `POST /api/cart/discount {items:[{id:"db-1",qty}], code?, country?, phone?, email?}`
  ← `{codes_enabled, subtotal, coupon:{code,title,label,discount,free_shipping}|null, error, offer:{title,label,discount,free_shipping}|null}`.
  الطلب يرسل `coupon` (الكود) و expected_total بعد الخصم (والشحن 0 إذا free_shipping). بدون كود يطبّق الخادم أفضل «عرض تلقائي»؛ إذا أرسل التطبيق
  الإجمالي بدون العرض يُقبل الطلب ويُطبّق العرض (العميل يدفع أقل). خانة الكود تُخفى إذا settings/public.coupons_enabled = false.
  orders.coupon_code قد يحمل اسم العرض بدل الكود. (تم في 0.9).
- سلايدر الصفحة الرئيسية (ديسمبر 2026): `GET /api/home` فيه حقل جديد `slider: {autoplay, interval (ثوانٍ), sizes, slides:[{image:{desktop,tablet,mobile} (روابط كاملة؛
  الجوال يرجع لصورة التابلت ثم الكمبيوتر), alt, link ("/c/slug" أو "/p/slug" أو "/b/slug" أو رابط كامل أو null)}]}`. نسبة صورة الجوال 800×400 (2:1)، والتابلت 1200×450. وفيه effect (slide|fade|zoom|parallax|cube|cards) = حركة الانتقال التي اختارها المدير (اختياري تطبيقها).
  (تم في 0.9، وأُضيف `fit` لكل شريحة).

## تحديث من المتجر: الشحن ورقم التتبع
- `shipment` في GET /api/account/orders (لكل طلب) و /api/account/orders/{number} و /api/orders/view: `null` أو
  `{carrier: courier|dhl|aramex|arabex|fedex|other, carrier_name, carrier_name_en, is_courier, tracking_number?, tracking_url?, shipped_at?}`.
  (تم في 0.9: `ShipmentBox`).

## مصدر الطلب (متجر matjari 558335e)
- عند POST /api/orders أرسل مع X-App-Platform (android|ios) هذه الرؤوس الاختيارية حتى تظهر في لوحة التحكم ← صفحة الطلب ← «مصدر الطلب وجهاز العميل»:
  `X-App-Version` (مثل 0.11.0)، `X-Device-Model` (مثل SM-S918B أو iPhone15,2)، `X-OS-Version` (مثل 14 أو 17.2). الحروف المسموحة: حروف وأرقام ومسافة . , ( ) / + -
- بدونها يظهر رقم النسخة من app_devices فقط. لا تغيير في الاستجابة.
