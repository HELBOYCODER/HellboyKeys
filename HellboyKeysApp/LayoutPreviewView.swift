import SwiftUI

/// Live preview of the real keyboard proportions. Reads the same
/// `KeyboardSettings` and `KeyboardLayoutData` as `KeyboardViewController`, so
/// height, number row, borders, compact labels, one-handed mode, accent and the
/// key preview bubble all show up before the user opens the keyboard.
struct KeyboardMiniPreview: View {
    let settings: KeyboardSettings
    let language: KeyboardLanguage

    private var accent: Color { HellboyTheme.accent(for: settings.accent) }
    private var keyboardHeight: CGFloat { CGFloat(settings.keyboardHeight) }
    private var topBarHeight: CGFloat { settings.quickToolbar ? 28 : 22 }
    private var clipboardHeight: CGFloat { settings.clipboardStrip ? 22 : 0 }

    private var dataRowCount: Int {
        settings.showNumberRow ? 4 : 3
    }

    private var rowSpacing: CGFloat {
        let rowsArea = keyboardHeight - 8 - topBarHeight - (settings.clipboardStrip ? 8 : 4) - clipboardHeight
        let total = max(rowsArea - 42, 80)
        let count = CGFloat(dataRowCount)
        let sumUnits: CGFloat = settings.showNumberRow ? 3.72 : 3
        var unit = (total - 8 * count) / sumUnits
        if unit > 46 {
            unit = 46
            let leftover = total - unit * sumUnits
            return min(max(leftover / count, 8), 18)
        }
        return 8
    }

    private var unitHeight: CGFloat {
        let rowsArea = keyboardHeight - 8 - topBarHeight - (settings.clipboardStrip ? 8 : 4) - clipboardHeight
        let total = max(rowsArea - 42, 80)
        let count = CGFloat(dataRowCount)
        let spacing = rowSpacing
        let sumUnits: CGFloat = settings.showNumberRow ? 3.72 : 3
        var unit = (total - spacing * count) / sumUnits
        if unit > 46 { unit = 46 }
        return min(max(unit, 24), 46)
    }

    var body: some View {
        GeometryReader { geo in
            let contentWidth: CGFloat = settings.oneHanded == .off ? geo.size.width : geo.size.width * 0.83
            ZStack(alignment: alignment) {
                HellboyTheme.charcoal
                VStack(spacing: 4) {
                    toolbar
                    if settings.clipboardStrip { clipboardStrip }
                    keyRows
                    bottomRow
                }
                .padding(.horizontal, 3)
                .padding(.top, 4)
                .padding(.bottom, 4)
                .frame(width: contentWidth, height: keyboardHeight)
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: alignment)
        }
        .frame(height: keyboardHeight)
        .clipShape(RoundedRectangle(cornerRadius: HellboyTheme.radiusLarge, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: HellboyTheme.radiusLarge, style: .continuous)
                .stroke(HellboyTheme.border.opacity(0.8), lineWidth: 1)
        )
    }

    private var alignment: Alignment {
        switch settings.oneHanded {
        case .left: return .leading
        case .right: return .trailing
        default: return .center
        }
    }

    private var toolbar: some View {
        HStack(spacing: 2) {
            Text("آماده")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(HellboyTheme.textMuted)
            Spacer()
            if settings.quickToolbar {
                Image(systemName: "chevron.left").font(.system(size: 12, weight: .semibold))
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold))
                Image(systemName: "slider.horizontal.3").font(.system(size: 12, weight: .semibold))
            }
            if settings.oneHanded != .off {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(accent)
            }
        }
        .foregroundColor(HellboyTheme.textMuted)
        .padding(.horizontal, 4)
        .frame(height: topBarHeight)
    }

    private var clipboardStrip: some View {
        Text("چسباندن از کلیپ‌بورد")
            .font(.system(size: 11))
            .foregroundColor(HellboyTheme.textMuted)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 8)
            .frame(height: 22)
            .background(RoundedRectangle(cornerRadius: 6).fill(HellboyTheme.surface))
    }

    private var keyRows: some View {
        VStack(spacing: rowSpacing) {
            if settings.showNumberRow {
                row(KeyboardLayoutData.numberRow(language: language), height: unitHeight * 0.72)
            }
            ForEach(Array(KeyboardLayoutData.letterRows(language: language, page: .letters, shifted: false).enumerated()), id: \.offset) { item in
                row(item.element, height: unitHeight, demoPopupAt: item.offset == 1 ? 1 : nil)
            }
        }
    }

    private func row(_ keys: [KeySpec], height: CGFloat, demoPopupAt: Int? = nil) -> some View {
        HStack(spacing: 6) {
            ForEach(Array(keys.enumerated()), id: \.offset) { item in
                previewKey(item.element, height: height, showPopup: demoPopupAt == item.offset)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private var bottomRow: some View {
        HStack(spacing: 6) {
            previewKey(KeySpec(id: "p-123", title: "123", systemImage: nil, action: .pageToggle, style: .function), height: 42)
                .frame(width: 44)
            previewKey(KeySpec(id: "p-lang", title: language.shortLabel, systemImage: nil, action: .languageToggle, style: .function), height: 42)
                .frame(width: 40)
            if language == .persian && settings.showZWNJKey {
                previewKey(KeySpec(id: "p-zwnj", title: "نیم‌فاصله", systemImage: nil, action: .insert(KeyboardLayoutData.zwnj), style: .function), height: 42)
                    .frame(width: 58)
            } else if language == .english {
                previewKey(KeySpec(id: "p-dot", title: ".", systemImage: nil, action: .insert("."), style: .letter), height: 42)
                    .frame(width: 36)
            }
            previewKey(KeySpec(id: "p-emoji", title: "", systemImage: "face.smiling", action: .emojiToggle, style: .function), height: 42)
                .frame(width: 40)
            previewKey(KeySpec(id: "p-mic", title: "", systemImage: "mic.fill", action: .mic, style: .accent), height: 42)
                .frame(width: 44)
            previewKey(KeySpec(id: "p-space", title: KeyboardLayoutData.spaceTitle(language: language), systemImage: nil, action: .space, style: .letter), height: 42)
                .frame(maxWidth: .infinity)
            previewKey(KeySpec(id: "p-return", title: KeyboardLayoutData.returnTitle(language: language), systemImage: nil, action: .ret, style: .accent), height: 42)
                .frame(width: 54)
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    private func previewKey(_ spec: KeySpec, height: CGFloat, showPopup: Bool = false) -> some View {
        let scale: CGFloat = settings.compactKeyLabels ? 0.88 : 1.0
        let fontSize: CGFloat
        switch spec.style {
        case .accent: fontSize = min(max(height * 0.46, 14), 22)
        case .function: fontSize = min(max(height * 0.36, 11), 16)
        case .letter: fontSize = min(max(height * 0.5, 15), 24)
        }
        let fill: Color
        let foreground: Color
        switch spec.style {
        case .letter:
            fill = HellboyTheme.keyLetter
            foreground = HellboyTheme.text
        case .function:
            fill = HellboyTheme.keyModifier
            foreground = HellboyTheme.text
        case .accent:
            fill = accent
            foreground = HellboyTheme.onAccent
        }
        return ZStack {
            RoundedRectangle(cornerRadius: 5.5, style: .continuous).fill(fill)
            if let image = spec.systemImage {
                Image(systemName: image)
                    .font(.system(size: fontSize * scale * 0.85, weight: .semibold))
                    .foregroundColor(foreground)
            } else {
                let adjusted: CGFloat
                if spec.style == .letter {
                    adjusted = spec.title.count > 1 ? fontSize * 0.74 : fontSize * scale
                } else {
                    adjusted = spec.title.count > 1 ? min(fontSize * scale * 0.62, 13) : fontSize * scale * 0.78
                }
                Text(spec.title)
                    .font(.system(size: adjusted, weight: spec.style == .letter ? .regular : .semibold))
                    .foregroundColor(foreground)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .padding(.horizontal, 2)
            }
        }
        .frame(height: height)
        .overlay(
            RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                .stroke(settings.showKeyBorders ? HellboyTheme.borderInput.opacity(0.8) : Color.clear, lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.35), radius: 0, x: 0, y: 1)
        .overlay(alignment: .top) {
            if showPopup && settings.keyPressPopup && spec.style == .letter {
                Text(spec.title)
                    .font(.system(size: fontSize * 1.28, weight: .regular))
                    .foregroundColor(HellboyTheme.text)
                    .frame(width: 36, height: 46)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous).fill(HellboyTheme.keyPressed)
                    )
                    .shadow(color: .black.opacity(0.38), radius: 4, x: 0, y: 2)
                    .offset(y: -36)
                    .zIndex(2)
            }
        }
    }
}

struct LayoutPreviewView: View {
    @AppStorage("previewLanguage") private var previewLanguageRaw = KeyboardLanguage.persian.rawValue
    @State private var settings = KeyboardSettingsStore.load()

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
                    Text("همان تنظیمات واقعی کیبورد: ارتفاع، ردیف اعداد، خط کلیدها، پاپ‌آپ، یک‌دستی و رنگ تأکید. کلیدها اینجا فقط نمایشی‌اند.")
                        .font(.system(size: 13))
                        .foregroundColor(HellboyTheme.textMuted)
                        .fixedSize(horizontal: false, vertical: true)

                    Picker("زبان", selection: $previewLanguageRaw) {
                        Text("فارسی").tag(KeyboardLanguage.persian.rawValue)
                        Text("English").tag(KeyboardLanguage.english.rawValue)
                    }
                    .pickerStyle(.segmented)

                    KeyboardMiniPreview(settings: settings, language: language)
                    featureList
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 18)
            }
        }
        .onAppear { settings = KeyboardSettingsStore.load() }
        .onReceive(NotificationCenter.default.publisher(for: KeyboardSettingsStore.didChangeNotification)) { _ in
            settings = KeyboardSettingsStore.load()
        }
    }

    private var featureList: some View {
        HellboyCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("ویژگی‌های فاز ۲")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(HellboyTheme.text)
                featureRow("موتور آفلاین tinyasr با مدل en-fa (فارسی + انگلیسی)")
                featureRow("درج فوری حروف روی touchDown مثل کیبورد خود آیفون")
                featureRow("اندازهٔ کلیدها، ارتفاع، حالت یک‌دست و تنظیمات سریع داخل کیبورد")
                featureRow("پاپ‌آپ کلید، خط کلیدها، لرزش و صدای کلیک قابل تنظیم")
                featureRow("ردیف اعداد، نیم‌فاصله، ایموجی و کشیدن نوار فاصله")
                featureRow("کلیدهای ◄ ► نوار ابزار برای حرکت نشانگر")
                featureRow("فضای دوتایی → نقطه، و تکرار حذف با تسریع و حذف کلمه")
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
