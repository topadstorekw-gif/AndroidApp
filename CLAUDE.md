# ملاحظات مشروع تطبيق توباد (للمحادثات الجديدة)

تطبيق متجر توباد لأندرويد وآيفون، مبني بـ **Flutter** (كود واحد للنظامين). يتصل بالمتجر **https://topadstore.com**
(الرابط في `lib/core/config.dart`) ويستخدم نفس الـ API الذي يستخدمه الموقع (مستودع المتجر: `topadstorekw-gif/matjari`).

## طريقة العمل مع صاحب المشروع
- لا يبرمج: الرد بالعربي، بشرح بسيط وخطوات واضحة.
- **لا تبنِ APK ولا IPA إلا إذا طلب ذلك صراحة** («ارسل نسخة الآيفون» / «ابنِ التطبيقات»). التعديلات: commit + push فقط.
- رقّم الإصدار في `pubspec.yaml` مع كل تحديث (مثل 0.8.0+10) واذكره في رسالة الـ commit.
- بعد كل ميزة: `flutter analyze` بدون أخطاء ثم commit + push على `main`.
- عند طلب نسخة: شغّل الـ workflow يدوياً عبر `gh api -X POST repos/topadstorekw-gif/AndroidApp/actions/workflows/<file>/dispatches -f ref=main`
  وتابع حتى ينتهي، ثم أعطه رابط صفحة التشغيل (الملف في Artifacts). الشبكة في الجلسة لا تسمح بتنزيل الـ Artifact نفسه.

## البناء (GitHub Actions، يدوي فقط)
- `build-apk.yml` ← ملف `topad-apk` (أندرويد، arm64).
- `build-ipa.yml` ← ملف `topad-ipa` غير موقّع، على `macos-15-intel` (أجهزة arm64 كانت مزدحمة وتُلغى). يثبّته على جواله بـ **Sideloadly**
  بحساب Apple ID مجاني (يعمل 7 أيام). لا يوجد حساب Apple Developer بعد.
- المستودع خاص: دقائق ماك تُحسب ×10، لذلك البناء يدوي.

## المعرّفات
- أندرويد: `applicationId = com.topadstore.app` (الـ namespace/الكود Kotlin: `com.topadstore.topad`).
- آيفون: Bundle ID `com.topadstore.topad`، أقل إصدار iOS 15.

## ما تم (حتى الإصدار 0.8)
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

## الخطوات القادمة / المعلّق
- **فاتورة PDF للعميل (الخادم جاهز ومختبَر — ديسمبر 2026، لم تُضف في التطبيق بعد):** الموقع صار فيه «تحميل الفاتورة PDF» أسفل الفاتورة.
  - الرابط: `GET /api/orders/invoice.pdf?n={رقم الطلب}&k={المفتاح}` — بدون توكن (محمي بمفتاح الطلب نفسه)، يرجع `application/pdf`.
    `&download=1` يغيّر Content-Disposition فقط. اسم الملف `invoice-{رقم}.pdf`. عند الخطأ 500 بصفحة HTML (اعرض «تعذّر تحميل الفاتورة»).
  - من أين يأتي الرابط:
    - تفاصيل الطلب `GET /api/account/orders/{number}` فيها حقل جديد `invoice_pdf_url` (مسار نسبي يبدأ بـ /api/…).
    - بعد إتمام الطلب، الرد فيه `view_url` (`/order?n=…&k=…`): خذ n و k منه وكوّن رابط PDF.
    - في `account_screen.dart` (`_open`) يُقرأ n و k من `invoice_url` بالفعل، فنفس القيم تصلح لرابط PDF.
  - المطلوب: زر «الفاتورة PDF» في تفاصيل الطلب وفي شاشة «تم الطلب بنجاح» يحمّل الملف ثم يعرضه/يشاركه
    (`share_plus` بـ `XFile(path, mimeType: 'application/pdf')`، أو فتح الرابط الكامل بـ `url_launcher` في المتصفح كحل أبسط).
    الرابط الكامل = عنوان المتجر + المسار.
  - العميل يستلم نفس الفاتورة أيضاً مرفقة في بريد تأكيد الطلب، وعلى واتساب كملف بعد رسالة التأكيد.
- **الإشعارات لم تُجرَّب على جهاز بعد**، ولم يُبنَ التطبيق منذ إضافة Firebase (الإصدار 0.8): أول بناء أندرويد سيؤكد أنه يُبنى.
  المطلوب من المالك: تحديث المتجر («تحديث الآن» للـ migrations)، إنشاء مشروع Firebase، تطبيق أندرويد باسم `com.topadstore.app`،
  رفع google-services.json + ملف حساب الخدمة في لوحة التحكم ← إشعارات التطبيق، ثم طلب نسخة أندرويد والتجربة.
- **الآيفون للنشر والإشعارات** يحتاج حساب Apple Developer (99$/سنة): بعدها توقيع + رفع TestFlight من GitHub Actions،
  تطبيق iOS في Firebase + مفتاح APNs، وإضافة Push Notifications entitlement (aps-environment) عند التوقيع.
- متطلبات App Store: رابط سياسة الخصوصية، صور الشاشات، الوصف (حذف الحساب موجود بالفعل).

## تغيير في المتجر (ديسمبر 2026): رابط الطلب يعمل 24 ساعة + تتبع الطلب
- `GET /api/orders/view?n=&k=` و `orders/invoice.pdf` يعملان 24 ساعة من وقت الطلب فقط. بعدها يرجع 403 بـ
  `{"error":{"code":"order_link_expired","number":"…","message":"…"}}` إلا للعميل المسجّل صاحب الطلب، أو بعد التحقق بالتتبع (إذن في جلسة الكوكي 12 ساعة).
- أثره على التطبيق: طلبات الضيف المحفوظة محلياً (order_screen.dart يفتحها بـ n/k) ستفشل بعد يوم. المطلوب: عند 403 order_link_expired
  اعرض نموذجاً «الجوال أو البريد المستخدم في الطلب» ← `POST /api/track-order/lookup {order, contact}` ← أعد طلب orders/view (نفس CookieManager)،
  مع زر تسجيل الدخول. طلبات العميل المسجّل من account لا تتأثر.
- تتبع بدون رقم طلب: `POST /api/track-order/send {contact}` (رمز 6 أرقام على واتساب أو البريد) ثم `POST /api/track-order/verify {contact, code}`
  ← `{orders:[{number,status,status_ar,total,currency,items,created_at,url}]}`، و url فيه n/k. (الطلبات POST تحتاج X-XSRF-TOKEN مثل باقي الواجهات.)
- الكوبونات والعروض (ديسمبر 2026): الحساب كله في الخادم. `POST /api/cart/discount {items:[{id:"db-1",qty}], code?, country?, phone?, email?}`
  ← `{codes_enabled, subtotal, coupon:{code,title,label,discount,free_shipping}|null, error, offer:{title,label,discount,free_shipping}|null}`.
  الطلب يرسل `coupon` (الكود) و expected_total بعد الخصم (والشحن 0 إذا free_shipping). بدون كود يطبّق الخادم أفضل «عرض تلقائي»؛ إذا أرسل التطبيق
  الإجمالي بدون العرض يُقبل الطلب ويُطبّق العرض (العميل يدفع أقل). خانة الكود تُخفى إذا settings/public.coupons_enabled = false.
  orders.coupon_code قد يحمل اسم العرض بدل الكود. التطبيق حالياً يرسل coupon: null — يمكن إضافة خانة الكود والعرض لاحقاً.
- سلايدر الصفحة الرئيسية (ديسمبر 2026): `GET /api/home` فيه حقل جديد `slider: {autoplay, interval (ثوانٍ), sizes, slides:[{image:{desktop,tablet,mobile} (روابط كاملة؛
  الجوال يرجع لصورة التابلت ثم الكمبيوتر), alt, link ("/c/slug" أو "/p/slug" أو "/b/slug" أو رابط كامل أو null)}]}`. نسبة صورة الجوال 800×400 (2:1)، والتابلت 1200×450. وفيه effect (slide|fade|zoom|parallax|cube|cards) = حركة الانتقال التي اختارها المدير (اختياري تطبيقها).
  يمكن عرضه أعلى الشاشة الرئيسية بـ PageView وفتح الرابط داخل التطبيق (قسم/منتج/علامة) — الحقل إضافي فلا يكسر النسخة الحالية.

## تحديث من المتجر: الشحن ورقم التتبع
- `shipment` في GET /api/account/orders (لكل طلب) و /api/account/orders/{number} و /api/orders/view: `null` أو
  `{carrier: courier|dhl|aramex|arabex|fedex|other, carrier_name, carrier_name_en, is_courier, tracking_number?, tracking_url?, shipped_at?}`.
  اعرض «مع مندوب المتجر» عند is_courier، وإلا اسم الشركة + رقم التتبع (نسخ) + زر «تتبع الشحنة» يفتح tracking_url في المتصفح إن وُجد.
