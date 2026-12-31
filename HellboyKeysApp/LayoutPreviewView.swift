import SwiftUI

struct LayoutPreviewView: View {
    @AppStorage("previewLanguage") private var previewLanguageRaw = KeyboardLanguage.persian.rawValue

    private var language: KeyboardLanguage {
        KeyboardLanguage(rawValue: previewLanguageRaw) ?? .persian
    }

    var body: some View {
        ZStack {
            HellboyTheme.charcoal.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("پیش‌نمایش چیدمان")
                        .font(.system(size: 24, weight: .heavy, design: .rounded))
                        .foregroundColor(HellboyTheme.text)
                    Text("چیدمان واقعی کیبورد با همان فایل مشترک ساخته شده است. کلیدها در این صفحه فقط نمایشی‌اند.")
                        .font(.system(size: 13))
                        .foregroundColor(HellboyTheme.textMuted)
                        .fixedSize(horizontal: false, vertical: true)

                    Picker("زبان", selection: $previewLanguageRaw) {
                        Text("فارسی").tag(KeyboardLanguage.persian.rawValue)
                        Text("English").tag(KeyboardLanguage.english.rawValue)
                    }
                    .pickerStyle(.segmented)

                    keyboardPreview
                    featureList
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 18)
            }
        }
    }

    private var keyboardPreview: some View {
        VStack(spacing: 4) {
            HStack(spacing: 6) {
                Text("آماده")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(HellboyTheme.textMuted)
                Spacer()
                ForEach(0..<3, id: \.self) { _ in
                    Text("…")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(HellboyTheme.textMuted)
                        .frame(width: 28, height: 20)
                        .background(RoundedRectangle(cornerRadius: 5).fill(HellboyTheme.surface))
                }
            }
            .padding(.horizontal, 4)

            Text(KeyboardLayoutData.clipboardTitle(hasFullAccess: true, hasStrings: true))
                .font(.system(size: 11))
                .foregroundColor(HellboyTheme.textMuted)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 8)
                .frame(height: 24)
                .background(RoundedRectangle(cornerRadius: 6).fill(HellboyTheme.surface))

            keyboardRows
                .environment(\.layoutDirection, .leftToRight)

            bottomRow
                .environment(\.layoutDirection, .leftToRight)
        }
        .padding(6)
        .background(
            RoundedRectangle(cornerRadius: HellboyTheme.radiusLarge, style: .continuous)
                .fill(HellboyTheme.charcoal)
        )
        .overlay(
            RoundedRectangle(cornerRadius: HellboyTheme.radiusLarge, style: .continuous)
                .stroke(HellboyTheme.border.opacity(0.7), lineWidth: 1)
        )
        .environment(\.layoutDirection, .rightToLeft)
    }

    private var keyboardRows: some View {
        VStack(spacing: 4) {
            previewRow(KeyboardLayoutData.numberRow(language: language), height: 30)
            ForEach(Array(KeyboardLayoutData.letterRows(language: language, page: .letters, shifted: false).enumerated()), id: \.offset) { item in
                previewRow(item.element, height: 38)
            }
        }
    }

    private func previewRow(_ keys: [KeySpec], height: CGFloat) -> some View {
        HStack(spacing: 4) {
            ForEach(Array(keys.enumerated()), id: \.offset) { item in
                previewKey(item.element, height: height)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private var bottomRow: some View {
        HStack(spacing: 4) {
            previewKey(KeySpec(id: "preview-123", title: "123", systemImage: nil, action: .pageToggle, style: .function), height: 40)
                .frame(width: 40)
            previewKey(KeySpec(id: "preview-lang", title: language.shortLabel, systemImage: nil, action: .languageToggle, style: .function), height: 40)
                .frame(width: 38)
            if language == .persian {
                previewKey(KeySpec(id: "preview-zwnj", title: "نیم‌فاصله", systemImage: nil, action: .insert(KeyboardLayoutData.zwnj), style: .function), height: 40, fontSize: 10)
                    .frame(width: 56)
            } else {
                previewKey(KeySpec(id: "preview-dot", title: ".", systemImage: nil, action: .insert("."), style: .function), height: 40)
                    .frame(width: 34)
            }
            previewKey(KeySpec(id: "preview-mic", title: "", systemImage: "mic.fill", action: .mic, style: .accent), height: 40)
                .frame(width: 42)
            previewKey(KeySpec(id: "preview-space", title: KeyboardLayoutData.spaceTitle(language: language), systemImage: nil, action: .space, style: .letter), height: 40, fontSize: 12)
                .frame(maxWidth: .infinity)
            previewKey(KeySpec(id: "preview-return", title: KeyboardLayoutData.returnTitle(language: language), systemImage: nil, action: .ret, style: .function), height: 40, fontSize: 11)
                .frame(width: 52)
        }
    }

    private func previewKey(_ key: KeySpec, height: CGFloat, fontSize: CGFloat = 17) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(key.style == .accent ? HellboyTheme.accent : (key.style == .function ? HellboyTheme.surface : HellboyTheme.elevated))
            if let image = key.systemImage {
                Image(systemName: image)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(key.style == .accent ? HellboyTheme.onAccent : HellboyTheme.text)
            } else {
                Text(key.title)
                    .font(.system(size: fontSize, weight: .medium))
                    .foregroundColor(key.style == .accent ? HellboyTheme.onAccent : HellboyTheme.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .padding(.horizontal, 2)
            }
        }
        .frame(height: height)
    }

    private var featureList: some View {
        HellboyCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("ویژگی‌های فاز ۱")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(HellboyTheme.text)
                featureRow("ردیف اعداد فارسی و انگلیسی")
                featureRow("نیم‌فاصله (ZWNJ) در ردیف پایین کیبورد فارسی")
                featureRow("کشیدن نوار فاصله برای جابه‌جایی نشانگر")
                featureRow("نوار چسباندن کلیپ‌بورد با دکمهٔ جداگانه")
                featureRow("نوار پیشنهاد واژه به‌صورت جایگزین (فاز ۲)")
                featureRow("دکمهٔ میکروفون نارنجی با کنتراست بالا")
            }
        }
    }

    private func featureRow(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(HellboyTheme.accent)
            Text(text)
                .font(.system(size: 14))
                .foregroundColor(HellboyTheme.text)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
