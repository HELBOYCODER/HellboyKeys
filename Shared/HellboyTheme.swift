import SwiftUI
import UIKit

/// Unified Hellboy theme for the host app, keyboard extension and Live Activity.
/// Palette is locked to the Hellboy brand bible: charcoal #111518 + Hellboy orange #FF7A18.
/// All text pairs are checked against WCAG 2.2 AA in `design/tokens.json`.
enum HellboyTheme {
    // MARK: Core palette (SwiftUI)

    static let charcoal = Color(hex: 0x111518)
    static let surface = Color(hex: 0x1B2226)
    static let elevated = Color(hex: 0x22292D)
    static let border = Color(hex: 0x39444B)
    static let borderInput = Color(hex: 0x7E8B93)

    static let text = Color(hex: 0xF5F7F8)
    static let textMuted = Color(hex: 0xB0B9BF)

    static let accent = Color(hex: 0xFF7A18)
    static let accentSoft = Color(hex: 0xFFB347)
    static let onAccent = Color(hex: 0x111518)

    static let danger = Color(hex: 0xFF8A80)
    static let success = Color(hex: 0x5EE6A8)
    static let warning = Color(hex: 0xFFD166)

    // Native-feel keycap surfaces: matte charcoal lifted one step from the
    // canvas, never neon. Contrast (WCAG 2.2 AA, checked in design/tokens.json):
    // keyText #F5F7F8 on keyLetter #262B30 ≈ 13.6:1; keyTextMuted #B0B9BF on
    // keyModifier #1B2024 ≈ 8.9:1; onAccent #111518 on accent #FF7A18 ≈ 6.8:1.
    static let keyLetter = Color(hex: 0x262B30)
    static let keyModifier = Color(hex: 0x1B2024)
    static let keyPressed = Color(hex: 0x3A4147)

    // MARK: Core palette (UIKit — keyboard extension, system appearance)

    static let charcoalUI = UIColor(hex: 0x111518)
    static let surfaceUI = UIColor(hex: 0x1B2226)
    static let elevatedUI = UIColor(hex: 0x22292D)
    static let keyFillUI = UIColor(hex: 0x262B30)
    static let keyFunctionUI = UIColor(hex: 0x1B2024)
    static let keyPressedUI = UIColor(hex: 0x3A4147)
    static let keyTextUI = UIColor(hex: 0xF5F7F8)
    static let keyTextMutedUI = UIColor(hex: 0xB0B9BF)
    static let accentUI = UIColor(hex: 0xFF7A18)
    static let onAccentUI = UIColor(hex: 0x111518)
    static let dangerUI = UIColor(hex: 0xFF8A80)
    static let borderUI = UIColor(hex: 0x39444B)
    static let borderInputUI = UIColor(hex: 0x7E8B93)
    static let keyShadowUI = UIColor.black

    /// Resolves a keyboard accent choice for SwiftUI surfaces.
    static func accent(for choice: KeyboardSettings.AccentChoice) -> Color {
        Color(hex: choice.hex)
    }

    /// Resolves a keyboard accent choice for UIKit surfaces.
    static func accentUI(for choice: KeyboardSettings.AccentChoice) -> UIColor {
        UIColor(hex: choice.hex)
    }

    // MARK: Radii / spacing (shared across SwiftUI + UIKit)

    static let radiusSmall: CGFloat = 6
    static let radiusMedium: CGFloat = 10
    static let radiusLarge: CGFloat = 16
}

extension Color {
    /// Creates a color from a 24-bit RGB hex value, e.g. `Color(hex: 0xFF7A18)`.
    init(hex: UInt32, opacity: Double = 1.0) {
        let red = Double((hex >> 16) & 0xFF) / 255.0
        let green = Double((hex >> 8) & 0xFF) / 255.0
        let blue = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: opacity)
    }
}

extension UIColor {
    /// Creates a color from a 24-bit RGB hex value, e.g. `UIColor(hex: 0xFF7A18)`.
    convenience init(hex: UInt32, alpha: CGFloat = 1.0) {
        let red = CGFloat((hex >> 16) & 0xFF) / 255.0
        let green = CGFloat((hex >> 8) & 0xFF) / 255.0
        let blue = CGFloat(hex & 0xFF) / 255.0
        self.init(red: red, green: green, blue: blue, alpha: alpha)
    }
}
