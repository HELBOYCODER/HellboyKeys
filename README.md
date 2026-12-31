# HellboyKeys

کیبورد فارسی و انگلیسی برای iOS با تم Hellboy، چیدمان شبیه Gboard و معماری ورودی صوتی آفلاین.

**وضعیت:** فاز ۱ کامل شده است؛ چیدمان کیبورد، نیم‌فاصله، ردیف اعداد، کشیدن نوار فاصله، نوار چسباندن کلیپ‌بورد، لایو آیلند و مسیر ارتباط داخلی بین برنامه و کیبورد کار می‌کنند. **موتور تشخیص گفتار هنوز وصل نیست** و در فاز ۲ اضافه می‌شود؛ تا آن زمان هیچ متن ساختگی درج نمی‌شود.

مخزن: <https://github.com/HELBOYCODER/HellboyKeys>

## در فاز ۱ چه چیزی واقعاً کار می‌کند

- کیبورد `UIInputViewController` با چیدمان فارسی و انگلیسی، ردیف اعداد، کلید نیم‌فاصله (ZWNJ)، کلیدهای علامت، Shift و Backspace.
- کشیدن انگشت روی نوار فاصله برای جابه‌جایی نشانگر متن.
- نوار چسباندن کلیپ‌بورد با دکمهٔ «چسباندن از کلیپ‌بورد» (نیازمند دسترسی کامل).
- نوار پیشنهاد واژه به‌صورت جایگزین؛ پیشنهاد واقعی در فاز ۲ اضافه می‌شود.
- دکمهٔ میکروفون نارنجی با کنتراست بالا. کیبورد به میکروفون دسترسی ندارد و فقط سیگنال شروع، توقف یا لغو ضبط می‌فرستد.
- برنامهٔ میزبان با `AVAudioEngine` صدا را با فرمت ۱۶ کیلوهرتز مونو Float32 ضبط می‌کند و سرور داخلی `127.0.0.1:48231` نتیجه را به کیبورد می‌دهد.
- لایو آیلند و Dynamic Island فارسی برای وضعیت‌های «در حال ضبط»، «پردازش صدا» و «غیرفعال».
- تنظیمات ظاهر، پیش‌نمایش چیدمان با همان فایل مشترک کیبورد، و راهنمای سه‌مرحله‌ای راه‌اندازی کیبورد.
- گردش‌کار ساخت GitHub Actions روی `macos-15-intel` که فایل `HellboyKeys-unsigned.ipa` را می‌سازد.

## در فاز ۱ چه چیزی کار نمی‌کند

- **تشخیص گفتار واقعی:** پیاده‌سازی فاز ۱ (`PhaseOneStubSpeechEngine`) عمداً درخواست رونویسی را با پیام «موتور گفتار در فاز ۲ فعال می‌شود» برمی‌گرداند. صدا ضبط می‌شود و مسیر رفت‌وبرگشت کیبورد و لایو آیلند واقعی است، ولی هیچ متنی از صدا ساخته نمی‌شود.
- پیشنهاد واژهٔ هوشمند: نوار آن هست، ولی فقط جایگزین است.
- همگام‌سازی تنظیمات بین برنامه و کیبورد: چون App Group استفاده نمی‌شود، ترجیحات هر کدام جداست؛ زبان کیبورد با کلید «فا / EN» داخل خود کیبورد عوض می‌شود.
- تست روی آیفون فیزیکی: این نسخه فقط در CI macOS ساخته و از نظر Mach-O و Info.plist بررسی شده است؛ رفتار کیبورد، لایو آیلند و امضای sideload روی دستگاه واقعی باید جداگانه تست شود.

## نصب از روی IPA بدون امضا

فایل خروجی CI با نام `HellboyKeys-unsigned.ipa` در Artifactهای همان اجرای Actions قرار می‌گیرد. iOS این فایل را بدون امضا نصب نمی‌کند؛ باید با یکی از روش‌های زیر امضا شود:

- ربات `@namira_ipasign_bot` یا ابزار `zsign` با گواهی و پروفایل sideload؛
- AltStore، SideStore یا Sideloadly با Apple ID رایگان یا حساب توسعه‌دهنده.

نکته‌های مهم:

- در این IPA سه باندل وجود دارد: برنامهٔ اصلی `ir.kalaqertas.hellboykeys`، کیبورد `ir.kalaqertas.hellboykeys.keyboard` و لایو آیلند `ir.kalaqertas.hellboykeys.liveisland`. ابزار امضا باید هر سه افزونهٔ داخل `PlugIns` را با پروفایل سازگار امضا کند. اگر ربات امضا فقط باندل اصلی را امضا کند، کیبورد و ویجت روی آیفون اجرا نمی‌شوند.
- هیچ App Group یا entitlement ویژه‌ای لازم نیست؛ به همین دلیل این معماری برای امضای شخصی و `zsign` ساده‌تر است.
- بعد از نصب، کیبورد را از مسیر «تنظیمات ← عمومی ← کیبورد ← کیبوردها ← افزودن کیبورد جدید ← HellboyKeys» اضافه کنید و **Allow Full Access** را روشن کنید. بدون دسترسی کامل، ارتباط داخلی با برنامه، چسباندن کلیپ‌بورد و باز کردن برنامه از کیبورد کار نمی‌کند.
- با Apple ID رایگان، امضا بعد از ۷ روز منقضی می‌شود و باید دوباره امضا شود.
- برنامه برای فعال ماندن میکروفون در پس‌زمینه از حالت پس‌زمینهٔ `audio` استفاده می‌کند؛ نشانگر نارنجی میکروفون iOS طبیعی است. اگر iOS برنامه را معلق کند، دوباره برنامه را باز کنید و جلسهٔ صوتی را روشن کنید.
- لایو آیلند در تنظیمات iOS قابل خاموش کردن است و Dynamic Island فقط روی مدل‌های دارای Dynamic Island نمایش داده می‌شود.

## ساختار پروژه

```text
HellboyKeys/
├── project.yml                         # XcodeGen، سه تارگت
├── Shared/
│   ├── HellboyTheme.swift              # تم زغالی #111518 و نارنجی #FF7A18
│   ├── HellboyFlowIPC.swift            # نام‌های Darwin notification و پورت 48231
│   ├── HellboyVoiceActivityAttributes.swift
│   ├── KeyboardLayoutData.swift        # منبع مشترک چیدمان فارسی و انگلیسی
│   └── SpeechEngine.swift              # پروتکل موتور صوت + جایگزین صادقانهٔ فاز ۱
├── HellboyKeysApp/                     # برنامهٔ SwiftUI: جلسهٔ صوتی، پیش‌نمایش، تنظیمات
├── HellboyKeyboardExtension/           # کیبورد UIKit
├── HellboyLiveIslandExtension/         # ActivityKit / Dynamic Island
├── design/tokens.json                  # توکن‌های رنگ و نتیجهٔ WCAG AA
├── docs/ARCHITECTURE.md                # معماری و نقشهٔ فاز ۲
└── .github/workflows/build-unsigned-ipa.yml
```

## معماری در یک نگاه

سیستم‌عامل iOS اجازهٔ دسترسی مستقیم به میکروفون را به افزونهٔ کیبورد نمی‌دهد. در HellboyKeys برنامهٔ میزبان میکروفون را در اختیار دارد و کیبورد فقط با Darwin notification سیگنال `start`، `stop` یا `cancel` می‌فرستد. برنامه صدا را ضبط می‌کند، جواب را در سرور داخلی `127.0.0.1:48231` می‌گذارد و با `done` یا `fail` به کیبورد خبر می‌دهد؛ کیبورد متن را با یک درخواست TCP محلی می‌گیرد و در محل نشانگر درج می‌کند. جزئیات، جدول سیگنال‌ها، محدودیت‌های امنیتی و نقشهٔ دقیق فاز ۲ در [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) آمده است.

## مجوز

کد فاز ۱ با مجوز **MIT** منتشر می‌شود؛ چون هیچ کدی از موتور `tinyasr` در آن لینک نشده است. اگر در فاز ۲ موتور `tinyasr` یا مدل‌های TZF7 با مجوز GPL-3.0-or-later اضافه شوند، نسخهٔ توزیعی ترکیبی باید تحت **GPL-3.0-or-later** منتشر شود و کد منبع آن در دسترس قرار گیرد. موتور `WhisperKit` جایگزین با مجوز MIT است، ولی حجم مدل و کیفیت فارسی آن باید جدا ارزیابی شود. مرجع حقوقی مراجع بررسی‌شده در [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md) آمده است.

## مراجع بررسی‌شده (بدون کپی کد در فاز ۱)

| مخزن | وضعیت | مجوز | آخرین کامیت | استفاده در فاز ۱ |
| --- | --- | --- | --- | --- |
| `aminghaseminia/telegram-offline-asr-tinyasr` | موجود، عمومی | GPL-3.0 | `3b29a48` (۲۰۲۶-۱۲-۰۸) | فقط بررسی نقشهٔ فاز ۲ |
| `ampl0/persian-offline-stt` | موجود، عمومی | MIT برای کد، همراه با هشدار باینری/مدل اختصاصی تلگرام | `5afa5e1` (۲۰۲۶-۱۱-۲۶) | بررسی مدل‌ها و JNI اندروید، غیرقابل استفادهٔ مستقیم در iOS |
| `davidcjw/voicekeys` | موجود، عمومی | MIT | `0538596` (۲۰۲۶-۰۶-۲۶) | الهام و اقتباس از الگوی Darwin + loopback |
| `getdictus/dictus-ios` | موجود، عمومی | MIT | `caae337` (۲۰۲۶-۱۲-۰۷) | فقط مرجع UI؛ حجم مخزن حدود ۲٫۱ گیگابایت است |

## English summary

HellboyKeys is an unsigned iOS keyboard project for Persian and English with a Hellboy theme (charcoal `#111518`, orange `#FF7A18`). Phase 1 ships a working `UIInputViewController` keyboard (Persian/English layouts, ZWNJ key, number row, spacebar cursor drag, clipboard paste strip, placeholder suggestion bar, high-contrast mic button), a SwiftUI host app that owns the microphone and speaks to the keyboard through Darwin notifications plus a loopback-only TCP server (`127.0.0.1:48231`) without App Groups, and an ActivityKit Live Activity / Dynamic Island extension. Speech recognition is intentionally a stub in Phase 1: the app records 16 kHz mono audio and runs the full IPC path, but inserts no fabricated transcript. Phase 2 will link the GPL-3.0-or-later `tinyasr` `en-fa` model through a C/XCFramework bridge behind `SpeechEngineProtocol`, with WhisperKit (MIT) as the fallback. The repository is MIT for Phase 1 and must move to GPL-3.0-or-later if GPL engine code or models are linked. A GitHub Actions workflow on `macos-15-intel` builds `HellboyKeys-unsigned.ipa`; the unsigned IPA still requires signing (zsign, `@namira_ipasign_bot`, AltStore/Sideloadly) and all three nested bundles must be signed with matching profiles.
