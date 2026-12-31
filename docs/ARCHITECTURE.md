# معماری HellboyKeys

## ۱. هدف و مرز فاز ۱

پروژهٔ HellboyKeys یک کیبورد فارسی و انگلیسی برای iOS است که در فاز ۱ فقط روی «اسکلت قابل ساخت» تمرکز دارد: چیدمان کیبورد، ارتباط داخلی کیبورد با برنامهٔ میزبان، ضبط صدا در برنامه، لایو آیلند و ساخت IPA بدون امضا در CI. تشخیص گفتار واقعی در فاز ۱ وجود ندارد و این را در کد و UI صریح گفته‌ایم: `PhaseOneStubSpeechEngine` درخواست رونویسی را با خطای «موتور گفتار در فاز ۲ فعال می‌شود» رد می‌کند و هیچ متن ساختگی درج نمی‌شود.

سه تارگت در `project.yml` تعریف شده‌اند:

| تارگت | نوع | نقش |
| --- | --- | --- |
| `HellboyKeysApp` | application | برنامهٔ SwiftUI: راه‌اندازی، جلسهٔ صوتی، ضبط صدا، سرور داخلی، پیش‌نمایش چیدمان، تنظیمات |
| `HellboyKeyboardExtension` | app-extension (`com.apple.keyboard-service`) | کیبورد فارسی و انگلیسی، درج متن، نیم‌فاصله، کشیدن نوار فاصله، چسباندن کلیپ‌بورد |
| `HellboyLiveIslandExtension` | app-extension (`com.apple.widgetkit-extension`) | ActivityKit Live Activity و Dynamic Island |

## ۲. مشکل میکروفون در افزونهٔ کیبورد iOS

سیستم‌عامل iOS اجازهٔ دسترسی به میکروفون را به افزونهٔ کیبورد (`UIInputViewController`) نمی‌دهد و `AVAudioSession` در کیبورد با خطا شکست می‌خورد. راه‌حل رایج این است که برنامهٔ میزبان صاحب میکروفون باشد و کیبورد فقط ضبط را هدایت کند. در HellboyKeys:

1. برنامهٔ میزبان با `AVAudioEngine` میکروفون را باز می‌کند و با `UIBackgroundModes = audio` جلسه را در پس‌زمینه زنده نگه می‌دارد.
2. کیبورد فقط سیگنال‌های کوچک و بدون محتوا با Darwin notification می‌فرستد.
3. متن یا پیام خطا از طریق یک سرور TCP فقط-لوپ‌بک در `127.0.0.1:48231` به کیبورد برمی‌گردد.

نشانگر نارنجی میکروفون iOS در این حالت طبیعی است. اگر iOS برنامه را معلق یا متوقف کند، کاربر باید برنامه را باز کند و جلسهٔ صوتی را دوباره روشن کند.

## ۳. ارتباط داخلی بدون App Group

قابلیت App Group نیاز به entitlement و پروفایل امضای سازگار دارد و روی امضای شخصی و ابزارهایی مثل `zsign` دردسر اضافه می‌کند. به همین دلیل HellboyKeys هیچ App Group یا Keychain Sharing استفاده نمی‌کند.

### ۳.۱ سیگنال‌ها با Darwin notification

نام‌ها در `Shared/HellboyFlowIPC.swift` تعریف شده‌اند و هر دو طرف فقط با `CFNotificationCenterGetDarwinNotifyCenter` کار می‌کنند. این اعلان‌ها payload ندارند و فقط نقش «تریگر» دارند:

| نام | فرستنده | گیرنده | معنی |
| --- | --- | --- | --- |
| `ir.kalaqertas.hellboykeys.voice.ping` | کیبورد | برنامه | آیا جلسهٔ صوتی فعال است؟ |
| `ir.kalaqertas.hellboykeys.voice.pong` | برنامه | کیبورد | بله، جلسه فعال است |
| `ir.kalaqertas.hellboykeys.voice.start` | کیبورد | برنامه | شروع ضبط |
| `ir.kalaqertas.hellboykeys.voice.stop` | کیبورد | برنامه | پایان ضبط و پردازش |
| `ir.kalaqertas.hellboykeys.voice.cancel` | کیبورد | برنامه | لغو ضبط و دور ریختن صدا |
| `ir.kalaqertas.hellboykeys.voice.done` | برنامه | کیبورد | نتیجه آماده است؛ از loopback بگیر |
| `ir.kalaqertas.hellboykeys.voice.fail` | برنامه | کیبورد | خطا آماده است؛ از loopback بگیر |

کلاس `HellboyDarwinCenter` ثبت‌نام هر نام را جایگزین می‌کند تا observerهای تکراری روی هم سوار نشوند و متن دو بار درج نشود. هندلرها روی صف اصلی اجرا می‌شوند.

### ۳.۲ انتقال متن با سرور لوپ‌بک

برنامهٔ میزبان یک `NWListener` با `NWParameters.tcp` می‌سازد که `requiredInterfaceType = .loopback` دارد و فقط روی پورت `48231` گوش می‌دهد. وقتی نتیجه آماده شد:

1. برنامه متن یا پیام خطا را با `setResult` در حافظه می‌گذارد؛ هر نتیجه فقط یک بار قابل خواندن است و تا ۲۰ ثانیه اعتبار دارد.
2. برنامه `done` یا `fail` را اعلام می‌کند.
3. کیبورد با `NWConnection` به `127.0.0.1:48231` وصل می‌شود، متن را می‌گیرد و در محل نشانگر درج یا در نوار وضعیت نمایش می‌دهد. مهلت دریافت ۳ ثانیه است.

این روش از کلیپ‌بورد به‌عنوان مسیر اصلی قابل‌اعتمادتر است، چون افزونهٔ کیبورد تصویر کش‌شده و قدیمی کلیپ‌بورد را می‌بیند. با این حال برنامه در پایان موفق ضبط، متن را در کلیپ‌بورد هم می‌گذارد تا کاربر در صورت نیاز دستی بچسباند. کیبورد در فاز ۱ فقط زمانی کلیپ‌بورد را می‌خواند که کاربر دکمهٔ «چسباندن از کلیپ‌بورد» را بزند.

### ۳.۳ محدودیت‌های امنیتی که باید بدانیم

- حلقهٔ loopback روی iOS بین برنامه‌های همان دستگاه مشترک است. اگرچه اتصال از بیرون دستگاه ممکن نیست و پورت کوتاه‌مدت و یک‌بارمصرف است، این پروتکل رمزنگاری یا احراز هویت ندارد. برای فاز ۱ با داده‌های کوتاه و عمر ۲۰ ثانیه پذیرفتنی است؛ اگر در فاز ۲ داده حساس‌تر شد، باید nonce کوتاه‌عمر یا امضای محلی اضافه شود.
- کلید `RequestsOpenAccess = true` در Info.plist کیبورد یعنی کاربر باید «Allow Full Access» را روشن کند. بدون آن، کیبورد به شبکهٔ محلی و کلیپ‌بورد دسترسی ندارد و `extensionContext.open` برای باز کردن برنامه کار نمی‌کند.
- هیچ درخواست اینترنتی، تحلیل آماری یا ارسال صدا به سرور وجود ندارد. صدا فقط در حافظهٔ برنامه ضبط و در فاز ۱ بدون ذخیرهٔ دائمی دور ریخته می‌شود.

## ۴. ضبط صدا و لایو آیلند

کلاس `AudioCapture` در برنامهٔ میزبان با `AVAudioEngine` از میکروفون می‌خواند و با `AVAudioConverter` به ۱۶ کیلوهرتز، تک‌کانال، Float32 تبدیل می‌کند. این همان فرمتی است که موتورهای فاز ۲ انتظار دارند. بافر نمونه‌ها فقط در طول ضبط نگه داشته می‌شود.

کلاس `HellboyLiveActivityController` با ActivityKit یک Live Activity از نوع `HellboyVoiceActivityAttributes` می‌سازد و با فازهای `recording`، `transcribing`، `ready` و `unavailable` به‌روزش می‌کند. کلید `NSSupportsLiveActivities` در Info.plist برنامه روشن است و ویجت در `HellboyLiveIslandExtension` با `ActivityConfiguration` آن را روی صفحهٔ قفل و Dynamic Island نشان می‌دهد. Dynamic Island فقط روی آیفون‌های دارای آن دیده می‌شود؛ روی مدل‌های دیگر Live Activity روی صفحهٔ قفل و مرکز اعلان ظاهر می‌شود. اگر کاربر Live Activities را در تنظیمات خاموش کرده باشد، ضبط همچنان کار می‌کند و فقط لایو آیلند ساخته نمی‌شود.

## ۵. نقشهٔ فاز ۲: اتصال موتور آفلاین

### ۵.۱ گزینهٔ اصلی: `tinyasr` با مدل `en-fa`

مخزن `aminghaseminia/telegram-offline-asr-tinyasr` (مجوز GPL-3.0، آخرین کامیت بررسی‌شده `3b29a48` در ۲۰۲۶-۱۲-۰۸) موتور `tinyasr` را به‌صورت متن Rust و کتابخانهٔ C و CLI بسته‌بندی کرده است. مدل‌های TZF7 از جمله بستهٔ `en-fa` (فارسی به‌همراه انگلیسی، حدود ۲۸٫۷ مگابایت) با اسکریپت‌های همان مخزن قابل دریافت‌اند و در git نگهداری نمی‌شوند. این مخزن هنوز XCFramework آمادهٔ iOS ندارد و ساخت آمادهٔ آن روی macOS arm64/Linux آزمایش شده است، نه iOS.

مراحل پیشنهادی فاز ۲:

1. ساخت کتابخانهٔ استاتیک `tinyasr` برای هدف `aarch64-apple-ios` با Rust (و در صورت نیاز `aarch64-apple-ios-sim` برای شبیه‌ساز) و قرار دادن هدر C در کنار آن؛ سپس بسته‌بندی به‌صورت XCFramework یا لینک مستقیم کتابخانهٔ استاتیک در تارگت برنامه.
2. افزودن یک پل C به Swift و پیاده‌سازی `TinyASRSpeechEngine: SpeechEngineProtocol` فقط در تارگت برنامه. متد `prepare()` مدل `en-fa.tzf` و `silero_vad.onnx` را بار می‌کند و متد `transcribe` نمونه‌های ۱۶ کیلوهرتز را به API نشست یا فایل موتور می‌دهد. امضای دقیق توابع در فاز ۲ از هدر همان نسخهٔ pinشده خوانده می‌شود.
3. نگهداری مدل در بستهٔ برنامهٔ میزبان، نه در کیبورد؛ افزونهٔ کیبورد سقف حافظهٔ سخت‌گیرانه‌ای دارد و وظیفه‌ای جز درج متن ندارد.
4. به‌روزرسانی مجوز: هر نسخه‌ای که کد یا مدل GPL-3.0-or-later را لینک یا توزیع کند باید تحت GPL-3.0-or-later منتشر شود، متن مجوز و منبع کد در دسترس باشد و مدل‌ها با اطلاعیهٔ مجوز همراه شوند. CI می‌تواند کتابخانه را بسازد یا از یک Artifact منتشرشده با SHA-256 استفاده کند.

ریسک‌ها: زمان ساخت Rust در CI، حجم مدل و کتابخانه در IPA، ناسازگاری نسخهٔ هدر C با موتور، و کیفیت رونویسی فارسی روی صدای واقعی که باید با نمونه‌های محلی ارزیابی شود.

### ۵.۲ گزینهٔ جایگزین: `WhisperKit`

ابزار `WhisperKit` (مجوز MIT، بستهٔ SwiftPM) مدل‌های Whisper را با CoreML روی دستگاه اجرا می‌کند. مزیت آن مجوز ساده‌تر و آمادهٔ iOS بودن است؛ محدودیت‌هایش حجم مدل (حدود ۷۵ مگابایت برای `whisper-tiny.en` و بیشتر برای مدل‌های بزرگ‌تر)، کندی بارگذاری اولیه و کیفیت متغیر فارسی است. اگر ساخت iOS موتور `tinyasr` در زمان یا کیفیت به نتیجه نرسد، `WhisperEngine` همان `SpeechEngineProtocol` را پیاده می‌کند و هیچ تغییری در کیبورد، IPC یا لایو آیلند لازم نیست. تصمیم نهایی باید بر اساس مقایسهٔ واقعی WER فارسی و زمان رونویسی روی صدای فارسی گرفته شود، نه حدس.

## ۶. مراجع بررسی‌شده و امکان‌سنجی ساخت

| مخزن | وجود و مجوز تأییدشده | آخرین کامیت | امکان ساخت روی `macos-15-intel` | نتیجه‌گیری |
| --- | --- | --- | --- | --- |
| `aminghaseminia/telegram-offline-asr-tinyasr` | موجود، عمومی، GPL-3.0 | `3b29a48`، ۲۰۲۶-۱۲-۰۸ | موتور Rust با C API روی macOS arm64/Linux ساخته می‌شود؛ iOS XCFramework آماده ندارد و نیاز به cross-compile برای `aarch64-apple-ios` دارد | نامزد اصلی فاز ۲ با کار مهندسی مشخص |
| `ampl0/persian-offline-stt` | موجود، عمومی، MIT برای کد به‌همراه `NOTICE.md` برای باینری و مدل اختصاصی تلگرام | `5afa5e1`، ۲۰۲۶-۱۱-۲۶ | اپ اندروید با JNI است؛ کتابخانهٔ `.so` اندروید روی iOS قابل استفاده نیست | مرجع مدل‌ها و مسیر JNI، غیرقابل استفادهٔ مستقیم در iOS |
| `davidcjw/voicekeys` | موجود، عمومی، MIT | `0538596`، ۲۰۲۶-۰۶-۲۶ | پروژهٔ SwiftUI/UIKit با XcodeGen و WhisperKit؛ روی Xcode macOS قابل ساخت است ولی به دانلود مدل و تست دستگاه واقعی نیاز دارد | الگوی Darwin + loopback از آن اقتباس شد؛ در فاز ۱ لینک نشد |
| `getdictus/dictus-ios` | موجود، عمومی، MIT | `caae337`، ۲۰۲۶-۱۲-۰۷ (نسخهٔ v2.1.0، build 62) | مخزن حدود ۲٫۱ گیگابایت است و ساخت CI آن سنگین و پرهزینه است | فقط مرجع UI و تجربهٔ کاربری |

## ۷. حد و مرز صداقتی در sideload بدون امضا

- خروجی CI یک IPA بدون امضا است و مستقیماً روی آیفون نصب نمی‌شود. امضا با گواهی شخصی، `zsign`، `@namira_ipasign_bot`، AltStore یا Sideloadly انجام می‌شود.
- سه باندل باید امضا شوند: برنامه، کیبورد و ویجت. یک ربات امضا ممکن است فقط باندل اصلی را دست بزند؛ در آن صورت کیبورد در فهرست کیبوردها ظاهر نمی‌شود یا نمی‌تواند به برنامه وصل شود.
- امضای رایگان Apple ID بعد از ۷ روز منقضی می‌شود. حساب توسعه‌دهندهٔ پرداختی امضای طولانی‌تر می‌دهد.
- قابلیت‌های App Group، Network Extension، وی‌پی‌ان و هر قابلیت وابسته به entitlement در این پروژه استفاده نمی‌شوند.
- سیستم‌عامل iOS ممکن است برنامهٔ پس‌زمینه را معلق کند. جلسهٔ صوتی باید در برنامه روشن باشد تا دکمهٔ میکروفون کیبورد کار کند.
- تیم CI فقط ساخت و بررسی باینری‌های Mach-O arm64، Info.plist، اندازه و SHA-256 را تأیید می‌کند. تست لمسی چیدمان، دسترسی کامل، میکروفون واقعی، لایو آیلند و امضای دستگاه باید روی آیفون فیزیکی انجام شود.

---

# فاز ۲: موتور واقعی tinyasr، امکانات Gboard و احساس بومی آیفون

> بخش‌های ۱ تا ۷ بالا معماری فاز ۱ را شرح می‌دهند (استاب صوتی). در فاز ۲ استاب فقط به‌عنوان جایگزین صادقانه وقتی فایل‌های مدل در بسته نباشند باقی مانده و موتور واقعی `TinyASREngine` پیش‌فرض فعال است.

## ۸. یکپارچه‌سازی tinyasr (GPL-3.0-or-later)

- **سورس:** `vendor/tinyasr/` از مخزن `aminghaseminia/telegram-offline-asr-tinyasr` کامیت `3b29a488598a7bd3d50cbff3db38002f7c3d9693` (که خودش نسخهٔ `5144cc9dc6251fc6f451d59f3431e1664ab07fc3` از `dkaraush/tinyasr` را vendor کرده) کپی شده است؛ بدون هیچ تغییری در کد Rust. هدر `include/tinyasr.h` و `Cargo.toml` (license = GPL-3.0-or-later) همراه آن است.
- **ساخت در CI:** گام «Build tinyasr static library for aarch64-apple-ios» در `.github/workflows/build-unsigned-ipa.yml` با `rustup target add aarch64-apple-ios` و `cargo build --release --target aarch64-apple-ios --features c-api` کتابخانهٔ `libtinyasr.a` را می‌سازد و در `vendor/libtinyasr/` می‌گذارد. کش `actions/cache` روی `vendor/tinyasr/target` و رجیستری cargo قرار دارد. کرِیت هیچ وابستگی خارجی ندارد، پس ساخت سریع و قطعی است.
- **مدل‌ها:** گام «Fetch and verify bundled models» فایل‌های `en-fa.tzf.gz` و `silero_vad.onnx.gz` را از ریلیز `v0.1.0` همان مخزن می‌گیرد، SHA-256 فشرده و بازشده را بررسی می‌کند و `VendoredModels/en-fa.tzf` (۳۴٬۶۱۹٬۱۲۷ بایت، `35464d05…583c8`) و `VendoredModels/silero_vad.onnx` (۲٬۲۰۴٬۱۰۳ بایت، `f6f4407b…09b31`) را می‌سازد. XcodeGen این پوشه را به‌عنوان منبع تارگت برنامه (resources) اضافه می‌کند؛ `VendoredModels/` در git نیست.
- **لینک و پل:** در `project.yml` تارگت `HellboyKeysApp` دارای `SWIFT_OBJC_BRIDGING_HEADER`، `HEADER_SEARCH_PATHS` به `vendor/tinyasr/include`، `LIBRARY_SEARCH_PATHS` به `vendor/libtinyasr` و `OTHER_LDFLAGS = -ltinyasr` است. `STRIP_INSTALLED_PRODUCT = NO` تا سمبل‌های C برای بررسی CI با `nm -gU` بمانند.
- **`TinyASREngine` (`HellboyKeysApp/TinyASREngine.swift`):** `prepare()` فایل‌ها را با `mappedIfSafe` می‌خواند و `tinyasr_load(asr, len, vad, len, err, len)` را صدا می‌زند؛ تعداد نخ‌ها را از `hw.perflevel0.physicalcpu` (حداکثر ۴) می‌گیرد و با `tinyasr_set_threads` اعمال می‌کند. `transcribe(samples: 16kHz, language:)` با `tinyasr_file_new(..., beam: 4)` و حلقهٔ `tinyasr_file_next` هر تکه را به‌صورت JSON آرایه‌ای از `{text,start,end,join}` می‌گیرد و متن را با رعایت `join` می‌سازد. خطاها نوع‌دار هستند (`modelMissing`، `modelLoadFailed`، `noSpeechRecognized`، …) و هرگز متن ساختگی برنمی‌گردانند.
- **`VoiceCoordinator`:** اگر `TinyASREngine.hasBundledModels` درست باشد موتور واقعی انتخاب می‌شود؛ هنگام روشن شدن جلسه یک `prepare()` گرم‌کردنی اجرا می‌شود. زبان رونویسی از `KeyboardSettings.speechLanguage` («fa»/«en») می‌آید. خروجی موفق مثل قبل در سرور لوپ‌بک، کلیپ‌بورد و لایو آیلند قرار می‌گیرد.

## ۹. تنظیمات مشترک بدون App Group

- `Shared/KeyboardSettings.swift` یک struct کدی‌پذیر (`KeyboardSettings`) با مقادیر پیش‌فرض و رمزگشایی تحمل‌پذیر (کلیدهای غایب = پیش‌فرض) و `KeyboardSettingsStore` برای خواندن/نوشتن JSON در `UserDefaults.standard` هر پروسه است. کلید ذخیره‌سازی: `hellboy.keyboard.settings.v1`.
- سرور لوپ‌بک برنامه (`LocalResultServer`) حالا دو درخواست متنی را سرو می‌کند: `GET_RESULT` (پیلود یک‌بارمصرف متن/خطا با TTL ۲۰ ثانیه) و `GET_SETTINGS` (JSON تنظیمات فعلی برنامه). کلاینت کیبورد (`ResultClient` / `SettingsClient`) قبل از خواندن، درخواست را می‌فرستد. مهلت دریافت تنظیمات ۱٫۲ ثانیه است تا کیبورد هیچ‌وقت منتظر نماند.
- کیبورد هنگام `viewWillAppear`، اگر `hasFullAccess` روشن باشد، تنظیمات برنامه را می‌گیرد، ذخیره و اعمال می‌کند. تغییر تنظیمات از پنل سریع داخل کیبورد فقط در حافظهٔ خود کیبورد می‌ماند (همگام‌سازی یک‌طرفه است).

## ۱۰. مشخصات بومی کیبورد (فاز ۲)

| مورد | مقدار پیش‌فرض | توضیح |
| --- | --- | --- |
| ارتفاع کیبورد | ۳۰۰pt بدون ناحیهٔ امن (+ safeAreaInsets.bottom) | اسلایدر ۲۱۰–۳۴۰؛ پیش‌تنظیم‌ها ۲۵۰/۳۰۰/۳۲۰/۳۴۰ |
| ارتفاع کلید حروف | ≈۴۳pt (در ارتفاع ۳۰۰ با ردیف اعداد و نوار کلیپ‌بورد) | از فرمول `rowsArea` بدست می‌آید؛ ردیف اعداد ×۰٫۷۲ |
| فاصلهٔ افقی کلیدها | ۶pt | `UIStackView.spacing` |
| فاصلهٔ عمودی ردیف‌ها | ۸pt (در ارتفاع‌های بلند تا ۱۸pt) | |
| حاشیهٔ کناری | ۳pt | |
| ارتفاع ردیف پایین | ۴۲pt | |
| گوشهٔ کلید | ۵٫۵pt (continuous) | |
| سایهٔ کلید | ۱pt زیر، مشکی ۳۵٪ | `shadowPath` در `layoutSubviews` |
| ناحیهٔ لمس نامرئی | +۲pt افقی و +۳pt عمودی | داخل فاصله‌ها، بدون هم‌پوشانی |
| پاپ‌آپ کلید | یک ویو مشترک، ۹۰ms ease-out | `KeycapPopupView` |

- **سرعت:** درج حروف/اعداد/ایموجی/نیم‌فاصله روی `.touchDown`؛ Shift در جای خود به‌روزرسانی می‌شود (بدون بازسازی درخت ویو)؛ `KeyboardHaptics` ژنراتورها را `prepare()` می‌کند؛ `KeycapPopupView` تک‌نمونه‌ای است و `CATransaction.setDisableActions(true)` برای جابه‌جایی بدون انیمیشن چیدمان.
- **رنگ‌ها:** بوم `#111518`، کلید حروف `#262B30`، کلید عملکردی `#1B2024`، حالت فشرده `#3A4147`، متن `#F5F7F8`، متن کم‌رنگ `#B0B9BF`، تأکید `#FF7A18` (یا کهربایی `#FFB347` / اخگر `#FF5A3C`) روی متن `#111518`.

### ۱۰.۱ فاصله، نشانگر و Backspace

- **`SpaceKeyControl`** (UIControl اختصاصی): آستانهٔ کشیدن ۱۱pt؛ تا قبل از آن لمس = ضربهٔ فاصله روی `endTracking` (اگر بکشد و رها کند هیچ فاصله‌ای درج نمی‌شود). گام هر کاراکتر `14 / sensitivity` pt است؛ `accumulator` باقی‌ماندهٔ کسری را نگه می‌دارد. جهت: `dragDirection = +1` برای انگلیسی و `-1` برای فارسی تا نشانگر روی صفحه دنبال انگشت بماند.
- **`adjustTextPosition(byCharacterOffset:)`** بر اساس ترتیب منطقی رشته است: منفی = عقب، مثبت = جلو. در فارسی (راست‌به‌چپ) «جلو» روی صفحه به چپ است و در انگلیسی به راست. کلیدهای ◄ ► نوار ابزار (`stepCursor(visualLeft:)`) همیشه در جهت فلش روی صفحه حرکت می‌کنند و هر گام یک `selectionChanged()` لرزشی دارد.
- **Backspace:** حذف روی `.touchDown`؛ تایمرهای `Timer` با `RunLoop.main.add(..., forMode: .common)` (تا حین نگه داشتن انگشت و حالت tracking اجرا شوند): تأخیر اول ۰٫۴۲s، تکرار ۰٫۰۸۵s، بعد از ۸ تکرار ۰٫۰۴۵s، بعد از ۲۲ تکرار حذف کلمه (۰٫۱۱s). لغو روی `touchUpInside`/`touchUpOutside`/`touchCancel`/`touchDragExit` و `viewWillDisappear` و پیش از هر بازسازی ردیف‌ها. `hasText` محافظ متن خالی است و حذف کلمه با `Character` (گرافم‌کلاستر) کار می‌کند تا ZWJ/ایموجی/جفت جانشین و نیم‌فاصله فارسی درست باشند.
- **فضای دوتایی → نقطه:** فقط اگر کاراکتر قبل از فاصلهٔ انتهایی حرف یا رقم باشد؛ یک `deleteBackward` و درج `. `.

### ۱۰.۲ پنل سریع، ایموجی و یک‌دست

- `QuickSettingsPanel` یک `UIScrollView` است که با چرخ‌دنده باز می‌شود و ردیف‌های کیبورد را موقتاً پنهان می‌کند؛ کشیدن اسلایدر ارتفاع فقط `applyMetrics()` را صدا می‌زند (بدون بازسازی کلیدها) و بقیهٔ تغییرها `buildRows()` را دوباره می‌سازند.
- صفحهٔ ایموجی از `KeyboardLayoutData.emojiRows` (۵×۸) ساخته می‌شود؛ در صفحات علامت و ایموجی، Backspace به ردیف پایین منتقل می‌شود.
- حالت یک‌دست با تغییر ثابت‌های leading/trailing (`17%` عرض) اعمال می‌شود و دکمهٔ بزرگ‌نمایی در نوار ابزار آن را خاموش می‌کند.

## ۱۱. طراحی: اسکیل‌های خوانده‌شده و تغییرهای اعمال‌شده

از کتابخانهٔ `/workspace/dev-library/repos/` این فایل‌ها خوانده شدند (هیچ اسکریپتی اجرا نشد): `emilkowalski-skills/skills/mobile-native/SKILL.md`، `apple-design/SKILL.md`، `gestures/SKILL.md`، `emil-design-eng/SKILL.md`، `write-swift/SKILL.md`؛ `impeccable/plugin/skills/impeccable/SKILL.md` و `reference/ios.md` و `reference/craft-floor.md`؛ `taste-skill/skills/taste-skill/SKILL.md`؛ `dimensional-drawing/skills/dimensional-drawing/SKILL.md`؛ `hallmark/skills/hallmark/SKILL.md`؛ `replica-skill/replica-design/SKILL.md`؛ `qa-skills/skills/mobile-testing/SKILL.md`؛ `vibe-security-skill/vibe-security/SKILL.md`؛ `persian-writing/skills/persian-writing/SKILL.md` و `references/localization.md`.

تغییرهای عملی:

- **پاسخ در لحظهٔ لمس (apple-design §1، mobile-native §5):** درج روی `touchDown`، حالت فشرده با ۴۰ms تغییر رنگ، لرزش آماده.
- **هندسه و مادی‌بودن بومی (impeccable/reference/ios.md، dimensional-drawing):** اعداد پیش‌فرض از نسبت‌های کیبورد آیفون (۴۲–۴۳pt کلید، فاصلهٔ ۶pt افقی، ۸pt عمودی، گوشهٔ ۵٫۵pt، سایهٔ ۱pt زیرین، حداقل هدف لمسی ۴۴pt با گسترش نامرئی).
- **کنترل‌های پلتفرم (ios.md):** TabView/SwiftUI Picker/Toggle/Slider سیستمی در برنامه؛ SF Symbols یک‌دست؛ بدون آیکون‌های ساختگی؛ Dynamic Type تا حد امکان با اندازه‌های نسبی نسبت به ارتفاع ردیف.
- **کنترل‌های صدادار و بدون نویز (taste-skill، craft-floor):** حذف گرادیان/گلو/نئون؛ نارنجی فقط برای میکروفون، بازگشت، Shift فعال و کلید فعال؛ سایهٔ با آفست واقعی؛ پرهیز از کارت‌های تودرتو و دکور اضافه؛ کنتراست AA برای همهٔ جفت‌ها.
- **ژست‌ها (gestures، emil-design-eng):** رهگیری ۱:۱ انگشت روی فاصله (بدون easing/spring در فاز track)، آستانهٔ روشن، snap-back فوری، لغو تمیز؛ مدت‌های کوتاه ۶۰–۹۰ms `ease-out` برای پاپ‌آپ؛ احترام به Reduce Motion در حد امکان (بدون انیمیشن تزئینی در کیبورد).
- **حریم خصوصی و امنیت (vibe-security):** سرور فقط روی loopback و پیلود یک‌بارمصرف با TTL؛ `hasFullAccess` برای هر تماس شبکه/کلیپ‌بورد؛ بدون ذخیرهٔ صدا روی دیسک؛ مدل‌ها با SHA-256 در CI قفل شده‌اند؛ بدون توکن یا secret در کد.
- **نگارش فارسی (persian-writing):** واژه‌های ثابت UI («تنظیمات»، «بازگشت»، «بازنشانی»، «در حال پردازش…»)، نیم‌فاصله درست، جمله‌های کوتاه و لحن یکدست.

## ۱۲. Dynamic Island و Live Activity اختصاصی HellboyKeys

فایل `HellboyLiveIslandExtension/HellboyVoiceLiveActivity.swift` با طراحی اختصاصی بازنویسی شد و `HellboyVoiceActivityAttributes.ContentState` علاوه بر فاز، جزئیات و زمان شروع، یک `level: Double` (۰ تا ۱) هم دارد که سطح قابل‌شنیدن میکروفون را حمل می‌کند.

### وضعیت‌ها و چرخهٔ عمر

| فاز | جزئیات | نمایش |
| --- | --- | --- |
| `recording` | «در حال شنیدن…» + تایمر زنده | Compact leading: نشان دایره‌ای با میکروفون نارنجی؛ Compact trailing: تایمر مونواسپیس نارنجی؛ Minimal: حلقهٔ نارنجی با نقطهٔ مرکزی؛ Expanded و Lock Screen: نوار موج چندمیله‌ای زنده + تایمر + بیم «ضبط» |
| `transcribing` | «تبدیل با tinyasr…» | نوار موج آرام کوتاه‌تر با میله‌های میانی کهربایی، برچسب «تبدیل / tinyasr»، تگ `waveform` کهربایی |
| `ready` | «متن آماده شد» | تیک سبز `#5EE6A8` و بعد از ۱٫۸ ثانیه پایان خودکار |
| `unavailable` | پیام کوتاه فارسی خطا | مثلث هشدار `#FF8A80` و پایان خودکار |

- `LiveActivityController.startRecording`: هر Activity قدیمی به‌جامانده را فوراً پایان می‌دهد، Activity جدید با `staleDate = now + 120s` می‌سازد یا Activity موجود را با `startedAt` تازه ریست می‌کند.
- `updateLevel` هر ۰٫۲ ثانیه (فقط در فاز `recording`) سطح `AudioCapture.currentLevel()` (RMS نرمال‌شده) را می‌فرستد و `staleDate` را تازه نگه می‌دارد.
- `finish` فاز نهایی را ۱٫۸ ثانیه نشان می‌دهد و بعد `end()` می‌کند؛ `end()` در `stopSession`، `cancel`، خطا و پایان ضبط هم صدا زده می‌شود و idempotent است.
- ضبط مستقیم در برنامه (دکمهٔ «ضبط آزمایشی در برنامه» در صفحهٔ خانه) از همان خط لولهٔ `AudioCapture → tinyasr → server/Live Activity` استفاده می‌کند تا Dynamic Island حتی بدون کیبورد هم فعال شود.

### طراحی بصری

- سطح زغالی `#111518`، حاشیهٔ مویی نارنجی با شفافیت ۳۰٪، کاشی آیکون ۴۰/۳۴pt با گوشهٔ ۲۸٪ و پس‌زمینهٔ نارنجی ۱۶٪، بدون گرادیان/گلو/سایهٔ رنگی.
- تایمر با `Text(startedAt, style: .timer)` و ارقام مونواسپیس (بدون به‌روزرسانی اضافه)، تایپوگرافی SF Pro Rounded برای برند و SF Pro برای متن، ریتم ۸pt.
- نوار موج ۱۴ میله‌ای (Lock Screen) / ۱۱ میله‌ای (Expanded) با پوش ثابت و ارگانیک؛ ارتفاع هر میله `maxHeight × (0.16 + 0.84 × level × factor)` در حالت ضبط، پوش آرام در تبدیل، کوتاه سبز در آماده و خطی در خطا؛ دو میلهٔ میانی تأکید کامل و بقیه ۵۵٪ برای خوانایی شارپ.
- کنتراست روی زغالی: متن ۱۷:۱، متن کم‌رنگ ۹٫۲:۱، نارنجی ۷٫۰:۱، کهربایی ۱۰٫۳:۱، سبز ۱۱٫۷:۱، قرمز ۸٫۰:۱ (همه ≥ AA).

## ۱۳. اصلاح `LayoutPreviewView.swift`

خطاهای کامپایلر `buildExpression` در `previewKey` ناشی از انتساب شرطی متغیر `adjusted` داخل ViewBuilder بود (`let adjusted` + `if/else` داخل `ZStack`). محاسبهٔ اندازهٔ قلم به بیرون از `ZStack` منتقل شد و ردیف‌های پیش‌نمایش هم از همان فرمول واحد `unitHeight/spacing` کیبورد واقعی استفاده می‌کنند.
