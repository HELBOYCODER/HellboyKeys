import Foundation

enum KeyboardLanguage: String, CaseIterable {
    case persian = "fa"
    case english = "en"

    var shortLabel: String {
        switch self {
        case .persian: return "فا"
        case .english: return "EN"
        }
    }

    var nameFA: String {
        switch self {
        case .persian: return "فارسی"
        case .english: return "انگلیسی"
        }
    }
}

enum KeyboardPage: Equatable {
    case letters
    case symbols
    case emoji
}

enum KeyAction: Equatable {
    case insert(String)
    case backspace
    case shift
    case pageToggle
    case emojiToggle
    case languageToggle
    case space
    case ret
    case mic
}

struct KeySpec: Equatable {
    enum Style: Equatable {
        case letter
        case function
        case accent
    }

    let id: String
    let title: String
    let systemImage: String?
    let action: KeyAction
    let style: Style
}

/// Single source of truth for the Persian / English Gboard-style layouts.
/// Used by the keyboard extension and by the host app's layout preview.
enum KeyboardLayoutData {
    static let persianRow1 = ["ض", "ص", "ث", "ق", "ف", "غ", "ع", "ه", "خ", "ح", "ج", "چ"]
    static let persianRow2 = ["ش", "س", "ی", "ب", "ل", "ا", "ت", "ن", "م", "ک", "گ"]
    static let persianRow3 = ["ظ", "ط", "ز", "ر", "ذ", "د", "پ", "و"]

    static let symbolRow1 = ["،", "؟", "!", "؛", ":", "«", "»", "(", ")", "ـ"]
    static let symbolRow2 = ["@", "#", "$", "%", "&", "*", "-", "_", "+", "="]
    static let symbolRow3 = ["/", "\\", "|", "~", "<", ">", "[", "]", "{", "}"]

    static let zwnj = "\u{200C}"

    /// Curated Gboard-style emoji grid: 5 rows × 8 columns.
    static let emojiRows: [[String]] = [
        ["😀", "😃", "😄", "😁", "😆", "😅", "😂", "🙂"],
        ["🙃", "😉", "😊", "😇", "🥰", "😍", "😘", "😋"],
        ["😎", "🤩", "🥳", "🤔", "🤗", "😢", "😭", "😡"],
        ["🥺", "😴", "👍", "👏", "🙏", "👌", "🤝", "💪"],
        ["❤️", "🧡", "🔥", "✨", "🎉", "💯", "✅", "⚡"]
    ]

    static func numberRow(language: KeyboardLanguage) -> [KeySpec] {
        let digits: [String]
        switch language {
        case .persian:
            digits = ["۱", "۲", "۳", "۴", "۵", "۶", "۷", "۸", "۹", "۰"]
        case .english:
            digits = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"]
        }
        return digits.map { characterKey($0, idPrefix: "num") }
    }

    static func letterRows(language: KeyboardLanguage, page: KeyboardPage, shifted: Bool) -> [[KeySpec]] {
        switch page {
        case .symbols:
            return [
                symbolRow1.map { characterKey($0, idPrefix: "sym") },
                symbolRow2.map { characterKey($0, idPrefix: "sym") },
                symbolRow3.map { characterKey($0, idPrefix: "sym") }
            ]
        case .emoji:
            return emojiRows.enumerated().map { rowIndex, row in
                row.enumerated().map { columnIndex, emoji in
                    KeySpec(
                        id: "emoji-\(rowIndex)-\(columnIndex)",
                        title: emoji,
                        systemImage: nil,
                        action: .insert(emoji),
                        style: .letter
                    )
                }
            }
        case .letters:
            break
        }

        switch language {
        case .persian:
            let punctuation = KeySpec(id: "fa-question", title: "؟", systemImage: nil, action: .insert("؟"), style: .letter)
            return [
                persianRow1.map { characterKey($0, idPrefix: "fa") },
                persianRow2.map { characterKey($0, idPrefix: "fa") },
                [punctuation] + persianRow3.map { characterKey($0, idPrefix: "fa") } + [backspaceKey]
            ]
        case .english:
            let row1 = (shifted ? "QWERTYUIOP" : "qwertyuiop").map { characterKey(String($0), idPrefix: "en") }
            let row2 = (shifted ? "ASDFGHJKL" : "asdfghjkl").map { characterKey(String($0), idPrefix: "en") }
            let row3Letters = (shifted ? "ZXCVBNM" : "zxcvbnm").map { characterKey(String($0), idPrefix: "en") }
            return [row1, row2, [shiftKey(active: shifted)] + row3Letters + [backspaceKey]]
        }
    }

    static func characterKey(_ text: String, idPrefix: String) -> KeySpec {
        KeySpec(id: "\(idPrefix)-\(text)", title: text, systemImage: nil, action: .insert(text), style: .letter)
    }

    static let backspaceKey = KeySpec(
        id: "backspace",
        title: "",
        systemImage: "delete.left.fill",
        action: .backspace,
        style: .function
    )

    static func shiftKey(active: Bool) -> KeySpec {
        KeySpec(
            id: "shift",
            title: "",
            systemImage: active ? "shift.fill" : "shift",
            action: .shift,
            style: .function
        )
    }

    static func spaceTitle(language: KeyboardLanguage) -> String {
        language == .persian ? "فاصله" : "space"
    }

    static func returnTitle(language: KeyboardLanguage) -> String {
        language == .persian ? "بازگشت" : "return"
    }

    static func clipboardTitle(hasFullAccess: Bool, hasStrings: Bool) -> String {
        if !hasFullAccess { return "چسباندن از کلیپ‌بورد (دسترسی کامل خاموش است)" }
        return hasStrings ? "چسباندن از کلیپ‌بورد" : "کلیپ‌بورد خالی است"
    }
}
