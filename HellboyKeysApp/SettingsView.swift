import SwiftUI
import UIKit

struct SettingsView: View {
    @EnvironmentObject private var voice: VoiceCoordinator
    @Environment(\.openURL) private var openURL
    @AppStorage("previewLanguage") private var previewLanguageRaw = KeyboardLanguage.persian.rawValue

    var body: some View {
        ZStack {
            HellboyTheme.charcoal.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("تنظیمات")
                        .font(.system(size: 24, weight: .heavy, design: .rounded))
                        .foregroundColor(HellboyTheme.text)

                    keyboardSetupCard
                    previewCard
                    aboutCard
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 18)
            }
        }
    }

    private var keyboardSetupCard: some View {
        HellboyCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("راه‌اندازی کیبورد")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(HellboyTheme.text)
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

    private var previewCard: some View {
        HellboyCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("ترجیحات پیش‌نمایش")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(HellboyTheme.text)
                Picker("زبان پیش‌نمایش", selection: $previewLanguageRaw) {
                    Text("فارسی").tag(KeyboardLanguage.persian.rawValue)
                    Text("English").tag(KeyboardLanguage.english.rawValue)
                }
                .pickerStyle(.segmented)
                Text("این ترجیح فقط چیدمان صفحهٔ پیش‌نمایش را عوض می‌کند. در فاز ۱ کیبورد و برنامه App Group ندارند، پس تنظیمات مشترکی بین آن‌ها ردوبدل نمی‌شود؛ زبان کیبورد را با کلید «فا / EN» داخل خود کیبورد عوض کن.")
                    .font(.system(size: 12))
                    .foregroundColor(HellboyTheme.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var aboutCard: some View {
        HellboyCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("درباره")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(HellboyTheme.text)
                infoRow(title: "نسخه", value: "1.0.0 (فاز ۱)")
                infoRow(title: "موتور صوت", value: voice.engineName)
                infoRow(title: "وضعیت جلسه", value: voice.sessionActive ? "فعال" : "خاموش")
                Text("مجوز کد فاز ۱: MIT. اگر در فاز ۲ موتور tinyasr با مجوز GPL-3.0-or-later لینک شود، نسخهٔ توزیعی باید GPL-3.0-or-later باشد.")
                    .font(.system(size: 12))
                    .foregroundColor(HellboyTheme.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
                Link(destination: URL(string: "https://github.com/HELBOYCODER/HellboyKeys")!) {
                    Label("مخزن GitHub", systemImage: "link")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(HellboyTheme.accent)
                }
            }
        }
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
