import SwiftUI
import UIKit

struct SettingsView: View {
    @EnvironmentObject private var voice: VoiceCoordinator
    @Environment(\.openURL) private var openURL
    @AppStorage("previewLanguage") private var previewLanguageRaw = KeyboardLanguage.persian.rawValue
    @State private var settings = KeyboardSettingsStore.load()

    private var accent: Color { HellboyTheme.accent(for: settings.accent) }

    private var previewLanguage: KeyboardLanguage {
        KeyboardLanguage(rawValue: previewLanguageRaw) ?? .persian
    }

    var body: some View {
        ZStack {
            HellboyTheme.charcoal.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("تنظیمات")
                        .font(.system(size: 24, weight: .heavy, design: .rounded))
                        .foregroundColor(HellboyTheme.text)
                    Text("تغییرات همین‌جا ذخیره می‌شوند و وقتی کیبورد با دسترسی کامل باز شود از طریق سرور داخلی به کیبورد می‌رسند.")
                        .font(.system(size: 12))
                        .foregroundColor(HellboyTheme.textMuted)
                        .fixedSize(horizontal: false, vertical: true)

                    sizeCard
                    typingCard
                    feedbackCard
                    toolbarCard
                    voiceCard
                    keyboardSetupCard
                    aboutCard
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 18)
            }
        }
        .onAppear { settings = KeyboardSettingsStore.load() }
        .onChange(of: settings) { newValue in
            KeyboardSettingsStore.save(newValue)
        }
    }

    // MARK: - Size & layout

    private var sizeCard: some View {
        HellboyCard {
            VStack(alignment: .leading, spacing: 12) {
                sectionTitle("اندازه و چیدمان کیبورد")

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(KeyboardSettings.heightPresets, id: \.titleFA) { preset in
                            chip(preset.titleFA, selected: abs(settings.keyboardHeight - preset.value) < 0.5) {
                                settings.keyboardHeight = preset.value
                            }
                        }
                    }
                }

                HStack(spacing: 10) {
                    Text("ارتفاع")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(HellboyTheme.textMuted)
                    Slider(
                        value: binding(\.keyboardHeight),
                        in: KeyboardSettings.heightRange,
                        step: 1
                    )
                    .tint(accent)
                    Text("\(Int(settings.keyboardHeight)) pt")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(HellboyTheme.text)
                        .monospacedDigit()
                        .frame(width: 52, alignment: .trailing)
                }

                KeyboardMiniPreview(settings: settings, language: previewLanguage)

                Text("یک‌دست")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(HellboyTheme.textMuted)
                Picker("یک‌دست", selection: binding(\.oneHandedMode)) {
                    ForEach(KeyboardSettings.OneHandedMode.allCases, id: \.rawValue) { mode in
                        Text(mode.titleFA).tag(mode.rawValue)
                    }
                }
                .pickerStyle(.segmented)
            }
        }
    }

    // MARK: - Keys & typing

    private var typingCard: some View {
        HellboyCard {
            VStack(alignment: .leading, spacing: 12) {
                sectionTitle("کلیدها و تایپ")
                toggleRow("ردیف اعداد", subtitle: "ردیف اعداد فارسی و انگلیسی بالای کیبورد", keyPath: \.showNumberRow)
                toggleRow("خط دور کلیدها", subtitle: "حاشیهٔ نازک برای جدا شدن کلیدها", keyPath: \.showKeyBorders)
                toggleRow("پاپ‌آپ پیش‌نمایش کلید", subtitle: "حرف بزرگ‌شده بالای کلید هنگام فشار دادن", keyPath: \.keyPressPopup)
                toggleRow("کلید نیم‌فاصله", subtitle: "دکمهٔ نیم‌فاصله (ZWNJ) در ردیف پایین فارسی", keyPath: \.showZWNJKey)
                toggleRow("حرف بزرگ خودکار (انگلیسی)", subtitle: "اول جمله و بعد از نقطه/علامت سؤال و تعجب", keyPath: \.autoCapitalization)
                toggleRow("فضای دوتایی → نقطه", subtitle: "دو بار زدن فاصله بعد از کلمه، «. » می‌سازد", keyPath: \.doubleSpacePeriod)
                toggleRow("کشیدن نوار فاصله برای نشانگر", subtitle: "کشیدن افقی روی فاصله، نشانگر را جابه‌جا می‌کند", keyPath: \.spaceCursorDrag)

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("حساسیت کشیدن فاصله")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(HellboyTheme.textMuted)
                        Spacer()
                        Text(String(format: "%.1f×", settings.spaceCursorSensitivity))
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(HellboyTheme.text)
                            .monospacedDigit()
                    }
                    Slider(
                        value: binding(\.spaceCursorSensitivity),
                        in: KeyboardSettings.sensitivityRange,
                        step: 0.1
                    )
                    .tint(accent)
                }
            }
        }
    }

    // MARK: - Feedback & appearance

    private var feedbackCard: some View {
        HellboyCard {
            VStack(alignment: .leading, spacing: 12) {
                sectionTitle("بازخورد و ظاهر")
                toggleRow("لرزش هنگام تایپ", subtitle: "بازخورد لمسی برای هر کلید و هر حرکت نشانگر", keyPath: \.hapticEnabled)
                Picker("شدت لرزش", selection: binding(\.hapticIntensity)) {
                    ForEach(KeyboardSettings.HapticIntensity.allCases, id: \.rawValue) { intensity in
                        Text(intensity.titleFA).tag(intensity.rawValue)
                    }
                }
                .pickerStyle(.segmented)
                .disabled(!settings.hapticEnabled)

                toggleRow("صدای کلیک", subtitle: "صدای استاندارد کیبورد iOS", keyPath: \.keyClickSound)
                toggleRow("برچسب‌های جمع‌وجور", subtitle: "اندازهٔ نوشتهٔ کلیدها کمی کوچک‌تر", keyPath: \.compactKeyLabels)

                Text("رنگ تأکید")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(HellboyTheme.textMuted)
                HStack(spacing: 8) {
                    ForEach(KeyboardSettings.AccentChoice.allCases, id: \.rawValue) { choice in
                        chip(choice.titleFA, selected: settings.accent == choice) {
                            settings.accent = choice
                        }
                    }
                }
            }
        }
    }

    // MARK: - Toolbar

    private var toolbarCard: some View {
        HellboyCard {
            VStack(alignment: .leading, spacing: 12) {
                sectionTitle("نوار ابزار و کلیپ‌بورد")
                toggleRow("نوار چسباندن کلیپ‌بورد", subtitle: "نیازمند دسترسی کامل", keyPath: \.clipboardStrip)
                toggleRow("نوار سریع بالا", subtitle: "کلیدهای ◄ ► برای نشانگر و چرخ‌دندهٔ تنظیمات سریع داخل کیبورد", keyPath: \.quickToolbar)
                Text("داخل خود کیبورد روی چرخ‌دنده بزن تا ارتفاع، حالت یک‌دست، ردیف اعداد، لرزش و بقیه را سریع عوض کنی؛ حتی وقتی دسترسی کامل خاموش باشد تنظیمات همان‌جا کار می‌کند.")
                    .font(.system(size: 12))
                    .foregroundColor(HellboyTheme.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: - Voice

    private var voiceCard: some View {
        HellboyCard {
            VStack(alignment: .leading, spacing: 10) {
                sectionTitle("موتور صوت آفلاین")
                Text(voice.engineName)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(accent)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    HellboyStatusPill(
                        text: voice.engineReady ? "آماده" : "در انتظار بارگذاری",
                        color: voice.engineReady ? HellboyTheme.success : HellboyTheme.warning
                    )
                    Spacer()
                }
                Picker("زبان تشخیص گفتار", selection: binding(\.speechLanguage)) {
                    Text("فارسی").tag(SpeechLanguage.persian.rawValue)
                    Text("English").tag(SpeechLanguage.english.rawValue)
                }
                .pickerStyle(.segmented)
                Text("مدل en-fa (حدود ۳۵ مگابایت) و Silero VAD داخل بستهٔ برنامه هستند و هیچ صدایی به اینترنت فرستاده نمی‌شود؛ رونویسی کاملاً روی گوشی انجام می‌شود.")
                    .font(.system(size: 12))
                    .foregroundColor(HellboyTheme.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: - Setup

    private var keyboardSetupCard: some View {
        HellboyCard {
            VStack(alignment: .leading, spacing: 10) {
                sectionTitle("راه‌اندازی کیبورد")
                Text("۱. تنظیمات ← عمومی ← کیبورد ← کیبوردها ← افزودن کیبورد جدید ← HellboyKeys")
                    .font(.system(size: 13))
                    .foregroundColor(HellboyTheme.text)
                    .fixedSize(horizontal: false, vertical: true)
                Text("۲. روی HellboyKeys بزن و «Allow Full Access» را روشن کن.")
                    .font(.system(size: 13))
                    .foregroundColor(HellboyTheme.text)
                    .fixedSize(horizontal: false, vertical: true)
                Text("۳. در همین برنامه جلسهٔ صوتی را روشن کن تا دکمهٔ میکروفون کیبورد کار کند.")
                    .font(.system(size: 13))
                    .foregroundColor(HellboyTheme.text)
                    .fixedSize(horizontal: false, vertical: true)
                Button {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        openURL(url)
                    }
                } label: {
                    Label("باز کردن تنظیمات iOS", systemImage: "gearshape.fill")
                }
                .buttonStyle(HellboySecondaryButtonStyle())
            }
        }
    }

    // MARK: - About

    private var aboutCard: some View {
        HellboyCard {
            VStack(alignment: .leading, spacing: 10) {
                sectionTitle("درباره")
                infoRow(title: "نسخه", value: "2.0.0 (فاز ۲)")
                infoRow(title: "موتور صوت", value: voice.engineName)
                infoRow(title: "وضعیت جلسه", value: voice.sessionActive ? "فعال" : "خاموش")
                Text("این نسخه کد و مدل tinyasr با مجوز GPL-3.0-or-later را لینک و توزیع می‌کند، پس کل اثر ترکیبی تحت GPL-3.0-or-later منتشر می‌شود. متن مجوز در فایل LICENSE و اطلاعیهٔ منابع در THIRD_PARTY_NOTICES.md است.")
                    .font(.system(size: 12))
                    .foregroundColor(HellboyTheme.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
                Button {
                    settings = KeyboardSettings()
                    KeyboardSettingsStore.save(settings)
                } label: {
                    Label("بازنشانی تنظیمات کیبورد", systemImage: "arrow.counterclockwise")
                }
                .buttonStyle(HellboySecondaryButtonStyle())
                Link(destination: URL(string: "https://github.com/HELBOYCODER/HellboyKeys")!) {
                    Label("مخزن GitHub", systemImage: "link")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(HellboyTheme.accent)
                }
            }
        }
    }

    // MARK: - Components

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 17, weight: .bold))
            .foregroundColor(HellboyTheme.text)
    }

    private func binding<T>(_ keyPath: WritableKeyPath<KeyboardSettings, T>) -> Binding<T> {
        Binding(
            get: { settings[keyPath: keyPath] },
            set: { newValue in
                settings[keyPath: keyPath] = newValue
            }
        )
    }

    private func toggleRow(_ title: String, subtitle: String? = nil, keyPath: WritableKeyPath<KeyboardSettings, Bool>) -> some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(HellboyTheme.text)
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 12))
                        .foregroundColor(HellboyTheme.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            Toggle("", isOn: binding(keyPath))
                .labelsHidden()
                .tint(accent)
        }
        .frame(minHeight: 44)
    }

    private func chip(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(selected ? HellboyTheme.onAccent : HellboyTheme.text)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(selected ? accent : HellboyTheme.elevated)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(selected ? Color.clear : HellboyTheme.border.opacity(0.8), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }

    private func infoRow(title: String, value: String) -> some View {
        HStack(alignment: .top) {
            Text(title)
                .font(.system(size: 13))
                .foregroundColor(HellboyTheme.textMuted)
            Spacer(minLength: 12)
            Text(value)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(HellboyTheme.text)
                .multilineTextAlignment(.trailing)
        }
    }
}
